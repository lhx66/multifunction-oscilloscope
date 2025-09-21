library verilog;
use verilog.vl_types.all;
entity complex_multiply is
    port(
        a               : in     vl_logic_vector(11 downto 0);
        b               : in     vl_logic_vector(31 downto 0);
        clk             : in     vl_logic;
        rst             : in     vl_logic;
        ce              : in     vl_logic;
        p               : out    vl_logic_vector(43 downto 0)
    );
end complex_multiply;
