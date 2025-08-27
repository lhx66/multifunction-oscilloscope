`timescale 1ns/100ps
// osc_ui_display.v — 完整版（包含字库与所有函数）
// - CHAR_STEP = 9 (6px glyph + 3px gap)
// - char6_pixel_on 中 xrel/yrel 扩展为 11 位，避免槽重叠截断 bug
module osc_ui_display #(
    parameter integer DATA_W = 9
)(
    input                pixel_clk,
    input                sys_rst_n,
    input        [10:0]  column,
    input        [10:0]  row,
    output reg   [23:0]  vga_rgb888,
    input  wire [DATA_W-1:0]    ch1_min,
    input  wire [DATA_W-1:0]    ch1_max,
    input  wire [1:0] ch1_overflow,
    input  wire [DATA_W-1:0]    ch2_min,
    input  wire [DATA_W-1:0]    ch2_max,
    input  wire [1:0] ch2_overflow,
    input [23:0] FS_rgb,
    output reg [14:0] FS_rdaddr_in,

//测量线
    input  wire [10:0]  meas_col_pos, // 相对于波形区: 0 .. WAVE_WIDTH-1
    input  wire [10:0]  meas_row_pos, // 相对于波形区: 0 .. WAVE_HEIGHT-1

//参数
    input  wire         trigger_on,
    input  wire [31:0]  timebase_ms,
    input  wire fftspring_on
);

// -------------------- 基本参数 --------------------
localparam integer H_PIX = 1280;
localparam integer V_PIX = 720;

localparam integer WAVE_WIDTH_DESIRED  = 1024; 
localparam integer WAVE_HEIGHT_DESIRED = 512;

localparam integer LEFT_MARGIN    = 10;
localparam integer TOP_MARGIN     = 40;
localparam integer WAVE_LEFT   = LEFT_MARGIN;
localparam integer WAVE_TOP    = TOP_MARGIN;
localparam integer WAVE_WIDTH  = WAVE_WIDTH_DESIRED;
localparam integer WAVE_HEIGHT = WAVE_HEIGHT_DESIRED;
localparam integer WAVE_RIGHT  = WAVE_LEFT + WAVE_WIDTH - 1;
localparam integer WAVE_BOTTOM = WAVE_TOP  + WAVE_HEIGHT - 1;
localparam integer WAVE_LINE_MIDDLE = WAVE_LEFT + WAVE_WIDTH/2 - 1;
localparam integer WAVE_ROW_MIDDLE = WAVE_TOP + WAVE_HEIGHT/2 - 1;

// -------------------- 网格（重新设计：8 等分主格） --------------------
localparam integer GRID_SPAN_X_CONST = WAVE_WIDTH / 8; // 修改：水平主格 = 128
localparam integer GRID_SPAN_Y_CONST = WAVE_HEIGHT / 8; // 修改：垂直主格 = 64
localparam integer GRID_SPAN_X_MINOR = GRID_SPAN_X_CONST / 2; // 修改：次格 = 64
localparam integer GRID_SPAN_Y_MINOR = GRID_SPAN_Y_CONST / 2; // 次格 = 32

localparam integer GRID_X1 = WAVE_LEFT + GRID_SPAN_X_CONST;
localparam integer GRID_X2 = GRID_X1 + GRID_SPAN_X_CONST;
localparam integer GRID_X3 = GRID_X2 + GRID_SPAN_X_CONST;
localparam integer GRID_X4 = GRID_X3 + GRID_SPAN_X_CONST;
localparam integer GRID_X5 = GRID_X4 + GRID_SPAN_X_CONST;
localparam integer GRID_X6 = GRID_X5 + GRID_SPAN_X_CONST;
localparam integer GRID_X7 = GRID_X6 + GRID_SPAN_X_CONST;
localparam integer GRID_X8 = GRID_X7 + GRID_SPAN_X_CONST;
localparam integer GRID_X9 = GRID_X8 + GRID_SPAN_X_CONST;

localparam integer MMX1  = WAVE_LEFT + GRID_SPAN_X_MINOR;
localparam integer MMX2  = MMX1 + GRID_SPAN_X_MINOR;
localparam integer MMX3  = MMX2 + GRID_SPAN_X_MINOR;
localparam integer MMX4  = MMX3 + GRID_SPAN_X_MINOR;
localparam integer MMX5  = MMX4 + GRID_SPAN_X_MINOR;
localparam integer MMX6  = MMX5 + GRID_SPAN_X_MINOR;
localparam integer MMX7  = MMX6 + GRID_SPAN_X_MINOR;
localparam integer MMX8  = MMX7 + GRID_SPAN_X_MINOR;
localparam integer MMX9  = MMX8 + GRID_SPAN_X_MINOR;
localparam integer MMX10 = MMX9 + GRID_SPAN_X_MINOR;
localparam integer MMX11 = MMX10 + GRID_SPAN_X_MINOR;
localparam integer MMX12 = MMX11 + GRID_SPAN_X_MINOR;
localparam integer MMX13 = MMX12 + GRID_SPAN_X_MINOR;
localparam integer MMX14 = MMX13 + GRID_SPAN_X_MINOR;
localparam integer MMX15 = MMX14 + GRID_SPAN_X_MINOR;
localparam integer MMX16 = MMX15 + GRID_SPAN_X_MINOR;
localparam integer MMX17 = MMX16 + GRID_SPAN_X_MINOR;
localparam integer MMX18 = MMX17 + GRID_SPAN_X_MINOR;
localparam integer MMX19 = MMX18 + GRID_SPAN_X_MINOR;

localparam integer GRID_Y1 = WAVE_TOP + GRID_SPAN_Y_CONST;
localparam integer GRID_Y2 = GRID_Y1 + GRID_SPAN_Y_CONST;
localparam integer GRID_Y3 = GRID_Y2 + GRID_SPAN_Y_CONST;
localparam integer GRID_Y4 = GRID_Y3 + GRID_SPAN_Y_CONST;
localparam integer GRID_Y5 = GRID_Y4 + GRID_SPAN_Y_CONST;
localparam integer GRID_Y6 = GRID_Y5 + GRID_SPAN_Y_CONST;
localparam integer GRID_Y7 = GRID_Y6 + GRID_SPAN_Y_CONST;

localparam integer MMY1  = WAVE_TOP + GRID_SPAN_Y_MINOR;
localparam integer MMY2  = MMY1 + GRID_SPAN_Y_MINOR;
localparam integer MMY3  = MMY2 + GRID_SPAN_Y_MINOR;
localparam integer MMY4  = MMY3 + GRID_SPAN_Y_MINOR;
localparam integer MMY5  = MMY4 + GRID_SPAN_Y_MINOR;
localparam integer MMY6  = MMY5 + GRID_SPAN_Y_MINOR;
localparam integer MMY7  = MMY6 + GRID_SPAN_Y_MINOR;
localparam integer MMY8  = MMY7 + GRID_SPAN_Y_MINOR;
localparam integer MMY9  = MMY8 + GRID_SPAN_Y_MINOR;
localparam integer MMY10 = MMY9 + GRID_SPAN_Y_MINOR;
localparam integer MMY11 = MMY10 + GRID_SPAN_Y_MINOR;
localparam integer MMY12 = MMY11 + GRID_SPAN_Y_MINOR;
localparam integer MMY13 = MMY12 + GRID_SPAN_Y_MINOR;
localparam integer MMY14 = MMY13 + GRID_SPAN_Y_MINOR;
localparam integer MMY15 = MMY14 + GRID_SPAN_Y_MINOR;

localparam integer WAVE_HALF_WIDTH  = WAVE_WIDTH / 2; // 修改：512
localparam integer WAVE_HALF_HEIGHT = WAVE_HEIGHT / 2; // 256
localparam integer WAVE_CENTER_X = WAVE_LEFT + WAVE_HALF_WIDTH;
localparam integer WAVE_CENTER_Y = WAVE_TOP  + WAVE_HALF_HEIGHT;

// -------------------- 颜色 --------------------
localparam [23:0] COLOR_BG         = 24'h808080;
localparam [23:0] COLOR_PANEL      = 24'h1C1C1C;
localparam [23:0] COLOR_GRID       = 24'h444444;
localparam [23:0] COLOR_GRID_AXIS  = 24'hBBBBBB;
localparam [23:0] COLOR_GRID_MINOR = 24'h2A2A2A;
localparam [23:0] COLOR_CH1        = 24'h00FFFF;
localparam [23:0] COLOR_CH2        = 24'hFFAA00;
localparam [23:0] COLOR_MEAS_LINE  = 24'hDB7093;
localparam [23:0] COLOR_BOX_BG     = 24'h202038;
localparam [23:0] COLOR_BOX_BORDER = 24'h8888FF;
localparam [23:0] COLOR_TEXT       = 24'hFFFFFF;

// -------------------- 输入寄存 --------------------
reg [DATA_W-1:0] r_ch1_min, r_ch1_max, r_ch2_min, r_ch2_max;
always @(posedge pixel_clk or negedge sys_rst_n) begin
    if (!sys_rst_n) begin
        r_ch1_min <= {DATA_W{1'b0}}; r_ch1_max <= {DATA_W{1'b0}};
        r_ch2_min <= {DATA_W{1'b0}}; r_ch2_max <= {DATA_W{1'b0}};
    end else begin
        r_ch1_min <= ch1_min;
        r_ch1_max <= ch1_max;
        r_ch2_min <= ch2_min;
        r_ch2_max <= ch2_max;
    end
end

// -------------------- 测量十字寄存（现在为相对于绘图区域） --------------------
wire [10:0] r_meas_col_pos = meas_col_pos; // relative to wave area: 0..WAVE_WIDTH-1
wire [10:0] r_meas_row_pos = meas_row_pos; // relative to wave area: 0..WAVE_HEIGHT-1

// -------------------- ADC 映射 --------------------
localparam integer ADC_MAX = (1 << DATA_W) - 1;
wire [15:0] ch1_y_a = WAVE_TOP + (ADC_MAX - r_ch1_min);
wire [15:0] ch1_y_b = WAVE_TOP + (ADC_MAX - r_ch1_max);
wire [15:0] ch2_y_a = WAVE_TOP + (ADC_MAX - r_ch2_min);
wire [15:0] ch2_y_b = WAVE_TOP + (ADC_MAX - r_ch2_max);

wire [15:0] ch1_y_low  = (ch1_y_a <= ch1_y_b) ? ch1_y_a : ch1_y_b;
wire [15:0] ch1_y_high = (ch1_y_a <= ch1_y_b) ? ch1_y_b : ch1_y_a;
wire [15:0] ch2_y_low  = (ch2_y_a <= ch2_y_b) ? ch2_y_a : ch2_y_b;
wire [15:0] ch2_y_high = (ch2_y_a <= ch2_y_b) ? ch2_y_b : ch2_y_a;

wire [15:0] ch1_y_low_clipped  = (ch1_y_low  < WAVE_TOP) ? WAVE_TOP : ( (ch1_y_low  > WAVE_BOTTOM) ? WAVE_BOTTOM : ch1_y_low  );
wire [15:0] ch1_y_high_clipped = (ch1_y_high < WAVE_TOP) ? WAVE_TOP : ( (ch1_y_high > WAVE_BOTTOM) ? WAVE_BOTTOM : ch1_y_high );
wire [15:0] ch2_y_low_clipped  = (ch2_y_low  < WAVE_TOP) ? WAVE_TOP : ( (ch2_y_low  > WAVE_BOTTOM) ? WAVE_BOTTOM : ch2_y_low  );
wire [15:0] ch2_y_high_clipped = (ch2_y_high < WAVE_TOP) ? WAVE_TOP : ( (ch2_y_high > WAVE_BOTTOM) ? WAVE_BOTTOM : ch2_y_high );

// -------------------- 区域判断 --------------------
wire in_wave_area = (column >= WAVE_LEFT) && (column <= WAVE_RIGHT) && (row >= WAVE_TOP) && (row <= WAVE_BOTTOM);

wire vgrid_major = in_wave_area &&
    (
      (column == GRID_X1) || (column == GRID_X2) || (column == GRID_X3) ||
      (column == GRID_X4) || (column == GRID_X5) || (column == GRID_X6) ||
      (column == GRID_X7) || (column == GRID_X8) || (column == GRID_X9)
    );

wire hgrid_major = in_wave_area &&
    (
      (row == GRID_Y1) || (row == GRID_Y2) || (row == GRID_Y3) ||
      (row == GRID_Y4) || (row == GRID_Y5) || (row == GRID_Y6) ||
      (row == GRID_Y7)
    );

wire vgrid_minor = in_wave_area &&
    (
      (column == MMX1) || (column == MMX2) || (column == MMX3) || (column == MMX4) ||
      (column == MMX5) || (column == MMX6) || (column == MMX7) || (column == MMX8) ||
      (column == MMX9) || (column == MMX10)|| (column == MMX11)|| (column == MMX12)||
      (column == MMX13)|| (column == MMX14)|| (column == MMX15)|| (column == MMX16)||
      (column == MMX17)|| (column == MMX18)|| (column == MMX19)
    );

wire hgrid_minor = in_wave_area &&
    (
      (row == MMY1) || (row == MMY2) || (row == MMY3) || (row == MMY4) ||
      (row == MMY5) || (row == MMY6) || (row == MMY7) || (row == MMY8) ||
      (row == MMY9) || (row == MMY10)|| (row == MMY11)|| (row == MMY12)||
      (row == MMY13)|| (row == MMY14)|| (row == MMY15)
    );

wire vcenter = in_wave_area && (column == WAVE_CENTER_X);
wire hcenter = in_wave_area && (row == WAVE_CENTER_Y);

// -------------------- 测量十字（现在用相对于绘图区域的坐标） --------------------
wire meas_col_valid = (r_meas_col_pos <= (WAVE_WIDTH - 1));  // 相对于绘图区域
wire meas_row_valid = (r_meas_row_pos <= (WAVE_HEIGHT - 1)); // 相对于绘图区域
wire meas_vline = in_wave_area && meas_col_valid && (column == (WAVE_LEFT + r_meas_col_pos)); // 绘图区域偏移
wire meas_hline = in_wave_area && meas_row_valid && (row == (WAVE_BOTTOM  - r_meas_row_pos));    // 绘图区域偏移

// -------------------- 值拆位（X 升级为 4 位；Y 显示为相对于波形区的像素坐标） --------------------
wire [11:0] raw_x_val = (meas_col_valid) ? r_meas_col_pos : 12'd0; // 相对 x（0..1023）
wire [15:0] raw_y_val_wide = (meas_row_valid) ? r_meas_row_pos : 0; // **修改**：显示为相对像素坐标 (0..511)
wire [9:0] raw_y_val = raw_y_val_wide[9:0];

reg [3:0] x_thou; reg [3:0] x_hund; reg [3:0] x_tens; reg [3:0] x_ones; // 千/百/十/一
reg [3:0] y_hund; reg [3:0] y_tens; reg [3:0] y_ones;
reg [3:0] tb_hund; reg [3:0] tb_tens; reg [3:0] tb_ones;
integer tmp;
always @(*) begin
    // X: 支持 0..1023 -> 千位(0/1), 百/十/一
    tmp = raw_x_val;
    if (tmp >= 1000) begin x_thou = 1; tmp = tmp - 1000; end
    else begin x_thou = 0; end

    if (tmp >= 800) begin x_hund = 8; tmp = tmp - 800; end
    else if (tmp >= 700) begin x_hund = 7; tmp = tmp - 700; end
    else if (tmp >= 600) begin x_hund = 6; tmp = tmp - 600; end
    else if (tmp >= 500) begin x_hund = 5; tmp = tmp - 500; end
    else if (tmp >= 400) begin x_hund = 4; tmp = tmp - 400; end
    else if (tmp >= 300) begin x_hund = 3; tmp = tmp - 300; end
    else if (tmp >= 200) begin x_hund = 2; tmp = tmp - 200; end
    else if (tmp >= 100) begin x_hund = 1; tmp = tmp - 100; end
    else begin x_hund = 0; end

    if (tmp >= 90) begin x_tens = 9; tmp = tmp - 90; end
    else if (tmp >= 80) begin x_tens = 8; tmp = tmp - 80; end
    else if (tmp >= 70) begin x_tens = 7; tmp = tmp - 70; end
    else if (tmp >= 60) begin x_tens = 6; tmp = tmp - 60; end
    else if (tmp >= 50) begin x_tens = 5; tmp = tmp - 50; end
    else if (tmp >= 40) begin x_tens = 4; tmp = tmp - 40; end
    else if (tmp >= 30) begin x_tens = 3; tmp = tmp - 30; end
    else if (tmp >= 20) begin x_tens = 2; tmp = tmp - 20; end
    else if (tmp >= 10) begin x_tens = 1; tmp = tmp - 10; end
    else begin x_tens = 0; end
    x_ones = tmp[3:0];

    // Y: 使用相对像素坐标（0..511）
    tmp = raw_y_val;
    if (tmp >= 500) begin y_hund = 5; tmp = tmp - 500; end
    else if (tmp >= 400) begin y_hund = 4; tmp = tmp - 400; end
    else if (tmp >= 300) begin y_hund = 3; tmp = tmp - 300; end
    else if (tmp >= 200) begin y_hund = 2; tmp = tmp - 200; end
    else if (tmp >= 100) begin y_hund = 1; tmp = tmp - 100; end
    else begin y_hund = 0; end

    if (tmp >= 90) begin y_tens = 9; tmp = tmp - 90; end
    else if (tmp >= 80) begin y_tens = 8; tmp = tmp - 80; end
    else if (tmp >= 70) begin y_tens = 7; tmp = tmp - 70; end
    else if (tmp >= 60) begin y_tens = 6; tmp = tmp - 60; end
    else if (tmp >= 50) begin y_tens = 5; tmp = tmp - 50; end
    else if (tmp >= 40) begin y_tens = 4; tmp = tmp - 40; end
    else if (tmp >= 30) begin y_tens = 3; tmp = tmp - 30; end
    else if (tmp >= 20) begin y_tens = 2; tmp = tmp - 20; end
    else if (tmp >= 10) begin y_tens = 1; tmp = tmp - 10; end
    else begin y_tens = 0; end
    y_ones = tmp[3:0];

    tmp = (timebase_ms > 999) ? 999 : timebase_ms;
    if (tmp >= 900) begin tb_hund = 9; tmp = tmp - 900; end
    else if (tmp >= 800) begin tb_hund = 8; tmp = tmp - 800; end
    else if (tmp >= 700) begin tb_hund = 7; tmp = tmp - 700; end
    else if (tmp >= 600) begin tb_hund = 6; tmp = tmp - 600; end
    else if (tmp >= 500) begin tb_hund = 5; tmp = tmp - 500; end
    else if (tmp >= 400) begin tb_hund = 4; tmp = tmp - 400; end
    else if (tmp >= 300) begin tb_hund = 3; tmp = tmp - 300; end
    else if (tmp >= 200) begin tb_hund = 2; tmp = tmp - 200; end
    else if (tmp >= 100) begin tb_hund = 1; tmp = tmp - 100; end
    else begin tb_hund = 0; end

    if (tmp >= 90) begin tb_tens = 9; tmp = tmp - 90; end
    else if (tmp >= 80) begin tb_tens = 8; tmp = tmp - 80; end
    else if (tmp >= 70) begin tb_tens = 7; tmp = tmp - 70; end
    else if (tmp >= 60) begin tb_tens = 6; tmp = tmp - 60; end
    else if (tmp >= 50) begin tb_tens = 5; tmp = tmp - 50; end
    else if (tmp >= 40) begin tb_tens = 4; tmp = tmp - 40; end
    else if (tmp >= 30) begin tb_tens = 3; tmp = tmp - 30; end
    else if (tmp >= 20) begin tb_tens = 2; tmp = tmp - 20; end
    else if (tmp >= 10) begin tb_tens = 1; tmp = tmp - 10; end
    else begin tb_tens = 0; end
    tb_ones = tmp[3:0];
end

// -------------------- 6x8 字库（完整） --------------------
localparam [47:0] G0 = 48'b011110_100001_100011_100101_101001_110001_100001_011110;
localparam [47:0] G1 = 48'b001100_011100_001100_001100_001100_001100_001100_011111;
localparam [47:0] G2 = 48'b011110_100001_000001_000010_000100_001000_010000_111111;
localparam [47:0] G3 = 48'b011110_100001_000001_001110_000001_000001_100001_011110;
localparam [47:0] G4 = 48'b000010_000110_001010_010010_100010_111111_000010_000010;
localparam [47:0] G5 = 48'b111111_100000_100000_111110_000001_000001_100001_011110;
localparam [47:0] G6 = 48'b001110_010000_100000_111110_100001_100001_010001_001110;
localparam [47:0] G7 = 48'b111111_000001_000010_000100_000100_001000_001000_001000;
localparam [47:0] G8 = 48'b011110_100001_100001_011110_100001_100001_100001_011110;
localparam [47:0] G9 = 48'b011110_100001_100001_100001_011111_000001_000010_011100;

localparam [47:0] GA = 48'b011110_100001_100001_111111_100001_100001_100001_100001;
localparam [47:0] GB = 48'b111110_100001_100001_111110_100001_100001_100001_111110;
localparam [47:0] GC = 48'b011110_100001_100000_100000_100000_100000_100001_011110;
localparam [47:0] GD = 48'b111100_100010_100001_100001_100001_100001_100010_111100;
localparam [47:0] GE = 48'b111111_100000_100000_111110_100000_100000_100000_111111;
localparam [47:0] GF = 48'b111111_100000_100000_111110_100000_100000_100000_100000;
localparam [47:0] GG = 48'b011110_100001_100000_100111_100001_100001_100001_011110;
localparam [47:0] GH = 48'b100001_100001_100001_111111_100001_100001_100001_100001;
localparam [47:0] GI = 48'b011110_001100_001100_001100_001100_001100_001100_011110;
localparam [47:0] GJ = 48'b001111_000110_000110_000110_000110_100110_100110_011100;
localparam [47:0] GK = 48'b100001_100010_100100_111000_100100_100010_100001_100001;
localparam [47:0] GL = 48'b100000_100000_100000_100000_100000_100000_100000_111111;
localparam [47:0] GM = 48'b100001_110011_101101_101101_100001_100001_100001_100001;
localparam [47:0] GN = 48'b100001_110001_101001_100101_100011_100001_100001_100001;
localparam [47:0] GO = 48'b011110_100001_100001_100001_100001_100001_100001_011110;
localparam [47:0] GP = 48'b111110_100001_100001_111110_100000_100000_100000_100000;
localparam [47:0] GQ = 48'b011110_100001_100001_100001_100101_100011_100001_011110;
localparam [47:0] GR = 48'b111110_100001_100001_111110_100100_100010_100001_100001;
localparam [47:0] GS = 48'b011111_100000_100000_011110_000001_000001_100001_011110;
localparam [47:0] GT = 48'b111111_001100_001100_001100_001100_001100_001100_001100;
localparam [47:0] GU = 48'b100001_100001_100001_100001_100001_100001_100001_011110;
localparam [47:0] GV = 48'b100001_100001_100001_100001_100001_010010_010010_001100;
localparam [47:0] GW = 48'b100001_100001_100001_101101_101101_101101_110011_100001;
localparam [47:0] GX = 48'b100001_010010_001100_001100_001100_001100_010010_100001;
localparam [47:0] GY = 48'b100001_010010_001100_001100_001100_001100_001100_001100;
localparam [47:0] GZ = 48'b111111_000001_000010_000100_001000_010000_100000_111111;

localparam [47:0] Ga = 48'b000000_000000_011110_000001_011111_100001_011111_000000;
localparam [47:0] Gb = 48'b100000_100000_101110_110001_100001_100001_111110_000000;
localparam [47:0] Gc = 48'b000000_000000_011110_100001_100000_100001_011110_000000;
localparam [47:0] Gd = 48'b000001_000001_011101_100011_100001_100011_011101_000000;
localparam [47:0] Ge = 48'b000000_000000_011110_100001_111111_100000_011110_000000;
localparam [47:0] Gf = 48'b001110_010001_011111_010001_010001_010001_010001_000000;
localparam [47:0] Gg = 48'b000000_000000_011111_100001_011111_000001_011110_000000;
localparam [47:0] Gh = 48'b100000_100000_101110_110001_100001_100001_100001_000000;
localparam [47:0] Gi = 48'b001100_000000_001100_001100_001100_001100_001100_000000;
localparam [47:0] Gj = 48'b000110_000000_000110_000110_000110_100110_100110_011100;
localparam [47:0] Gk = 48'b100000_100000_100100_101000_110000_101000_100100_000000;
localparam [47:0] Gl = 48'b011000_001000_001000_001000_001000_001000_001110_000000;
localparam [47:0] Gm = 48'b000000_000000_110110_101101_101101_100001_100001_000000;
localparam [47:0] Gn = 48'b000000_000000_101110_110001_100001_100001_100001_000000;
localparam [47:0] Go = 48'b000000_000000_011110_100001_100001_100001_011110_000000;
localparam [47:0] Gp = 48'b000000_000000_111110_100001_111110_100000_100000_000000;
localparam [47:0] Gq = 48'b000000_000000_011101_100011_011111_000001_000001_000000;
localparam [47:0] Gr = 48'b000000_000000_101110_110001_100000_100000_100000_000000;
localparam [47:0] Gs = 48'b000000_000000_011111_100000_011110_000001_111110_000000;
localparam [47:0] Gt = 48'b001000_001000_111110_001000_001000_001001_000110_000000;
localparam [47:0] Gu = 48'b000000_000000_100001_100001_100001_100011_011101_000000;
localparam [47:0] Gv = 48'b000000_000000_100001_100001_010010_010010_001100_000000;
localparam [47:0] Gw = 48'b000000_000000_100001_100001_101101_101101_010010_000000;
localparam [47:0] Gx = 48'b000000_000000_100001_010010_001100_010010_100001_000000;
localparam [47:0] Gy = 48'b000000_000000_100001_100001_011111_000001_011110_000000;
localparam [47:0] Gz = 48'b000000_000000_111111_000010_001100_010000_111111_000000;

localparam [47:0] GCOL = 48'b000000_000000_001100_001100_000000_001100_001100_000000;
localparam [47:0] GMIN = 48'b000000_000000_000000_000000_000000_111111_000000_000000;
localparam [47:0] GSP  = 48'b000000_000000_000000_000000_000000_000000_000000_000000;

// glyph lookup（严格区分大小写）
function [47:0] glyph6_for_char;
    input [7:0] ch;
    begin
        case (ch)
            "0": glyph6_for_char = G0;  "1": glyph6_for_char = G1;  "2": glyph6_for_char = G2;
            "3": glyph6_for_char = G3;  "4": glyph6_for_char = G4;  "5": glyph6_for_char = G5;
            "6": glyph6_for_char = G6;  "7": glyph6_for_char = G7;  "8": glyph6_for_char = G8;
            "9": glyph6_for_char = G9;

            "A": glyph6_for_char = GA; "B": glyph6_for_char = GB; "C": glyph6_for_char = GC;
            "D": glyph6_for_char = GD; "E": glyph6_for_char = GE; "F": glyph6_for_char = GF;
            "G": glyph6_for_char = GG; "H": glyph6_for_char = GH; "I": glyph6_for_char = GI;
            "J": glyph6_for_char = GJ; "K": glyph6_for_char = GK; "L": glyph6_for_char = GL;
            "M": glyph6_for_char = GM; "N": glyph6_for_char = GN; "O": glyph6_for_char = GO;
            "P": glyph6_for_char = GP; "Q": glyph6_for_char = GQ; "R": glyph6_for_char = GR;
            "S": glyph6_for_char = GS; "T": glyph6_for_char = GT; "U": glyph6_for_char = GU;
            "V": glyph6_for_char = GV; "W": glyph6_for_char = GW; "X": glyph6_for_char = GX;
            "Y": glyph6_for_char = GY; "Z": glyph6_for_char = GZ;

            "a": glyph6_for_char = Ga; "b": glyph6_for_char = Gb; "c": glyph6_for_char = Gc;
            "d": glyph6_for_char = Gd; "e": glyph6_for_char = Ge; "f": glyph6_for_char = Gf;
            "g": glyph6_for_char = Gg; "h": glyph6_for_char = Gh; "i": glyph6_for_char = Gi;
            "j": glyph6_for_char = Gj; "k": glyph6_for_char = Gk; "l": glyph6_for_char = Gl;
            "m": glyph6_for_char = Gm; "n": glyph6_for_char = Gn; "o": glyph6_for_char = Go;
            "p": glyph6_for_char = Gp; "q": glyph6_for_char = Gq; "r": glyph6_for_char = Gr;
            "s": glyph6_for_char = Gs; "t": glyph6_for_char = Gt; "u": glyph6_for_char = Gu;
            "v": glyph6_for_char = Gv; "w": glyph6_for_char = Gw; "x": glyph6_for_char = Gx;
            "y": glyph6_for_char = Gy; "z": glyph6_for_char = Gz;

            ":": glyph6_for_char = GCOL;
            "-": glyph6_for_char = GMIN;
            " ": glyph6_for_char = GSP;
            default: glyph6_for_char = GSP;
        endcase
    end
endfunction

// -------------------- 字体/步进参数 --------------------
localparam integer FONT6_W = 6;
localparam integer FONT6_H = 8;
localparam integer CHAR_STEP = 9;

// -------------------- 右侧子框 (按 CHAR_STEP=9 计算宽度) --------------------
localparam integer BOX_LEFT   = WAVE_RIGHT + 1;
localparam integer CUR_W  = 116; // 12 slots 文本（含边距）
localparam integer CUR_H  = 48;
localparam integer CUR_RIGHT = BOX_LEFT + CUR_W - 1;
localparam integer CUR_TOP = WAVE_TOP+30;
localparam integer CUR_BOTTOM = CUR_TOP + CUR_H - 1;

localparam integer TRG_LEFT = BOX_LEFT;
localparam integer TRG_TOP  = CUR_BOTTOM + 1;
localparam integer TRG_W = CUR_W;
localparam integer TRG_H = 28;
localparam integer TRG_RIGHT = TRG_LEFT + TRG_W - 1;
localparam integer TRG_BOTTOM= TRG_TOP + TRG_H - 1;

localparam integer TB_LEFT = BOX_LEFT;
localparam integer TB_TOP  = TRG_BOTTOM + 1;
localparam integer TB_W = CUR_W;
localparam integer TB_H = 28;
localparam integer TB_RIGHT = TB_LEFT + TB_W - 1;
localparam integer TB_BOTTOM= TB_TOP + TB_H - 1;

localparam integer CUR_TEXT_X = BOX_LEFT + 4;
localparam integer CUR_TEXT_Y = CUR_TOP + 10;
localparam integer TRG_TEXT_X = TRG_LEFT + 4;
localparam integer TRG_TEXT_Y = TRG_TOP + 10;
localparam integer TB_TEXT_X  = TB_LEFT + 4;
localparam integer TB_TEXT_Y  = TB_TOP + 10;

// -------------------- 文本字面量 --------------------
wire [7:0] xc0 = "X"; wire [7:0] xc1 = "c"; wire [7:0] xc2 = "u"; wire [7:0] xc3 = "r";
wire [7:0] xc4 = "s"; wire [7:0] xc5 = "o"; wire [7:0] xc6 = "r"; wire [7:0] xc7 = ":";

wire [7:0] yc0 = "Y"; wire [7:0] yc1 = "c"; wire [7:0] yc2 = "u"; wire [7:0] yc3 = "r";
wire [7:0] yc4 = "s"; wire [7:0] yc5 = "o"; wire [7:0] yc6 = "r"; wire [7:0] yc7 = ":";

wire [7:0] xc_th = (8'd48 + x_thou); // 千位字符
wire [7:0] xc_dh = (8'd48 + x_hund);
wire [7:0] xc_dt = (8'd48 + x_tens);
wire [7:0] xc_do = (8'd48 + x_ones);

wire [7:0] yc_dh = (8'd48 + y_hund);
wire [7:0] yc_dt = (8'd48 + y_tens);
wire [7:0] yc_do = (8'd48 + y_ones);

wire [7:0] t0 = "T"; wire [7:0] t1 = "r"; wire [7:0] t2 = "i"; wire [7:0] t3 = "g"; wire [7:0] t4 = ":";
wire [7:0] O  = "O"; wire [7:0] N  = "N"; wire [7:0] F  = "F";

wire [7:0] tb0 = "T"; wire [7:0] tb1 = "B"; wire [7:0] tb2 = ":";

wire [7:0] tb_dh = (8'd48 + tb_hund);
wire [7:0] tb_dt = (8'd48 + tb_tens);
wire [7:0] tb_do = (8'd48 + tb_ones);

// -------------------- 字符像素测试函数（xrel,yrel 扩展，计算 char_x 用移位+加） --------------------
function char6_pixel_on;
    input [10:0] px; input [10:0] py;
    input [10:0] text_x; input [10:0] text_y;
    input [7:0] ch;
    input integer char_index;
    reg [10:0] xrel;    // expanded to avoid truncation bug
    reg [10:0] yrel;
    reg [47:0] glyph;
    integer bitindex;
    reg [10:0] char_x;
    begin
        // char_x = text_x + char_index * CHAR_STEP
        // CHAR_STEP = 9  => char_index*9 = (char_index<<3) + char_index
        char_x = text_x + ((char_index << 3) + char_index);
        if (px < char_x) begin
            char6_pixel_on = 1'b0;
        end else begin
            xrel = px - char_x;
            if (xrel >= FONT6_W) begin
                char6_pixel_on = 1'b0;
            end else begin
                if (py < text_y) begin
                    char6_pixel_on = 1'b0;
                end else begin
                    yrel = py - text_y;
                    if (yrel >= FONT6_H) begin
                        char6_pixel_on = 1'b0;
                    end else begin
                        glyph = glyph6_for_char(ch);
                        bitindex = ((yrel << 2) + (yrel << 1)) + xrel; // yrel*6 + xrel
                        char6_pixel_on = ( glyph >> (47 - bitindex) ) & 1'b1;
                    end
                end
            end
        end
    end
endfunction

// -------------------- 主绘制逻辑 --------------------
always @(posedge pixel_clk or negedge sys_rst_n) begin
    if (!sys_rst_n) begin
        vga_rgb888 <= 24'd0;
    end else begin
        // 背景 / 面板
        if (!in_wave_area) begin
            if (column > WAVE_RIGHT)
                vga_rgb888 <= COLOR_PANEL;
            else
                vga_rgb888 <= COLOR_BG;
        end
        else begin
            // FFT瀑布图、波形、测量线、轴线、网格
            if(in_fs_area && fftspring_on)      vga_rgb888 <= FS_rgb;
            else if((~ch1_overflow[0]) && (~ch1_overflow[1]) && (row >= ch1_y_low_clipped) && (row <= ch1_y_high_clipped)) vga_rgb888 <= COLOR_CH1;
            else if((~ch1_overflow[0]) && (ch1_overflow[1]) && (row >= ch1_y_low_clipped)) vga_rgb888 <= COLOR_CH1;//通道一
            else if((ch1_overflow[0]) && (~ch1_overflow[1]) && (row <= ch1_y_high_clipped)) vga_rgb888 <= COLOR_CH1;

            else if((~ch2_overflow[0]) && (~ch2_overflow[1]) && (row >= ch2_y_low_clipped) && (row <= ch2_y_high_clipped)) vga_rgb888 <= COLOR_CH2;
            else if((~ch2_overflow[0]) && (ch2_overflow[1]) && (row >= ch2_y_low_clipped)) vga_rgb888 <= COLOR_CH2;//通道二
            else if((ch2_overflow[0]) && (~ch2_overflow[1]) && (row <= ch2_y_high_clipped)) vga_rgb888 <= COLOR_CH2;

            else if (meas_vline || meas_hline) vga_rgb888 <= COLOR_MEAS_LINE;
            else if (vcenter || hcenter) vga_rgb888 <= COLOR_GRID_AXIS;
            else if (vgrid_major || hgrid_major) vga_rgb888 <= COLOR_GRID;
            else if (vgrid_minor || hgrid_minor) vga_rgb888 <= COLOR_GRID_MINOR;
            else vga_rgb888 <= COLOR_BG;
        end

        // LOGO图片
        if(in_logo_area) begin
            vga_rgb888 <= COLOR_LOGO;
        end
        else if(in_colormap_area && fftspring_on) begin
            vga_rgb888 <= colormap_pic_data;
        end    

        // CUR box 背景与 2px 边框
        if ((column >= BOX_LEFT) && (column <= CUR_RIGHT) && (row >= CUR_TOP) && (row <= CUR_BOTTOM)) begin
            if ((column <= BOX_LEFT + 1) || (column >= CUR_RIGHT - 1) || (row <= CUR_TOP + 1) || (row >= CUR_BOTTOM - 1))
                vga_rgb888 <= COLOR_BOX_BORDER;
            else
                vga_rgb888 <= COLOR_BOX_BG;
        end

        // CUR 第一行 "Xcursor:dddd" (12 slots -> width = (12<<3)+12)
        if ((column >= CUR_TEXT_X) && (column < (CUR_TEXT_X + ((12 << 3) + 12))) && (row >= CUR_TEXT_Y) && (row < (CUR_TEXT_Y + FONT6_H))) begin
            if (char6_pixel_on(column, row, CUR_TEXT_X, CUR_TEXT_Y, xc0, 0)) vga_rgb888 <= COLOR_TEXT;
            else if (char6_pixel_on(column, row, CUR_TEXT_X, CUR_TEXT_Y, xc1, 1)) vga_rgb888 <= COLOR_TEXT;
            else if (char6_pixel_on(column, row, CUR_TEXT_X, CUR_TEXT_Y, xc2, 2)) vga_rgb888 <= COLOR_TEXT;
            else if (char6_pixel_on(column, row, CUR_TEXT_X, CUR_TEXT_Y, xc3, 3)) vga_rgb888 <= COLOR_TEXT;
            else if (char6_pixel_on(column, row, CUR_TEXT_X, CUR_TEXT_Y, xc4, 4)) vga_rgb888 <= COLOR_TEXT;
            else if (char6_pixel_on(column, row, CUR_TEXT_X, CUR_TEXT_Y, xc5, 5)) vga_rgb888 <= COLOR_TEXT;
            else if (char6_pixel_on(column, row, CUR_TEXT_X, CUR_TEXT_Y, xc6, 6)) vga_rgb888 <= COLOR_TEXT;
            else if (char6_pixel_on(column, row, CUR_TEXT_X, CUR_TEXT_Y, xc7, 7)) vga_rgb888 <= COLOR_TEXT;
            // digits: thousand, hund, ten, one
            else if (char6_pixel_on(column, row, CUR_TEXT_X, CUR_TEXT_Y, xc_th, 8)) vga_rgb888 <= COLOR_TEXT;
            else if (char6_pixel_on(column, row, CUR_TEXT_X, CUR_TEXT_Y, xc_dh, 9)) vga_rgb888 <= COLOR_TEXT;
            else if (char6_pixel_on(column, row, CUR_TEXT_X, CUR_TEXT_Y, xc_dt, 10)) vga_rgb888 <= COLOR_TEXT;
            else if (char6_pixel_on(column, row, CUR_TEXT_X, CUR_TEXT_Y, xc_do, 11)) vga_rgb888 <= COLOR_TEXT;
        end

        // CUR 第二行 "Ycursor:ddd" (显示相对像素坐标 0..WAVE_HEIGHT-1)
        if ((column >= CUR_TEXT_X) && (column < (CUR_TEXT_X + ((11 << 3) + 11))) && (row >= (CUR_TEXT_Y + 16)) && (row < (CUR_TEXT_Y + 16 + FONT6_H))) begin
            if (char6_pixel_on(column, row, CUR_TEXT_X, CUR_TEXT_Y + 16, yc0, 0)) vga_rgb888 <= COLOR_TEXT;
            else if (char6_pixel_on(column, row, CUR_TEXT_X, CUR_TEXT_Y + 16, yc1, 1)) vga_rgb888 <= COLOR_TEXT;
            else if (char6_pixel_on(column, row, CUR_TEXT_X, CUR_TEXT_Y + 16, yc2, 2)) vga_rgb888 <= COLOR_TEXT;
            else if (char6_pixel_on(column, row, CUR_TEXT_X, CUR_TEXT_Y + 16, yc3, 3)) vga_rgb888 <= COLOR_TEXT;
            else if (char6_pixel_on(column, row, CUR_TEXT_X, CUR_TEXT_Y + 16, yc4, 4)) vga_rgb888 <= COLOR_TEXT;
            else if (char6_pixel_on(column, row, CUR_TEXT_X, CUR_TEXT_Y + 16, yc5, 5)) vga_rgb888 <= COLOR_TEXT;
            else if (char6_pixel_on(column, row, CUR_TEXT_X, CUR_TEXT_Y + 16, yc6, 6)) vga_rgb888 <= COLOR_TEXT;
            else if (char6_pixel_on(column, row, CUR_TEXT_X, CUR_TEXT_Y + 16, yc7, 7)) vga_rgb888 <= COLOR_TEXT;
            else if (char6_pixel_on(column, row, CUR_TEXT_X, CUR_TEXT_Y + 16, yc_dh, 8)) vga_rgb888 <= COLOR_TEXT;
            else if (char6_pixel_on(column, row, CUR_TEXT_X, CUR_TEXT_Y + 16, yc_dt, 9)) vga_rgb888 <= COLOR_TEXT;
            else if (char6_pixel_on(column, row, CUR_TEXT_X, CUR_TEXT_Y + 16, yc_do, 10)) vga_rgb888 <= COLOR_TEXT;
        end

        // TRG box
        if ((column >= TRG_LEFT) && (column <= TRG_RIGHT) && (row >= TRG_TOP) && (row <= TRG_BOTTOM)) begin
            if ((column <= TRG_LEFT + 1) || (column >= TRG_RIGHT - 1) || (row <= TRG_TOP + 1) || (row >= TRG_BOTTOM - 1))
                vga_rgb888 <= COLOR_BOX_BORDER;
            else
                vga_rgb888 <= COLOR_BOX_BG;
        end

        // TRG text "Trig:ON"/"Trig:OFF"
        if ((column >= TRG_TEXT_X) && (column < (TRG_TEXT_X + ((8 << 3) + 8))) && (row >= TRG_TEXT_Y) && (row < (TRG_TEXT_Y + FONT6_H))) begin
            if (char6_pixel_on(column, row, TRG_TEXT_X, TRG_TEXT_Y, t0, 0)) vga_rgb888 <= COLOR_TEXT;
            else if (char6_pixel_on(column, row, TRG_TEXT_X, TRG_TEXT_Y, t1, 1)) vga_rgb888 <= COLOR_TEXT;
            else if (char6_pixel_on(column, row, TRG_TEXT_X, TRG_TEXT_Y, t2, 2)) vga_rgb888 <= COLOR_TEXT;
            else if (char6_pixel_on(column, row, TRG_TEXT_X, TRG_TEXT_Y, t3, 3)) vga_rgb888 <= COLOR_TEXT;
            else if (char6_pixel_on(column, row, TRG_TEXT_X, TRG_TEXT_Y, t4, 4)) vga_rgb888 <= COLOR_TEXT;
            else begin
                if (~trigger_on) begin
                    if (char6_pixel_on(column, row, TRG_TEXT_X, TRG_TEXT_Y, O, 5)) vga_rgb888 <= COLOR_TEXT;
                    else if (char6_pixel_on(column, row, TRG_TEXT_X, TRG_TEXT_Y, N, 6)) vga_rgb888 <= COLOR_TEXT;
                end else begin
                    if (char6_pixel_on(column, row, TRG_TEXT_X, TRG_TEXT_Y, O, 5)) vga_rgb888 <= COLOR_TEXT;
                    else if (char6_pixel_on(column, row, TRG_TEXT_X, TRG_TEXT_Y, F, 6)) vga_rgb888 <= COLOR_TEXT;
                    else if (char6_pixel_on(column, row, TRG_TEXT_X, TRG_TEXT_Y, F, 7)) vga_rgb888 <= COLOR_TEXT;
                end
            end
        end

        // TB box
        if ((column >= TB_LEFT) && (column <= TB_RIGHT) && (row >= TB_TOP) && (row <= TB_BOTTOM)) begin
            if ((column <= TB_LEFT + 1) || (column >= TB_RIGHT - 1) || (row <= TB_TOP + 1) || (row >= TB_BOTTOM - 1))
                vga_rgb888 <= COLOR_BOX_BORDER;
            else
                vga_rgb888 <= COLOR_BOX_BG;
        end

        // TB text "TB:ddd"
        if ((column >= TB_TEXT_X) && (column < (TB_TEXT_X + ((6 << 3) + 6))) && (row >= TB_TEXT_Y) && (row < (TB_TEXT_Y + FONT6_H))) begin
            if (char6_pixel_on(column, row, TB_TEXT_X, TB_TEXT_Y, tb0, 0)) vga_rgb888 <= COLOR_TEXT;
            else if (char6_pixel_on(column, row, TB_TEXT_X, TB_TEXT_Y, tb1, 1)) vga_rgb888 <= COLOR_TEXT;
            else if (char6_pixel_on(column, row, TB_TEXT_X, TB_TEXT_Y, tb2, 2)) vga_rgb888 <= COLOR_TEXT;
            else if (char6_pixel_on(column, row, TB_TEXT_X, TB_TEXT_Y, tb_dh, 3)) vga_rgb888 <= COLOR_TEXT;
            else if (char6_pixel_on(column, row, TB_TEXT_X, TB_TEXT_Y, tb_dt, 4)) vga_rgb888 <= COLOR_TEXT;
            else if (char6_pixel_on(column, row, TB_TEXT_X, TB_TEXT_Y, tb_do, 5)) vga_rgb888 <= COLOR_TEXT;
        end

    end
end

// -------------------- 取LOGO图片 --------------------
localparam integer LOGO_W  = 116; // 12 slots 文本（含边距）
localparam integer LOGO_H  = 70;
localparam integer LOGO_LEFT  = BOX_LEFT;
localparam integer LOGO_RIGHT = BOX_LEFT + LOGO_W - 1;
localparam integer LOGO_TOP = CUR_TOP-LOGO_H;//40
localparam integer LOGO_BOTTOM = CUR_TOP - 1;

wire in_logo_area = (column >= LOGO_LEFT) && (column <= LOGO_RIGHT) && (row >= LOGO_TOP) && (row <= LOGO_BOTTOM);
reg [12:0] logo_addr;
always @(posedge pixel_clk or negedge sys_rst_n) begin
    if (!sys_rst_n) begin
        logo_addr <= 13'd0;
    end else if(column==LOGO_RIGHT && row==LOGO_BOTTOM) begin
        logo_addr <= 13'd0;
    end else if(in_logo_area) begin
        logo_addr <= logo_addr + 1'b1;
    end else
        logo_addr <= logo_addr;
end

wire [23:0] COLOR_LOGO;       
LOGO_ROM LOGO_ROM_M0 (
  .addr(logo_addr),          // input [12:0]
  .clk(pixel_clk),            // input
  .rd_data(COLOR_LOGO)     // output [23:0]
);

// -------------------- 取色表图片 --------------------
localparam integer COLORMAP_W  = 256; // 12 slots 文本（含边距）
localparam integer COLORMAP_H  = 30;
localparam integer COLORMAP_LEFT  = WAVE_LINE_MIDDLE+128;
localparam integer COLORMAP_RIGHT = COLORMAP_LEFT + COLORMAP_W - 1;
localparam integer COLORMAP_TOP = WAVE_BOTTOM+14;//40
localparam integer COLORMAP_BOTTOM = COLORMAP_TOP + COLORMAP_H - 1;

wire in_colormap_area = (column >= COLORMAP_LEFT) && (column <= COLORMAP_RIGHT) && (row >= COLORMAP_TOP) && (row <= COLORMAP_BOTTOM);
reg [12:0] colormap_addr;
always @(posedge pixel_clk or negedge sys_rst_n) begin
    if (!sys_rst_n) begin
        colormap_addr <= 13'd0;
    end else if(column==COLORMAP_RIGHT && row==COLORMAP_BOTTOM) begin
        colormap_addr <= 13'd0;
    end else if(in_colormap_area) begin
        colormap_addr <= colormap_addr + 1'b1;
    end else
        colormap_addr <= colormap_addr;
end

wire [23:0] colormap_pic_data;
COLORMAP_PIC_ROM COLORMAP_PIC_ROM_M0 (
  .addr(colormap_addr),          // input [12:0]
  .clk(pixel_clk),            // input
  .rd_data(colormap_pic_data)     // output [23:0]
);

//取FFT瀑布图
localparam integer FS_W  = 512; // 12 slots 文本（含边距）
localparam integer FS_H  = 64;
localparam integer FS_LEFT  = WAVE_LINE_MIDDLE;
localparam integer FS_RIGHT = FS_LEFT + FS_W - 1;
localparam integer FS_TOP = WAVE_ROW_MIDDLE;//40
localparam integer FS_BOTTOM = FS_TOP + FS_H - 1;
wire in_fs_area = (column >= FS_LEFT) && (column <= FS_RIGHT) && (row >= FS_TOP) && (row <= FS_BOTTOM);
always @(posedge pixel_clk or negedge sys_rst_n) begin
    if (!sys_rst_n) begin
        FS_rdaddr_in <= 15'd0;
    end else if(column==FS_RIGHT && row==FS_BOTTOM) begin
        FS_rdaddr_in <= 15'd0;
    end else if(in_fs_area) begin
        FS_rdaddr_in <= FS_rdaddr_in + 1'b1;
    end else
        FS_rdaddr_in <= FS_rdaddr_in;
end

endmodule
