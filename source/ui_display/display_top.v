module  display_top #(
    parameter ADC_BASE_WIDTH = 12
)(
    input        sys_clk,
    input        sys_rst_n,

//ADC底层驱动接口
    input [ADC_BASE_WIDTH-1:0]  adc_base_data1,//必须是无符号数，或者全部添加偏置后非负
    input [ADC_BASE_WIDTH-1:0]  adc_base_data2,
    input adc_base_clk,

//串口调整参数
    input [31:0] sample_div_in,//运行时请求的每桶样本数 初始10
    input [11:0] trigger_level_in,//触发电平选择 初始2048
    input acq_mode,//0 = 触发采集, 1 = 自由采集
    input edge_sel,//0 = 上升沿触发, 1 = 下降沿触发
    input  [1:0]  trig_mode,       // 00:ch1, 01:ch2, 10:any
    input  fftspring_on,
    input [1:0]               ch1_gain_change,// 00不变,01增加,10减少
    input [1:0]               ch2_gain_change,
    input [1:0]               ch1_offset_change,
    input [1:0]               ch2_offset_change,
   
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
    output     [7:0]  b_out         
);

//wire define
wire          pixel_clk;
wire          pixel_clk_5x;
wire          clk_locked;

wire  [10:0]  pixel_xpos_w;
wire  [10:0]  pixel_ypos_w;
wire  [23:0]  pixel_data_w;

wire          video_hs;
wire          video_vs;
wire          video_de;
wire  [23:0]  video_rgb;

//*****************************************************
//**                    main code
//*****************************************************

//像素时钟
hdmi_pll u_hdmi_pll (
  .clkout0(pixel_clk),    // output
  .lock(clk_locked),          // output
  .clkin1(sys_clk)       // input
);

//例化视频显示驱动模块
video_driver  u_video_driver(
    .pixel_clk      ( pixel_clk    ),
    .sys_rst_n      ( sys_rst_n    ),

    .video_hs       ( video_hs     ),
    .video_vs       ( video_vs     ),
    .video_de       ( video_de     ),
    .video_rgb      ( video_rgb    ),
	.data_req		(),

    .pixel_xpos     ( pixel_xpos_w ),
    .pixel_ypos     ( pixel_ypos_w ),
	.pixel_data     ( pixel_data_w )
);


//例化HDMI驱动模块
hdmi_drive u_hdmi_drive(
    .sys_clk(sys_clk)       , 
    .rstn_out(rstn_out)      ,
    .hd_scl(hd_scl)    ,
    .hd_sda(hd_sda)    ,
    .led_int(led_int)       ,
//hdmi_out 
    .pixclk_out(pixclk_out)       ,//pixclk                           
    .vs_out(vs_out)        , 
    .hs_out(hs_out)        , 
    .de_out(de_out)        ,
    .r_out(r_out)         , 
    .g_out(g_out)         , 
    .b_out(b_out)         ,
//HDMI_IN
    .pixclk_in(pixel_clk)     ,                            
    .vs_in(video_vs)         , 
    .hs_in(video_hs)         , 
    .de_in(video_de)         ,
    .r_in(video_rgb[23:16])          , 
    .g_in(video_rgb[15:8])          , 
    .b_in(video_rgb[7:0])          
);



//调整示波器采集模式（自由、触发），同步时钟域
wire [2*ADC_BASE_WIDTH-1:0]      display_data1;
wire [2*ADC_BASE_WIDTH-1:0]      display_data2;
wire frame_start = (pixel_xpos_w==0) && (pixel_ypos_w==0);
localparam rd_data_latency = 11'd5;//由于屏幕上并非从第一列开始写入数据，并且其他计算模块引入了延迟
wire [10:0] hdmi_read_x = (pixel_xpos_w>rd_data_latency)?(pixel_xpos_w - rd_data_latency):11'd0;

adc_data_send_to_display #(
    .DATA_W(ADC_BASE_WIDTH),               // ADC 位宽
    .COLUMNS(1024)            // HDMI 有效列数
)   adc_data_send_to_display_m0(
    .sys_rst_n(sys_rst_n),         // 异步低电复位（全模块使用）
    // 写域（ADC 时钟域）
    .adc_clk(adc_base_clk),           // ADC 时钟（写域）
    .adc_sample_in1(adc_base_data1),         // ADC 采样（始终有效）
    .adc_sample_in2(adc_base_data2),
    .sample_div_in(sample_div_in),     // 运行时请求的每桶样本数
    .trigger_level_in(trigger_level_in),  // 触发电平（运行时可调）
    .acq_mode(acq_mode),          // 0 = 触发采集, 1 = 自由采集（free-run）
    .trig_en(1),           // 当 acq_mode==0 时是否启用触发检测（1=使能）
    .edge_sel(edge_sel),          // 0 = 上升沿触发, 1 = 下降沿触发
    .auto_trig_en(1),      // 自动触发使能（超时后强制触发）
    .trig_mode(trig_mode),
    // 读域（HDMI 时钟域）
    .dpram_rd_clk(sys_clk),      // 读时钟（HDMI 像素时钟）
    .hdmi_x(pixel_xpos_w),          // 当前 HDMI 列（0..COLUMNS-1）
    // 输出：读域直接获得打包数据 {min,max}（宽度 = 2*DATA_W）
    .frame_start(frame_start),
    .display_data1(display_data1),
    .display_data2(display_data2)
);

//数据预处理
wire [2*ADC_BASE_WIDTH+1:0] ch1_display_data;
wire [2*ADC_BASE_WIDTH+1:0] ch2_display_data;

