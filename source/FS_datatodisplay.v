// FS_datatodisplay_using_user_index.v
// 与之前版本类似，但使用 FFT IP 的 o_axi4s_data_tuser[8:0] 作为 bin index（优先）
// 默认：FFT_SIZE=512 -> BIN_IDX_W=9
// FRAME_COUNT=64 -> FRAME_IDX_W=6
// total depth = 512*64 = 32768, ADDR_W = 15

module FS_datatodisplay #(
    parameter FFT_SIZE = 512,
    parameter BIN_IDX_W = 9,                  // log2(FFT_SIZE) = 9
    parameter FRAME_COUNT = 64,
    parameter FRAME_IDX_W = 6,                // log2(FRAME_COUNT) = 6
    parameter ADDR_W = FRAME_IDX_W + BIN_IDX_W, // 6 + 9 = 15
    parameter MAG_SHIFT = 8                   // 控制幅值到 8-bit 的缩放
)(
    input  wire                 sys_clk,
    input  wire                 sys_rst_n,

    // FFT 输入流（外部产生并送入本模块给内部 FFT IP）
    input  wire [31:0]          i_fft_data_tdata,   // 高16位虚部(填充+12位)，低16位实部(填充+12位)
    input  wire                 i_fft_data_tvalid,
    input  wire                 i_fft_data_tlast,
    input  wire                 i_aclk,

    // 外部读取接口（线性地址 0..FFT_SIZE*FRAME_COUNT-1）
    input  wire [ADDR_W-1:0]    rd_addr_in,
    input  wire                 rd_clk,             // 外部显示读取时钟
    output wire [23:0]          rd_data_out,        // 从 RAM 读出的 RGB888 数据（按最旧帧映射）

    // 输出：当 FFT 输出一个 bin 时，给出对应颜色（可选用于调试/即时显示）
    output reg  [23:0]          out_rgb_data,
    output reg                  out_rgb_valid,

    // FFT 输入 ready（保持 1）
    output wire                 o_fft_input_ready
);

//////////////////////////////////////////////////////////////////////////
// internal signals
//////////////////////////////////////////////////////////////////////////
wire [47:0] fft_o_data;
wire        fft_o_valid;
wire        fft_o_last;
wire [23:0] fft_o_user; // o_axi4s_data_tuser from FFT (低位包含 9-bit index)

assign o_fft_input_ready = 1'b1; // 保持对 FFT 输入一直 ready

// --- frame pointer (写入使用的帧索引)
reg  [FRAME_IDX_W-1:0] write_frame_idx;
wire [FRAME_IDX_W-1:0] oldest_frame_idx;
assign oldest_frame_idx = write_frame_idx;

// magnitude / colormap
wire [24:0] abs_real;
wire [24:0] abs_imag;
wire [8:0] mag;
wire [7:0]  col_idx;
wire [23:0] rom_color;

// RAM write
wire [ADDR_W-1:0] wr_addr;
wire [23:0]      wr_data;
wire             wr_en;
wire             wr_clk;
assign wr_clk = i_aclk;

// RAM read actual address and data
reg  [ADDR_W-1:0] rd_addr_actual;
wire [23:0]       ram_rd_data;

// extracted user index (from fft_o_user lower bits)
wire [BIN_IDX_W-1:0] fft_user_idx;
assign fft_user_idx = fft_o_user[BIN_IDX_W-1:0];

// registered bin index used for write timing stability
reg  [BIN_IDX_W-1:0] bin_index_reg;

//////////////////////////////////////////////////////////////////////////
// Instantiate FFT IP (adjust instance name / port names as required)
//////////////////////////////////////////////////////////////////////////
reg i_axi4s_cfg_tvalid;
always @(posedge sys_clk or negedge sys_rst_n) begin
    if (!sys_rst_n) 
        i_axi4s_cfg_tvalid <= 1'b1;
    else 
        i_axi4s_cfg_tvalid <= 1'b0;
