// tb_phase_diff.v - 测试基于mean_calculator的相位差测量
`timescale 1ps/1ps
module tb_phase_diff;

    // 如果工程里需要 GTP_GRS，请保留；没有则可注释掉下一行
    GTP_GRS GRS_INST();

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
    integer cycle_count;
    reg [2:0] prev_state;  // Track previous state for change detection

    // Clock generation parameters (65 MHz)
    localparam real CLOCK_PERIOD_NS = 15.384615;  // 1/65MHz = 15.38ns
    localparam real HALF_PERIOD_NS = CLOCK_PERIOD_NS / 2.0;

    // Clock generation - optimized for simulation speed
    initial begin
        data_clk = 0;
        forever begin
            #10 data_clk = ~data_clk;  // 50MHz, 20ns周期 - 较慢但稳定
        end
    end

    // Test procedure
    initial begin
        // Open files (must be in sim working directory or provide full path)
        // Use your paths; here kept as in your original tb
        fid1 = $fopen("C:\\Users\\lhx\\Desktop\\lan_osc\\doc\\data1.txt", "r");
        fid2 = $fopen("C:\\Users\\lhx\\Desktop\\lan_osc\\doc\\data2.txt", "r");
        if (fid1 == 0) begin
            $display("ERROR: cannot open data1.txt");
            $finish;
        end
        if (fid2 == 0) begin
            $display("ERROR: cannot open data2.txt");
            $finish;
        end

        // Dump waves for GTKWave / ModelSim if desired - disabled for speed
        `ifdef VCD_ENABLE
            $dumpfile("tb_phase_diff.vcd");
            $dumpvars(0, tb_phase_diff);
        `endif

        // init signals
        rst_n = 0;
        data1 = 0;
        data2 = 0;
        freq_hz = 32'd5_000;
        cycle_count = 0;

        // hold reset for a few clocks
        repeat (20) @(posedge data_clk);
        rst_n = 1; // release reset

        // Add initial data analysis
        $display("开始数据分析...");

        // Sample first 100 data points for analysis
        for (integer i = 0; i < 100; i = i + 1) begin
            ret1 = $fscanf(fid1, "%d\n", tmp1);
            ret2 = $fscanf(fid2, "%d\n", tmp2);
            if (i < 10) begin
                $display("Sample %0d: data1=%0d data2=%0d", i, tmp1, tmp2);
            end
            if (i == 99) begin
                $display("Data1范围估计: 数据看起来%s", (tmp1 > 1000) ? "较大" : "正常");
                $display("Data2范围估计: 数据看起来%s", (tmp2 < -500) ? "有负偏移" : "正常");
            end
        end

        // Reset file pointers
        $fclose(fid1);
        $fclose(fid2);
        fid1 = $fopen("C:\\Users\\lhx\\Desktop\\lan_osc\\doc\\data1.txt", "r");
        fid2 = $fopen("C:\\Users\\lhx\\Desktop\\lan_osc\\doc\\data2.txt", "r");

        // Read and feed samples on each posedge
        while (1) begin
            @(posedge data_clk);
            cycle_count = cycle_count + 1;

            // try to read one line from each file (signed decimal)
            ret1 = $fscanf(fid1, "%d\n", tmp1);
            ret2 = $fscanf(fid2, "%d\n", tmp2);
            if (ret1 != 1 || ret2 != 1) begin
                $display("Reached EOF or read error (ret1=%0d ret2=%0d) at time %0t", ret1, ret2, $time);
                $fclose(fid1);
                $fclose(fid2);

                // Continue running with zero inputs to allow mean calculation to complete
                data1 = 0;
                data2 = 0;
                $display("继续运行以完成mean_calculator计算...");

                // Run for additional time to complete simple averaging
                // With 32768 samples, much faster
                repeat (1_000_000) @(posedge data_clk); // ~16ms should be enough

                $display("仿真结束，总时间: %0t", $time);
                $finish;
            end
            // assign to DUT inputs (truncate to 12 bits if file contained larger)
            data1 = $signed(tmp1);
            data2 = $signed(tmp2);

            // Monitor very first samples to check data range
            if (cycle_count < 5) begin
                $display("Input sample %0d: data1=%0d data2=%0d", cycle_count, tmp1, tmp2);
            end

            // Monitor phase diff output with detailed debug
            if (phasediff_valid_o) begin
                $display("*** RESULT: phasediff=%0d (0x%08x) phasediff_deg=%.1f ***",
                        phasediff, phasediff, $itor(phasediff) / 65535.0);
                $display("    CORDIC inputs: I1=%0d Q1=%0d I2=%0d Q2=%0d",
                        dut.cordic1_x, dut.cordic1_y, dut.cordic2_x, dut.cordic2_y);
                $display("    CORDIC angles: angle1=%0d angle2=%0d",
                        dut.cordic1_angle, dut.cordic2_angle);
                $display("    Angle1_deg=%.1f Angle2_deg=%.1f",
                        $itor(dut.cordic1_angle) / 65535.0,
                        $itor(dut.cordic2_angle) / 65535.0);
            end

            // Monitor state machine transitions (detailed for CORDIC debug)
            if (cycle_count > 0 && dut.state != prev_state) begin
                $display("[STATE] %0d->%0d", prev_state, dut.state);
                if (dut.state == 4) begin  // Entering CORDIC_CALC
                    $display("    Entering CORDIC_CALC with inputs:");
                    $display("    cordic1_x=%0d cordic1_y=%0d", dut.cordic1_x, dut.cordic1_y);
                    $display("    cordic2_x=%0d cordic2_y=%0d", dut.cordic2_x, dut.cordic2_y);
                end
                prev_state = dut.state;
            end else if (cycle_count == 0) begin
                prev_state = dut.state;
            end

            // Less frequent progress monitoring with debug info
            if (cycle_count % 200000 == 0) begin
                $display("[PROGRESS] cycle=%0d state=%0d", cycle_count, dut.state);
                if (dut.state == 2) begin  // CALC state
                    $display("    avg counts: I1=%0d Q1=%0d I2=%0d Q2=%0d",
                            dut.u_avg_i1.count, dut.u_avg_q1.count,
                            dut.u_avg_i2.count, dut.u_avg_q2.count);
                end
                if (dut.all_avg_done) begin
                    $display("    avg results: I1=%0d Q1=%0d I2=%0d Q2=%0d",
                            dut.avg_result_i1, dut.avg_result_q1,
                            dut.avg_result_i2, dut.avg_result_q2);
                end
                if (dut.state == 4) begin  // CORDIC_CALC state
                    $display("    cordic_start=%b cordic1_done=%b cordic2_done=%b",
                            dut.cordic_start, dut.cordic1_done, dut.cordic2_done);
                end
            end

            // Monitor CORDIC signals continuously when in CORDIC_CALC state
            if (dut.state == 4) begin  // CORDIC_CALC state
                if (cycle_count % 10 == 0) begin  // Every 10 cycles
                    $display("[CORDIC] cycle=%0d start=%b done1=%b done2=%b",
                            cycle_count, dut.cordic_start, dut.cordic1_done, dut.cordic2_done);
                    $display("         angles: angle1=%0d angle2=%0d",
                            dut.cordic1_angle, dut.cordic2_angle);
                end
            end
        end
    end

endmodule
