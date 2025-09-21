library verilog;
use verilog.vl_types.all;
entity nco_cordic is
    generic(
        CLK_FREQ        : integer := 50000000
    );
    port(
        clk             : in     vl_logic;
        rst_n           : in     vl_logic;
        freq_hz         : in     vl_logic_vector(31 downto 0);
        enable          : in     vl_logic;
        sin             : out    vl_logic_vector(31 downto 0);
        cos             : out    vl_logic_vector(31 downto 0);
        post_vaild      : out    vl_logic
    );
    attribute mti_svvh_generic_type : integer;
    attribute mti_svvh_generic_type of CLK_FREQ : constant is 2;
end nco_cordic;