wave_preprocessing #(
    .DATA_W(ADC_BASE_WIDTH)   // 9–16 任意值
)wave_preprocessing_m0(
    .sys_clk_50m(sys_clk),
    .sys_rst_n(sys_rst_n),
    .ch1_initial_data(display_data1),
    .ch2_initial_data(display_data2),
    .ch1_gain_change(ch1_gain_change),
    .ch2_gain_change(ch2_gain_change),
    .ch1_offset_change(ch1_offset_change),
    .ch2_offset_change(ch2_offset_change),
    // 输出显示：每通道 {of_min, of_max, min, max}
    .ch1_display_data(ch1_display_data),
    .ch2_display_data(ch2_display_data),
    // 暴露当前档位/步数以便 UI 显示
    .ch1_gain_level_out(),   // -11..+11
    .ch2_gain_level_out(),
    .ch1_offset_level_out(), // -64..+64 (每步 = 8)
    .ch2_offset_level_out()
);


//FFT瀑布图数据产生
wire [ADC_BASE_WIDTH-1:0] fs_data_in = (display_data1[ADC_BASE_WIDTH-1])?{~display_data1[ADC_BASE_WIDTH-1], display_data1[ADC_BASE_WIDTH-2:0]}:
                                                                         ({~display_data1[ADC_BASE_WIDTH-1], display_data1[ADC_BASE_WIDTH-2:0]}+1);
wire [31:0] i_fft_data_tdata = {20'd0, fs_data_in};
reg valid_a;
always @(posedge sys_clk or negedge sys_rst_n) begin
    if(!sys_rst_n)
        valid_a <= 1'b0;
    else if(frame_start)
        valid_a <= 1'b1;
    else if(pixel_xpos_w>=1023)
        valid_a <= 1'b0;
end
wire i_fft_data_tvalid = (valid_a && (pixel_xpos_w>=512) && (pixel_xpos_w<1024))?1'b1:1'b0;
wire i_fft_data_tlast = (valid_a && (pixel_xpos_w==1023))?1'b1:1'b0;
wire [14:0] FS_rdaddr_in;
wire [23:0] FS_rgb;

/*
FS_datatodisplay #(
    .MAG_SHIFT(8)                   // 控制幅值到 8-bit 的缩放
)FS_datatodisplay_m0(
    .sys_clk(sys_clk),
    .sys_rst_n(sys_rst_n),

    // FFT 输入流（外部产生并送入本模块给内部 FFT IP）
    .i_fft_data_tdata(i_fft_data_tdata),   // 高16位虚部(填充+12位)，低16位实部(填充+12位)
    .i_fft_data_tvalid(i_fft_data_tvalid),
    .i_fft_data_tlast(i_fft_data_tlast),
    .i_aclk(sys_clk),

    // 外部读取接口（线性地址 0..FFT_SIZE*FRAME_COUNT-1）
    .rd_addr_in(FS_rdaddr_in),
    .rd_clk(pixel_clk),             // 外部显示读取时钟
    .rd_data_out(FS_rgb),        // 从 RAM 读出的 RGB888 数据（按最旧帧映射）

    // 输出：当 FFT 输出一个 bin 时，给出对应颜色（可选用于调试/即时显示）
    .out_rgb_data(),
    .out_rgb_valid(),
    .o_fft_input_ready()// FFT 输入 ready（保持 1）
);*/


//绘图只取高9位
wire [8:0] ch1_min = ch1_display_data[2*ADC_BASE_WIDTH-1:2*ADC_BASE_WIDTH-9];
wire [8:0] ch1_max = ch1_display_data[ADC_BASE_WIDTH-1:ADC_BASE_WIDTH-9];
wire [1:0] ch1_overflow = ch1_display_data[2*ADC_BASE_WIDTH+1:2*ADC_BASE_WIDTH];
wire [8:0] ch2_min = ch2_display_data[2*ADC_BASE_WIDTH-1:2*ADC_BASE_WIDTH-9];
wire [8:0] ch2_max = ch2_display_data[ADC_BASE_WIDTH-1:ADC_BASE_WIDTH-9];
wire [1:0] ch2_overflow = ch2_display_data[2*ADC_BASE_WIDTH+1:2*ADC_BASE_WIDTH];
wire [10:0]  meas_col_pos = 11'd1008;
wire [10:0]  meas_row_pos = 11'd220;
wire trigger_on = acq_mode;
wire [31:0]  timebase_ms = 32'd100;

//真正绘图的模块
osc_ui_display #(
   .DATA_W(9)    // 默认显示高9位
)osc_ui_display_m0(
    .pixel_clk(pixel_clk),
    .sys_rst_n(sys_rst_n),
    .column(pixel_xpos_w),    // 当前像素横坐标 (0..1279)
    .row(pixel_ypos_w),       // 当前像素纵坐标 (0..719)
    .vga_rgb888(pixel_data_w), // RGB888 输出

    //参数显示
    .meas_col_pos(meas_col_pos),
    .meas_row_pos(meas_row_pos),
    .trigger_on(trigger_on),
    .timebase_ms(timebase_ms),
    .fftspring_on(fftspring_on),

    // 每列对应的 min/max（外部按 column 把对应列的数据驱动到本模块）
    .ch1_min(ch1_min),
    .ch1_max(ch1_max),
    .ch1_overflow(ch1_overflow),
    .ch2_min(ch2_min),    // 可选：第二通道
    .ch2_max(ch2_max),
    .ch2_overflow(ch2_overflow),
    .FS_rgb(FS_rgb),
    .FS_rdaddr_in(FS_rdaddr_in)
);

endmodule 