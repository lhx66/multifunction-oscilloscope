`timescale 1ns/100ps
// adc_data_send_to_display 双通道（两个独立 RAM 实例）
// - 严谨的写时序：write data/addr 先寄存，一个周期后再assert wr_pulse
// - 可配置触发模式：ch1 / ch2 / any
module adc_data_send_to_display #(
    parameter integer DATA_W = 12,
    parameter integer COLUMNS = 1024,
    parameter integer RAM_OUTPUT_LATENCY = 1 // RAM 从 rd_addr 到 rd_data 的时钟延迟（周期数）
)(
    input  wire                     sys_rst_n,
    // 写域（ADC 时钟域）
    input  wire                     adc_clk,
    input  wire [DATA_W-1:0]        adc_sample_in1, // 通道1
    input  wire [DATA_W-1:0]        adc_sample_in2, // 通道2
    input  wire [31:0]              sample_div_in,   // 共享
    input  wire [DATA_W-1:0]        trigger_level_in,
    input  wire                     acq_mode,
    input  wire                     trig_en,
    input  wire                     edge_sel,
    input  wire                     auto_trig_en,
    input  wire [1:0]               trig_mode,       // 00:ch1, 01:ch2, 10:any
    // 读域（HDMI/显示时钟域）
    input  wire                     dpram_rd_clk,
    input  wire [$clog2(COLUMNS)-1:0] hdmi_x,
    input  wire                     frame_start, // 在读域，当 line/col 为 0 时拉高一个周期
    // 输出：两路 display data，每路为 {min,max}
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

    localparam integer PACK_W = 2*DATA_W; // 每路 RAM 存 {min,max}

    // ------------------ 写域信号 ------------------
    reg [DATA_W-1:0] cur_min1, cur_max1;
    reg [DATA_W-1:0] cur_min2, cur_max2;
    reg [31:0] sample_cnt;
    reg [31:0] sample_div_pending;
    reg [31:0] samples_per_bucket_eff;
    reg [DATA_W-1:0] trigger_level;
    reg armed;
    reg write_bank; // 0->ping, 1->pong (which bank writer will write to next)
    reg [HDMI_X_W-1:0] bucket_idx;
    reg [31:0] since_idle_cnt;
    reg [DATA_W-1:0] prev_sample1; // 用于触发判断
    reg [DATA_W-1:0] prev_sample2;
    reg [PACK_W-1:0] packed_write_data_ch1; // ch1: {min1,max1}
    reg [PACK_W-1:0] packed_write_data_ch2; // ch2: {min2,max2}
    reg write_enable_pulse;

    // write registers to RAM (registered) — 严格对齐：capture -> next-cycle pulse
    reg [ADDR_W-1:0] write_idx_reg;            // capture bucket index for write (old index)
    reg [ADDR_W-1:0] write_idx_capture;        // temporary capture when bucket finished
    reg [PACK_W-1:0] packed_write_data_reg_ch1; // stable data for RAM when wr_en asserted
    reg [PACK_W-1:0] packed_write_data_reg_ch2;
    reg wr_pulse_reg;                          // asserted ONE cycle after capture
    reg write_req;                             // request flag: capture done, waiting to pulse

    // request/ack toggles (handshake)
    reg req_toggle_adc;             // writer toggles when a bank is ready for read (frame done)
    reg req_pending_adc;            // writer has outstanding request (waiting for ack)

    // ack from read domain (synchronized into ADC domain)
    reg ack_sync0_adc, ack_sync1_adc;    // two-stage sync of ack_toggle_rd into ADC domain
    reg ack_sync1_adc_prev;               // previous snapshot for edge detection

    // ------------------ read-domain signals ------------------
    wire [PACK_W-1:0] ram_q_ch1; // rd_data from RAM ch1
    wire [PACK_W-1:0] ram_q_ch2; // rd_data from RAM ch2

    reg [PACK_W-1:0] ram_q_ch1_stage [0:RAM_OUTPUT_LATENCY-1];
    reg [PACK_W-1:0] ram_q_ch2_stage [0:RAM_OUTPUT_LATENCY-1];

    reg [PACK_W-1:0] display_data1_reg;
    reg [PACK_W-1:0] display_data2_reg;
    assign display_data1 = display_data1_reg;
    assign display_data2 = display_data2_reg;

    reg [ADDR_W-1:0] rd_addr_reg;
    reg rden_reg;

    // writer's bank synchronized into read domain
    reg write_bank_sync0_rd, write_bank_sync1_rd;

    // request toggle synchronized into read domain
    reg req_sync0_rd, req_sync1_rd;
    reg req_seen_rd; // the last seen value of req_sync1_rd at frame boundary

    // ack toggle generated in read domain and synchronized back to ADC domain
    reg ack_toggle_rd;        // toggled by read domain when it sees new req at frame_start

    reg read_bank_active; // which bank reader reads from (0 ping, 1 pong)

    wire in_valid_col = (hdmi_x < COLUMNS);

    // hdmi_x pipeline to align with ram_q pipeline
    reg [HDMI_X_W-1:0] hdmi_x_pipe [0:RAM_OUTPUT_LATENCY-1];
    reg in_valid_pipe [0:RAM_OUTPUT_LATENCY-1];

    // ------------------ helper: clamp sample_div ------------------
    function [31:0] clamp_sample_div;
        input [31:0] v;
        begin
            if (v == 0) clamp_sample_div = 1;
            else if (v > 1000000) clamp_sample_div = 1000000;
            else clamp_sample_div = v;
        end
    endfunction

    // ------------------ 写域：同步 ack_toggle_rd (来自 read 域) ------------------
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

    // ------------------ 写域：主采样与聚合逻辑（含 request 发出与 ack 处理） ------------------
    // 说明：当 bucket 满时（同原逻辑） -> 立即生成 packed_write_data_chX 与 write_idx_capture，
    //      并置 write_req=1；下一周期，根据 write_idx_capture 把 write_idx_reg/packed_write_data_reg_* 置稳并产生 wr_pulse_reg=1。
    always @(posedge adc_clk or negedge sys_rst_n) begin
        if (!sys_rst_n) begin
            cur_min1 <= {DATA_W{1'b1}};
            cur_max1 <= {DATA_W{1'b0}};
            cur_min2 <= {DATA_W{1'b1}};
            cur_max2 <= {DATA_W{1'b0}};
            sample_cnt <= 32'd0;
            sample_div_pending <= 32'd10;
            samples_per_bucket_eff <= 32'd10;
            trigger_level <= {DATA_W{1'b0}};
            armed <= 1'b0;
            write_bank <= 1'b0;
            bucket_idx <= {HDMI_X_W{1'b0}};
            since_idle_cnt <= 32'd0;
            prev_sample1 <= {DATA_W{1'b0}};
            prev_sample2 <= {DATA_W{1'b0}};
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
        end else begin
            // update config
            sample_div_pending <= sample_div_in;
            trigger_level <= trigger_level_in;
            if (sample_cnt == 0) samples_per_bucket_eff <= clamp_sample_div(sample_div_pending);

            // default
            write_enable_pulse <= 1'b0;

            // MAIN SAMPLING & AGGREGATION
            if (!req_pending_adc) begin
                if (!armed) begin
                    // decide to arm
                    if (acq_mode == 1'b1) begin
                        armed <= 1'b1;
                        bucket_idx <= {HDMI_X_W{1'b0}};
                        cur_min1 <= adc_sample_in1;
                        cur_max1 <= adc_sample_in1;
                        cur_min2 <= adc_sample_in2;
                        cur_max2 <= adc_sample_in2;
                        sample_cnt <= 32'd0;
                        since_idle_cnt <= 32'd0;
                    end else begin
                        if (!trig_en) begin
                            armed <= 1'b1;
                            bucket_idx <= {HDMI_X_W{1'b0}};
                            cur_min1 <= adc_sample_in1;
                            cur_max1 <= adc_sample_in1;
                            cur_min2 <= adc_sample_in2;
                            cur_max2 <= adc_sample_in2;
                            sample_cnt <= 32'd0;
                            since_idle_cnt <= 32'd0;
                        end else begin
                            // 触发判定：根据 trig_mode 选择
                            case (trig_mode)
                                2'b00: // ch1
                                    if ((edge_sel == 1'b0 && (prev_sample1 < trigger_level) && (adc_sample_in1 >= trigger_level))
                                        || (edge_sel == 1'b1 && (prev_sample1 > trigger_level) && (adc_sample_in1 <= trigger_level))) begin
                                        armed <= 1'b1;
                                        bucket_idx <= {HDMI_X_W{1'b0}};
                                        cur_min1 <= adc_sample_in1;
                                        cur_max1 <= adc_sample_in1;
                                        cur_min2 <= adc_sample_in2;
                                        cur_max2 <= adc_sample_in2;
                                        sample_cnt <= 32'd0;
                                        since_idle_cnt <= 32'd0;
                                    end
                                2'b01: // ch2
                                    if ((edge_sel == 1'b0 && (prev_sample2 < trigger_level) && (adc_sample_in2 >= trigger_level))
                                        || (edge_sel == 1'b1 && (prev_sample2 > trigger_level) && (adc_sample_in2 <= trigger_level))) begin
                                        armed <= 1'b1;
                                        bucket_idx <= {HDMI_X_W{1'b0}};
                                        cur_min1 <= adc_sample_in1;
                                        cur_max1 <= adc_sample_in1;
                                        cur_min2 <= adc_sample_in2;
                                        cur_max2 <= adc_sample_in2;
                                        sample_cnt <= 32'd0;
                                        since_idle_cnt <= 32'd0;
                                    end
                                2'b10: // any channel
                                    if (
                                        ((edge_sel == 1'b0 && (prev_sample1 < trigger_level) && (adc_sample_in1 >= trigger_level))
                                         || (edge_sel == 1'b1 && (prev_sample1 > trigger_level) && (adc_sample_in1 <= trigger_level)))
                                     || (((edge_sel == 1'b0 && (prev_sample2 < trigger_level) && (adc_sample_in2 >= trigger_level))
                                         || (edge_sel == 1'b1 && (prev_sample2 > trigger_level) && (adc_sample_in2 <= trigger_level))))
                                       ) begin
                                        armed <= 1'b1;
                                        bucket_idx <= {HDMI_X_W{1'b0}};
                                        cur_min1 <= adc_sample_in1;
                                        cur_max1 <= adc_sample_in1;
                                        cur_min2 <= adc_sample_in2;
                                        cur_max2 <= adc_sample_in2;
                                        sample_cnt <= 32'd0;
                                        since_idle_cnt <= 32'd0;
                                    end
                                default: // fallback to ch1
                                    if ((edge_sel == 1'b0 && (prev_sample1 < trigger_level) && (adc_sample_in1 >= trigger_level))
                                        || (edge_sel == 1'b1 && (prev_sample1 > trigger_level) && (adc_sample_in1 <= trigger_level))) begin
                                        armed <= 1'b1;
                                        bucket_idx <= {HDMI_X_W{1'b0}};
                                        cur_min1 <= adc_sample_in1;
                                        cur_max1 <= adc_sample_in1;
                                        cur_min2 <= adc_sample_in2;
                                        cur_max2 <= adc_sample_in2;
                                        sample_cnt <= 32'd0;
                                        since_idle_cnt <= 32'd0;
                                    end
                            endcase

                            // auto trigger fallback
                            if (!armed && auto_trig_en) begin
                                if (since_idle_cnt >= AUTO_TIMEOUT_SAMPLES) begin
                                    armed <= 1'b1;
                                    bucket_idx <= {HDMI_X_W{1'b0}};
                                    cur_min1 <= adc_sample_in1;
                                    cur_max1 <= adc_sample_in1;
                                    cur_min2 <= adc_sample_in2;
                                    cur_max2 <= adc_sample_in2;
                                    sample_cnt <= 32'd0;
                                    since_idle_cnt <= 32'd0;
                                end else begin
                                    since_idle_cnt <= since_idle_cnt + 1;
                                end
                            end
                        end
                    end
                end else begin
                    // armed: aggregate 两通道同时更新 min/max
                    if (adc_sample_in1 < cur_min1) cur_min1 <= adc_sample_in1;
                    if (adc_sample_in1 > cur_max1) cur_max1 <= adc_sample_in1;

                    if (adc_sample_in2 < cur_min2) cur_min2 <= adc_sample_in2;
                    if (adc_sample_in2 > cur_max2) cur_max2 <= adc_sample_in2;

                    if (sample_cnt + 1 >= samples_per_bucket_eff) begin
                        // bucket 输出：capture packed data and index (capture stage)
                        packed_write_data_ch1 <= {cur_min1, cur_max1};
                        packed_write_data_ch2 <= {cur_min2, cur_max2};

                        // capture the write index (use current bucket_idx as the index of the bucket just completed)
                        write_idx_capture <= bucket_idx;

                        // assert write_enable_pulse for capture (used locally)
                        write_enable_pulse <= 1'b1;

                        // reset aggregator
                        cur_min1 <= {DATA_W{1'b1}};
                        cur_max1 <= {DATA_W{1'b0}};
                        cur_min2 <= {DATA_W{1'b1}};
                        cur_max2 <= {DATA_W{1'b0}};
                        sample_cnt <= 32'd0;

                        // advance bucket_idx or finish frame
                        if (bucket_idx + 1 >= COLUMNS) begin
                            // frame done for this bank -> REQUEST read side to switch (toggle request)
                            if (!req_pending_adc) begin
                                req_toggle_adc <= ~req_toggle_adc;
                                req_pending_adc <= 1'b1;
                            end
                            bucket_idx <= {HDMI_X_W{1'b0}};
                            armed <= 1'b0; // stop until ack arrives and writer is re-armed
                        end else begin
                            bucket_idx <= bucket_idx + 1;
                        end
                    end else begin
                        sample_cnt <= sample_cnt + 1;
                    end
                end
            end
            // else: when req_pending_adc==1, writer pauses sampling/writing until ack arrives

            // -----------------------------------------------------------------
            // Strict write timing: capture -> next cycle pulse
            // If capture just occurred (write_enable_pulse), latch data into stable regs and set write_req.
            if (write_enable_pulse) begin
                // compute next write address base according to current write_bank
                // NOTE: use write_idx_capture (captured above) as the bucket index to write
                // store address and data into _reg (stable values)
                write_idx_reg <= (write_bank == 1'b0) ? (PING_BASE + write_idx_capture) : (PONG_BASE + write_idx_capture);
                packed_write_data_reg_ch1 <= packed_write_data_ch1;
                packed_write_data_reg_ch2 <= packed_write_data_ch2;
                // set request: will assert wr_pulse_reg next cycle
                write_req <= 1'b1;
            end

            // On next cycle, if write_req is set, assert wr_pulse_reg for exactly one cycle and clear write_req.
            // Also ensure wr_addr_reg holds the address for RAM in that same cycle (it was assigned above).
            if (write_req) begin
                wr_pulse_reg <= 1'b1;
                write_req <= 1'b0;
            end else begin
                wr_pulse_reg <= 1'b0;
            end

            // check for ack from read domain (synchronized into ADC domain)
            if (req_pending_adc && (ack_sync1_adc ^ ack_sync1_adc_prev)) begin
                // ack pulse observed: reader saw our request and switched read bank -> now safe to flip write_bank
                write_bank <= ~write_bank;
                req_pending_adc <= 1'b0;
                // re-arm for next acquisition based on acq_mode/trig settings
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

            // update prev samples（用于触发判断）
            prev_sample1 <= adc_sample_in1;
            prev_sample2 <= adc_sample_in2;
        end
    end

    // ------------------ 读域：产生 frame toggle（保留原逻辑） ------------------
    always @(posedge dpram_rd_clk or negedge sys_rst_n) begin
        if (!sys_rst_n) begin
            write_bank_sync0_rd <= 1'b0;
            write_bank_sync1_rd <= 1'b0;
        end else begin
            write_bank_sync0_rd <= write_bank;
            write_bank_sync1_rd <= write_bank_sync0_rd;
        end
    end

    // sync request toggle into read domain (two-stage)
    always @(posedge dpram_rd_clk or negedge sys_rst_n) begin
        if (!sys_rst_n) begin
            req_sync0_rd <= 1'b0;
            req_sync1_rd <= 1'b0;
        end else begin
            req_sync0_rd <= req_toggle_adc;
            req_sync1_rd <= req_sync0_rd;
        end
    end

    // On frame_start, if there is a new request (req_sync1_rd != req_seen_rd),
    // then set read_bank_active to the bank that writer marked as ready (write_bank_sync1_rd),
    // and generate ack_toggle_rd to inform writer that reader has switched.
    always @(posedge dpram_rd_clk or negedge sys_rst_n) begin
        if (!sys_rst_n) begin
            read_bank_active <= 1'b0;
            ack_toggle_rd <= 1'b0;
            req_seen_rd <= 1'b0;
        end else begin
            if (frame_start) begin
                if (req_sync1_rd != req_seen_rd) begin
                    read_bank_active <= write_bank_sync1_rd;
                    ack_toggle_rd <= ~ack_toggle_rd;
                    req_seen_rd <= req_sync1_rd;
                end
            end
        end
    end

    // ------------------ 读域：rd_addr 注册化 & rden, hdmi_x pipeline ------------------
    wire [ADDR_W-1:0] rd_addr_base = (read_bank_active == 1'b0) ? PING_BASE : PONG_BASE;
    wire [ADDR_W-1:0] hdmi_x_ext = { {(ADDR_W - HDMI_X_W){1'b0}}, hdmi_x };
    wire [ADDR_W-1:0] rd_addr_next = rd_addr_base + hdmi_x_ext;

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
            if (in_valid_col) begin
                rd_addr_reg <= rd_addr_next;
                rden_reg <= 1'b1;
            end else begin
                rden_reg <= 1'b0;
            end

            // shift hdmi_x and in_valid pipeline
            hdmi_x_pipe[0] <= hdmi_x;
            in_valid_pipe[0] <= in_valid_col;
            for (i = 1; i < RAM_OUTPUT_LATENCY; i = i + 1) begin
                hdmi_x_pipe[i] <= hdmi_x_pipe[i-1];
                in_valid_pipe[i] <= in_valid_pipe[i-1];
            end
        end
    end

    // ------------------ 读域：capture ram_q into pipeline, then drive display_data aligned with hdmi_x_pipe ------------------
    integer kk;
    localparam integer LAST_STAGE = (RAM_OUTPUT_LATENCY > 0) ? RAM_OUTPUT_LATENCY - 1 : 0;
    always @(posedge dpram_rd_clk or negedge sys_rst_n) begin
        if (!sys_rst_n) begin
            for (kk = 0; kk < RAM_OUTPUT_LATENCY; kk = kk + 1) begin
                ram_q_ch1_stage[kk] <= {(PACK_W){1'b0}};
                ram_q_ch2_stage[kk] <= {(PACK_W){1'b0}};
            end
            display_data1_reg <= {(PACK_W){1'b0}};
            display_data2_reg <= {(PACK_W){1'b0}};
        end else begin
            if (RAM_OUTPUT_LATENCY > 0) begin
                ram_q_ch1_stage[0] <= ram_q_ch1;
                ram_q_ch2_stage[0] <= ram_q_ch2;
                for (kk = 1; kk < RAM_OUTPUT_LATENCY; kk = kk + 1) begin
                    ram_q_ch1_stage[kk] <= ram_q_ch1_stage[kk-1];
                    ram_q_ch2_stage[kk] <= ram_q_ch2_stage[kk-1];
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

    // ------------------ 两个独立 DUAL-PORT RAM 实例（ch1, ch2） ------------------
    // 保持原 RAM IP 接口：wr_data/rd_data 宽度为 PACK_W (2*DATA_W)
    // 注意：wr_addr/reg 为 write_idx_reg（已在 ADC 域的 capture->next-cycle 中准备好）
    ram_adc_data_to_display ram_adc_data_to_display_ch1 (
        .wr_data   (packed_write_data_reg_ch1), // PACK_W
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
        .wr_data   (packed_write_data_reg_ch2), // PACK_W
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
