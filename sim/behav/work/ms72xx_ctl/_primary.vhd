library verilog;
use verilog.vl_types.all;
entity ms72xx_ctl is
    port(
        clk             : in     vl_logic;
        rst_n           : in     vl_logic;
        init_over       : out    vl_logic;
        iic_scl         : out    vl_logic;
        iic_sda         : inout  vl_logic
    );
end ms72xx_ctl;
