`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: Myminieye (modified)
// Engineer: Nill
// Create Date: 2019-09-16 19:46 (modified)
// Module Name: ms72xx_ctl (only ms7210 initialization)
// Description: 精简为只初始化 ms7210，移除了 ms7200 实例与多路复用逻辑
//////////////////////////////////////////////////////////////////////////////////

`define UD #1
module ms72xx_ctl(
    input       clk,
    input       rst_n,
    
    output      init_over,   // ms7210 的初始化完成信号
    output      iic_scl,
    inout       iic_sda
);
    // 同步复位（保留原实现）
    reg rstn_temp1, rstn_temp2;
    reg rstn;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            rstn_temp1 <= 1'b0;
        else
            rstn_temp1 <= rst_n;
    end

    always @(posedge clk) begin
        rstn_temp2 <= rstn_temp1;
        rstn <= rstn_temp2;
    end

    // -------------------------
    // ms7210 控制器相关信号
    // -------------------------
    wire   [7:0] device_id;
    wire         iic_trig;
    wire         w_r;
    wire  [15:0] addr;
    wire  [ 7:0] data_in;
    wire         busy;
    wire  [ 7:0] data_out;
    wire         byte_over;

    // 实例化 ms7210_ctl（你提供的模块）
    ms7210_ctl U_ms7210_ctl (
        .clk        ( clk       ), // input
        .rstn       ( rstn      ), // input
        .init_over  ( init_over ), // output reg -> 顶层输出
        .device_id  ( device_id ), // output [7:0] -> 连接到 iic_dri
        .iic_trig   ( iic_trig  ), // output reg -> iic_dri.pluse
        .w_r        ( w_r       ), // output reg -> iic_dri.w_r
        .addr       ( addr      ), // output reg [15:0] -> iic_dri.addr
        .data_in    ( data_in   ), // output reg [7:0]  -> iic_dri.data_in
        .busy       ( busy      ), // input  <- iic_dri.busy
        .data_out   ( data_out  ), // input [7:0] <- iic_dri.data_out
        .byte_over  ( byte_over )  // input  <- iic_dri.byte_over
    );

    // -------------------------
    // I2C 驱动 iic_dri
    // -------------------------
    wire sda_in;
    wire sda_out;
    wire sda_out_en;

    iic_dri #(
        .CLK_FRE    ( 27'd10_000_000 ), // system clock frequency
        .IIC_FREQ   ( 20'd400_000    ), // I2c clock frequency
        .T_WR       ( 10'd1          ),
        .ADDR_BYTE  ( 2'd2           ), // 16-bit addr
        .LEN_WIDTH  ( 8'd3           ),
        .DATA_BYTE  ( 2'd1           )
    ) iic_dri_inst (
        .clk        ( clk       ), // input
        .rstn       ( rstn      ), // input
        .device_id  ( device_id ), // input  <- from ms7210_ctl
        .pluse      ( iic_trig  ), // input  trigger
        .w_r        ( w_r       ), // input
        .byte_len   ( 4'd1      ), // input (可按需改变)
        .addr       ( addr      ), // input [15:0]
        .data_in    ( data_in   ), // input [7:0]
        .busy       ( busy      ), // output
        .byte_over  ( byte_over ), // output
        .data_out   ( data_out  ), // output [7:0]
        .scl        ( iic_scl   ), // output
        .sda_in     ( sda_in    ), // input
        .sda_out    ( sda_out   ), // output
        .sda_out_en ( sda_out_en)  // output
    );

    // tri-state SDA
    assign iic_sda = sda_out_en ? sda_out : 1'bz;
    assign sda_in  = iic_sda;

endmodule
