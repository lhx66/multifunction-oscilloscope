// nco_cordic.v
`timescale 1ns/1ps

module nco_cordic #(
    parameter integer CLK_FREQ = 50_000_000  // system clock frequency in Hz
)(
    input  wire         clk,
    input  wire         rst_n,
    input  wire [31:0]  freq_hz,      // desired frequency in Hz (integer)
    input  wire         enable,       // when 0 outputs stop updating (pre_vaild=0)
    output wire signed [31:0] sin,    // Q16
    output wire signed [31:0] cos,    // Q16
    output wire        post_vaild
);

    // constants (degree * 2^16)
    localparam integer FULL = 32'd23592960;  // 360 * 65536
    localparam integer HALF = 32'd11796480;  // 180 * 65536

    // compute phase increment: phase_inc = freq_hz * FULL / CLK_FREQ
    // use 64-bit intermediate
    wire [31:0] phase_inc;
    wire [63:0] mul_tmp = (64'd0 + freq_hz) * (64'd0 + FULL);
    assign phase_inc = (CLK_FREQ == 0) ? 32'd0 : (mul_tmp / (CLK_FREQ/2));

    reg [31:0] phase_acc; // keep modulo FULL

    // temp accumulator sum declared at module level (avoid declaring reg inside always)
    reg [63:0] sum_tmp;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            phase_acc <= 32'd0;
            sum_tmp  <= 64'd0;
        end else if (!enable) begin
            phase_acc <= phase_acc; // hold
        end else begin
            sum_tmp <= {32'd0, phase_acc} + {32'd0, phase_inc};
            if (sum_tmp >= FULL)
                phase_acc <= sum_tmp - FULL;
            else
                phase_acc <= sum_tmp[31:0];
        end
    end

    // convert phase_acc (0..FULL-1) to signed angle in [-HALF, +HALF)
    reg signed [31:0] angle_q16;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            angle_q16 <= 32'sd0;
        end else begin
            if (phase_acc >= HALF)
                angle_q16 <= $signed({1'b0, phase_acc}) - $signed(FULL);
            else
                angle_q16 <= $signed({1'b0, phase_acc});
        end
    end

    // instantiate cordic
    wire signed [31:0] cordic_sin;
    wire signed [31:0] cordic_cos;
    wire               cordic_vout;

    // pre_vaild: when enabled always 1 (continuous), otherwise 0
    wire pre_vaild = enable;

    cordic_sin_cos #(
        .PIPELINE(16)
    ) u_cordic_sin_cos (
        .clk       (clk),
        .rst_n     (rst_n),
        .angle     (angle_q16),
        .pre_vaild (pre_vaild),
        .sin       (cordic_sin),
        .cos       (cordic_cos),
        .post_vaild(cordic_vout)
    );

    assign sin = cordic_sin;
    assign cos = cordic_cos;
    assign post_vaild = cordic_vout;

endmodule
