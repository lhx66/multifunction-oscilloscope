

//////////////////////////////////////////////////////////////////////////////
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
// Filename:adder44.v                 
//////////////////////////////////////////////////////////////////////////////
`timescale 1ns/1ns
module adder44
( 
     ce         ,
     rst        ,
     clk        ,
     z          ,

     reload     ,
     p
);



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

//end of tmp variable
 
localparam  GRS_EN       = "FALSE"        ;


input                ce                   ;
input                rst                  ;
input                clk                  ;
input  [ZSIZE-1:0]   z                    ;

input                reload               ;
output [PSIZE-1:0]   p                    ;

ipm2l_acc_v1_2_adder44
#(  
    .ZSIZE              ( ZSIZE             ),
    .PSIZE              ( PSIZE             ),
    .OPTIMAL_TIMING     ( OPTIMAL_TIMING    ),
    .INREG_EN           ( INREG_EN          ),     
    .GRS_EN             ( GRS_EN            ), 
    .Z_SIGNED           ( Z_SIGNED          ),    
    .ASYNC_RST          ( ASYNC_RST         ),     
    .ACC_INIT_VALUE     ( ACC_INIT_VALUE    ), 
    .DYN_ACC_INIT       ( DYN_ACC_INIT      ),
    .ACC_ADDSUB_OP      ( ACC_ADDSUB_OP     ),   
    .DYN_ACC_ADDSUB_OP  ( DYN_ACC_ADDSUB_OP ) 
) 
u_ipm2l_acc_adder44
(
    .ce         ( ce        ),
    .rst        ( rst       ),
    .clk        ( clk       ),
    .z          ( z         ),

    .acc_init   ( {PSIZE{1'b0}} ),   //@IPC show DYN_ACC_INIT

    .acc_addsub ( 1'b0      ),	 //@IPC show DYN_ACC_ADDSUB_OP

    .reload     ( reload    ),
    .p          ( p         )
);

endmodule
