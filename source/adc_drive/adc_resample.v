module adc_resample(
    input sys_rst_n,
    input adc_clk,//65M
    input [11:0] adc_datain,
    input [7:0] adc_resample_level,//65M,32.5M,5M,1M,0.1M,0.01M,1k,100: 8-1
    output reg adc_resample_valid,
    output reg [11:0] adc_resample_data
   );

wire [19:0] cnt_sum = (adc_resample_level==8'd8)?20'd0://65M
                      (adc_resample_level==8'd7)?20'd1://32.5M
                      (adc_resample_level==8'd6)?20'd12://5M
                      (adc_resample_level==8'd5)?20'd64://1M
                      (adc_resample_level==8'd4)?20'd649://0.1M
                      (adc_resample_level==8'd3)?20'd6449://0.01M
                      (adc_resample_level==8'd2)?20'd64449://1K
                                                 20'd644449;//100
            
reg [19:0] div_cnt;
always @(posedge adc_clk or negedge sys_rst_n) begin
    if(!sys_rst_n) begin
        div_cnt <= 20'd0;
        adc_resample_data <= 12'd0;
        adc_resample_valid <= 1'b0;
    end else if(div_cnt < cnt_sum) begin
        div_cnt <= div_cnt + 1'b1;
        adc_resample_data <= 12'd0;
        adc_resample_valid <= 1'b0;
    end else begin
        div_cnt <= 20'd0;
        adc_resample_data <= adc_datain;
        adc_resample_valid <= 1'b1;
    end
end

endmodule