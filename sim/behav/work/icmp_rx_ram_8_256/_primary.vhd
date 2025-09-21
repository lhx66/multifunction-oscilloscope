library verilog;
use verilog.vl_types.all;
entity icmp_rx_ram_8_256 is
    port(
        wr_data         : in     vl_logic_vector(7 downto 0);
        wr_addr         : in     vl_logic_vector(10 downto 0);
        wr_en           : in     vl_logic;
        wr_clk          : in     vl_logic;
        wr_rst          : in     vl_logic;
        rd_data         : out    vl_logic_vector(7 downto 0);
        rd_addr         : in     vl_logic_vector(10 downto 0);
        rd_clk          : in     vl_logic;
        rd_rst          : in     vl_logic
    );
end icmp_rx_ram_8_256;
