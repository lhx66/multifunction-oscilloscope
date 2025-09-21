// tb_phase_diff.v
`timescale 1ps/1ps
module tb_phase_diff;

    // DUT interface signals
    reg            rst_n;
    reg            data_clk;
    reg signed [11:0] data1;
    reg signed [11:0] data2;
    reg  [31:0]    freq_hz;

    wire signed [31:0] phasediff;
    wire               phasediff_valid_o;

    // Instantiate DUT (assumes module name is phase_diff and ports as below)
    phase_diff dut (
        .rst_n(rst_n),
        .data_clk(data_clk),
        .data1(data1),
        .data2(data2),
        .freq_hz(freq_hz),
        .phasediff(phasediff),
        .phasediff_valid_o(phasediff_valid_o)
    );

    // File I/O variables
    integer fid1, fid2;
    integer ret1, ret2;
    integer tmp1, tmp2;

    // Clock generation parameters (65 MHz)
    real half_period_ps;
    initial begin
        // 1 second = 1e12 ps, period_ps = 1e12 / 65e6
        half_period_ps = (1e12 / 65000000.0) / 2.0;
    end

    // Generate clock using real delay. Most simulators accept real delays in testbench.
    initial begin
        data_clk = 0;
        forever begin
            #half_period_ps data_clk = ~data_clk;
        end
    end

    // Test procedure
    initial begin
        // Open files (must be in sim working directory)
        fid1 = $fopen("data1.txt", "r");
        fid2 = $fopen("data2.txt", "r");
        if (fid1 == 0) begin
            $display("ERROR: cannot open data1.txt");
            $finish;
        end
        if (fid2 == 0) begin
            $display("ERROR: cannot open data2.txt");
            $finish;
        end

        // Dump waves for GTKWave / ModelSim
        `ifdef VCD
            $dumpfile("tb_phase_diff.vcd");
            $dumpvars(0, tb_phase_diff);
        `endif

        // init signals
        rst_n = 0;
        data1 = 0;
        data2 = 0;
        freq_hz = 32'd5000000; // 5 MHz

        // hold reset for a few clocks
        repeat (20) @(posedge data_clk);
        rst_n = 1; // release reset

        // Read and feed samples on each posedge
        while (1) begin
            @(posedge data_clk);
            // try to read one line from each file (signed decimal)
            ret1 = $fscanf(fid1, "%d\n", tmp1);
            ret2 = $fscanf(fid2, "%d\n", tmp2);
            if (ret1 != 1 || ret2 != 1) begin
                $display("Reached EOF or read error (ret1=%0d ret2=%0d) at time %0t", ret1, ret2, $time);
                $fclose(fid1);
                $fclose(fid2);
                #1000;
                $finish;
            end
            // assign to DUT inputs (truncate to 12 bits if file contained larger)
            data1 = $signed(tmp1);
            data2 = $signed(tmp2);

            // optional: monitor outputs
            if (phasediff_valid_o) begin
                $display("time=%0t phasediff=%0d", $time, phasediff);
            end
        end
    end

endmodule
