library verilog;
use verilog.vl_types.all;
entity crc32_gen is
    port(
        clk             : in     vl_logic;
        rstn            : in     vl_logic;
        crc32_init      : in     vl_logic;
        crc32_en        : in     vl_logic;
        crc_read        : in     vl_logic;
        data            : in     vl_logic_vector(7 downto 0);
        crc_out         : out    vl_logic_vector(7 downto 0)
    );
end crc32_gen;
