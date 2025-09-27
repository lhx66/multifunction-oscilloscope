// phase_diff_with_mean_calculator.v
// 基于原始程序，去掉CIC和FIR，在mixer后直接加入mean_calculator
// 流程：NCO -> mixer -> mean_calculator -> CORDIC相位计算 -> 相位差
// ------------------------------------------------------------------------
module phase_diff #(
    parameter integer sample_rate = 65_000_000
)(
    input                rst_n,
    input                data_clk,
    input  signed [11:0] data1,
    input  signed [11:0] data2,
    input  [31:0]        freq_hz,

    output reg signed [31:0] phasediff,
    output reg               phasediff_valid_o
);

    // ------------------------
    // 参数
    // ------------------------
    localparam integer OUT_W = 28;          // mixer 输出位宽

    // ------------------------
    // NCO (Q16)
    // ------------------------
    wire signed [31:0] sin_q16;
    wire signed [31:0] cos_q16;
    wire               nco_valid;

    nco_cordic #(.CLK_FREQ(sample_rate)) u_nco_cordic (
        .clk(data_clk), .rst_n(rst_n), .freq_hz(freq_hz), .enable(1'b1),
        .sin(sin_q16), .cos(cos_q16), .post_vaild(nco_valid)
    );

    // ------------------------
    // mixers（下变频到基带）
    // ------------------------
    wire signed [OUT_W-1:0] I1;
    wire signed [OUT_W-1:0] Q1;
    wire mixer_valid1;
    real_to_complex_mixer #(.OUT_W(OUT_W)) u_mixer0 (
        .clk(data_clk), .rst(~rst_n), .ce(1'b1), .in_valid(nco_valid),
        .sample(data1), .cos_q16(cos_q16), .sin_q16(sin_q16),
        .I_q16(I1), .Q_q16(Q1), .out_valid(mixer_valid1)
    );

    wire signed [OUT_W-1:0] I2;
    wire signed [OUT_W-1:0] Q2;
    wire mixer_valid2;
    real_to_complex_mixer #(.OUT_W(OUT_W)) u_mixer1 (
        .clk(data_clk), .rst(~rst_n), .ce(1'b1), .in_valid(nco_valid),
        .sample(data2), .cos_q16(cos_q16), .sin_q16(sin_q16),
        .I_q16(I2), .Q_q16(Q2), .out_valid(mixer_valid2)
    );

    // 取两路中都有效的信号
    wire mixer_both_valid = mixer_valid1 & mixer_valid2;

    // ------------------------
    // 控制状态机信号声明
    // ------------------------
    localparam [2:0] IDLE = 3'b000,
                     WAIT_READY = 3'b001,
                     CALC = 3'b010,
                     WAIT_DONE = 3'b011,
                     CORDIC_CALC = 3'b100,
                     DONE = 3'b101;

    reg [2:0] state;
    reg [31:0] sample_count;
    reg mean_start_reg;
    reg [3:0] cordic_wait_count;
    reg cordic_start;
    reg signed [31:0] temp_diff;  // 用于相位差计算的临时变量

    // ------------------------
    // 基于adder44 IP核的平均器实例化（四个，分别计算两通道的I和Q平均）
    // ------------------------
    wire avg_ready_i1, avg_ready_q1, avg_ready_i2, avg_ready_q2;
    wire avg_done_i1, avg_done_q1, avg_done_i2, avg_done_q2;
    wire signed [31:0] avg_result_i1, avg_result_q1, avg_result_i2, avg_result_q2;

    mean_calculator #(.SAMPLES(262144), .DATA_WIDTH(28)) u_avg_i1 (
        .clk(data_clk),
        .rst(~rst_n),
        .start(mean_start_reg),
        .data_in(I1),
        .data_valid(1'b1),
        .ready(avg_ready_i1),
        .done(avg_done_i1),
        .avg_result(avg_result_i1)
    );

    mean_calculator #(.SAMPLES(262144), .DATA_WIDTH(28)) u_avg_q1 (
        .clk(data_clk),
        .rst(~rst_n),
        .start(mean_start_reg),
        .data_in(Q1),
        .data_valid(1'b1),
        .ready(avg_ready_q1),
        .done(avg_done_q1),
        .avg_result(avg_result_q1)
    );

    mean_calculator #(.SAMPLES(262144), .DATA_WIDTH(28)) u_avg_i2 (
        .clk(data_clk),
        .rst(~rst_n),
        .start(mean_start_reg),
        .data_in(I2),
        .data_valid(1'b1),
        .ready(avg_ready_i2),
        .done(avg_done_i2),
        .avg_result(avg_result_i2)
    );

    mean_calculator #(.SAMPLES(262144), .DATA_WIDTH(28)) u_avg_q2 (
        .clk(data_clk),
        .rst(~rst_n),
        .start(mean_start_reg),
        .data_in(Q2),
        .data_valid(1'b1),
        .ready(avg_ready_q2),
        .done(avg_done_q2),
        .avg_result(avg_result_q2)
    );

    // ------------------------
    // CORDIC相位计算模块（两个，分别计算两通道相位）
    // ------------------------
    // 直接使用32位平均器输出（已包含4位小数精度）
    wire signed [31:0] cordic1_x = avg_result_i1;
    wire signed [31:0] cordic1_y = avg_result_q1;
    wire signed [31:0] cordic2_x = avg_result_i2;
    wire signed [31:0] cordic2_y = avg_result_q2;

    wire signed [31:0] cordic1_ampl, cordic1_angle;
    wire cordic1_done;
    cordic_amplitude_angle #(.PIPELINE(16)) u_cordic1 (
        .clk(data_clk),
        .rst_n(rst_n),
        .x(cordic1_x),
        .y(cordic1_y),
        .pre_vaild(cordic_start),
        .amplitude(cordic1_ampl),
        .angle(cordic1_angle),
        .post_vaild(cordic1_done)
    );

    wire signed [31:0] cordic2_ampl, cordic2_angle;
    wire cordic2_done;
    cordic_amplitude_angle #(.PIPELINE(16)) u_cordic2 (
        .clk(data_clk),
        .rst_n(rst_n),
        .x(cordic2_x),
        .y(cordic2_y),
        .pre_vaild(cordic_start),
        .amplitude(cordic2_ampl),
        .angle(cordic2_angle),
        .post_vaild(cordic2_done)
    );

    // ------------------------
    // 控制状态机逻辑
    // ------------------------
    // 所有simple_averager都准备好
    wire all_avg_ready = avg_ready_i1 & avg_ready_q1 & avg_ready_i2 & avg_ready_q2;
    wire all_avg_done = avg_done_i1 & avg_done_q1 & avg_done_i2 & avg_done_q2;

    always @(posedge data_clk) begin
        if (!rst_n) begin
            state <= IDLE;
            mean_start_reg <= 1'b0;
            cordic_start <= 1'b0;
            cordic_wait_count <= 4'd0;
            sample_count <= 32'd0;
            phasediff <= 32'sd0;
            phasediff_valid_o <= 1'b0;
        end else begin
            case (state)
                IDLE: begin
                    phasediff_valid_o <= 1'b0;
                    mean_start_reg <= 1'b0;
                    cordic_start <= 1'b0;
                    sample_count <= 32'd0;
                    // 等待所有simple_averager准备好
                    if (all_avg_ready) begin
                        state <= WAIT_READY;
                    end
                end

                WAIT_READY: begin
                    // 确保simple_averager完全准备好后启动
                    if (all_avg_ready) begin
                        mean_start_reg <= 1'b1;
                        state <= CALC;
                        sample_count <= 32'd0;
                    end
                end

                CALC: begin
                    mean_start_reg <= 1'b0;  // start只需要一个周期的脉冲

                    // 直接等待所有simple_averager完成，不要自己计数
                    if (all_avg_done) begin
                        state <= CORDIC_CALC;
                        cordic_start <= 1'b1;  // 启动CORDIC计算
                    end
                end

                WAIT_DONE: begin
                    // 这个状态不再需要，直接从CALC跳到CORDIC_CALC
                    state <= CORDIC_CALC;
                end

                CORDIC_CALC: begin
                    // 保持cordic_start高电平直到CORDIC计算完成
                    // 这样CORDIC内部的有效信号移位寄存器才能正确工作
                    if (cordic1_done && cordic2_done) begin
                        cordic_start <= 1'b0;  // CORDIC完成后才清除start信号
                        // 计算相位差：angle2 - angle1，并规范化到-180°到180°范围
                        // CORDIC输出：角度值除以65535得到度数，所以11796480对应180度
                        temp_diff <= cordic2_angle - cordic1_angle;

                        // 规范化到-180°到180°范围
                        // 180度 = 11796480, 360度 = 23592960
                        if ((cordic2_angle - cordic1_angle) > $signed(32'd11796480)) begin
                            phasediff <= (cordic2_angle - cordic1_angle) - $signed(32'd23592960);  // 减去360度
                        end else if ((cordic2_angle - cordic1_angle) < $signed(-32'd11796480)) begin
                            phasediff <= (cordic2_angle - cordic1_angle) + $signed(32'd23592960);  // 加上360度
                        end else begin
                            phasediff <= cordic2_angle - cordic1_angle;
                        end

                        phasediff_valid_o <= 1'b1;
                        state <= DONE;
                    end
                end

                DONE: begin
                    // 保持valid信号一个周期后回到IDLE
                    phasediff_valid_o <= 1'b0;
                    state <= IDLE;
                end

                default: state <= IDLE;
            endcase
        end
    end

endmodule