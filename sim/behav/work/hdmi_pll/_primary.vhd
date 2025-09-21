library verilog;
use verilog.vl_types.all;
entity hdmi_pll is
    port(
        clkout0         : out    vl_logic;
        clkin1          : in     vl_logic;
        lock            : out    vl_logic
    );
end hdmi_pll;
