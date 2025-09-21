module phase_diff #(
    parameter integer sample_rate = 65_000_000
)(
    input               rst_n,
    input               data_clk,
    input  signed [11:0] data1, // signed ADC sample
    input  signed [11:0] data2, // signed ADC sample
    input  [31:0]       freq_hz, // 待测信号频率
    output signed [31:0] phasediff,
    output              phasediff_valid_o
   );

    // NCO outputs (signed)
    wire signed [31:0] sin;
    wire signed [31:0] cos;
    wire               nco_valid;

    nco_cordic #(
        .CLK_FREQ(sample_rate)  // system clock frequency in Hz
    ) u_nco_cordic (
        .clk(data_clk),
        .rst_n(rst_n),
        .freq_hz(freq_hz),
        .enable(1'b1),
        .sin(sin),    // Q16 (signed)
        .cos(cos),    // Q16 (signed)
        .post_vaild(nco_valid) // 注意：保留你原模块的端口拼写，若实际端口为 post_valid 请相应修改
    );

    // 宽度参数（只定义一次）
    localparam integer OUT_W = 44;

    // 第一/二路 mixer 输出设为 signed
    wire signed [OUT_W-1:0] I1;
    wire signed [OUT_W-1:0] Q1;
    wire mixer_valid1;

    real_to_complex_mixer #(
        .OUT_W(OUT_W)
    ) u0_real_to_complex_mixer (
        .clk(data_clk),
        .rst(~rst_n),       // 注意：real_to_complex_mixer 的 rst 是 active-high（你原来写的是这样）
        .ce(1'b1),
        .in_valid(nco_valid),
        .sample(data1),
        .cos_q16(cos),
        .sin_q16(sin),
        .I_q16(I1),
        .Q_q16(Q1),
        .out_valid(mixer_valid1)
    );

    wire signed [OUT_W-1:0] I2;
    wire signed [OUT_W-1:0] Q2;
    wire mixer_valid2;

    real_to_complex_mixer #(
        .OUT_W(OUT_W)
    ) u1_real_to_complex_mixer (
        .clk(data_clk),
        .rst(~rst_n),
        .ce(1'b1),
        .in_valid(nco_valid),
        .sample(data2),
        .cos_q16(cos),
        .sin_q16(sin),
        .I_q16(I2),
        .Q_q16(Q2),
        .out_valid(mixer_valid2)
    );

    // FIR Decimators (decimator_factor=128)
    // 为了避免端口未连接导致的问题，显式声明一些占位 wire
    wire [71:0] I1_dedata;
    wire I1_valid;
    wire fir1_ready;
    wire fir1_last;

    FIR_Decimator128 FIR_Decimator128_I1 (
      .i_clk(data_clk),
      .i_rstn(rst_n),
      .i_axi4s_data_tdata(I1),       // input [47:0] (注意与模块定义宽度一致)
      .i_axi4s_data_tlast(1'b0),     // 如果你有 tlast 信号，请替换
      .o_axi4s_data_tready(fir1_ready),
      .i_axi4s_data_tvalid(mixer_valid1),
      .o_axi4s_data_tdata(I1_dedata),
      .o_axi4s_data_tlast(fir1_last),
      .i_axi4s_data_tready(1'b1),
      .o_axi4s_data_tvalid(I1_valid)
    );

    wire [71:0] Q1_dedata;
    wire Q1_valid;
    wire fir2_ready;
    wire fir2_last;

    FIR_Decimator128 FIR_Decimator128_Q1 (
      .i_clk(data_clk),
      .i_rstn(rst_n),
      .i_axi4s_data_tdata(Q1),
      .i_axi4s_data_tlast(1'b0),
      .o_axi4s_data_tready(fir2_ready),
      .i_axi4s_data_tvalid(mixer_valid1),
      .o_axi4s_data_tdata(Q1_dedata),
      .o_axi4s_data_tlast(fir2_last),
      .i_axi4s_data_tready(1'b1),
      .o_axi4s_data_tvalid(Q1_valid)
    );

    wire [71:0] I2_dedata;
    wire I2_valid;
    wire fir3_ready;
    wire fir3_last;

    FIR_Decimator128 FIR_Decimator128_I2 (
      .i_clk(data_clk),
      .i_rstn(rst_n),
      .i_axi4s_data_tdata(I2),
      .i_axi4s_data_tlast(1'b0),
      .o_axi4s_data_tready(fir3_ready),
      .i_axi4s_data_tvalid(mixer_valid2),
      .o_axi4s_data_tdata(I2_dedata),
      .o_axi4s_data_tlast(fir3_last),
      .i_axi4s_data_tready(1'b1),
      .o_axi4s_data_tvalid(I2_valid)
    );

    wire [71:0] Q2_dedata;
    wire Q2_valid;
    wire fir4_ready;
    wire fir4_last;

    FIR_Decimator128 FIR_Decimator128_Q2 (
      .i_clk(data_clk),
      .i_rstn(rst_n),
      .i_axi4s_data_tdata(Q2),
      .i_axi4s_data_tlast(1'b0),
      .o_axi4s_data_tready(fir4_ready),
      .i_axi4s_data_tvalid(mixer_valid2),
      .o_axi4s_data_tdata(Q2_dedata),
      .o_axi4s_data_tlast(fir4_last),
      .i_axi4s_data_tready(1'b1),
      .o_axi4s_data_tvalid(Q2_valid)
    );

    // 第一通道角度计算（把幅度接到占位信号）
    wire signed [31:0] angle1;
    wire angle_valid1;
    wire [31:0] amp1;

    cordic_amplitude_angle u0_cordic_amplitude_angle (
        .clk(data_clk),
        .rst_n(rst_n),
        .x({I1_dedata[71], I1_dedata[46:16]}), // 注意宽度与 cordic 模块要求一致
        .y({Q1_dedata[71], Q1_dedata[46:16]}),
        .pre_vaild(I1_valid), // 保留你的拼写 pre_vaild，如果实际模块是 pre_valid 请修改
        .amplitude(amp1),
        .angle(angle1),
        .post_vaild(angle_valid1)
    );

    // 第二通道角度计算
    wire signed [31:0] angle2;
    wire angle_valid2;
    wire [31:0] amp2;

    cordic_amplitude_angle u1_cordic_amplitude_angle (
        .clk(data_clk),
        .rst_n(rst_n),
        .x({I2_dedata[71], I2_dedata[46:16]}),
        .y({Q2_dedata[71], Q2_dedata[46:16]}),
        .pre_vaild(I2_valid),
        .amplitude(amp2),
        .angle(angle2),
        .post_vaild(angle_valid2)
    );

    // 求相位差 — 使用 $signed，不用 &signed
    assign phasediff = $signed(angle1) - $signed(angle2);

    // 输出有效信号（这里简单使用第一路的有效作示例）
    assign phasediff_valid_o = angle_valid1;

endmodule
