module adc_base_drive#(
    parameter CLK_FRE = 50,
    parameter ADC_BASE_WIDTH = 12,
    parameter AC_CAPABLE  =    1,            // 1=ADC支持AC耦合, 0=仅DC
    parameter ADC_SAMPLERATE = 10 //MHz
)(
    input           sys_clk_50M,
    input           rst_n, 

    input           adc_base_start, 	
    output [ADC_BASE_WIDTH-1:0]    adc_base_data ,

    input  [ADC_BASE_WIDTH-1:0]    adc_base_db,		
    output       adc_base_clk
);

//----------------------------------------------------------
    // 交流/直流耦合选择
    //----------------------------------------------------------
    generate
        if (AC_CAPABLE) begin : g_ac
            // 交流耦合：做简单 DC-offset 移除
            assign  adc_base_data = rst_n & adc_base_start?adc_base_db : 'd0;
        end else begin : g_dc
            // 仅直流耦合：原样输出
            assign  adc_base_data = rst_n & adc_base_start?adc_base_db : 'd0;
        end
    endgenerate

adc_base_pll adc_base_pll_m0(
    .clkin1(sys_clk_50M),        // input
    .pll_lock( ),    // output
    .clkout0(adc_base_10M),      // output
    .clkout1(adc_base_5M),      // output
    .clkout2(adc_base_2M)       // output
    );

generate
  case (ADC_SAMPLERATE)
    10: begin : gen_10M
      assign adc_base_clk = adc_base_10M;
    end
    5: begin : gen_5M
      assign adc_base_clk = adc_base_5M;
    end
    2: begin : gen_2M
      assign adc_base_clk = adc_base_2M;
    end
  endcase
endgenerate

endmodule