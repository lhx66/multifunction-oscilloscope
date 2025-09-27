`timescale 1ns/1ps
module mean_calculator #(
    parameter SAMPLES = 262144,  // 平均样本数
    parameter DATA_WIDTH = 28    // 输入数据位宽
)(
    input                        clk,
    input                        rst,           // 全局复位（高电平有效）
    input                        start,         // 开始计算信号
    input signed [DATA_WIDTH-1:0] data_in,     // 输入数据
    input                        data_valid,    // 输入数据有效
    output reg                   ready,         // 模块准备好接收新数据
    output reg                   done,          // 计算完成
    output reg signed [31:0]     avg_result    // 32位平均值结果（保留4位小数精度）
);

    // 计算样本数位宽
    localparam SAMPLE_BITS = $clog2(SAMPLES);

    // 状态定义
    localparam IDLE = 1'b0,
               ACCUMULATING = 1'b1;

    // 状态和计数器
    reg state;
    reg [SAMPLE_BITS-1:0] count;

    // adder44 IP核相关信号
    reg signed [27:0] acc1_in;
    reg acc1_reload;
    wire [95:0] acc1_out;

    // adder44 IP核实例化
    adder44 acc1 (
        .z(acc1_in),
        .clk(clk),
        .rst(rst),            // global rst not used inside adder; we use reload
        .ce(1'b1),
        .reload(acc1_reload),
        .p(acc1_out)
    );

    // 主控制逻辑
    always @(posedge clk) begin
        if (rst) begin
            state <= IDLE;
            ready <= 1'b1;
            done <= 1'b0;
            count <= {SAMPLE_BITS{1'b0}};
            avg_result <= 32'sd0;
            acc1_reload <= 1'b1;  // 复位时清空累加器
            acc1_in <= 28'd0;
        end else begin
            // 默认值
            acc1_reload <= 1'b0;
            done <= 1'b0;

            case (state)
                IDLE: begin
                    ready <= 1'b1;
                    if (start) begin
                        state <= ACCUMULATING;
                        ready <= 1'b0;
                        count <= {SAMPLE_BITS{1'b0}};
                        acc1_reload <= 1'b1;  // 开始新的累加前清空累加器
                    end
                end

                ACCUMULATING: begin
                    if (data_valid) begin
                        // 将输入数据送入累加器
                        acc1_in <= data_in;
                        count <= count + 1;

                        // 检查是否达到目标样本数
                        if (count == SAMPLES - 1) begin
                            // 从96位累加器输出中提取32位结果
                            // 保留4位小数精度：右移(SAMPLE_BITS-4)位
                            state <= IDLE;
                            ready <= 1'b1;
                            done <= 1'b1;
                            // 保留32位结果，其中低4位为小数位
                            avg_result <= $signed(acc1_out[DATA_WIDTH+SAMPLE_BITS-1:SAMPLE_BITS-4]);
                        end
                    end
                end
            endcase
        end
    end

endmodule