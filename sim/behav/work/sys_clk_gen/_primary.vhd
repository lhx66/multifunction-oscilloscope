library verilog;
use verilog.vl_types.all;
entity sys_clk_gen is
    port(
        clkout0         : out    vl_logic;
        clkin1          : in     vl_logic;
        lock            : out    vl_logic
    );
end sys_clk_gen;
