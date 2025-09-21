library verilog;
use verilog.vl_types.all;
entity ram_adc_data_to_display is
    port(
        wr_data         : in     vl_logic_vector(23 downto 0);
        wr_addr         : in     vl_logic_vector(10 downto 0);
        wr_en           : in     vl_logic;
        wr_clk          : in     vl_logic;
        wr_rst          : in     vl_logic;
        rd_data         : out    vl_logic_vector(23 downto 0);
        rd_addr         : in     vl_logic_vector(10 downto 0);
        rd_clk          : in     vl_logic;
        rd_rst          : in     vl_logic
    );
end ram_adc_data_to_display;
