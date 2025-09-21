`timescale 1ns/100ps

// trigger_detector - 针对12位ADC优化的触发器
module trigger_detector #(
    parameter integer DATA_W = 12,
    parameter integer TRIG_HYST = 4,           // 滞回值
    parameter integer TRIG_DEBOUNCE = 4,       // 去抖动深度
    parameter integer SUPPRESS_CYCLES = 8,     // 触发抑制周期
    parameter integer CONFIRM_CYCLES = 4,      // 确认周期
    parameter integer NOISE_THRESHOLD = 8,     // 噪声门限
    parameter integer TRIGGER_DEPTH = 128      // 保持兼容性
)(
    input  wire                     sys_rst_n,
    input  wire                     adc_clk,
    input  wire [DATA_W-1:0]        adc_sample_in1,
    input  wire [DATA_W-1:0]        adc_sample_in2,
    input  wire [DATA_W-1:0]        trigger_level_in,
    input  wire                     trig_en,
    input  wire                     edge_sel,       // 0 = rising, 1 = falling
    input  wire [1:0]               trig_mode,      // 00 ch1, 01 ch2, 10 any
    output reg                      trig_asserted   // one-shot pulse in adc_clk domain
);

    // ---------- 动态滞回触发电平计算 ----------
    // 改进的动态滞回算法，针对不同触发电平范围进行优化
    wire [DATA_W-1:0] base_hyst = TRIG_HYST;
    wire [DATA_W-1:0] effective_hyst =
        (trigger_level_in < 12'd512) ? (base_hyst + 2) :      // 低电平区域，增加滞回
        (trigger_level_in < 12'd1024) ? (base_hyst + 1) :     // 中低电平区域，稍微增加滞回
        (trigger_level_in > 12'd3584) ? (base_hyst + 2) :     // 高电平区域，增加滞回
        base_hyst;                                             // 中间区域使用基本滞回

    wire [DATA_W-1:0] trigger_high = (trigger_level_in > {DATA_W{1'b1}} - effective_hyst) ?
                                     {DATA_W{1'b1}} :
                                     (trigger_level_in + effective_hyst);
    wire [DATA_W-1:0] trigger_low = (trigger_level_in < effective_hyst) ?
                                    {DATA_W{1'b0}} :
                                    (trigger_level_in - effective_hyst);

    // ---------- 多级状态稳定检测 ----------
    reg [DATA_W-1:0] prev_sample1, prev_sample2;
    reg ch1_state, ch2_state;  // 0=低电平状态, 1=高电平状态
    reg [3:0] ch1_stable_cnt, ch2_stable_cnt;    // 稳定计数器
    reg [7:0] suppress_cnt;
    reg sample_valid;
    reg [7:0] init_counter;  // 初始化计数器，等待更多采样点

    // ---------- 状态判断逻辑 ----------
    wire ch1_clearly_high = (adc_sample_in1 >= trigger_high);
    wire ch1_clearly_low = (adc_sample_in1 <= trigger_low);
    wire ch2_clearly_high = (adc_sample_in2 >= trigger_high);
    wire ch2_clearly_low = (adc_sample_in2 <= trigger_low);

    // ---------- 边沿检测 ----------
    reg ch1_prev_state, ch2_prev_state;
    // 改进的边沿检测：增加额外的条件确保边沿的真实性
    wire ch1_rising_edge = (!ch1_prev_state) && ch1_state && (init_counter >= 8'd16) &&
                          (adc_sample_in1 >= trigger_high);  // 确保当前采样确实高于触发高电平
    wire ch1_falling_edge = ch1_prev_state && (!ch1_state) && (init_counter >= 8'd16) &&
                           (adc_sample_in1 <= trigger_low);   // 确保当前采样确实低于触发低电平
    wire ch2_rising_edge = (!ch2_prev_state) && ch2_state && (init_counter >= 8'd16) &&
                          (adc_sample_in2 >= trigger_high);
    wire ch2_falling_edge = ch2_prev_state && (!ch2_state) && (init_counter >= 8'd16) &&
                           (adc_sample_in2 <= trigger_low);

    // ---------- 触发条件 ----------
    wire ch1_trigger = (edge_sel == 1'b0) ? ch1_rising_edge : ch1_falling_edge;
    wire ch2_trigger = (edge_sel == 1'b0) ? ch2_rising_edge : ch2_falling_edge;

    wire trigger_detected = trig_en && sample_valid && (
        (trig_mode == 2'b00 && ch1_trigger) ||   // CH1 only
        (trig_mode == 2'b01 && ch2_trigger) ||   // CH2 only
        (trig_mode == 2'b10 && (ch1_trigger || ch2_trigger))  // Any channel
    );

    // ---------- 主逻辑 ----------
    always @(posedge adc_clk or negedge sys_rst_n) begin
        if (!sys_rst_n) begin
            prev_sample1 <= {DATA_W{1'b0}};
            prev_sample2 <= {DATA_W{1'b0}};
            ch1_state <= 1'b0;
            ch2_state <= 1'b0;
            ch1_prev_state <= 1'b0;
            ch2_prev_state <= 1'b0;
            ch1_stable_cnt <= 4'b0;
            ch2_stable_cnt <= 4'b0;
            suppress_cnt <= 8'b0;
            trig_asserted <= 1'b0;
            sample_valid <= 1'b0;
            init_counter <= 8'b0;
        end else begin
            // 更新历史样本和状态
            prev_sample1 <= adc_sample_in1;
            prev_sample2 <= adc_sample_in2;
            ch1_prev_state <= ch1_state;
            ch2_prev_state <= ch2_state;
            sample_valid <= 1'b1;

            // 初始化计数器递增
            if (init_counter < 8'd32) begin
                init_counter <= init_counter + 1'b1;
            end

            // 默认不输出触发
            trig_asserted <= 1'b0;

            // 抑制计数器递减
            if (suppress_cnt > 0) begin
                suppress_cnt <= suppress_cnt - 1'b1;
            end

            // 初始化阶段：观察信号并设置正确的初始状态
            if (init_counter < 8'd16) begin
                // 在初始化期间，统计信号的主要状态
                if (ch1_clearly_high) begin
                    if (ch1_stable_cnt < 15) ch1_stable_cnt <= ch1_stable_cnt + 1'b1;
                end else if (ch1_clearly_low) begin
                    if (ch1_stable_cnt > 0) ch1_stable_cnt <= ch1_stable_cnt - 1'b1;
                end

                if (ch2_clearly_high) begin
                    if (ch2_stable_cnt < 15) ch2_stable_cnt <= ch2_stable_cnt + 1'b1;
                end else if (ch2_clearly_low) begin
                    if (ch2_stable_cnt > 0) ch2_stable_cnt <= ch2_stable_cnt - 1'b1;
                end

                // 在初始化的最后阶段，根据统计结果设置状态
                if (init_counter == 8'd15) begin
                    ch1_state <= (ch1_stable_cnt > 8'd8) ? 1'b1 : 1'b0;
                    ch2_state <= (ch2_stable_cnt > 8'd8) ? 1'b1 : 1'b0;
                end
            end else begin
                // 正常运行阶段：稳定的状态转换逻辑
                // CH1 状态更新
                if (ch1_clearly_high && !ch1_state) begin
                    // 尝试从低转高
                    if (ch1_stable_cnt >= TRIG_DEBOUNCE) begin
                        ch1_state <= 1'b1;
                        ch1_stable_cnt <= 4'b0;
                    end else begin
                        ch1_stable_cnt <= ch1_stable_cnt + 1'b1;
                    end
                end else if (ch1_clearly_low && ch1_state) begin
                    // 尝试从高转低
                    if (ch1_stable_cnt >= TRIG_DEBOUNCE) begin
                        ch1_state <= 1'b0;
                        ch1_stable_cnt <= 4'b0;
                    end else begin
                        ch1_stable_cnt <= ch1_stable_cnt + 1'b1;
                    end
                end else if ((ch1_state && ch1_clearly_high) || (!ch1_state && ch1_clearly_low)) begin
                    // 状态稳定，重置计数器
                    ch1_stable_cnt <= 4'b0;
                end else begin
                    // 在滞回区间，如果计数器过大则重置，避免长时间累积
                    if (ch1_stable_cnt > (TRIG_DEBOUNCE * 2)) begin
                        ch1_stable_cnt <= 4'b0;
                    end
                end

                // CH2 状态更新（同样逻辑）
                if (ch2_clearly_high && !ch2_state) begin
                    if (ch2_stable_cnt >= TRIG_DEBOUNCE) begin
                        ch2_state <= 1'b1;
                        ch2_stable_cnt <= 4'b0;
                    end else begin
                        ch2_stable_cnt <= ch2_stable_cnt + 1'b1;
                    end
                end else if (ch2_clearly_low && ch2_state) begin
                    if (ch2_stable_cnt >= TRIG_DEBOUNCE) begin
                        ch2_state <= 1'b0;
                        ch2_stable_cnt <= 4'b0;
                    end else begin
                        ch2_stable_cnt <= ch2_stable_cnt + 1'b1;
                    end
                end else if ((ch2_state && ch2_clearly_high) || (!ch2_state && ch2_clearly_low)) begin
                    ch2_stable_cnt <= 4'b0;
                end else begin
                    // 在滞回区间，如果计数器过大则重置，避免长时间累积
                    if (ch2_stable_cnt > (TRIG_DEBOUNCE * 2)) begin
                        ch2_stable_cnt <= 4'b0;
                    end
                end
            end

            // 触发检测
            if (trigger_detected && suppress_cnt == 0) begin
                trig_asserted <= 1'b1;
                suppress_cnt <= SUPPRESS_CYCLES;
            end
        end
    end

endmodule