end
FFT_512 u_fft_512 (
  .i_axi4s_data_tdata(i_fft_data_tdata),      // input [31:0]
  .i_axi4s_data_tvalid(i_fft_data_tvalid),    // input
  .i_axi4s_data_tlast(i_fft_data_tlast),      // input
  .o_axi4s_data_tready(),                      // output (unused)
  .i_axi4s_cfg_tdata(1'b1),                    // input: FFT mode
  .i_axi4s_cfg_tvalid(i_axi4s_cfg_tvalid),     // input: config valid
  .i_aclk(i_aclk),                            // input
  .o_axi4s_data_tdata(fft_o_data),             // output [47:0]
  .o_axi4s_data_tvalid(fft_o_valid),           // output
  .o_axi4s_data_tlast(fft_o_last),             // output
  .o_axi4s_data_tuser(fft_o_user),             // output [23:0]
  .o_alm(),                                    // unused
  .o_stat()                                    // unused
);

//////////////////////////////////////////////////////////////////////////
// colormap ROM (256 x 24bit)
//////////////////////////////////////////////////////////////////////////
colormap_table_rom u_colormap_rom (
  .addr(col_idx),
  .clk(sys_clk),
  .rst(~sys_rst_n),
  .rd_data(rom_color)
);

//////////////////////////////////////////////////////////////////////////
// waterfall RAM instance (ports per your interface)
//////////////////////////////////////////////////////////////////////////
FFTspring_display_ram u_fftram (
  .wr_data(wr_data),
  .wr_addr(wr_addr),
  .wr_en(wr_en),
  .wr_clk(wr_clk),
  .rd_addr(rd_addr_actual),
  .rd_data(ram_rd_data),
  .rd_clk(rd_clk)
);

assign rd_data_out = ram_rd_data;

//////////////////////////////////////////////////////////////////////////
// Magnitude computation (|Re| + |Im|)
//////////////////////////////////////////////////////////////////////////
wire signed [7:0] real_s = fft_o_data[17:10];
wire signed [7:0] imag_s = fft_o_data[41:34];

assign abs_real = (real_s[7]) ? (~real_s + 1'b1) : real_s;
assign abs_imag = (imag_s[7]) ? (~imag_s + 1'b1) : imag_s;
assign mag = abs_real + abs_imag;

//wire [7:0] mag_shifted_full = mag;
assign col_idx = mag[7:0];

//////////////////////////////////////////////////////////////////////////
// RAM write signals
//////////////////////////////////////////////////////////////////////////
assign wr_data = rom_color;
assign wr_en   = fft_o_valid;
assign wr_addr = { write_frame_idx, bin_index_reg }; // 使用寄存的 bin index

//////////////////////////////////////////////////////////////////////////
// Update registered bin index & frame pointer; produce out_rgb_data/out_valid
//////////////////////////////////////////////////////////////////////////
always @(posedge sys_clk or negedge sys_rst_n) begin
    if (!sys_rst_n) begin
        bin_index_reg  <= {BIN_IDX_W{1'b0}};
        write_frame_idx<= {FRAME_IDX_W{1'b0}};
        out_rgb_data   <= 24'd0;
        out_rgb_valid  <= 1'b0;
    end else begin
        out_rgb_valid <= 1'b0;

        if (fft_o_valid) begin
            // 1) 使用 FFT 提供的 user index（低 BIN_IDX_W 位）作为写入 bin 索引
            //    将其寄存，保证在写 RAM 时时序稳定。
            bin_index_reg <= fft_user_idx;

            // 2) 输出当前对应的颜色（rom_color），用于即时显示或调试
            out_rgb_data  <= rom_color;
            out_rgb_valid <= 1'b1;

            // 3) 若为帧尾（tlast），推进帧指针（循环覆盖）
            if (fft_o_last) begin
                write_frame_idx <= write_frame_idx + 1'b1;
            end
        end
    end
end

//////////////////////////////////////////////////////////////////////////
// rd_addr conversion：外部 rd_addr_in 的高 FRAME_IDX_W 位是相对帧偏移
// 映射为：actual_frame = (oldest_frame_idx + rd_frame_offset) % FRAME_COUNT
//////////////////////////////////////////////////////////////////////////
wire [BIN_IDX_W-1:0] rd_bin_offset   = rd_addr_in[BIN_IDX_W-1:0];
wire [FRAME_IDX_W-1:0] rd_frame_offset = rd_addr_in[ADDR_W-1:BIN_IDX_W];

reg  [FRAME_IDX_W-1:0] actual_frame;
wire [FRAME_IDX_W-1:0] sum_frame = oldest_frame_idx + rd_frame_offset;

always @(*) begin
    if (sum_frame >= FRAME_COUNT)
        actual_frame = sum_frame - FRAME_COUNT;
    else
        actual_frame = sum_frame;
    rd_addr_actual = { actual_frame, rd_bin_offset };
end

endmodule
