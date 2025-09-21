library verilog;
use verilog.vl_types.all;
entity ipsxe_fir_cross_sync_v1_0 is
    generic(
        RST_CNTR_WIDTH  : integer := 16;
        RST_CNTR_VALUE  : vl_logic_vector(0 to 15) := (Hi1, Hi1, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0)
    );
    port(
        clk             : in     vl_logic;
        rstn_in         : in     vl_logic;
        rstn_out        : out    vl_logic
    );
    attribute mti_svvh_generic_type : integer;
    attribute mti_svvh_generic_type of RST_CNTR_WIDTH : constant is 1;
    attribute mti_svvh_generic_type of RST_CNTR_VALUE : constant is 1;
end ipsxe_fir_cross_sync_v1_0;
