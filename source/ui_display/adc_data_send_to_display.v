`timescale 1ns/100ps
module adc_data_send_to_display_core #(
    parameter integer DATA_W = 12,
    parameter integer COLUMNS = 1024,
    parameter integer RAM_OUTPUT_LATENCY = 1
)(
    input  wire                     sys_rst_n,
    // 写域（ADC 时钟域）
    input  wire                     adc_clk,
    input  wire [DATA_W-1:0]        adc_sample_in1,
    input  wire [DATA_W-1:0]        adc_sample_in2,
    input  wire [31:0]              sample_div_in,
    // trigger input from external trigger_detector (one-cycle pulse on adc_clk domain)
    input  wire                     trig_asserted_in,
    input  wire [DATA_W-1:0]        trigger_level_in, // kept for compatibility (not used by core)
    input  wire                     acq_mode,
    input  wire                     trig_en,          // kept for interface parity
    input  wire                     edge_sel,         // kept for interface parity
    input  wire                     auto_trig_en,
    input  wire [1:0]               trig_mode,        // kept for interface parity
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

    // ---------- 写域信号 ----------
    reg [DATA_W-1:0] cur_min1, cur_max1;
    reg [DATA_W-1:0] cur_min2, cur_max2;
    reg [31:0] sample_cnt;
    reg [31:0] sample_div_pending;
    reg [31:0] samples_per_bucket_eff;

    reg armed;
    reg write_bank;
    reg [HDMI_X_W-1:0] bucket_idx;
    reg [31:0] since_idle_cnt;

    reg [PACK_W-1:0] packed_write_data_ch1;
    reg [PACK_W-1:0] packed_write_data_ch2;
    reg write_enable_pulse;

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

    // ---------- 读域信号 ----------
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

    // ---------- 写域：采样/聚合/写入逻辑（触发事件来自 trig_asserted_in） ----------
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
        end else begin
            // config updates
            sample_div_pending <= sample_div_in;
            if (sample_cnt == 0) samples_per_bucket_eff <= clamp_sample_div(sample_div_pending);
            write_enable_pulse <= 1'b0;

            // handle external trigger pulse (from trigger_detector)
            if (trig_asserted_in && !armed) begin
                if (acq_mode == 1'b0) begin
                    // 触发采集模式：响应触发信号，但需要检查是否ready
                    if (!req_pending_adc) begin  // 只有显示端ready时才采集
                        armed <= 1'b1;
                        bucket_idx <= {HDMI_X_W{1'b0}};
                        sample_cnt <= 32'd0;
                        cur_min1 <= adc_sample_in1;
                        cur_max1 <= adc_sample_in1;
                        cur_min2 <= adc_sample_in2;
                        cur_max2 <= adc_sample_in2;
                        since_idle_cnt <= 32'd0;
                    end
                end else begin
                    // 自由采集模式：正常逻辑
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
                    if (acq_mode == 1'b0) begin
                        // 触发采集模式：检查ready状态
                        if (!req_pending_adc) begin
                            armed <= 1'b1;
                            bucket_idx <= {HDMI_X_W{1'b0}};
                            sample_cnt <= 32'd0;
                            cur_min1 <= adc_sample_in1;
                            cur_max1 <= adc_sample_in1;
                            cur_min2 <= adc_sample_in2;
                            cur_max2 <= adc_sample_in2;
                            since_idle_cnt <= 32'd0;
                        end
                    end else begin
                        // 自由采集模式：正常逻辑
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

            // aggregation - 修复时序逻辑
            if (armed) begin
                // 在触发模式下，只有当req_pending_adc为0时才聚合数据
                // 在自由模式下，总是聚合数据
                if ((acq_mode == 1'b0 && !req_pending_adc) || (acq_mode == 1'b1)) begin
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
