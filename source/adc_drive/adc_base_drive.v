module adc_base_drive#(
    parameter ADC_BASE_WIDTH = 12
)(
    input           sys_clk_50M,
    input           rst_n, 

    input           adc_mode_select,//0:普通模式 1:交叉采样 
    input  [ADC_BASE_WIDTH-1:0]    adc_base_db1,
    input  [ADC_BASE_WIDTH-1:0]    adc_base_db2,	
	
    output reg [ADC_BASE_WIDTH-1:0]    adc_base_data1,
    output reg [ADC_BASE_WIDTH-1:0]    adc_base_data2,
    output reg [ADC_BASE_WIDTH-1:0]    adc_interleave_data,//交叉采样信号，130M采样率

    output       adc_base_clk1,
    output       adc_base_clk2,
    output       adc_interleave_clk
);

wire clk_130M,clk_65M,clk_65M_shift;

adc_base_pll adc_base_pll_m0 (
  .clkout0(clk_130M),    // output 130M
  .clkout1(clk_65M),    // output 65M
  .clkout2(clk_65M_shift),    // output 65M反相
  .clkin1(sys_clk_50M)       // input
);

assign adc_base_clk1 = clk_65M;
assign adc_base_clk2 = (adc_mode_select)?clk_65M_shift:clk_65M;
assign adc_interleave_clk = clk_130M;

always @(posedge adc_base_clk1 or negedge rst_n) begin
    if(!rst_n) begin
        adc_base_data1 <= {ADC_BASE_WIDTH{1'b0}};
    end else 
        adc_base_data1 <= adc_base_db1;
end

always @(posedge adc_base_clk1 or negedge rst_n) begin
    if(!rst_n) begin
        adc_base_data2 <= {ADC_BASE_WIDTH{1'b0}};
    end else 
        adc_base_data2 <= adc_base_db2;
end

reg adc_flag;
always @(posedge adc_interleave_clk  or negedge rst_n) begin
    if(!rst_n) begin
        adc_interleave_data <= {ADC_BASE_WIDTH{1'b0}};
        adc_flag <= 1'b0;
    end else if(adc_flag) begin
        adc_interleave_data <= adc_base_data2;
        adc_flag <= 1'b0;
    end else begin
        adc_interleave_data <= adc_base_data1;
        adc_flag <= 1'b1;
    end
end

endmodule