// real_to_complex_mixer_param_outw.v
// Verilog-2001 compliant
`timescale 1ns/1ps
module real_to_complex_mixer #(
    parameter integer P_W = 44,            // product width (12 + 32)
    parameter integer OUT_W = 28,          // output width, can be up to P_W (44)
    parameter integer MULT_LATENCY = 3,    // multiplier latency (cycles)
    parameter integer TRUNC_MODE = 0       // 0 = LOW_WITH_SAT, 1 = HIGH_NO_SAT
)(
    input  wire                 clk,
    input  wire                 rst,       // active-high reset
    input  wire                 ce,
    input  wire                 in_valid,
    input  wire [11:0]          sample,    // ADC sample (signed)
    input  wire [31:0]          cos_q16,   // NCO cos (Q16)
    input  wire [31:0]          sin_q16,   // NCO sin (Q16)
    output reg  [OUT_W-1:0]     I_q16,     // signed outputs (treat as signed with $signed)
    output reg  [OUT_W-1:0]     Q_q16,
    output reg                  out_valid
);

    // --------------------------
    // multiplier IPs (assumed interface)
    // --------------------------
    wire [P_W-1:0] p_i; // sample * cos
    wire [P_W-1:0] p_q; // sample * sin

    complex_multiply mul_i (
        .a(sample),
        .b(cos_q16),
        .clk(clk),
        .rst(rst),
        .ce(ce),
        .p(p_i)
    );

    complex_multiply mul_q (
        .a(sample),
        .b(sin_q16),
        .clk(clk),
        .rst(rst),
        .ce(ce),
        .p(p_q)
    );

    // --------------------------
    // valid shift register to align input valid with p_i/p_q outputs
    // valid_shift[0] = oldest, valid_shift[VSZ-1] = most delayed
    // VSZ = MULT_LATENCY + 1 so that valid_shift[VSZ-1] aligns with multiplier outputs
    // --------------------------
    localparam integer VSZ = MULT_LATENCY + 1;
    reg [VSZ-1:0] valid_shift;
    integer vi;
    always @(posedge clk) begin
        if (rst) begin
            valid_shift <= {VSZ{1'b0}};
        end else begin
            if (ce) valid_shift <= {valid_shift[VSZ-2:0], in_valid};
        end
    end

    // --------------------------
    // sample multiplier outputs (when they become valid) and the aligned valid flag
    // --------------------------
    reg [P_W-1:0] p_i_sample;
    reg [P_W-1:0] p_q_sample;
    reg           sampled_valid;

    always @(posedge clk) begin
        if (rst) begin
            p_i_sample <= {P_W{1'b0}};
            p_q_sample <= {P_W{1'b0}};
            sampled_valid <= 1'b0;
        end else begin
            if (ce) begin
                p_i_sample <= p_i;
                p_q_sample <= p_q;
                sampled_valid <= valid_shift[VSZ-1];
            end
        end
    end

    // --------------------------
    // truncation / saturation helpers (handle OUT_W <= P_W, OUT_W == P_W, OUT_W > P_W)
    // Mode 0 (LOW_WITH_SAT): keep low OUT_W bits but check upper bits for sign-extension; if mismatch -> saturate
    // Mode 1 (HIGH_NO_SAT): take high OUT_W bits (essentially right-shift by P_W-OUT_W), no extra saturation
    // --------------------------
    function [OUT_W-1:0] sat_low;
        input [P_W-1:0] val;
        integer k;
        reg sign;
        reg ok;
        reg [OUT_W-1:0] tmp_ext;
        begin
            // if OUT_W >= P_W: sign-extend val to OUT_W and return
            if (OUT_W >= P_W) begin
                // sign-extend
                tmp_ext = {{(OUT_W-P_W){val[P_W-1]}}, val};
                sat_low = tmp_ext;
            end else begin
                sign = val[OUT_W-1];
                ok = 1'b1;
                for (k = OUT_W; k <= P_W-1; k = k + 1) begin
                    if (val[k] !== sign) ok = 1'b0;
                end
                if (ok) sat_low = val[OUT_W-1:0];
                else begin
                    if (sign == 1'b0) sat_low = {1'b0, {(OUT_W-1){1'b1}}}; // +max
                    else sat_low = {1'b1, {(OUT_W-1){1'b0}}};               // -min (two's)
                end
            end
        end
    endfunction

        function [OUT_W-1:0] take_high;
        input [P_W-1:0] val;
        reg [OUT_W-1:0] tmp_ext;
        begin
            if (OUT_W >= P_W) begin
                // sign-extend val up to OUT_W
                tmp_ext = {{(OUT_W-P_W){val[P_W-1]}}, val};
                take_high = tmp_ext;
            end else begin
                // use constant part-select (both P_W and OUT_W are parameters)
                take_high = val[P_W-1 : P_W-OUT_W];
            end
        end
    endfunction


    // --------------------------
    // final pipeline stage: apply truncation/saturation and register outputs
    // --------------------------
    reg [OUT_W-1:0] next_I;
    reg [OUT_W-1:0] next_Q;
    reg             next_valid;

    always @(posedge clk) begin
        if (rst) begin
            next_I <= {OUT_W{1'b0}};
            next_Q <= {OUT_W{1'b0}};
            next_valid <= 1'b0;
            I_q16 <= {OUT_W{1'b0}};
            Q_q16 <= {OUT_W{1'b0}};
            out_valid <= 1'b0;
        end else begin
            if (ce) begin
                if (TRUNC_MODE == 0) begin
                    next_I <= sat_low(p_i_sample);
                    next_Q <= sat_low(p_q_sample);
                end else begin
                    next_I <= take_high(p_i_sample);
                    next_Q <= take_high(p_q_sample);
                end
                next_valid <= sampled_valid;

                // register outputs (one extra cycle register)
                I_q16 <= next_I;
                Q_q16 <= next_Q;
                out_valid <= next_valid;
            end
        end
    end

endmodule
