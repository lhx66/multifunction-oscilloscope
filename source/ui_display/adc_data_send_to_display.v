`timescale 1ns/100ps
// 修正版：统一在时序 always 块使用非阻塞赋值 <=，并修复 prev_sample_valid 的单一驱动问题。
// 保留触发同步、滞回、去抖、deferred trigger、读写握手与读侧 flush 的逻辑。
module adc_data_send_to_display #(
    parameter integer DATA_W = 12,
    parameter integer COLUMNS = 1024,
    parameter integer RAM_OUTPUT_LATENCY = 1,
    parameter integer TRIG_HYST = 0,          // 滞回 (LSB)
    parameter integer TRIG_DEBOUNCE = 1      // 防抖: 连续 N 个样点满足触发判定
)(
    input  wire                     sys_rst_n,
    // 写域（ADC 时钟域）
    input  wire                     adc_clk,
    input  wire [DATA_W-1:0]        adc_sample_in1,
    input  wire [DATA_W-1:0]        adc_sample_in2,
    input  wire [31:0]              sample_div_in,
    input  wire [DATA_W-1:0]        trigger_level_in, // 异步输入到 adc_clk 域
    input  wire                     acq_mode,
    input  wire                     trig_en,
    input  wire                     edge_sel,       // 0 rising, 1 falling
    input  wire                     auto_trig_en,
    input  wire [1:0]               trig_mode,      // 00 ch1, 01 ch2, 10 any
    // 读域（HDMI/显示时钟域）
    input  wire                     dpram_rd_clk,
    input  wire [$clog2(COLUMNS)-1:0] hdmi_x,
    input  wire                     frame_start,
    output wire [2*DATA_W-1:0]      display_data1,
    output wire [2*DATA_W-1:0]      display_data2
);

    // constants
    localparam integer AUTO_TIMEOUT_SAMPLES = 1000000;
    localparam integer RAM_DEPTH = COLUMNS * 2;
    localparam integer ADDR_W = $clog2(RAM_DEPTH);
    localparam integer PING_BASE = 0;
    localparam integer PONG_BASE = COLUMNS;
    localparam integer HDMI_X_W = $clog2(COLUMNS);
    localparam integer PACK_W = 2*DATA_W;

    // ensure streak width at least 1
    localparam integer TRIG_STREAK_W = ($clog2(TRIG_DEBOUNCE + 1) == 0) ? 1 : $clog2(TRIG_DEBOUNCE + 1);

    // ---------- 写域信号（模块作用域） ----------
    reg [DATA_W-1:0] cur_min1, cur_max1;
    reg [DATA_W-1:0] cur_min2, cur_max2;
    reg [31:0] sample_cnt;
    reg [31:0] sample_div_pending;
    reg [31:0] samples_per_bucket_eff;

    // trigger_level 同步寄存
    reg [DATA_W-1:0] trigger_level_reg;       // 同 adc_clk 域的 current level
    reg [DATA_W-1:0] trigger_level_reg_prev;  // previous value for change detection
    reg trigger_level_reg_valid;              // 标记已经稳定过一次

    reg armed;
    reg write_bank;
    reg [HDMI_X_W-1:0] bucket_idx;
    reg [31:0] since_idle_cnt;

    // prev samples for triggering:
    reg [DATA_W-1:0] prev_sample1;
    reg [DATA_W-1:0] prev_sample2;
    reg prev_sample1_valid;
    reg prev_sample2_valid;

    // NEW: flag to request clearing prev_sample_valid (only set by trigger sync block)
    reg prev_sample_valid_clear_flag;

    reg [PACK_W-1:0] packed_write_data_ch1;
    reg [PACK_W-1:0] packed_write_data_ch2;
    reg write_enable_pulse;

    // deferred trigger (single-shot while req_pending)
    reg deferred_trigger;

    // trigger helper (module scope)
    reg trig_detected;
    reg [TRIG_STREAK_W-1:0] trig_streak1;
    reg [TRIG_STREAK_W-1:0] trig_streak2;
    reg trig_asserted; // final debounced assertion (one-cycle)

    // temporaries used in trigger computation (moved to module scope to avoid in-always decl)
    reg [DATA_W-1:0] low_thr;
    reg [DATA_W-1:0] high_thr;
    reg [DATA_W-1:0] lvl_cur;
    reg [DATA_W-1:0] lvl_prev;

    // write registers
    reg [ADDR_W-1:0] write_idx_reg;
    reg [ADDR_W-1:0] write_idx_capture;
    reg [PACK_W-1:0] packed_write_data_reg_ch1;
    reg [PACK_W-1:0] packed_write_data_reg_ch2;
    reg wr_pulse_reg;
    reg write_req;

    // request/ack handshake
    reg req_toggle_adc;
    reg req_pending_adc;
    reg req_toggle_pending_adc;
    reg req_bank_adc;
    reg write_bank_for_capture;

    // ack sync into ADC domain
    reg ack_sync0_adc, ack_sync1_adc;
    reg ack_sync1_adc_prev;

    // ---------- 读域信号 (模块作用域) ----------
    wire [PACK_W-1:0] ram_q_ch1;
    wire [PACK_W-1:0] ram_q_ch2;

    reg [PACK_W-1:0] ram_q_ch1_stage [0:RAM_OUTPUT_LATENCY-1];
    reg [PACK_W-1:0] ram_q_ch2_stage [0:RAM_OUTPUT_LATENCY-1];

    reg [PACK_W-1:0] display_data1_reg;
    reg [PACK_W-1:0] display_data2_reg;
    assign display_data1 = display_data1_reg;
    assign display_data2 = display_data2_reg;

    reg [ADDR_W-1:0] rd_addr_reg;
    reg rden_reg;

    reg write_bank_sync0_rd, write_bank_sync1_rd;
    reg req_sync0_rd, req_sync1_rd;
    reg req_seen_rd;
    reg req_bank_sync0_rd, req_bank_sync1_rd;
    reg pending_req_switch_rd;
    reg pending_req_bank_rd;
    reg [$clog2(RAM_OUTPUT_LATENCY+2)-1:0] suppress_read_cnt;
    reg ack_toggle_rd;
    reg read_bank_active;

    wire in_valid_col = (hdmi_x < COLUMNS);
    reg [HDMI_X_W-1:0] hdmi_x_pipe [0:RAM_OUTPUT_LATENCY-1];
    reg in_valid_pipe [0:RAM_OUTPUT_LATENCY-1];

    // helper clamp
    function [31:0] clamp_sample_div;
        input [31:0] v;
        begin
            if (v == 0) clamp_sample_div = 1;
            else if (v > 1000_000_0) clamp_sample_div = 1000_000_0;
            else clamp_sample_div = v;
        end
    endfunction

    // ---------- ack sync ----------
    always @(posedge adc_clk or negedge sys_rst_n) begin
        if (!sys_rst_n) begin
            ack_sync0_adc <= 1'b0;
            ack_sync1_adc <= 1'b0;
            ack_sync1_adc_prev <= 1'b0;
        end else begin
            ack_sync0_adc <= ack_toggle_rd;
            ack_sync1_adc <= ack_sync0_adc;
            ack_sync1_adc_prev <= ack_sync1_adc;
        end
    end

    // ---------- trigger_level 同步到 ADC 域（两级同步） & 变化检测 ----------
    // NOTE: 不直接写 prev_sample*_valid；而是产生 prev_sample_valid_clear_flag，由采样 always 使用该标志清 valid
    always @(posedge adc_clk or negedge sys_rst_n) begin
        if (!sys_rst_n) begin
            trigger_level_reg <= {DATA_W{1'b0}};
            trigger_level_reg_prev <= {DATA_W{1'b0}};
            trigger_level_reg_valid <= 1'b0;
            prev_sample_valid_clear_flag <= 1'b0;
        end else begin
            trigger_level_reg_prev <= trigger_level_reg;
            trigger_level_reg <= trigger_level_in;
            if (trigger_level_reg_valid == 1'b0) trigger_level_reg_valid <= 1'b1;

            // If trigger level changed, assert a one-cycle clear flag (sample block will clear valids)
            if (trigger_level_reg != trigger_level_reg_prev) begin
                prev_sample_valid_clear_flag <= 1'b1;
            end else begin
                prev_sample_valid_clear_flag <= 1'b0;
            end
        end
    end

    // ---------- 写域：采样/触发/聚合/写入逻辑(含滞回+防抖) ----------
    integer kk;
    always @(posedge adc_clk or negedge sys_rst_n) begin
        if (!sys_rst_n) begin
            cur_min1 <= {DATA_W{1'b1}};
            cur_max1 <= {DATA_W{1'b0}};
            cur_min2 <= {DATA_W{1'b1}};
            cur_max2 <= {DATA_W{1'b0}};
            sample_cnt <= 32'd0;
            sample_div_pending <= 32'd10;
            samples_per_bucket_eff <= 32'd10;
            armed <= 1'b0;
            write_bank <= 1'b0;
            bucket_idx <= {HDMI_X_W{1'b0}};
            since_idle_cnt <= 32'd0;
            prev_sample1 <= {DATA_W{1'b0}};
            prev_sample2 <= {DATA_W{1'b0}};
            prev_sample1_valid <= 1'b0;
            prev_sample2_valid <= 1'b0;
            deferred_trigger <= 1'b0;

            packed_write_data_ch1 <= {(PACK_W){1'b0}};
            packed_write_data_ch2 <= {(PACK_W){1'b0}};
            write_enable_pulse <= 1'b0;

            write_idx_reg <= {ADDR_W{1'b0}};
            write_idx_capture <= {ADDR_W{1'b0}};
            packed_write_data_reg_ch1 <= {(PACK_W){1'b0}};
            packed_write_data_reg_ch2 <= {(PACK_W){1'b0}};
            wr_pulse_reg <= 1'b0;
            write_req <= 1'b0;

            req_toggle_adc <= 1'b0;
            req_pending_adc <= 1'b0;
            req_toggle_pending_adc <= 1'b0;
            req_bank_adc <= 1'b0;
            write_bank_for_capture <= 1'b0;

            trig_detected <= 1'b0;
            trig_streak1 <= {TRIG_STREAK_W{1'b0}};
            trig_streak2 <= {TRIG_STREAK_W{1'b0}};
            trig_asserted <= 1'b0;

            // trigger temp regs init
            low_thr <= {DATA_W{1'b0}};
            high_thr <= {DATA_W{1'b0}};
            lvl_cur <= {DATA_W{1'b0}};
            lvl_prev <= {DATA_W{1'b0}};
        end else begin
            // config updates
            sample_div_pending <= sample_div_in;
            if (sample_cnt == 0) samples_per_bucket_eff <= clamp_sample_div(sample_div_pending);
            write_enable_pulse <= 1'b0;
            trig_asserted <= 1'b0; // default

            // ---------- trigger detection with hysteresis ----------
            lvl_cur <= trigger_level_reg;
            lvl_prev <= trigger_level_reg_prev;
            if (TRIG_HYST == 0) begin
                low_thr <= lvl_cur;
                high_thr <= lvl_cur;
            end else begin
                if (lvl_cur > TRIG_HYST) low_thr <= lvl_cur - TRIG_HYST;
                else low_thr <= {DATA_W{1'b0}};
                // clamp high
                if ((lvl_cur + TRIG_HYST) > {DATA_W{1'b1}}) high_thr <= {DATA_W{1'b1}};
                else high_thr <= lvl_cur + TRIG_HYST;
            end

            trig_detected <= 1'b0;

            if (trig_en) begin
                case (trig_mode)
                    2'b00: begin // ch1
                        if (prev_sample1_valid) begin
                            if (edge_sel == 1'b0) begin // rising
                                if ((prev_sample1 < low_thr) && (adc_sample_in1 >= high_thr)) trig_detected <= 1'b1;
                            end else begin // falling
                                if ((prev_sample1 > high_thr) && (adc_sample_in1 <= low_thr)) trig_detected <= 1'b1;
                            end
                        end
                    end
                    2'b01: begin // ch2
                        if (prev_sample2_valid) begin
                            if (edge_sel == 1'b0) begin
                                if ((prev_sample2 < low_thr) && (adc_sample_in2 >= high_thr)) trig_detected <= 1'b1;
                            end else begin
                                if ((prev_sample2 > high_thr) && (adc_sample_in2 <= low_thr)) trig_detected <= 1'b1;
                            end
                        end
                    end
                    2'b10: begin // any
                        if (prev_sample1_valid) begin
                            if (edge_sel == 1'b0) begin
                                if ((prev_sample1 < low_thr) && (adc_sample_in1 >= high_thr)) trig_detected <= 1'b1;
                            end else begin
                                if ((prev_sample1 > high_thr) && (adc_sample_in1 <= low_thr)) trig_detected <= 1'b1;
                            end
                        end
                        if (!trig_detected && prev_sample2_valid) begin
                            if (edge_sel == 1'b0) begin
                                if ((prev_sample2 < low_thr) && (adc_sample_in2 >= high_thr)) trig_detected <= 1'b1;
                            end else begin
                                if ((prev_sample2 > high_thr) && (adc_sample_in2 <= low_thr)) trig_detected <= 1'b1;
                            end
                        end
                    end
                    default: begin
                        if (prev_sample1_valid) begin
                            if (edge_sel == 1'b0) begin
                                if ((prev_sample1 < low_thr) && (adc_sample_in1 >= high_thr)) trig_detected <= 1'b1;
                            end else begin
                                if ((prev_sample1 > high_thr) && (adc_sample_in1 <= low_thr)) trig_detected <= 1'b1;
                            end
                        end
                    end
                endcase
            end

            // ---------- debounce handling ----------
            if (trig_detected) begin
                if (trig_streak1 + 1'b1 >= TRIG_DEBOUNCE) begin
                    trig_streak1 <= {TRIG_STREAK_W{1'b0}};
                    trig_asserted <= 1'b1;
                end else begin
                    trig_streak1 <= trig_streak1 + 1'b1;
                end
            end else begin
                trig_streak1 <= {TRIG_STREAK_W{1'b0}};
            end

            // If final trig asserted and not armed:
            if (trig_asserted && !armed) begin
                if ((acq_mode == 1'b0) && req_pending_adc) begin
                    deferred_trigger <= 1'b1;
                end else begin
                    armed <= 1'b1;
                    bucket_idx <= {HDMI_X_W{1'b0}};
                    cur_min1 <= adc_sample_in1;
                    cur_max1 <= adc_sample_in1;
                    cur_min2 <= adc_sample_in2;
                    cur_max2 <= adc_sample_in2;
                    sample_cnt <= 32'd0;
                    since_idle_cnt <= 32'd0;
                end
            end

            // auto-trigger behavior
            if (!armed && auto_trig_en) begin
                if (since_idle_cnt >= AUTO_TIMEOUT_SAMPLES) begin
                    if ((acq_mode == 1'b0) && req_pending_adc) begin
                        deferred_trigger <= 1'b1;
                    end else begin
                        armed <= 1'b1;
                        bucket_idx <= {HDMI_X_W{1'b0}};
                        cur_min1 <= adc_sample_in1;
                        cur_max1 <= adc_sample_in1;
                        cur_min2 <= adc_sample_in2;
                        cur_max2 <= adc_sample_in2;
                        sample_cnt <= 32'd0;
                        since_idle_cnt <= 32'd0;
                    end
                end else begin
                    since_idle_cnt <= since_idle_cnt + 1;
                end
            end

            if (deferred_trigger && !req_pending_adc && !armed) begin
                deferred_trigger <= 1'b0;
                armed <= 1'b1;
                bucket_idx <= {HDMI_X_W{1'b0}};
                cur_min1 <= adc_sample_in1;
                cur_max1 <= adc_sample_in1;
                cur_min2 <= adc_sample_in2;
                cur_max2 <= adc_sample_in2;
                sample_cnt <= 32'd0;
                since_idle_cnt <= 32'd0;
            end

            // ---------- aggregation ----------
            if ((!req_pending_adc) || (acq_mode == 1'b1)) begin
                if (armed) begin
                    if (adc_sample_in1 < cur_min1) cur_min1 <= adc_sample_in1;
                    if (adc_sample_in1 > cur_max1) cur_max1 <= adc_sample_in1;
                    if (adc_sample_in2 < cur_min2) cur_min2 <= adc_sample_in2;
                    if (adc_sample_in2 > cur_max2) cur_max2 <= adc_sample_in2;

                    if (sample_cnt + 1 >= samples_per_bucket_eff) begin
                        packed_write_data_ch1 <= {cur_min1, cur_max1};
                        packed_write_data_ch2 <= {cur_min2, cur_max2};
                        write_idx_capture <= bucket_idx;
                        write_enable_pulse <= 1'b1;
                        write_bank_for_capture <= write_bank;

                        // reset aggregator
                        cur_min1 <= {DATA_W{1'b1}};
                        cur_max1 <= {DATA_W{1'b0}};
                        cur_min2 <= {DATA_W{1'b1}};
                        cur_max2 <= {DATA_W{1'b0}};
                        sample_cnt <= 32'd0;

                        if (bucket_idx + 1 >= COLUMNS) begin
                            if (!req_pending_adc) begin
                                req_toggle_pending_adc <= 1'b1;
                                req_pending_adc <= 1'b1;
                            end
                            bucket_idx <= {HDMI_X_W{1'b0}};
                            if (acq_mode == 1'b1) write_bank <= ~write_bank;
                            armed <= 1'b0;
                        end else begin
                            bucket_idx <= bucket_idx + 1;
                        end
                    end else begin
                        sample_cnt <= sample_cnt + 1;
                    end
                end
            end

            // capture->latch->wr pulse
            if (write_enable_pulse) begin
                write_idx_reg <= (write_bank_for_capture == 1'b0) ? (PING_BASE + write_idx_capture) : (PONG_BASE + write_idx_capture);
                packed_write_data_reg_ch1 <= packed_write_data_ch1;
                packed_write_data_reg_ch2 <= packed_write_data_ch2;
                write_req <= 1'b1;
            end

            if (write_req) begin
                wr_pulse_reg <= 1'b1;
                write_req <= 1'b0;
                if (req_toggle_pending_adc) begin
                    req_bank_adc <= write_bank_for_capture;
                    req_toggle_adc <= ~req_toggle_adc;
                    req_toggle_pending_adc <= 1'b0;
                end
            end else begin
                wr_pulse_reg <= 1'b0;
            end

            // ack handling
            if (req_pending_adc && (ack_sync1_adc ^ ack_sync1_adc_prev)) begin
                if (acq_mode == 1'b0) write_bank <= ~write_bank;
                req_pending_adc <= 1'b0;
                if (acq_mode == 1'b1) begin
                    armed <= 1'b1;
                    bucket_idx <= {HDMI_X_W{1'b0}};
                    sample_cnt <= 32'd0;
                    cur_min1 <= adc_sample_in1;
                    cur_max1 <= adc_sample_in1;
                    cur_min2 <= adc_sample_in2;
                    cur_max2 <= adc_sample_in2;
                    since_idle_cnt <= 32'd0;
                end else begin
                    armed <= 1'b0;
                    bucket_idx <= {HDMI_X_W{1'b0}};
                    sample_cnt <= 32'd0;
                end
            end

            // update prev samples and mark valid (SINGLE place updates for prev_sample*_valid)
            prev_sample1 <= adc_sample_in1;
            prev_sample2 <= adc_sample_in2;

            // If trigger_level was changed recently, clear valid flags this cycle; otherwise set valid when we have a stable trigger_level
            if (prev_sample_valid_clear_flag) begin
                prev_sample1_valid <= 1'b0;
                prev_sample2_valid <= 1'b0;
            end else begin
                if (trigger_level_reg_valid) begin
                    prev_sample1_valid <= 1'b1;
                    prev_sample2_valid <= 1'b1;
                end
            end
        end
    end

    // ---------- 读域: 合并同步 + pending + switch ----------
    always @(posedge dpram_rd_clk or negedge sys_rst_n) begin
        if (!sys_rst_n) begin
            write_bank_sync0_rd <= 1'b0;
            write_bank_sync1_rd <= 1'b0;
            req_sync0_rd <= 1'b0;
            req_sync1_rd <= 1'b0;
            req_bank_sync0_rd <= 1'b0;
            req_bank_sync1_rd <= 1'b0;
            pending_req_switch_rd <= 1'b0;
            pending_req_bank_rd <= 1'b0;
            suppress_read_cnt <= {($clog2(RAM_OUTPUT_LATENCY+2)){1'b0}};
            read_bank_active <= 1'b0;
            ack_toggle_rd <= 1'b0;
            req_seen_rd <= 1'b0;
        end else begin
            write_bank_sync0_rd <= write_bank;
            write_bank_sync1_rd <= write_bank_sync0_rd;

            req_sync0_rd <= req_toggle_adc;
            req_sync1_rd <= req_sync0_rd;
            req_bank_sync0_rd <= req_bank_adc;
            req_bank_sync1_rd <= req_bank_sync0_rd;

            if ((req_sync1_rd != req_seen_rd) && (pending_req_switch_rd == 1'b0)) begin
                pending_req_switch_rd <= 1'b1;
                pending_req_bank_rd <= req_bank_sync1_rd;
            end

            if (suppress_read_cnt != 0) suppress_read_cnt <= suppress_read_cnt - 1'b1;

            if (frame_start) begin
                if (pending_req_switch_rd) begin
                    read_bank_active <= pending_req_bank_rd;
                    ack_toggle_rd <= ~ack_toggle_rd;
                    req_seen_rd <= req_sync1_rd;
                    pending_req_switch_rd <= 1'b0;
                    suppress_read_cnt <= RAM_OUTPUT_LATENCY + 1;
                end
            end
        end
    end

    // ---------- 读域: rd_addr pipeline ----------
    wire [ADDR_W-1:0] rd_addr_base = (read_bank_active == 1'b0) ? PING_BASE : PONG_BASE;
    wire [ADDR_W-1:0] hdmi_x_ext = { {(ADDR_W - HDMI_X_W){1'b0}}, hdmi_x };
    wire [ADDR_W-1:0] rd_addr_next = rd_addr_base + hdmi_x_ext;
    wire effective_in_valid_col = in_valid_col & (suppress_read_cnt == 0);

    integer i;
    always @(posedge dpram_rd_clk or negedge sys_rst_n) begin
        if (!sys_rst_n) begin
            rd_addr_reg <= {ADDR_W{1'b0}};
            rden_reg <= 1'b0;
            for (i = 0; i < RAM_OUTPUT_LATENCY; i = i + 1) begin
                hdmi_x_pipe[i] <= {HDMI_X_W{1'b0}};
                in_valid_pipe[i] <= 1'b0;
            end
        end else begin
            if (effective_in_valid_col) begin
                rd_addr_reg <= rd_addr_next;
                rden_reg <= 1'b1;
            end else begin
                rden_reg <= 1'b0;
            end

            hdmi_x_pipe[0] <= (suppress_read_cnt == 0) ? hdmi_x : {HDMI_X_W{1'b0}};
            in_valid_pipe[0] <= (suppress_read_cnt == 0) ? in_valid_col : 1'b0;
            for (i = 1; i < RAM_OUTPUT_LATENCY; i = i + 1) begin
                hdmi_x_pipe[i] <= hdmi_x_pipe[i-1];
                in_valid_pipe[i] <= in_valid_pipe[i-1];
            end
        end
    end

    // ---------- 读域: output pipeline ----------
    localparam integer LAST_STAGE = (RAM_OUTPUT_LATENCY > 0) ? RAM_OUTPUT_LATENCY - 1 : 0;
    integer kk2;
    always @(posedge dpram_rd_clk or negedge sys_rst_n) begin
        if (!sys_rst_n) begin
            for (kk2 = 0; kk2 < RAM_OUTPUT_LATENCY; kk2 = kk2 + 1) begin
                ram_q_ch1_stage[kk2] <= {(PACK_W){1'b0}};
                ram_q_ch2_stage[kk2] <= {(PACK_W){1'b0}};
            end
            display_data1_reg <= {(PACK_W){1'b0}};
            display_data2_reg <= {(PACK_W){1'b0}};
        end else begin
            if (RAM_OUTPUT_LATENCY > 0) begin
                ram_q_ch1_stage[0] <= ram_q_ch1;
                ram_q_ch2_stage[0] <= ram_q_ch2;
                for (kk2 = 1; kk2 < RAM_OUTPUT_LATENCY; kk2 = kk2 + 1) begin
                    ram_q_ch1_stage[kk2] <= ram_q_ch1_stage[kk2-1];
                    ram_q_ch2_stage[kk2] <= ram_q_ch2_stage[kk2-1];
                end
            end

            if (RAM_OUTPUT_LATENCY == 0) begin
                display_data1_reg <= {(PACK_W){1'b0}};
                display_data2_reg <= {(PACK_W){1'b0}};
            end else begin
                if (in_valid_pipe[LAST_STAGE]) begin
                    display_data1_reg <= ram_q_ch1_stage[LAST_STAGE];
                    display_data2_reg <= ram_q_ch2_stage[LAST_STAGE];
                end else begin
                    display_data1_reg <= {(PACK_W){1'b0}};
                    display_data2_reg <= {(PACK_W){1'b0}};
                end
            end
        end
    end

    // ---------- RAM instances ----------
    ram_adc_data_to_display ram_adc_data_to_display_ch1 (
        .wr_data   (packed_write_data_reg_ch1),
        .wr_addr   (write_idx_reg[ADDR_W-1:0]),
        .wr_clk    (adc_clk),
        .wr_en     (wr_pulse_reg),
        .rd_addr   (rd_addr_reg),
        .rd_clk    (dpram_rd_clk),
        .rd_data   (ram_q_ch1),
        .wr_rst    (),
        .rd_rst    ()
    );

    ram_adc_data_to_display ram_adc_data_to_display_ch2 (
        .wr_data   (packed_write_data_reg_ch2),
        .wr_addr   (write_idx_reg[ADDR_W-1:0]),
        .wr_clk    (adc_clk),
        .wr_en     (wr_pulse_reg),
        .rd_addr   (rd_addr_reg),
        .rd_clk    (dpram_rd_clk),
        .rd_data   (ram_q_ch2),
        .wr_rst    (),
        .rd_rst    ()
    );

endmodule
