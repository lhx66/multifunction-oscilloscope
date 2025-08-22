//我想生成一个fft瀑布图，帮我完善下面模块，可以对变量重新命名.用于产生瀑布图的颜色数据。
module FS_datatodisplay(
    input                            sys_clk,
    input                            sys_rst_n,
    //其他输入端口有 输入数据、输入数据时钟（暂时设为sys_clk)、输出数据的地址
    //输出端口有输出数据的时钟，输出的rgb888数据
   );

//生成FFT512点的数据。流水线模式，要求每一帧中的输入不间断，否则出错。每一帧之间可以连续输入。输入均为实信号，不包含虚部
FFT_512 the_instance_name (
  .i_axi4s_data_tdata(i_axi4s_data_tdata),      // input [31:0] 输入数据 高16位包含填充字和12位输入数据虚部；低16位包含填充字和12位输入数据实部
  .i_axi4s_data_tvalid(i_axi4s_data_tvalid),    // input 数据输入有效指示信号。上升沿后的个第一个时钟周期开始传输数据。在最后一个数据传输完之前，应该一直保持 1’b1 不变。本模块中数据持续输入，可以认为复位完成后其一直有效
  .i_axi4s_data_tlast(i_axi4s_data_tlast),      // input 最后一个数据输入指示信号。1’b1 表示当前输入数据是最后一个数据，即Xn[N-1]。写一个计数器来产生该信号
  .o_axi4s_data_tready(o_axi4s_data_tready),    // output 保持1'b1不变，也就是一直允许输入
  .i_axi4s_cfg_tdata(1'b1),        // input 1’b1：IP 工作在 FFT 模式；1’b0：IP 工作在 IFFT 模式。
  .i_axi4s_cfg_tvalid(1'b1),      // input 动态配置有效指示信号。1’b1 表示配置有效。
  .i_aclk(sys_clk),                              // input 外部时钟输入 
  .o_axi4s_data_tdata(o_axi4s_data_tdata),      // output [47:0] 输出数据。 高24位包含2位符号位拓展，22位虚部输出；低24位包含2位符号位拓展，22位实部输出
  .o_axi4s_data_tvalid(o_axi4s_data_tvalid),    // output 数据输出有效指示信号。上升沿后的个第一个时钟周期开始传输数据。在最后一个数据传输完之前，一直保持 1’b1不变。
  .o_axi4s_data_tlast(o_axi4s_data_tlast),      // output 最后一个数据输出指示信号。1’b1 表示当前输出数据是最后一个数据，即Xk[N-1]。
  .o_axi4s_data_tuser(o_axi4s_data_tuser),      // output [23:0] 输出信息，低16位包含7位填充字（都是0）和9位XK_Index，XK_Index 为数据序号，用于指示当前传输的数据在数据帧中的序号，范围：0~N-1
  .o_alm(o_alm),                                // output 暂不需要
  .o_stat(o_stat)                               // output 暂不需要
);

//存储着色表的RBG888值的ROM，包含256个值。需要根据计算出来的FFT幅值，来转换到0-255范围内，索取对应的颜色值
colormap_table_rom the_instance_name (
  .addr(addr),          // input [7:0]
  .clk(clk),            // input
  .rst(rst),            // input
  .rd_data(rd_data)     // output [23:0]
);

//用于存储FFT瀑布图像素数据的RAM。
FFTspring_display_ram the_instance_name (
  .wr_data(wr_data),    // input [23:0]
  .wr_addr(wr_addr),    // input [14:0] 写入数据地址，FFT的结果每帧512个数据，一共可以写入64帧。当所有帧全部写入后，需要从地址0重新开始写入新帧。
  .wr_en(wr_en),        // input
  .wr_clk(wr_clk),      // input
  .rd_addr(rd_addr_actual),    // input [14:0]  外部会产生一个读取地址来读取当前像素的rbg值，但是由于后面的帧会覆盖前面的帧，而我希望都从最旧的帧开始读。因此外部输入的读取地址，需要进一步转换为rd_addr_actual
  .rd_data(rd_data),    // output [23:0]
  .rd_clk(rd_clk)       // input
);

endmodule