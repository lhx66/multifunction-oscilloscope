library verilog;
use verilog.vl_types.all;
entity cordic_sin_cos is
    generic(
        PIPELINE        : integer := 16
    );
    port(
        clk             : in     vl_logic;
        rst_n           : in     vl_logic;
        angle           : in     vl_logic_vector(31 downto 0);
        pre_vaild       : in     vl_logic;
        sin             : out    vl_logic_vector(31 downto 0);
        cos             : out    vl_logic_vector(31 downto 0);
        post_vaild      : out    vl_logic
    );
    attribute mti_svvh_generic_type : integer;
    attribute mti_svvh_generic_type of PIPELINE : constant is 1;
end cordic_sin_cos;
