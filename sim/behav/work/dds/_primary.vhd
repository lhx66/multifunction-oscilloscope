library verilog;
use verilog.vl_types.all;
entity dds is
    generic(
        CNT_MAX         : vl_logic_vector(0 to 19) := (Hi1, Hi1, Hi1, Hi0, Hi1, Hi0, Hi0, Hi0, Hi0, Hi1, Hi0, Hi0, Hi1, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0)
    );
    port(
        sys_clk         : in     vl_logic;
        sys_rst_n       : in     vl_logic;
        key_wave        : in     vl_logic;
        key_freq        : in     vl_logic;
        da_clk          : out    vl_logic;
        da_data         : out    vl_logic_vector(11 downto 0)
    );
    attribute mti_svvh_generic_type : integer;
    attribute mti_svvh_generic_type of CNT_MAX : constant is 1;
end dds;
