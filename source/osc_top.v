`timescale 1ns/100ps
// osc_top.v

module osc_top #(
    parameter ADC_BASE_WIDTH = 12
)(
    input                            sys_clk_27M,
    input                            sys_rst_n,

    // ADC 底层接口（来自 ADC 或模数转换前端）
    input [ADC_BASE_WIDTH-1:0]      adc_base_db1,
    input [ADC_BASE_WIDTH-1:0]      adc_base_db2,
    output adc_base_clk1,
    output adc_base_clk2,

    // DAC 接口
    output da_clk,
    output [11:0] da_data,

    //hdmi接口 
    output rstn_out,
    output            hd_scl    ,
    inout             hd_sda    ,
    output            led_int       ,
    output              pixclk_out       ,//pixclk                           
    output         vs_out        , 
    output         hs_out        , 
    output         de_out        ,
    output     [7:0]  r_out         , 
    output     [7:0]  g_out         , 
    output     [7:0]  b_out   ,

    //dds修改波形频率按键
    input dds_wave,
    input dds_freq,    

    // UART 接口，用于命令控制
    input                            uart_rx,
    output                           uart_tx

);

wire sys_clk; 
sys_clk_gen sys_clk_gen_m0 (
  .clkout0(sys_clk),    // output
  .clkin1(sys_clk_27M)       // input
);

//ADC底层驱动
wire [ADC_BASE_WIDTH-1:0]      adc_base_data1;
wire [ADC_BASE_WIDTH-1:0]      adc_base_data2;
wire adc_base_clk = (adc_interleave_on)?adc_interleave_clk:adc_base_clk1;
wire adc_interleave_on = 1'b0;
wire [ADC_BASE_WIDTH-1:0] adc_interleave_data;
wire adc_interleave_clk;

adc_base_drive#(
    .ADC_BASE_WIDTH(ADC_BASE_WIDTH)
)adc_base_drive_m0(
    .sys_clk_50M(sys_clk),
    .rst_n(sys_rst_n), 
    .adc_mode_select(adc_interleave_on),//0:普通模式 1:交叉采样 
    .adc_base_db1(adc_base_db1),
    .adc_base_db2(adc_base_db2),		
    .adc_base_data1(adc_base_data1),//-5V:000000000000 0V:100000000000 5V:111111111111
    .adc_base_data2(adc_base_data2),
    .adc_interleave_data(adc_interleave_data),//交叉采样信号，130M采样率
    .adc_base_clk1(adc_base_clk1),
    .adc_base_clk2(adc_base_clk2),
    .adc_interleave_clk(adc_interleave_clk)
);

// ------------------------------------------------------
// display_top 实例：负责 ADC 驱动、帧缓冲、HDMI 输出等
// 参数使用默认 ADC_BASE_WIDTH，也可以在此处覆盖
// ------------------------------------------------------
wire [31:0] sample_div_in;
wire [11:0] trigger_level_in;
wire acq_mode;
wire edge_sel;
wire [1:0] trig_mode;
wire fftspring_on;
wire [1:0]  ch1_gain_change = gain_offset_change[7:6];// 00不变,01增加,10减少
wire [1:0]  ch2_gain_change = gain_offset_change[5:4];
wire [1:0]  ch1_offset_change = gain_offset_change[3:2];
wire [1:0]  ch2_offset_change = gain_offset_change[1:0];
wire [7:0] gain_offset_change;
wire [ADC_BASE_WIDTH-1:0] adc_base_data1_in = (adc_interleave_on)?adc_interleave_data:adc_base_data1;
wire [ADC_BASE_WIDTH-1:0] adc_base_data2_in = (adc_interleave_on) ? {1'b0,{(ADC_BASE_WIDTH-1){1'b1}}}  : adc_base_data2;

display_top #(
    .ADC_BASE_WIDTH(ADC_BASE_WIDTH)
) display_top_m0 (
    .sys_clk       (sys_clk),
    .sys_rst_n     (sys_rst_n),

    // ADC 底层驱动接口（顶层输入直接连入）
    .adc_base_data1 (adc_base_data1_in),
    .adc_base_data2 (adc_base_data2_in),
    .adc_base_clk  (adc_base_clk),

    //采集参数设置
    .sample_div_in(sample_div_in),//运行时请求的每桶样本数 初始10
    .trigger_level_in(trigger_level_in),//触发电平选择 初始2048
    .acq_mode(acq_mode),//0 = 触发采集, 1 = 自由采集
    .edge_sel(edge_sel),//0 = 上升沿触发, 1 = 下降沿触发
    .trig_mode(trig_mode),// 00:ch1, 01:ch2, 10:any
    .fftspring_on(fftspring_on),
    .ch1_gain_change(ch1_gain_change),
    .ch2_gain_change(ch2_gain_change),
    .ch1_offset_change(ch1_offset_change),
    .ch2_offset_change(ch2_offset_change),
    

    // HDMI
    .rstn_out(rstn_out)      ,
    .hd_scl(hd_scl)    ,
    .hd_sda(hd_sda)    ,
    .led_int(led_int)       ,
    .pixclk_out(pixclk_out)       ,//pixclk                           
    .vs_out(vs_out)        , 
    .hs_out(hs_out)        , 
    .de_out(de_out)        ,
    .r_out(r_out)         , 
    .g_out(g_out)         , 
    .b_out(b_out)          
);


//控制dds
dds dds_m0(
    .sys_clk(sys_clk)     ,  //系统时钟
    .sys_rst_n(sys_rst_n)   ,  //系统复位，低电平有效
    .key_wave(dds_wave)    ,  //波形控制按键
    .key_freq(dds_freq)    ,  //频率控制按键
    //DA芯片接口
    .da_clk(da_clk)      ,  //DAC驱动时钟
    .da_data(da_data)        //输出给DA的数据
);

wire signed [31:0] phasediff;
wire phasediff_valid_o;
reg signed [11:0] adc1_signed;
reg signed [11:0] adc2_signed;
always @(posedge adc_base_clk1 or negedge sys_rst_n) begin
    if(~sys_rst_n) begin
        adc1_signed <= 12'd0;
        adc2_signed <= 12'd0;
    end else begin
        adc1_signed <= adc_base_data1 ^ 12'h800;
        adc2_signed <= adc_base_data2 ^ 12'h800;
    end
end
assign adc_signed = adc_base_data1 - 12'd2048;
phase_diff #(
    .sample_rate(65_000_000)
) phase_diff_m0(
    .rst_n(sys_rst_n),
    .data_clk(adc_base_clk1),
    .data1(adc1_signed),
    .data2(adc2_signed),
    .freq_hz(32'd5_000),
    .phasediff(phasediff),
    .phasediff_valid_o(phasediff_valid_o)
);

// ------------------------------------------------------
// command_control 实例：负责串口接收命令、返回数据
// ------------------------------------------------------
command_control command_control_m0 (
    .clk            (sys_clk),
    .rst_n          (sys_rst_n),
    .uart_rx        (uart_rx),
    .uart_tx        (uart_tx),

//采集参数设置
    .sample_div_in(sample_div_in),//运行时请求的每桶样本数 初始10
    .trigger_level_in(trigger_level_in),//触发电平选择 初始2048
    .acq_mode(acq_mode),//0 = 触发采集, 1 = 自由采集
    .edge_sel(edge_sel),//0 = 上升沿触发, 1 = 下降沿触发
    .trig_mode(trig_mode),// 00:ch1, 01:ch2, 10:any
    .gain_offset_change(gain_offset_change),
    .fftspring_on(fftspring_on),//瀑布图开关
    .phasediff(phasediff)
);


//内部连接用于测试
reg [ADC_BASE_WIDTH-1:0] test_wave;
reg [31:0] wav_cnt;
always @(posedge sys_clk or negedge sys_rst_n) begin
    if(!sys_rst_n) begin
        test_wave<=0;
        wav_cnt<=0;
    end else if(wav_cnt<5) begin
        wav_cnt<=wav_cnt+1;
    end
    else begin
        wav_cnt<=0;
        test_wave<=(test_wave<(4095))?(test_wave+1):0;
    end
end


endmodule
