`timescale 1ns/100ps
// adc_data_send_to_display
// - DATA_W: ADC bits
// - COLUMNS: 波形宽度 (e.g. 1024)
// - RAM_OUTPUT_LATENCY: RAM 从 rd_addr 到 rd_data 的周期延迟（1 或 2 常见）
//
// 说明：实现了 toggle-request / toggle-ack 双向握手，确保 writer 不会覆盖 reader 正在读的 bank。
//       读域在 frame_start 时根据同步过来的 request 决定是否切换 read_bank_active，并把 ack toggle 回传给 writer。
//       Writer 在收到 ack 后才切换 write_bank 并继续写入下一帧。
module adc_data_send_to_display #(
    parameter integer DATA_W = 12,
    parameter integer COLUMNS = 1024,
    parameter integer RAM_OUTPUT_LATENCY = 1 // RAM 从 rd_addr 到 rd_data 的时钟延迟（周期数）
)(
    input  wire                     sys_rst_n,
    // 写域（ADC 时钟域）
    input  wire                     adc_clk,
    input  wire [DATA_W-1:0]        sample_in,
    input  wire [31:0]              sample_div_in,
    input  wire [DATA_W-1:0]        trigger_level_in,
    input  wire                     acq_mode,
    input  wire                     trig_en,
    input  wire                     edge_sel,
    input  wire                     auto_trig_en,
    // 读域（HDMI/显示时钟域）
    input  wire                     dpram_rd_clk,
    input  wire [$clog2(COLUMNS)-1:0] hdmi_x,
    input  wire                     frame_start, // 在读域，当 line/col 为 0 时拉高一个周期
    // 输出
    output wire [2*DATA_W-1:0]      display_data
);

    // constants
    localparam integer AUTO_TIMEOUT_SAMPLES = 1000000;
    localparam integer RAM_DEPTH = COLUMNS * 2;
    localparam integer ADDR_W = $clog2(RAM_DEPTH);
    localparam integer PING_BASE = 0;
    localparam integer PONG_BASE = COLUMNS;
    localparam integer HDMI_X_W = $clog2(COLUMNS);

    // ------------------ 写域信号 ------------------
    reg [DATA_W-1:0] cur_min, cur_max;
    reg [31:0] sample_cnt;
    reg [31:0] sample_div_pending;
    reg [31:0] samples_per_bucket_eff;
    reg [DATA_W-1:0] trigger_level;
    reg armed;
    reg write_bank; // 0->ping, 1->pong (which bank writer will write to next)
    reg [HDMI_X_W-1:0] bucket_idx;
    reg [31:0] since_idle_cnt;
    reg [DATA_W-1:0] prev_sample;
    reg [2*DATA_W-1:0] packed_write_data;
    reg write_enable_pulse;

    // write registers to RAM (registered with wr_pulse_reg)
    reg [ADDR_W-1:0] wr_addr_reg;
    reg [2*DATA_W-1:0] packed_write_data_reg;
    reg wr_pulse_reg;

    // request/ack toggles (handshake)
    reg req_toggle_adc;             // writer toggles when a bank is ready for read (frame done)
    reg req_pending_adc;            // writer has outstanding request (waiting for ack)

    // ack from read domain (synchronized into ADC domain)
    reg ack_sync0_adc, ack_sync1_adc;    // two-stage sync of ack_toggle_rd into ADC domain
    reg ack_sync1_adc_prev;               // previous snapshot for edge detection

    // ------------------ read-domain signals ------------------
    wire [2*DATA_W-1:0] ram_q;
    reg [2*DATA_W-1:0] ram_q_stage [0:RAM_OUTPUT_LATENCY-1];
    reg [2*DATA_W-1:0] display_data_reg;
    assign display_data = display_data_reg;

    reg rden_reg;
    reg [ADDR_W-1:0] rd_addr_reg;

    // writer's bank synchronized into read domain
    reg write_bank_sync0_rd, write_bank_sync1_rd;

    // request toggle synchronized into read domain
    reg req_sync0_rd, req_sync1_rd;
    reg req_seen_rd; // the last seen value of req_sync1_rd at frame boundary

    // ack toggle generated in read domain and synchronized back to ADC domain
    reg ack_toggle_rd;        // toggled by read domain when it sees new req at frame_start
    // ack_sync0_adc / ack_sync1_adc are used in ADC domain to detect ack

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
    // ack_toggle_rd 来自读域（异域），在 ADC 域做两级同步到 ack_sync1_adc
    always @(posedge adc_clk or negedge sys_rst_n) begin
        if (!sys_rst_n) begin
            ack_sync0_adc <= 1'b0;
            ack_sync1_adc <= 1'b0;
            ack_sync1_adc_prev <= 1'b0;
        end else begin
            // ack_toggle_rd is a signal from read domain (cross-domain)
            ack_sync0_adc <= ack_toggle_rd;
            ack_sync1_adc <= ack_sync0_adc;
            ack_sync1_adc_prev <= ack_sync1_adc; // keep previous for edge detection
        end
    end

    // ------------------ 写域：主采样与聚合逻辑（含 request 发出与 ack 处理） ------------------
    always @(posedge adc_clk or negedge sys_rst_n) begin
        if (!sys_rst_n) begin
            cur_min <= {DATA_W{1'b1}};
            cur_max <= {DATA_W{1'b0}};
            sample_cnt <= 32'd0;
            sample_div_pending <= 32'd10;
            samples_per_bucket_eff <= 32'd10;
            trigger_level <= {DATA_W{1'b0}};
            armed <= 1'b0;
            write_bank <= 1'b0;
            bucket_idx <= {HDMI_X_W{1'b0}};
            since_idle_cnt <= 32'd0;
            prev_sample <= {DATA_W{1'b0}};
            packed_write_data <= {(2*DATA_W){1'b0}};
            write_enable_pulse <= 1'b0;

            wr_addr_reg <= {ADDR_W{1'b0}};
            packed_write_data_reg <= {(2*DATA_W){1'b0}};
            wr_pulse_reg <= 1'b0;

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
                // only sample/aggregate when there's no outstanding request; if pending, writer waits
                if (!armed) begin
                    // decide to arm
                    if (acq_mode == 1'b1) begin
                        armed <= 1'b1;
                        bucket_idx <= {HDMI_X_W{1'b0}};
                        cur_min <= sample_in;
                        cur_max <= sample_in;
                        sample_cnt <= 32'd0;
                        since_idle_cnt <= 32'd0;
                    end else begin
                        if (!trig_en) begin
                            armed <= 1'b1;
                            bucket_idx <= {HDMI_X_W{1'b0}};
                            cur_min <= sample_in;
                            cur_max <= sample_in;
                            sample_cnt <= 32'd0;
                            since_idle_cnt <= 32'd0;
                        end else begin
                            if ((edge_sel == 1'b0 && (prev_sample < trigger_level) && (sample_in >= trigger_level))
                                || (edge_sel == 1'b1 && (prev_sample > trigger_level) && (sample_in <= trigger_level))) begin
                                armed <= 1'b1;
                                bucket_idx <= {HDMI_X_W{1'b0}};
                                cur_min <= sample_in;
                                cur_max <= sample_in;
                                sample_cnt <= 32'd0;
                                since_idle_cnt <= 32'd0;
                            end else begin
                                if (auto_trig_en) begin
                                    if (since_idle_cnt >= AUTO_TIMEOUT_SAMPLES) begin
                                        armed <= 1'b1;
                                        bucket_idx <= {HDMI_X_W{1'b0}};
                                        cur_min <= sample_in;
                                        cur_max <= sample_in;
                                        sample_cnt <= 32'd0;
                                        since_idle_cnt <= 32'd0;
                                    end else begin
                                        since_idle_cnt <= since_idle_cnt + 1;
                                    end
                                end
                            end
                        end
                    end
                end else begin
                    // armed: aggregate
                    if (sample_in < cur_min) cur_min <= sample_in;
                    if (sample_in > cur_max) cur_max <= sample_in;

                    if (sample_cnt + 1 >= samples_per_bucket_eff) begin
                        // output bucket
                        packed_write_data <= {cur_min, cur_max};
                        write_enable_pulse <= 1'b1;
                        // reset aggregator
                        cur_min <= {DATA_W{1'b1}};
                        cur_max <= {DATA_W{1'b0}};
                        sample_cnt <= 32'd0;

                        // advance bucket_idx or finish frame
                        if (bucket_idx + 1 >= COLUMNS) begin
                            // frame done for this bank -> REQUEST read side to switch (toggle request)
                            // do NOT flip write_bank yet; wait for ack from read side
                            // ensure we only toggle once per frame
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

            // write timing: register write address/data/use pulse
            wr_pulse_reg <= 1'b0;
            if (write_enable_pulse) begin
                // writer writes to current write_bank at bucket_idx (the bucket_idx was just advanced for next)
                if (write_bank == 1'b0) wr_addr_reg <= PING_BASE + bucket_idx;
                else wr_addr_reg <= PONG_BASE + bucket_idx;
                packed_write_data_reg <= packed_write_data;
                wr_pulse_reg <= 1'b1;
            end

            // check for ack from read domain (synchronized into ADC domain)
            // ack_sync1_adc_prev updated in the earlier always block each cycle; here we can detect rising toggles
            if (req_pending_adc && (ack_sync1_adc ^ ack_sync1_adc_prev)) begin
                // ack pulse observed: reader saw our request and switched read bank -> now safe to flip write_bank
                write_bank <= ~write_bank;
                req_pending_adc <= 1'b0;
                // re-arm for next acquisition based on acq_mode/trig settings
                if (acq_mode == 1'b1) begin
                    armed <= 1'b1;
                    bucket_idx <= {HDMI_X_W{1'b0}};
                    sample_cnt <= 32'd0;
                    cur_min <= sample_in;
                    cur_max <= sample_in;
                    since_idle_cnt <= 32'd0;
                end else begin
                    // triggered: remain disarmed
                    armed <= 1'b0;
                    bucket_idx <= {HDMI_X_W{1'b0}};
                    sample_cnt <= 32'd0;
                end
            end

            // update prev sample
            prev_sample <= sample_in;
        end
    end

    // ------------------ 读域：产生 frame toggle（保留原逻辑） ------------------
    // 读域只负责接收 request_toggle（来自 ADC）和根据 frame_start 在边界处理它
    // write_bank synchronized into read domain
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
            req_sync0_rd <= req_toggle_adc;   // req_toggle_adc is driven in ADC domain (cross-domain)
            req_sync1_rd <= req_sync0_rd;     // stable version used at frame boundary
            // ack_toggle_rd will be toggled when a new req_sync1_rd is seen at frame_start (see below)
        end
    end

    // On frame_start, if there is a new request (req_sync1_rd != req_seen_rd),
    // then set read_bank_active to the bank that writer marked as ready (write_bank_sync1_rd),
    // and generate ack_toggle_rd to inform writer that reader has switched.
    always @(posedge dpram_rd_clk or negedge sys_rst_n) begin
        if (!sys_rst_n) begin
            read_bank_active <= 1'b0;
        end else begin
            if (frame_start) begin
                if (req_sync1_rd != req_seen_rd) begin
                    // new request observed at frame boundary
                    read_bank_active <= write_bank_sync1_rd; // read the bank that writer marked ready
                    ack_toggle_rd <= ~ack_toggle_rd;         // toggle ack back to ADC domain
                    req_seen_rd <= req_sync1_rd;             // remember we've handled this request
                end else begin
                    // no new request this frame_start -> do nothing special
                end
            end
            // when there's no request signal at all, req_seen_rd will follow req_sync1_rd on the next frame_start anyway
        end
    end

    // ------------------ ack_toggle_rd 已由读域生成，现在在 ADC 域同步到 ack_sync0_adc/ack_sync1_adc（上面） --
    // note: ack_sync0_adc & ack_sync1_adc are updated in ADC always block reading ack_toggle_rd (cross-domain)

    // ------------------ 读域：rd_addr 注册化 & rden, hdmi_x pipeline ------------------
    // compute rd base (uses read_bank_active)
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
                ram_q_stage[kk] <= {(2*DATA_W){1'b0}};
            end
            display_data_reg <= {(2*DATA_W){1'b0}};
        end else begin
            if (RAM_OUTPUT_LATENCY > 0) begin
                ram_q_stage[0] <= ram_q;
                for (kk = 1; kk < RAM_OUTPUT_LATENCY; kk = kk + 1) ram_q_stage[kk] <= ram_q_stage[kk-1];
            end

            if (RAM_OUTPUT_LATENCY == 0) begin
                display_data_reg <= {(2*DATA_W){1'b0}};
            end else begin
                if (in_valid_pipe[LAST_STAGE]) display_data_reg <= ram_q_stage[LAST_STAGE];
                else display_data_reg <= {(2*DATA_W){1'b0}};
            end
        end
    end

    // ------------------ DUAL-PORT RAM instance (user IP) ------------------
    ram_adc_data_to_display ram_adc_data_to_display_m0 (
        .wr_data   (packed_write_data_reg),
        .wr_addr   (wr_addr_reg),
        .wr_clk    (adc_clk),
        .wr_en     (wr_pulse_reg),
        .rd_addr   (rd_addr_reg),
        .rd_clk    (dpram_rd_clk),
        .rd_data   (ram_q),
        .wr_rst    (),
        .rd_rst    ()
    );

endmodule
