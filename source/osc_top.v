`timescale 1ns/100ps
// osc_top.v

module osc_top #(
    parameter ADC_BASE_WIDTH = 12
)(
    input                            sys_clk,
    input                            sys_rst_n,

    // ADC 底层接口（来自 ADC 或模数转换前端）
    //input  [ADC_BASE_WIDTH-1:0]      adc_base_db,
    //output [ADC_BASE_WIDTH-1:0]      adc_base_data,
    //output                           adc_base_clk,

    // HDMI / TMDS 输出
    output                           hdmi_clk_p,
    output                           hdmi_clk_n,
    output [2:0]                     hdmi_data_p,
    output [2:0]                     hdmi_data_n,

    //dds修改波形频率按键
    input dds_wave,
    input dds_freq,    

    // UART 接口，用于命令控制
    input                            uart_rx,
    output                           uart_tx


);


//ADC底层驱动
wire [ADC_BASE_WIDTH-1:0]      adc_base_db;
wire [ADC_BASE_WIDTH-1:0]      adc_base_data;
wire adc_base_clk;
adc_base_drive#(
    .CLK_FRE(50),
    .ADC_BASE_WIDTH(ADC_BASE_WIDTH),
    .AC_CAPABLE(0),            // 1=ADC支持AC耦合, 0=仅DC
    .ADC_SAMPLERATE(10) //MHz
)adc_base_driver_m0(
    .sys_clk_50M(sys_clk),
    .rst_n(sys_rst_n), 
    .adc_base_start(1), 
    .adc_base_db(adc_base_db),	
    .adc_base_data(adc_base_data),   		
    .adc_base_clk(adc_base_clk)
);

// ------------------------------------------------------
// display_top 实例：负责 ADC 驱动、帧缓冲、HDMI 输出等
// 参数使用默认 ADC_BASE_WIDTH，也可以在此处覆盖
// ------------------------------------------------------
wire [31:0] sample_div_in;
wire [11:0] trigger_level_in;
wire acq_mode;
wire edge_sel;

display_top #(
    .ADC_BASE_WIDTH(ADC_BASE_WIDTH)
) display_top_m0 (
    .sys_clk       (sys_clk),
    .sys_rst_n     (sys_rst_n),

    // ADC 底层驱动接口（顶层输入直接连入）
    .adc_base_data (adc_base_data),
    .adc_base_clk  (adc_base_clk),

    //采集参数设置
    .sample_div_in(sample_div_in),//运行时请求的每桶样本数 初始10
    .trigger_level_in(trigger_level_in),//触发电平选择 初始2048
    .acq_mode(acq_mode),//0 = 触发采集, 1 = 自由采集
    .edge_sel(edge_sel),//0 = 上升沿触发, 1 = 下降沿触发

    // HDMI / TMDS 输出
    .tmds_clk_p    (hdmi_clk_p),
    .tmds_clk_n    (hdmi_clk_n),
    .tmds_data_p   (hdmi_data_p),
    .tmds_data_n   (hdmi_data_n)
);


//控制dds
wire da_clk;
wire [11:0] da_data;
dds dds_m0(
    .sys_clk(sys_clk)     ,  //系统时钟
    .sys_rst_n(sys_rst_n)   ,  //系统复位，低电平有效
    .key_wave(dds_wave)    ,  //波形控制按键
    .key_freq(dds_freq)    ,  //频率控制按键
    //DA芯片接口
    .da_clk(da_clk)      ,  //DAC驱动时钟
    .da_data(da_data)        //输出给DA的数据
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
    .edge_sel(edge_sel)//0 = 上升沿触发, 1 = 下降沿触发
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

wire [ADC_BASE_WIDTH-1:0]      adc_base_db = da_data;

endmodule
