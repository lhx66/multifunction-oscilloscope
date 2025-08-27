module command_control(
	input                        clk,
	input                        rst_n,
	input                        uart_rx,
	output                       uart_tx,

    output reg [31:0] sample_div_in,//运行时请求的每桶样本数 初始10
    output reg [11:0] trigger_level_in,//触发电平选择 初始2048
    output reg acq_mode,//0 = 触发采集, 1 = 自由采集
    output reg edge_sel,//0 = 上升沿触发, 1 = 下降沿触发
    output reg [1:0] trig_mode,// 00:ch1, 01:ch2, 10:any
    output reg [7:0] gain_offset_change, //{ch1_gain_change,ch2_gain_change,ch1_offset_change,ch2_offset_change}
    output reg fftspring_on
);

parameter                        CLK_FRE  = 50;//Mhz
parameter                        UART_FRE = 115200;//Mhz
parameter                        DATA_NUM = 32;
localparam                       IDLE =  0;
localparam                       SEND =  1;   //send 
localparam                       WAIT =  2;   //wait 1 second and send uart received data
reg[7:0]                         tx_data;
reg[7:0]                         tx_str;
reg                              tx_data_valid;
wire                             tx_data_ready;
reg[7:0]                         tx_cnt;
wire                             rx_data_ready;
reg[7:0]                         rx_cnt;
reg[31:0]                        wait_cnt;
reg[3:0]                         state;
reg [DATA_NUM * 8 - 1:0]                      send_data;
reg send_start;
reg [6*8-1:0] receive_data;
wire [7:0] rx_data;

assign rx_data_ready = 1'b1;//always can receive data,

