library verilog;
use verilog.vl_types.all;
entity rom_400x8b is
    port(
        addr            : in     vl_logic_vector(8 downto 0);
        rd_data         : out    vl_logic_vector(7 downto 0);
        clk             : in     vl_logic;
        rst             : in     vl_logic
    );
end rom_400x8b;
