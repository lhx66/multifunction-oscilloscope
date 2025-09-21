library verilog;
use verilog.vl_types.all;
entity LOGO_ROM is
    port(
        addr            : in     vl_logic_vector(12 downto 0);
        rd_data         : out    vl_logic_vector(23 downto 0);
        clk             : in     vl_logic;
        rst             : in     vl_logic
    );
end LOGO_ROM;