always@(posedge clk or negedge rst_n)
begin
	if(rst_n == 1'b0)
	begin
		wait_cnt <= 32'd0;
		tx_data <= 8'd0;
		state <= IDLE;
		tx_cnt <= 8'd0;
		tx_data_valid <= 1'b0;
        rx_cnt <= 8'd0;
	end
	else
	case(state)
		IDLE:
            if(send_start) state <= SEND;
            else  state <= IDLE;
		SEND:
		begin
			wait_cnt <= 32'd0;
			tx_data <= tx_str;

			if(tx_data_valid == 1'b1 && tx_data_ready == 1'b1 && tx_cnt < DATA_NUM - 1)//Send 12 bytes data
			begin
				tx_cnt <= tx_cnt + 8'd1; //Send data counter
			end
			else if(tx_data_valid && tx_data_ready)//last byte sent is complete
			begin
				tx_cnt <= 8'd0;
				tx_data_valid <= 1'b0;
				state <= WAIT;
			end
			else if(~tx_data_valid)
			begin
				tx_data_valid <= 1'b1;
			end
		end
		WAIT:
		begin
			wait_cnt <= wait_cnt + 32'd1;

			if(rx_data_valid == 1'b1 && rx_cnt < 8'd13)
			begin
				tx_data_valid <= 1'b1;
                rx_cnt <= rx_cnt + 1'b1;
//				tx_data <= rx_data;   // send uart received data
			end
            else if(rx_data_valid == 1'b1)
			begin
				tx_data_valid <= 1'b1;
                rx_cnt <= 8'b0;
//				tx_data <= rx_data;   // send uart received data    
			end
			else if(tx_data_valid && tx_data_ready)
			begin
				tx_data_valid <= 1'b0;
			end
			else if(wait_cnt >= CLK_FRE * 10_00) // 避免上位机发送命令太快
				state <= IDLE;
		end
		default:
			state <= IDLE;
	endcase
end


//combinational logic
always@(*) begin
	tx_str <= send_data[(DATA_NUM - 1 - tx_cnt) * 8 +: 8];
end



uart_rx#
(
	.CLK_FRE(CLK_FRE),
	.BAUD_RATE(UART_FRE)
) uart_rx_inst
(
	.clk                        (clk                      ),
	.rst_n                      (rst_n                    ),
	.rx_data                    (rx_data                  ),
	.rx_data_valid              (rx_data_valid            ),
	.rx_data_ready              (rx_data_ready            ),
	.rx_pin                     (uart_rx                  )
);

uart_tx#
(
	.CLK_FRE(CLK_FRE),
	.BAUD_RATE(UART_FRE)
) uart_tx_inst
(
	.clk                        (clk                      ),
	.rst_n                      (rst_n                    ),
	.tx_data                    (tx_data                  ),
	.tx_data_valid              (tx_data_valid            ),
	.tx_data_ready              (tx_data_ready            ),
	.tx_pin                     (uart_tx                  )
);

//cmd parse
wire up_down = (receive_data[23:16]==8'd1)?1'b1:1'b0;//1代表档位增加，0代表档位降低
always @ (posedge clk or negedge rst_n) begin
    if (~rst_n) begin
        receive_data <= 0;
        sample_div_in <= 32'd50;
        trigger_level_in <= 12'd2048;
        acq_mode <= 1'b1;
        edge_sel <= 0;
        trig_mode <= 2'b00;
        fftspring_on <= 1'b1;
        send_data <= {"高速示波器",16'h0d0a};
        send_start <= 1'b1;
    end  else  begin
        if(rx_data_valid)
            receive_data <= {receive_data[5*8-1:0], rx_data};
        else 
            case({receive_data[6*8-1:6*8-16], receive_data[15:0]}) //每次发命令都是6字节，包含两字节帧头和两字节帧尾
                32'hFEFE_0D0A:begin 
                sample_div_in <= (up_down&&sample_div_in==1)? 5:(up_down&&sample_div_in==5)? 10:
                                 (up_down&&sample_div_in==10)? 50:(up_down&&sample_div_in==50)? 100:
                                 (up_down&&sample_div_in==100)? 500:(up_down&&sample_div_in==500)? 1000:
                                 (up_down&&sample_div_in==1000)? 5000:(up_down&&sample_div_in==5000)? 10000:
                                 (up_down&&sample_div_in==10_000)? 50_000:(up_down&&sample_div_in==50_000)? 100_000:
                                 (up_down&&sample_div_in==100_000)? 500_000:(up_down&&sample_div_in==500_000)? 1000_000:
                                 (up_down&&sample_div_in==1000_000)? 5_000_000:(up_down&&sample_div_in>=5000_000)? 10_000_000:
                                 ((~up_down)&&sample_div_in<=5)? 1:((~up_down)&&sample_div_in==10)? 5:
                                 ((~up_down)&&sample_div_in==50)? 10:((~up_down)&&sample_div_in==100)? 50:
                                 ((~up_down)&&sample_div_in==500)? 100:((~up_down)&&sample_div_in==1000)? 500:
                                 ((~up_down)&&sample_div_in==5000)? 1000:((~up_down)&&sample_div_in==10000)? 5000:
                                 ((~up_down)&&sample_div_in==50_000)? 10000:((~up_down)&&sample_div_in==100_000)? 50000:
                                 ((~up_down)&&sample_div_in==500_000)? 100_000:((~up_down)&&sample_div_in==1000_000)? 500_000:
                                 ((~up_down)&&sample_div_in==5_000_000)? 100_000:((~up_down)&&sample_div_in==10_000_000)? 5_000_000:5_000_000;
                send_data <= (up_down)?{"timebase up",16'h0d0a}:{"timebase down",16'h0d0a};send_start <= 1'b1;                
                receive_data <= 0; end //时基调整器

                32'hFCFC_0D0A:begin
                trigger_level_in <= (up_down&&(trigger_level_in<12'd4068))? (trigger_level_in+40):
                                    ((~up_down)&&(trigger_level_in>12'd48))? (trigger_level_in-40):12'd2048;
                send_data <= (up_down)?{"triggerlevel up",16'h0d0a}:{"triggerlevel down",16'h0d0a};send_start <= 1'b1; 
                receive_data <= 0; end //触发电平调整

                32'hECEC_0D0A:begin
                acq_mode <= ~acq_mode;
                send_data <= (acq_mode)?{"trigger mode",16'h0d0a}:{"free mode",16'h0d0a};send_start <= 1'b1; 
                receive_data <= 0; end //0 = 触发采集, 1 = 自由采集

                32'hEDED_0D0A:begin
                edge_sel <= ~edge_sel;
                send_data <= (edge_sel)?{"up trigger",16'h0d0a}:{"down trigger",16'h0d0a};send_start <= 1'b1; 
                receive_data <= 0; end //0 = 上升沿触发, 1 = 下降沿触发

                32'hCACA_0D0A:begin
                trig_mode <= receive_data[17:16];
                send_data <= {"trigger source set",16'h0d0a};send_start <= 1'b1;
                receive_data <= 0; end // 00:ch1, 01:ch2, 10:any

                32'hCDCA_0D0A:begin
                gain_offset_change <= receive_data[23:16];
                send_data <= {"gain offset set",16'h0d0a};send_start <= 1'b1;
                receive_data <= 0; end//{ch1_gain_change,ch2_gain_change,ch1_offset_change,ch2_offset_change}

                32'hCBCA_0D0A:begin
                fftspring_on <= ~fftspring_on;
                send_data <= (fftspring_on)?{"fftspring off",16'h0d0a}:{"fftspring on",16'h0d0a};send_start <= 1'b1;
                receive_data <= 0; end//fft瀑布图开关

                default:begin
                send_start <= 1'b0;  gain_offset_change <= 8'd0;
                end     
            endcase
    end
end

endmodule