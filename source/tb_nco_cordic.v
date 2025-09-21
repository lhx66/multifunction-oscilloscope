// tb_nco_cordic.v  -- Verilog-2001 ºÊ»›∞Ê
`timescale 1ns/1ps
module tb_nco_cordic;

    reg clk;
    reg rst_n;
    reg [31:0] freq_hz;
    reg enable;

    wire signed [31:0] sin_q16;
    wire signed [31:0] cos_q16;
    wire post_vaild;

    // instantiate NCO (CLK_FREQ = 100 MHz)
    parameter integer TB_CLK = 100_000_000;
    nco_cordic #(.CLK_FREQ(TB_CLK)) dut (
        .clk(clk),
        .rst_n(rst_n),
        .freq_hz(freq_hz),
        .enable(enable),
        .sin(sin_q16),
        .cos(cos_q16),
        .post_vaild(post_vaild)
    );

    // clock 100 MHz
    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    real sin_real, cos_real;

    initial begin
        $dumpfile("tb_nco_cordic.vcd");
        $dumpvars(0, tb_nco_cordic);

        // reset
        rst_n = 0;
        enable = 0;
        freq_hz = 0;
        #100;
        rst_n = 1;
        #100;

        // test frequencies (add or change as you like)
        run_test(32'd1000);    // 1 kHz
        run_test(32'd10000);   // 10 kHz
        run_test(32'd50000);   // 50 kHz
        run_test(32'd1);       // 1 Hz (demonstrate phase_inc==0 possibility)

        // finish
        $display("All tests done.");
        #200;
        $finish;
    end

    // task to run a single frequency test
    task run_test;
        input [31:0] f;
        integer cycles_per_period;
        integer run_cycles;
        integer N_periods;
        integer max_cycles;
        reg [63:0] expected_inc;
        begin
            freq_hz = f;
            enable = 1;
            #20; // let combinational settle

            if (f == 0) begin
                $display("WARN: freq = 0 Hz, skipping.");
                run_cycles = 1000;
            end else begin
                // compute cycles per period = ceil(CLK_FREQ / f)
                cycles_per_period = (TB_CLK + f - 1) / f;
                N_periods = 6; // show 6 periods
                run_cycles = cycles_per_period * N_periods;

                // bounds to avoid too-short or too-long simulation
                if (run_cycles < 2000) run_cycles = 2000;
                max_cycles = 200000;
                if (run_cycles > max_cycles) run_cycles = max_cycles;

                $display("\n=== Test freq = %0d Hz : cycles_per_period=%0d ; running %0d cycles ===",
                         f, cycles_per_period, run_cycles);
            end

            // compute expected integer phase_inc = f * FULL / CLK_FREQ
            // use 64-bit reg to avoid overflow
            if (f != 0) begin
                expected_inc = ( f * 64'd23592960 ) / TB_CLK;
                if (expected_inc == 0) begin
                    $display("WARNING: expected integer phase_inc == 0 for freq=%0d Hz. The NCO will not advance phase with integer-only freq. Use fractional freq (Q format) or wider accumulator.", f);
                end else begin
                    $display(" expected integer phase_inc °÷ %0d (non-zero => phase will advance).", expected_inc);
                end
            end

            // run and print when post_vaild asserted
            run_for_cycles(run_cycles);
            // small idle between tests
            enable = 0;
            #100;
        end
    endtask

    // task to run for N cycles and print on each post_vaild
    task run_for_cycles;
        input integer num_cycles;
        integer i;
        integer print_limit;
        integer printed;
        begin
            printed = 0;
            print_limit = 5000; // safety: don't print more than this lines
            for (i = 0; i < num_cycles; i = i + 1) begin
                @(posedge clk);
                if (post_vaild) begin
                    sin_real = $itor(sin_q16) / 65536.0;
                    cos_real = $itor(cos_q16) / 65536.0;
                    if (printed < print_limit) begin
                        $display("t=%0t : sin=%f cos=%f (q16: %0d %0d)", $time, sin_real, cos_real, sin_q16, cos_q16);
                        printed = printed + 1;
                    end
                end
            end
            $display("--- ran %0d cycles ---", num_cycles);
        end
    endtask

endmodule
