library verilog;
use verilog.vl_types.all;
entity colormap_table_rom is
    port(
        addr            : in     vl_logic_vector(7 downto 0);
        rd_data         : out    vl_logic_vector(23 downto 0);
        clk             : in     vl_logic;
        rst             : in     vl_logic
    );
end colormap_table_rom;
