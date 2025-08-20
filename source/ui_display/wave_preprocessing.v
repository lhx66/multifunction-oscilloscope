`timescale 1ns/100ps
// wave_preprocessing_unsigned_distance_gain.v
// 说明：
// - 输入按无符号处理；真正的增益作用在 sample 相对于 MID 的距离上（distance = sample - MID）
// - gain_level: -11..+11（保持电平时持续增/减）
// - offset_steps: -256..+256（每步 = 8，用 <<3 实现）  <-- 已修改
// - 溢出位表示：在 增益+偏置 阶段（shift distance -> +MID -> +offset）是否越出 [0, ADC_MAX]
// - 输出每通道：{of_min, of_max, min, max} （全部 unsigned）
// - 无乘法/除法
module wave_preprocessing #(
    parameter integer DATA_W = 12
)(
    input  wire                     sys_clk_50m,
    input  wire                     sys_rst_n,
    // 输入（无符号）{min, max}
    input  wire [2*DATA_W-1:0]      ch1_initial_data,
    input  wire [2*DATA_W-1:0]      ch2_initial_data,
    // 控制：2'b00=不变, 2'b01=增加(level++), 2'b10=减少(level--)
    input  wire [1:0]               ch1_gain_change,
    input  wire [1:0]               ch2_gain_change,
    input  wire [1:0]               ch1_offset_change,
    input  wire [1:0]               ch2_offset_change,
    // 输出：每通道 {of_min, of_max, min, max}
    output reg  [2*DATA_W+1:0]      ch1_display_data,
    output reg  [2*DATA_W+1:0]      ch2_display_data,
    // 暴露当前档位/步数以便 UI 显示（signed 便于正负展示）
    output reg signed [4:0]         ch1_gain_level_out,   // -11..+11
    output reg signed [4:0]         ch2_gain_level_out,
    output reg signed [9:0]         ch1_offset_level_out, // **-256..+256 (每步 = 8)**
    output reg signed [9:0]         ch2_offset_level_out
);

    // ---------------- 参数 ----------------
    localparam integer MAX_SHIFT = 11;
    localparam integer MIN_GAIN  = -11;
    localparam integer MAX_GAIN  =  11;
    localparam integer MAX_OFFSET_STEPS = 256; // steps 范围 -256..+256  <-- 修改

    // distance 宽度 = 原样本宽 + 1（因为 sample - MID 可能需要额外一位符号宽度）
    localparam integer DIST_W = DATA_W + 1;
    // 用于移位的临时位宽 = DIST_W + MAX_SHIFT
    localparam integer TMP_W  = DIST_W + MAX_SHIFT;
    // 最终中间位宽用于加偏置/比较：多留 1 位（避免丢失）
    localparam integer FINAL_W = TMP_W + 1;

    localparam integer ADC_MAX = (1 << DATA_W) - 1;

    // MID = 2^(DATA_W-1)（unsigned 中点）
    localparam integer MID_U = (1 << (DATA_W-1));

    // 无符号原始范围边界（用于判定增益/偏置阶段是否越界）
    localparam signed [FINAL_W-1:0] S_MIN = 0;
    localparam signed [FINAL_W-1:0] S_MAX = ADC_MAX;

    // ----------------  输入拆包（unsigned） ----------------
    wire [DATA_W-1:0] ch1_min_in_u = ch1_initial_data[2*DATA_W-1:DATA_W];
    wire [DATA_W-1:0] ch1_max_in_u = ch1_initial_data[DATA_W-1:0];
    wire [DATA_W-1:0] ch2_min_in_u = ch2_initial_data[2*DATA_W-1:DATA_W];
    wire [DATA_W-1:0] ch2_max_in_u = ch2_initial_data[DATA_W-1:0];

    // ---------------- 内部状态 ----------------
    reg signed [4:0] ch1_gain_level;   // -11..+11
    reg signed [4:0] ch2_gain_level;
    reg signed [9:0] ch1_offset_steps_reg; // **-256..+256 (10 bits)**
    reg signed [9:0] ch2_offset_steps_reg;

    // ---------------- 中间量 ----------------
    // distance = sample - MID （signed, 宽 DIST_W）
    reg signed [DIST_W-1:0] ch1_dist_min;
    reg signed [DIST_W-1:0] ch1_dist_max;
    reg signed [DIST_W-1:0] ch2_dist_min;
    reg signed [DIST_W-1:0] ch2_dist_max;

    // distance 扩展到 TMP_W 再移位（signed）
    reg signed [TMP_W-1:0] ch1_dist_min_sh;
    reg signed [TMP_W-1:0] ch1_dist_max_sh;
    reg signed [TMP_W-1:0] ch2_dist_min_sh;
    reg signed [TMP_W-1:0] ch2_dist_max_sh;

    // 偏置 signed（steps << 3），扩展到 FINAL_W
    reg signed [FINAL_W-1:0] ch1_offset_signed;
    reg signed [FINAL_W-1:0] ch2_offset_signed;

    // 增益+偏置阶段的中间量： (shifted_distance) + MID + offset
    reg signed [FINAL_W-1:0] ch1_before_bias_min_s;
    reg signed [FINAL_W-1:0] ch1_before_bias_max_s;
    reg signed [FINAL_W-1:0] ch2_before_bias_min_s;
    reg signed [FINAL_W-1:0] ch2_before_bias_max_s;

    // 最终 unsigned 输出暂存
    reg [DATA_W-1:0] ch1_out_min_u, ch1_out_max_u, ch2_out_min_u, ch2_out_max_u;
    reg ch1_of_min, ch1_of_max, ch2_of_min, ch2_of_max;

    // ---------------- 连续电平控制（保持电平时持续递增/递减） ----------------
    always @(posedge sys_clk_50m or negedge sys_rst_n) begin
        if (!sys_rst_n) begin
            ch1_gain_level       <= 5'sd0;
            ch2_gain_level       <= 5'sd0;
            ch1_offset_steps_reg <= 10'sd0;
            ch2_offset_steps_reg <= 10'sd0;
        end else begin
            // ch1 gain level
            if (ch1_gain_change == 2'b01) begin
                if (ch1_gain_level < MAX_GAIN) ch1_gain_level <= ch1_gain_level + 5'sd1;
            end else if (ch1_gain_change == 2'b10) begin
                if (ch1_gain_level > MIN_GAIN) ch1_gain_level <= ch1_gain_level - 5'sd1;
            end
            // ch2 gain level
            if (ch2_gain_change == 2'b01) begin
                if (ch2_gain_level < MAX_GAIN) ch2_gain_level <= ch2_gain_level + 5'sd1;
            end else if (ch2_gain_change == 2'b10) begin
                if (ch2_gain_level > MIN_GAIN) ch2_gain_level <= ch2_gain_level - 5'sd1;
            end

            // ch1 offset steps (每步 = 8)，范围 clamp 到 -MAX_OFFSET_STEPS..+MAX_OFFSET_STEPS
            if (ch1_offset_change == 2'b01) begin
                if (ch1_offset_steps_reg < MAX_OFFSET_STEPS) ch1_offset_steps_reg <= ch1_offset_steps_reg + 10'sd1;
            end else if (ch1_offset_change == 2'b10) begin
                if (ch1_offset_steps_reg > -MAX_OFFSET_STEPS) ch1_offset_steps_reg <= ch1_offset_steps_reg - 10'sd1;
            end
            // ch2 offset
            if (ch2_offset_change == 2'b01) begin
                if (ch2_offset_steps_reg < MAX_OFFSET_STEPS) ch2_offset_steps_reg <= ch2_offset_steps_reg + 10'sd1;
            end else if (ch2_offset_change == 2'b10) begin
                if (ch2_offset_steps_reg > -MAX_OFFSET_STEPS) ch2_offset_steps_reg <= ch2_offset_steps_reg - 10'sd1;
            end
        end
    end

    // 同步把内部档位/步数输出以便 UI 显示
    always @(posedge sys_clk_50m or negedge sys_rst_n) begin
        if (!sys_rst_n) begin
            ch1_gain_level_out   <= 5'sd0;
            ch2_gain_level_out   <= 5'sd0;
            ch1_offset_level_out <= 10'sd0;
            ch2_offset_level_out <= 10'sd0;
        end else begin
            ch1_gain_level_out   <= ch1_gain_level;
            ch2_gain_level_out   <= ch2_gain_level;
            ch1_offset_level_out <= ch1_offset_steps_reg;
            ch2_offset_level_out <= ch2_offset_steps_reg;
        end
    end

    // ---------------- 计算 distance = sample - MID （signed，宽 DIST_W） ----------------
    // 注意：用 zero-extend sample 到 DIST_W 使用 signed subtraction 得到 signed distance
    always @(posedge sys_clk_50m or negedge sys_rst_n) begin
        if (!sys_rst_n) begin
            ch1_dist_min <= {DIST_W{1'b0}};
            ch1_dist_max <= {DIST_W{1'b0}};
            ch2_dist_min <= {DIST_W{1'b0}};
            ch2_dist_max <= {DIST_W{1'b0}};
        end else begin
            ch1_dist_min <= $signed({1'b0, ch1_min_in_u}) - $signed({1'b0, MID_U});
            ch1_dist_max <= $signed({1'b0, ch1_max_in_u}) - $signed({1'b0, MID_U});
            ch2_dist_min <= $signed({1'b0, ch2_min_in_u}) - $signed({1'b0, MID_U});
            ch2_dist_max <= $signed({1'b0, ch2_max_in_u}) - $signed({1'b0, MID_U});
        end
    end

    // Replace integer amt with explicit registers (one per channel)
    reg [4:0] amt1; reg [4:0] amt2; // 0..31 but we'll clamp to MAX_SHIFT (11)

    // ----------------  对 distance 做档位移位（signed 扩展到 TMP_W 再移位） ----------------
    always @(posedge sys_clk_50m or negedge sys_rst_n) begin
        if (!sys_rst_n) begin
            ch1_dist_min_sh <= {TMP_W{1'b0}};
            ch1_dist_max_sh <= {TMP_W{1'b0}};
            ch2_dist_min_sh <= {TMP_W{1'b0}};
            ch2_dist_max_sh <= {TMP_W{1'b0}};
            amt1 <= 5'd0;
            amt2 <= 5'd0;
        end else begin
            // compute amt1 for ch1 (absolute shift amount, clamped)
            if (ch1_gain_level >= 0) begin
                if (ch1_gain_level > MAX_SHIFT) amt1 <= MAX_SHIFT; else amt1 <= ch1_gain_level[4:0];
            end else begin
                if ((-ch1_gain_level) > MAX_SHIFT) amt1 <= MAX_SHIFT; else amt1 <= (-ch1_gain_level[4:0]);
            end

            // compute amt2 for ch2
            if (ch2_gain_level >= 0) begin
                if (ch2_gain_level > MAX_SHIFT) amt2 <= MAX_SHIFT; else amt2 <= ch2_gain_level[4:0];
            end else begin
                if ((-ch2_gain_level) > MAX_SHIFT) amt2 <= MAX_SHIFT; else amt2 <= (-ch2_gain_level[4:0]);
            end

            // ch1 min
            if (ch1_gain_level >= 0) begin
                ch1_dist_min_sh <= $signed({ {(TMP_W-DIST_W){ ch1_dist_min[DIST_W-1] }}, ch1_dist_min }) <<< amt1;
            end else begin
                ch1_dist_min_sh <= $signed({ {(TMP_W-DIST_W){ ch1_dist_min[DIST_W-1] }}, ch1_dist_min }) >>> amt1;
            end
            // ch1 max
            if (ch1_gain_level >= 0) begin
                ch1_dist_max_sh <= $signed({ {(TMP_W-DIST_W){ ch1_dist_max[DIST_W-1] }}, ch1_dist_max }) <<< amt1;
            end else begin
                ch1_dist_max_sh <= $signed({ {(TMP_W-DIST_W){ ch1_dist_max[DIST_W-1] }}, ch1_dist_max }) >>> amt1;
            end

            // ch2 min/max
            if (ch2_gain_level >= 0) begin
                ch2_dist_min_sh <= $signed({ {(TMP_W-DIST_W){ ch2_dist_min[DIST_W-1] }}, ch2_dist_min }) <<< amt2;
            end else begin
                ch2_dist_min_sh <= $signed({ {(TMP_W-DIST_W){ ch2_dist_min[DIST_W-1] }}, ch2_dist_min }) >>> amt2;
            end

            if (ch2_gain_level >= 0) begin
                ch2_dist_max_sh <= $signed({ {(TMP_W-DIST_W){ ch2_dist_max[DIST_W-1] }}, ch2_dist_max }) <<< amt2;
            end else begin
                ch2_dist_max_sh <= $signed({ {(TMP_W-DIST_W){ ch2_dist_max[DIST_W-1] }}, ch2_dist_max }) >>> amt2;
            end
        end
    end


    // ---------------- 偏置（steps << 3，无乘法），符号扩展到 FINAL_W ----------------
    always @(posedge sys_clk_50m or negedge sys_rst_n) begin
        if (!sys_rst_n) begin
            ch1_offset_signed <= {FINAL_W{1'b0}};
            ch2_offset_signed <= {FINAL_W{1'b0}};
        end else begin
            ch1_offset_signed <= $signed(ch1_offset_steps_reg) <<< 3; // steps * 8
            ch2_offset_signed <= $signed(ch2_offset_steps_reg) <<< 3;
        end
    end

    // ---------------- 组合： shifted_distance + MID + offset -> 判定 overflow & clamp 输出 ----------------
    // 说明：将 shifted_distance sign-extend 到 FINAL_W，加上 MID（zero-extended signed）和 offset_signed
    always @(posedge sys_clk_50m or negedge sys_rst_n) begin
        if (!sys_rst_n) begin
            ch1_before_bias_min_s <= {FINAL_W{1'b0}};
            ch1_before_bias_max_s <= {FINAL_W{1'b0}};
            ch2_before_bias_min_s <= {FINAL_W{1'b0}};
            ch2_before_bias_max_s <= {FINAL_W{1'b0}};
            ch1_out_min_u <= {DATA_W{1'b0}};
            ch1_out_max_u <= {DATA_W{1'b0}};
            ch2_out_min_u <= {DATA_W{1'b0}};
            ch2_out_max_u <= {DATA_W{1'b0}};
            ch1_of_min <= 1'b0; ch1_of_max <= 1'b0; ch2_of_min <= 1'b0; ch2_of_max <= 1'b0;
            ch1_display_data <= {(2*DATA_W+2){1'b0}};
            ch2_display_data <= {(2*DATA_W+2){1'b0}};
        end else begin
            // MID 扩展到 FINAL_W（unsigned MID 做 zero-extend 再当 signed 使用）
            ch1_before_bias_min_s <= $signed({ {(FINAL_W-TMP_W){ ch1_dist_min_sh[TMP_W-1] }}, ch1_dist_min_sh }) 
                                     + $signed({ {(FINAL_W-DATA_W){1'b0}}, MID_U }) 
                                     + ch1_offset_signed;
            ch1_before_bias_max_s <= $signed({ {(FINAL_W-TMP_W){ ch1_dist_max_sh[TMP_W-1] }}, ch1_dist_max_sh }) 
                                     + $signed({ {(FINAL_W-DATA_W){1'b0}}, MID_U }) 
                                     + ch1_offset_signed;

            ch2_before_bias_min_s <= $signed({ {(FINAL_W-TMP_W){ ch2_dist_min_sh[TMP_W-1] }}, ch2_dist_min_sh }) 
                                     + $signed({ {(FINAL_W-DATA_W){1'b0}}, MID_U }) 
                                     + ch2_offset_signed;
            ch2_before_bias_max_s <= $signed({ {(FINAL_W-TMP_W){ ch2_dist_max_sh[TMP_W-1] }}, ch2_dist_max_sh }) 
                                     + $signed({ {(FINAL_W-DATA_W){1'b0}}, MID_U }) 
                                     + ch2_offset_signed;

            // 增益+偏置阶段 overflow 判定（是否超出 [0, ADC_MAX]）
            ch1_of_min <= (ch1_before_bias_min_s < S_MIN) || (ch1_before_bias_min_s > S_MAX);
            ch1_of_max <= (ch1_before_bias_max_s < S_MIN) || (ch1_before_bias_max_s > S_MAX);
            ch2_of_min <= (ch2_before_bias_min_s < S_MIN) || (ch2_before_bias_min_s > S_MAX);
            ch2_of_max <= (ch2_before_bias_max_s < S_MIN) || (ch2_before_bias_max_s > S_MAX);

            // 最终 clamp 到 [0, ADC_MAX] 并输出 unsigned DATA_W
            if (ch1_before_bias_min_s < 0) ch1_out_min_u <= {DATA_W{1'b0}};
            else if (ch1_before_bias_min_s > $signed({ {(FINAL_W-DATA_W){1'b0}}, ADC_MAX })) ch1_out_min_u <= ADC_MAX;
            else ch1_out_min_u <= ch1_before_bias_min_s[DATA_W-1:0];

            if (ch1_before_bias_max_s < 0) ch1_out_max_u <= {DATA_W{1'b0}};
            else if (ch1_before_bias_max_s > $signed({ {(FINAL_W-DATA_W){1'b0}}, ADC_MAX })) ch1_out_max_u <= ADC_MAX;
            else ch1_out_max_u <= ch1_before_bias_max_s[DATA_W-1:0];

            if (ch2_before_bias_min_s < 0) ch2_out_min_u <= {DATA_W{1'b0}};
            else if (ch2_before_bias_min_s > $signed({ {(FINAL_W-DATA_W){1'b0}}, ADC_MAX })) ch2_out_min_u <= ADC_MAX;
            else ch2_out_min_u <= ch2_before_bias_min_s[DATA_W-1:0];

            if (ch2_before_bias_max_s < 0) ch2_out_max_u <= {DATA_W{1'b0}};
            else if (ch2_before_bias_max_s > $signed({ {(FINAL_W-DATA_W){1'b0}}, ADC_MAX })) ch2_out_max_u <= ADC_MAX;
            else ch2_out_max_u <= ch2_before_bias_max_s[DATA_W-1:0];

            // 打包输出
            ch1_display_data <= { ch1_of_min, ch1_of_max, ch1_out_min_u, ch1_out_max_u };
            ch2_display_data <= { ch2_of_min, ch2_of_max, ch2_out_min_u, ch2_out_max_u };
        end
    end

endmodule
