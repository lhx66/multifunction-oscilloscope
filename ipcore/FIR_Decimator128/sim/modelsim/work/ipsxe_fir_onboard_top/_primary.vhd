library verilog;
use verilog.vl_types.all;
entity ipsxe_fir_onboard_top is
    port(
        i_clk           : in     vl_logic;
        i_rstn          : in     vl_logic;
        o_chk_err       : out    vl_logic;
        o_chk_over      : out    vl_logic;
        o_signal        : out    vl_logic
    );
end ipsxe_fir_onboard_top;
