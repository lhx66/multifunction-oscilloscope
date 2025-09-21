// tb_real_to_complex_mixer_out44.v
`timescale 1ns/1ps

// ------------------------------------------------------------------
// Mock multiplier IP (3-stage pipeline) - top-level module
// ------------------------------------------------------------------
module complex_multiply (
    a, b, clk, rst, ce, p
);
    input  wire [11:0] a;
    input  wire [31:0] b;
    input  wire clk;
    input  wire rst; // active-high reset
    input  wire ce;
    output reg [43:0] p;

    reg [11:0] a_pipe0, a_pipe1, a_pipe2;
    reg [31:0] b_pipe0, b_pipe1, b_pipe2;

    always @(posedge clk) begin
        if (rst) begin
            a_pipe0 <= 12'd0; a_pipe1 <= 12'd0; a_pipe2 <= 12'd0;
            b_pipe0 <= 32'd0; b_pipe1 <= 32'd0; b_pipe2 <= 32'd0;
            p <= 44'd0;
        end else begin
            if (ce) begin
                a_pipe2 <= a_pipe1;
                a_pipe1 <= a_pipe0;
                a_pipe0 <= a;

                b_pipe2 <= b_pipe1;
                b_pipe1 <= b_pipe0;
                b_pipe0 <= b;

                // compute signed product from delayed stage -> output after 3 cycles
                p <= $signed(a_pipe2) * $signed(b_pipe2);
            end
        end
    end
endmodule


// ------------------------------------------------------------------
// Testbench for OUT_W = 44 (full-precision)
// ------------------------------------------------------------------
module tb_real_to_complex_mixer_out44;

    // clock / reset / control (module scope)
    reg clk;
    reg rst;   // active-high reset
    reg ce;
    reg in_valid;

    // DUT IO signals (OUT_W = 44)
    reg  [11:0] tb_sample;
    reg  [31:0] tb_cos_q16;
    reg  [31:0] tb_sin_q16;
    wire [43:0] dut_I_q44;
    wire [43:0] dut_Q_q44;
    wire        dut_out_valid;

    // instantiate DUT (make sure real_to_complex_mixer exists in project)
    real_to_complex_mixer #(
        .OUT_W(44),
        .MULT_LATENCY(3),
        .TRUNC_MODE(0)
    ) dut (
        .clk(clk),
        .rst(rst),
        .ce(ce),
        .in_valid(in_valid),
        .sample(tb_sample),
        .cos_q16(tb_cos_q16),
        .sin_q16(tb_sin_q16),
        .I_q16(dut_I_q44),
        .Q_q16(dut_Q_q44),
        .out_valid(dut_out_valid)
    );

    // FIFO to remember inputs for golden comparison (module scope)
    parameter FIFO_DEPTH = 4096;
    reg fifo_valid [0:FIFO_DEPTH-1];
    reg [11:0] fifo_sample [0:FIFO_DEPTH-1];
    reg [31:0] fifo_cos    [0:FIFO_DEPTH-1];
    reg [31:0] fifo_sin    [0:FIFO_DEPTH-1];
    integer write_ptr;
    integer read_ptr;
    integer fifo_count;

    // temporaries and indices (module-scope)
    integer i;
    integer idx;
    integer wait_cycles;
    integer b;
    integer n;

    // golden-compare variables (module scope)
    reg signed [63:0] gold_full;
    reg signed [43:0] gold44;
    reg [11:0] exp_s_var;
    reg [31:0] exp_c_var;
    reg [31:0] exp_sn_var;

    // clock generation
    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk; // 100 MHz
    end

    // initialize FIFO
    initial begin
        write_ptr = 0;
        read_ptr  = 0;
        fifo_count = 0;
        for (i = 0; i < FIFO_DEPTH; i = i + 1) begin
            fifo_valid[i] = 1'b0;
            fifo_sample[i] = 12'd0;
            fifo_cos[i] = 32'd0;
            fifo_sin[i] = 32'd0;
        end
    end

    // FIFO push (task with module-scope variables only)
    task fifo_push;
        input [11:0] s;
        input [31:0] c;
        input [31:0] sn;
        begin
            fifo_sample[write_ptr] = s;
            fifo_cos[write_ptr] = c;
            fifo_sin[write_ptr] = sn;
            fifo_valid[write_ptr] = 1'b1;
            write_ptr = (write_ptr + 1) % FIFO_DEPTH;
            fifo_count = fifo_count + 1;
        end
    endtask

    // FIFO pop (module-scope variables used for output)
    task fifo_pop;
        begin
            exp_s_var  = fifo_sample[read_ptr];
            exp_c_var  = fifo_cos[read_ptr];
            exp_sn_var = fifo_sin[read_ptr];
            fifo_valid[read_ptr] = 1'b0;
            read_ptr = (read_ptr + 1) % FIFO_DEPTH;
            fifo_count = fifo_count - 1;
        end
    endtask

    // main stimulus (all declarations are module-scope)
    initial begin
        $dumpfile("tb_real_to_complex_mixer_out44.vcd");
        $dumpvars(0, tb_real_to_complex_mixer_out44);

        // initialize control signals
        rst = 1'b1; ce = 1'b1; in_valid = 1'b0;
        tb_sample = 12'd0; tb_cos_q16 = 32'd0; tb_sin_q16 = 32'd0;
        #100;

        // RELEASE reset permanently (rst active-high)
        rst = 1'b0;
        #20;

        $display("=== OUT_W=44 Full-precision test start ===");

        // --- Test A: continuous stream (cos=1.0, sin=0) ---
        $display("Test A: continuous stream (100 samples), cos=1.0, sin=0");
        for (idx = 0; idx < 100; idx = idx + 1) begin
            tb_sample = ($random & 12'h7ff); // 0..2047
            if ($random & 1) tb_sample = -tb_sample;
            tb_cos_q16 = 32'sd65536; // 1.0 Q16
            tb_sin_q16 = 32'sd0;
            in_valid = 1'b1;
            @(posedge clk);
            fifo_push(tb_sample, tb_cos_q16, tb_sin_q16);
        end
        in_valid = 1'b0;

        // wait and compare outputs
        wait_cycles = 600;
        for (idx = 0; idx < wait_cycles; idx = idx + 1) begin
            @(posedge clk);
            if (dut_out_valid) begin
                fifo_pop();
                // compute golden full product (signed)
                gold_full = $signed(exp_s_var) * $signed(exp_c_var); // result fits 44-bit but use 64-bit tmp
                gold44 = gold_full[43:0]; // take full 44-bit two's complement representation
                $display("OUT @ t=%0t: dutI=%0d dutQ=%0d  goldI=%0d goldQ=%0d (fifo_count=%0d)",
                    $time, $signed(dut_I_q44), $signed(dut_Q_q44), $signed(gold44), $signed(gold44 /* Q is zero */), fifo_count);
                // Compare I (should match gold44)
                if (dut_I_q44 !== gold44) begin
                    $display("  MISMATCH I: dut=%0h gold=%0h (signed: dut=%0d gold=%0d)", dut_I_q44, gold44, $signed(dut_I_q44), $signed(gold44));
                end
                // Q channel expected zero for this test
                if (dut_Q_q44 !== 44'd0) begin
                    $display("  MISMATCH Q: expected 0, got %0h (%0d)", dut_Q_q44, $signed(dut_Q_q44));
                end
            end
        end

        // --- Test B: extreme values to exercise full dynamic range ---
        $display("Test B: extremes (max/min values) to exercise full precision");
        // push a few extreme vectors
        // max positive sample * max positive cos
        tb_sample = 12'sd2047; tb_cos_q16 = 32'sd2147483647; tb_sin_q16 = 32'sd0; in_valid = 1'b1; @(posedge clk); fifo_push(tb_sample, tb_cos_q16, tb_sin_q16);
        tb_sample = -12'sd2048; tb_cos_q16 = 32'sd2147483647; tb_sin_q16 = 32'sd0; in_valid = 1'b1; @(posedge clk); fifo_push(tb_sample, tb_cos_q16, tb_sin_q16);
        tb_sample = 12'sd2047; tb_cos_q16 = -32'sd2147483648; tb_sin_q16 = 32'sd0; in_valid = 1'b1; @(posedge clk); fifo_push(tb_sample, tb_cos_q16, tb_sin_q16);
        in_valid = 1'b0;

        // wait and compare outputs
        wait_cycles = 50;
        for (idx = 0; idx < wait_cycles; idx = idx + 1) begin
            @(posedge clk);
            if (dut_out_valid) begin
                fifo_pop();
                gold_full = $signed(exp_s_var) * $signed(exp_c_var);
                gold44 = gold_full[43:0];
                $display("EXT OUT: dutI=%0h goldI=%0h (signed %0d vs %0d)", dut_I_q44, gold44, $signed(dut_I_q44), $signed(gold44));
                if (dut_I_q44 !== gold44) $display("  EXT MISMATCH!");
            end
        end

        // --- Test C: bursty stream with random cos/sin ---
        $display("Test C: bursty stream (10 bursts x 10 samples)");
        for (b = 0; b < 10; b = b + 1) begin
            for (n = 0; n < 10; n = n + 1) begin
                tb_sample = ($random & 12'h7ff);
                if ($random & 1) tb_sample = -tb_sample;
                tb_cos_q16 = $random;
                tb_sin_q16 = $random;
                in_valid = 1'b1;
                @(posedge clk);
                fifo_push(tb_sample, tb_cos_q16, tb_sin_q16);
            end
            in_valid = 1'b0;
            // gap
            for (n = 0; n < 5; n = n + 1) @(posedge clk);
        end

        // flush and check
        wait_cycles = 1000;
        for (idx = 0; idx < wait_cycles; idx = idx + 1) begin
            @(posedge clk);
            if (dut_out_valid) begin
                fifo_pop();
                gold_full = $signed(exp_s_var) * $signed(exp_c_var);
                gold44 = gold_full[43:0];
                if (dut_I_q44 !== gold44) $display("BUST MISMATCH I: dut=%0h gold=%0h", dut_I_q44, gold44);
            end
        end

        $display("=== OUT_W=44 test complete ===");
        #200;
        $finish;
    end

endmodule
