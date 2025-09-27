

/////////////////////////////////////////////////////////////////////////////
//
// Copyright (c) 2014 PANGO MICROSYSTEMS, INC
// ALL RIGHTS REVERVED.
//
// THE SOURCE CODE CONTAINED HEREIN IS PROPRIETARY TO PANGO MICROSYSTEMS, INC.
// IT SHALL NOT BE REPRODUCED OR DISCLOSED IN WHOLE OR IN PART OR USED BY
// PARTIES WITHOUT WRITTEN AUTHORIZATION FROM THE OWNER.
//
//////////////////////////////////////////////////////////////////////////////
//
// Library:
// Filename:TB adder44_tb.v
//////////////////////////////////////////////////////////////////////////////

`timescale 1ns/1ns

module adder44_tb();

localparam  T_CLK_PERIOD       = 10     ;       //clock a half perid
localparam  T_RST_TIME         = 200    ;       //reset time
localparam  T_SIM_TIME         = 100000 ;       //simulation time


localparam ZSIZE = 28 ; //@IPC int 2,240

localparam PSIZE = 96 ; //@IPC enum 24,48,96,144,192,240,288

localparam Z_SIGNED = 1 ; //@IPC enum 0,1

localparam ASYNC_RST = 1 ; //@IPC enum 0,1

localparam OPTIMAL_TIMING = 0 ; //@IPC enum 0,1

localparam INREG_EN = 1 ; //@IPC enum 0,1

localparam ACC_ADDSUB_OP = 0 ; //@IPC bool

localparam DYN_ACC_ADDSUB_OP = 0 ; //@IPC bool

localparam DYN_ACC_INIT = 0 ; //@IPC bool

localparam [PSIZE-1:0] ACC_INIT_VALUE = 96'h0 ; //@IPC string

//tmp variable for ipc purpose

localparam PIPE_STATUS = 2 ; //@IPC enum 0,1

localparam ASYNC_RST_BOOL = 1 ; //@IPC bool

localparam OPTIMAL_TIMING_BOOL = 0 ; //@IPC bool

localparam ZSIZE_SIGNED  = (Z_SIGNED == 1) ? ZSIZE : (ZSIZE + 1);
//end of tmp variable

// variable declaration
reg                 clk;
reg                 rst;
reg                 ce;
reg  [ZSIZE-1:0]    z;
wire [PSIZE-1:0]    p;
reg  [PSIZE-1:0]    p_acc;
wire [PSIZE-1:0]    p_check;

reg  [PSIZE-1:0]    acc_init;
reg                 acc_addsub;

reg  [9:0]          reload_cunt;
wire                reload;
reg                 reload_ff1;
wire                reload_inreg;

wire [287:0]        z_ext;
reg  [287:0]        z_ext_ff;
wire [287:0]        z_inreg;

wire [PSIZE-1:0]    acc_init_comb;
reg  [PSIZE-1:0]    acc_init_comb_ff1;
wire [PSIZE-1:0]    acc_init_inreg;

wire                acc_addsub_opcede;
reg                 acc_addsub_opcede_ff1;
wire                acc_addsub_inreg;

wire [287:0]        random_num;
 
reg                 pass;

initial
begin
    clk = 1'b1;
    rst = 1'b1;
    #T_RST_TIME
    rst = 1'b0;
end

always #T_CLK_PERIOD clk = ~clk;

GTP_GRS   GRS_INST( .GRS_N(1'b1) );

assign random_num =  {$random,$random,$random,$random,$random,$random,$random,$random,$random};

always@(negedge clk or posedge rst)
begin
    if(rst)
        ce <= 1'b1;
    else
        ce <= $random;
end

always@(posedge clk or posedge rst)
begin
    if (rst)
    begin
        z <= {ZSIZE{1'b0}};
        acc_addsub <= 1'b0;
        acc_init <= {PSIZE{1'b0}};
    end
    else
    begin
        z <= random_num[ZSIZE-1:0];
        acc_addsub <= $random;
        acc_init <= random_num[PSIZE-1:0];
    end
end

//z
assign z_ext = {{(288-ZSIZE){z[ZSIZE-1]&&Z_SIGNED}},z[ZSIZE-1:0]};

always@(posedge clk or posedge rst)
begin
    if(rst)
        z_ext_ff <= 288'b0;
    else if(ce)
        z_ext_ff <= z_ext;
end
assign z_inreg = (INREG_EN == 1) ? z_ext_ff : z_ext ;

//reload
always@(negedge clk or posedge rst)
begin
    if(rst)
        reload_cunt <= 9'b0;
    else
        reload_cunt <= reload_cunt + 9'b1;
end

assign reload = reload_cunt[9];

always@(posedge clk or posedge rst)
begin
    if(rst)
        reload_ff1 <= 1'b0;
    else if(ce)
        reload_ff1 <= reload;
end

assign reload_inreg = (INREG_EN == 1) ? reload_ff1 : reload ;

//acc_init
assign acc_init_comb =  (DYN_ACC_INIT == 1) ? acc_init : ACC_INIT_VALUE ;

always@(posedge clk or posedge rst)
begin
    if (rst)
        acc_init_comb_ff1 <= {PSIZE{1'b0}};
    else if(ce)
        acc_init_comb_ff1 <= acc_init_comb;
end

assign acc_init_inreg = (INREG_EN == 1 ) ? acc_init_comb_ff1 : acc_init_comb ;

//acc_addsub
assign acc_addsub_opcede = (ZSIZE_SIGNED <= 48) ? ((DYN_ACC_ADDSUB_OP == 1) ? acc_addsub : ACC_ADDSUB_OP) : 1'b0;

always@(posedge clk or posedge rst)
begin
    if(rst)
        acc_addsub_opcede_ff1 <= 1'b0;
    else if(ce)
        acc_addsub_opcede_ff1 <= acc_addsub_opcede;
end

assign acc_addsub_inreg = (INREG_EN == 1 ) ? acc_addsub_opcede_ff1 : acc_addsub_opcede ;


always @(posedge clk or posedge rst)
begin
    if (rst)
        p_acc   <= 288'b0;
    else if(ce)
    begin
        if (reload_inreg)
            p_acc <= acc_init_inreg;
        else if (acc_addsub_inreg)
            p_acc <= p_acc - z_inreg;
        else
            p_acc <= p_acc + z_inreg;
    end
end

assign p_check = p_acc;

integer  result_fid;
initial
begin
    $display("Simulation Starts ...\n");
    result_fid = $fopen ("sim_results.log","a");
    #T_SIM_TIME;
    $display("Simulation is done.\n");
    if (pass == 1)
        $display("Simulation Success!\n");
    else
        $display("Simulation Failed!\n");
    $finish;
end

always @(posedge clk or posedge rst)
begin
    if(rst)
        pass <= 1'b1;
    else if ( p_check !== p)
    begin
        $fdisplay(result_fid, "err_chk=1");
        $display("acc error! acc data = %h, product = %h",p_check,p);
        pass <= 1'b0;
    end
end

//***************************************************************** DUT  INST ********************************************************************************
adder44  U_adder44
(
    .ce         ( ce        ),
    .rst        ( rst       ),
    .clk        ( clk       ),
    .z          ( z         ),

    .reload     (reload     ),
    .p          (p          )
);
 endmodule
