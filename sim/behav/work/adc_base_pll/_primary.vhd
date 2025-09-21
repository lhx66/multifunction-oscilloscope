library verilog;
use verilog.vl_types.all;
entity adc_base_pll is
    port(
        clkout0         : out    vl_logic;
        clkout1         : out    vl_logic;
        clkout2         : out    vl_logic;
        clkin1          : in     vl_logic;
        lock            : out    vl_logic
    );
end adc_base_pll;
