`timescale 1ns/100ps
//==========================================================================
// wave_preprocessing.v
// 基于原始代码的最小修改版本：支持可配置 ADC 位宽（默认 12 位）
// 输入/输出均为打包 {min, max}（高位 min，低位 max），宽度 = 2*DATA_W
// 增益使用移位表（<<5..>>5），偏置使用若干档（-100..+100，按位宽缩放）
// ch2 的偏置逻辑与 ch1 对称
//==========================================================================

module wave_preprocessing #(
    parameter integer DATA_W = 12    // ADC 位宽（默认 12）
)(
    // system
    input  wire                     sys_clk_50m,
    input  wire                     sys_rst_n,
    // user signals：输入为 {min, max}
    input  wire [2*DATA_W-1:0]      ch1_initial_data,
    input  wire [2*DATA_W-1:0]      ch2_initial_data,
    input  wire [3:0]               ch1_gain_select,
    input  wire [3:0]               ch2_gain_select,
    input  wire [3:0]               ch1_offset_select,
    input  wire [3:0]               ch2_offset_select,
    // outputs：打包 {min, max}
    output reg  [2*DATA_W-1:0]      ch1_display_data,
    output reg  [2*DATA_W-1:0]      ch2_display_data
);

    // ---------------- 参数 ----------------
    localparam integer ADC_MAX = (1 << DATA_W) - 1;

    // 把原来 8-bit 常数（0..255）映射到 0..ADC_MAX （整数缩放）
    localparam integer C_100 = (100 * ADC_MAX) / 255;
    localparam integer C_80  = (80  * ADC_MAX) / 255;
    localparam integer C_60  = (60  * ADC_MAX) / 255;
    localparam integer C_40  = (40  * ADC_MAX) / 255;
    localparam integer C_20  = (20  * ADC_MAX) / 255;

    localparam integer C_155 = (155 * ADC_MAX) / 255;
    localparam integer C_175 = (175 * ADC_MAX) / 255;
    localparam integer C_195 = (195 * ADC_MAX) / 255;
    localparam integer C_215 = (215 * ADC_MAX) / 255;
    localparam integer C_235 = (235 * ADC_MAX) / 255;

    // 为支持 <<5，使用更宽的临时位宽
    localparam integer TMP_W = DATA_W + 6;

    // ---------------- 输入拆包（高半字为 min，低半字为 max） ----------------
    wire [DATA_W-1:0] ch1_min_in = ch1_initial_data[2*DATA_W-1:DATA_W];
    wire [DATA_W-1:0] ch1_max_in = ch1_initial_data[DATA_W-1:0];

    wire [DATA_W-1:0] ch2_min_in = ch2_initial_data[2*DATA_W-1:DATA_W];
    wire [DATA_W-1:0] ch2_max_in = ch2_initial_data[DATA_W-1:0];

    // ---------------- 中间寄存 ----------------
    reg [DATA_W-1:0] ch1_offset_data;    // 增益后（并做饱和）的 ch1 值（用于偏置）
    reg [TMP_W-1:0]  ch1_shift_tmp;

    reg [DATA_W-1:0] ch2_offset_data;
    reg [TMP_W-1:0]  ch2_shift_tmp;

    // ---------------- ch1 增益（移位表） ----------------
    always @(posedge sys_clk_50m or negedge sys_rst_n) begin
        if (!sys_rst_n) begin
            ch1_offset_data <= {DATA_W{1'b0}};
            ch1_shift_tmp   <= {TMP_W{1'b0}};
        end else begin
            // 先计算移位到更宽的临时寄存器
            case (ch1_gain_select)
                4'd0 : ch1_shift_tmp <= ({ {6{1'b0}}, ch1_min_in } << 5); // <<5
                4'd1 : ch1_shift_tmp <= ({ {6{1'b0}}, ch1_min_in } << 4);
                4'd2 : ch1_shift_tmp <= ({ {6{1'b0}}, ch1_min_in } << 3);
                4'd3 : ch1_shift_tmp <= ({ {6{1'b0}}, ch1_min_in } << 2);
                4'd4 : ch1_shift_tmp <= ({ {6{1'b0}}, ch1_min_in } << 1);
                4'd5 : ch1_shift_tmp <= ({ {6{1'b0}}, ch1_min_in }      ); // x1
                4'd6 : ch1_shift_tmp <= ({ {6{1'b0}}, ch1_min_in } >> 1);
                4'd7 : ch1_shift_tmp <= ({ {6{1'b0}}, ch1_min_in } >> 2);
                4'd8 : ch1_shift_tmp <= ({ {6{1'b0}}, ch1_min_in } >> 3);
                4'd9 : ch1_shift_tmp <= ({ {6{1'b0}}, ch1_min_in } >> 4);
                4'd10: ch1_shift_tmp <= ({ {6{1'b0}}, ch1_min_in } >> 5);
                default: ch1_shift_tmp <= ({ {6{1'b0}}, ch1_min_in }      );
            endcase

            // 饱和并截断到 DATA_W
            if (ch1_shift_tmp > ADC_MAX)
                ch1_offset_data <= ADC_MAX;
            else
                ch1_offset_data <= ch1_shift_tmp[DATA_W-1:0];
        end
    end

    // ch1 的另一路（max）增益（与 min 同时处理）
    reg [DATA_W-1:0] ch1_offset_data_max; // 增益后 max 值
    reg [TMP_W-1:0]  ch1_shift_tmp_max;
    always @(posedge sys_clk_50m or negedge sys_rst_n) begin
        if (!sys_rst_n) begin
            ch1_offset_data_max <= {DATA_W{1'b0}};
            ch1_shift_tmp_max   <= {TMP_W{1'b0}};
        end else begin
            case (ch1_gain_select)
                4'd0 : ch1_shift_tmp_max <= ({ {6{1'b0}}, ch1_max_in } << 5);
                4'd1 : ch1_shift_tmp_max <= ({ {6{1'b0}}, ch1_max_in } << 4);
                4'd2 : ch1_shift_tmp_max <= ({ {6{1'b0}}, ch1_max_in } << 3);
                4'd3 : ch1_shift_tmp_max <= ({ {6{1'b0}}, ch1_max_in } << 2);
                4'd4 : ch1_shift_tmp_max <= ({ {6{1'b0}}, ch1_max_in } << 1);
                4'd5 : ch1_shift_tmp_max <= ({ {6{1'b0}}, ch1_max_in }      );
                4'd6 : ch1_shift_tmp_max <= ({ {6{1'b0}}, ch1_max_in } >> 1);
                4'd7 : ch1_shift_tmp_max <= ({ {6{1'b0}}, ch1_max_in } >> 2);
                4'd8 : ch1_shift_tmp_max <= ({ {6{1'b0}}, ch1_max_in } >> 3);
                4'd9 : ch1_shift_tmp_max <= ({ {6{1'b0}}, ch1_max_in } >> 4);
                4'd10: ch1_shift_tmp_max <= ({ {6{1'b0}}, ch1_max_in } >> 5);
                default: ch1_shift_tmp_max <= ({ {6{1'b0}}, ch1_max_in }      );
            endcase

            if (ch1_shift_tmp_max > ADC_MAX)
                ch1_offset_data_max <= ADC_MAX;
            else
                ch1_offset_data_max <= ch1_shift_tmp_max[DATA_W-1:0];
        end
    end

    // ---------------- ch1 偏置（对 min/max 同步应用相同偏置） ----------------
    reg [DATA_W-1:0] ch1_min_final;
    reg [DATA_W-1:0] ch1_max_final;

    always @(posedge sys_clk_50m or negedge sys_rst_n) begin
        if (!sys_rst_n) begin
            ch1_min_final <= {DATA_W{1'b0}};
            ch1_max_final <= {DATA_W{1'b0}};
        end else begin
            case (ch1_offset_select)
                4'd0: begin
                    ch1_min_final <= (ch1_offset_data < C_100) ? {DATA_W{1'b0}} : (ch1_offset_data - C_100);
                    ch1_max_final <= (ch1_offset_data_max < C_100) ? {DATA_W{1'b0}} : (ch1_offset_data_max - C_100);
                end
                4'd1: begin
                    ch1_min_final <= (ch1_offset_data < C_80) ? {DATA_W{1'b0}} : (ch1_offset_data - C_80);
                    ch1_max_final <= (ch1_offset_data_max < C_80) ? {DATA_W{1'b0}} : (ch1_offset_data_max - C_80);
                end
                4'd2: begin
                    ch1_min_final <= (ch1_offset_data < C_60) ? {DATA_W{1'b0}} : (ch1_offset_data - C_60);
                    ch1_max_final <= (ch1_offset_data_max < C_60) ? {DATA_W{1'b0}} : (ch1_offset_data_max - C_60);
                end
                4'd3: begin
                    ch1_min_final <= (ch1_offset_data < C_40) ? {DATA_W{1'b0}} : (ch1_offset_data - C_40);
                    ch1_max_final <= (ch1_offset_data_max < C_40) ? {DATA_W{1'b0}} : (ch1_offset_data_max - C_40);
                end
                4'd4: begin
                    ch1_min_final <= (ch1_offset_data < C_20) ? {DATA_W{1'b0}} : (ch1_offset_data - C_20);
                    ch1_max_final <= (ch1_offset_data_max < C_20) ? {DATA_W{1'b0}} : (ch1_offset_data_max - C_20);
                end
                4'd5: begin
                    ch1_min_final <= ch1_offset_data;
                    ch1_max_final <= ch1_offset_data_max;
                end
                4'd6: begin
                    ch1_min_final <= (ch1_offset_data > (ADC_MAX - C_20)) ? ADC_MAX : (ch1_offset_data + C_20);
                    ch1_max_final <= (ch1_offset_data_max > (ADC_MAX - C_20)) ? ADC_MAX : (ch1_offset_data_max + C_20);
                end
                4'd7: begin
                    ch1_min_final <= (ch1_offset_data > (ADC_MAX - C_40)) ? ADC_MAX : (ch1_offset_data + C_40);
                    ch1_max_final <= (ch1_offset_data_max > (ADC_MAX - C_40)) ? ADC_MAX : (ch1_offset_data_max + C_40);
                end
                4'd8: begin
                    ch1_min_final <= (ch1_offset_data > (ADC_MAX - C_60)) ? ADC_MAX : (ch1_offset_data + C_60);
                    ch1_max_final <= (ch1_offset_data_max > (ADC_MAX - C_60)) ? ADC_MAX : (ch1_offset_data_max + C_60);
                end
                4'd9: begin
                    ch1_min_final <= (ch1_offset_data > (ADC_MAX - C_80)) ? ADC_MAX : (ch1_offset_data + C_80);
                    ch1_max_final <= (ch1_offset_data_max > (ADC_MAX - C_80)) ? ADC_MAX : (ch1_offset_data_max + C_80);
                end
                4'd10: begin
                    ch1_min_final <= (ch1_offset_data > (ADC_MAX - C_100)) ? ADC_MAX : (ch1_offset_data + C_100);
                    ch1_max_final <= (ch1_offset_data_max > (ADC_MAX - C_100)) ? ADC_MAX : (ch1_offset_data_max + C_100);
                end
                default: begin
                    ch1_min_final <= ch1_offset_data;
                    ch1_max_final <= ch1_offset_data_max;
                end
            endcase
        end
    end

    // ---------------- ch2：与 ch1 对称地同时处理 min 和 max ----------------
    // ch2 增益（min）
    always @(posedge sys_clk_50m or negedge sys_rst_n) begin
        if (!sys_rst_n) begin
            ch2_offset_data <= {DATA_W{1'b0}};
            ch2_shift_tmp   <= {TMP_W{1'b0}};
        end else begin
            case (ch2_gain_select)
                4'd0 : ch2_shift_tmp <= ({ {6{1'b0}}, ch2_min_in } << 5);
                4'd1 : ch2_shift_tmp <= ({ {6{1'b0}}, ch2_min_in } << 4);
                4'd2 : ch2_shift_tmp <= ({ {6{1'b0}}, ch2_min_in } << 3);
                4'd3 : ch2_shift_tmp <= ({ {6{1'b0}}, ch2_min_in } << 2);
                4'd4 : ch2_shift_tmp <= ({ {6{1'b0}}, ch2_min_in } << 1);
                4'd5 : ch2_shift_tmp <= ({ {6{1'b0}}, ch2_min_in }      );
                4'd6 : ch2_shift_tmp <= ({ {6{1'b0}}, ch2_min_in } >> 1);
                4'd7 : ch2_shift_tmp <= ({ {6{1'b0}}, ch2_min_in } >> 2);
                4'd8 : ch2_shift_tmp <= ({ {6{1'b0}}, ch2_min_in } >> 3);
                4'd9 : ch2_shift_tmp <= ({ {6{1'b0}}, ch2_min_in } >> 4);
                4'd10: ch2_shift_tmp <= ({ {6{1'b0}}, ch2_min_in } >> 5);
                default: ch2_shift_tmp <= ({ {6{1'b0}}, ch2_min_in }      );
            endcase

            if (ch2_shift_tmp > ADC_MAX)
                ch2_offset_data <= ADC_MAX;
            else
                ch2_offset_data <= ch2_shift_tmp[DATA_W-1:0];
        end
    end

    // ch2 增益（max）
    reg [DATA_W-1:0] ch2_offset_data_max;
    reg [TMP_W-1:0]  ch2_shift_tmp_max;
    always @(posedge sys_clk_50m or negedge sys_rst_n) begin
        if (!sys_rst_n) begin
            ch2_offset_data_max <= {DATA_W{1'b0}};
            ch2_shift_tmp_max   <= {TMP_W{1'b0}};
        end else begin
            case (ch2_gain_select)
                4'd0 : ch2_shift_tmp_max <= ({ {6{1'b0}}, ch2_max_in } << 5);
                4'd1 : ch2_shift_tmp_max <= ({ {6{1'b0}}, ch2_max_in } << 4);
                4'd2 : ch2_shift_tmp_max <= ({ {6{1'b0}}, ch2_max_in } << 3);
                4'd3 : ch2_shift_tmp_max <= ({ {6{1'b0}}, ch2_max_in } << 2);
                4'd4 : ch2_shift_tmp_max <= ({ {6{1'b0}}, ch2_max_in } << 1);
                4'd5 : ch2_shift_tmp_max <= ({ {6{1'b0}}, ch2_max_in }      );
                4'd6 : ch2_shift_tmp_max <= ({ {6{1'b0}}, ch2_max_in } >> 1);
                4'd7 : ch2_shift_tmp_max <= ({ {6{1'b0}}, ch2_max_in } >> 2);
                4'd8 : ch2_shift_tmp_max <= ({ {6{1'b0}}, ch2_max_in } >> 3);
                4'd9 : ch2_shift_tmp_max <= ({ {6{1'b0}}, ch2_max_in } >> 4);
                4'd10: ch2_shift_tmp_max <= ({ {6{1'b0}}, ch2_max_in } >> 5);
                default: ch2_shift_tmp_max <= ({ {6{1'b0}}, ch2_max_in }      );
            endcase

            if (ch2_shift_tmp_max > ADC_MAX)
                ch2_offset_data_max <= ADC_MAX;
            else
                ch2_offset_data_max <= ch2_shift_tmp_max[DATA_W-1:0];
        end
    end

    // ch2 偏置（与 ch1 对称）
    reg [DATA_W-1:0] ch2_min_final;
    reg [DATA_W-1:0] ch2_max_final;

    always @(posedge sys_clk_50m or negedge sys_rst_n) begin
        if (!sys_rst_n) begin
            ch2_min_final <= {DATA_W{1'b0}};
            ch2_max_final <= {DATA_W{1'b0}};
        end else begin
            case (ch2_offset_select)
                4'd0: begin
                    ch2_min_final <= (ch2_offset_data < C_100) ? {DATA_W{1'b0}} : (ch2_offset_data - C_100);
                    ch2_max_final <= (ch2_offset_data_max < C_100) ? {DATA_W{1'b0}} : (ch2_offset_data_max - C_100);
                end
                4'd1: begin
                    ch2_min_final <= (ch2_offset_data < C_80) ? {DATA_W{1'b0}} : (ch2_offset_data - C_80);
                    ch2_max_final <= (ch2_offset_data_max < C_80) ? {DATA_W{1'b0}} : (ch2_offset_data_max - C_80);
                end
                4'd2: begin
                    ch2_min_final <= (ch2_offset_data < C_60) ? {DATA_W{1'b0}} : (ch2_offset_data - C_60);
                    ch2_max_final <= (ch2_offset_data_max < C_60) ? {DATA_W{1'b0}} : (ch2_offset_data_max - C_60);
                end
                4'd3: begin
                    ch2_min_final <= (ch2_offset_data < C_40) ? {DATA_W{1'b0}} : (ch2_offset_data - C_40);
                    ch2_max_final <= (ch2_offset_data_max < C_40) ? {DATA_W{1'b0}} : (ch2_offset_data_max - C_40);
                end
                4'd4: begin
                    ch2_min_final <= (ch2_offset_data < C_20) ? {DATA_W{1'b0}} : (ch2_offset_data - C_20);
                    ch2_max_final <= (ch2_offset_data_max < C_20) ? {DATA_W{1'b0}} : (ch2_offset_data_max - C_20);
                end
                4'd5: begin
                    ch2_min_final <= ch2_offset_data;
                    ch2_max_final <= ch2_offset_data_max;
                end
                4'd6: begin
                    ch2_min_final <= (ch2_offset_data > (ADC_MAX - C_20)) ? ADC_MAX : (ch2_offset_data + C_20);
                    ch2_max_final <= (ch2_offset_data_max > (ADC_MAX - C_20)) ? ADC_MAX : (ch2_offset_data_max + C_20);
                end
                4'd7: begin
                    ch2_min_final <= (ch2_offset_data > (ADC_MAX - C_40)) ? ADC_MAX : (ch2_offset_data + C_40);
                    ch2_max_final <= (ch2_offset_data_max > (ADC_MAX - C_40)) ? ADC_MAX : (ch2_offset_data_max + C_40);
                end
                4'd8: begin
                    ch2_min_final <= (ch2_offset_data > (ADC_MAX - C_60)) ? ADC_MAX : (ch2_offset_data + C_60);
                    ch2_max_final <= (ch2_offset_data_max > (ADC_MAX - C_60)) ? ADC_MAX : (ch2_offset_data_max + C_60);
                end
                4'd9: begin
                    ch2_min_final <= (ch2_offset_data > (ADC_MAX - C_80)) ? ADC_MAX : (ch2_offset_data + C_80);
                    ch2_max_final <= (ch2_offset_data_max > (ADC_MAX - C_80)) ? ADC_MAX : (ch2_offset_data_max + C_80);
                end
                4'd10: begin
                    ch2_min_final <= (ch2_offset_data > (ADC_MAX - C_100)) ? ADC_MAX : (ch2_offset_data + C_100);
                    ch2_max_final <= (ch2_offset_data_max > (ADC_MAX - C_100)) ? ADC_MAX : (ch2_offset_data_max + C_100);
                end
                default: begin
                    ch2_min_final <= ch2_offset_data;
                    ch2_max_final <= ch2_offset_data_max;
                end
            endcase
        end
    end

    // ---------------- 最终输出打包为 {min, max} ----------------
    always @(posedge sys_clk_50m or negedge sys_rst_n) begin
        if (!sys_rst_n) begin
            ch1_display_data <= {(2*DATA_W){1'b0}};
            ch2_display_data <= {(2*DATA_W){1'b0}};
        end else begin
            ch1_display_data <= { ch1_min_final, ch1_max_final };
            ch2_display_data <= { ch2_min_final, ch2_max_final };
        end
    end

endmodule
