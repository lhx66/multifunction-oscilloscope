library verilog;
use verilog.vl_types.all;
entity FS_datatodisplay is
    generic(
        FFT_SIZE        : integer := 512;
        BIN_IDX_W       : integer := 9;
        FRAME_COUNT     : integer := 64;
        FRAME_IDX_W     : integer := 6;
        ADDR_W          : vl_notype;
        MAG_SHIFT       : integer := 8
    );
    port(
        sys_clk         : in     vl_logic;
        sys_rst_n       : in     vl_logic;
        i_fft_data_tdata: in     vl_logic_vector(31 downto 0);
        i_fft_data_tvalid: in     vl_logic;
        i_fft_data_tlast: in     vl_logic;
        i_aclk          : in     vl_logic;
        rd_addr_in      : in     vl_logic_vector;
        rd_clk          : in     vl_logic;
        rd_data_out     : out    vl_logic_vector(23 downto 0);
        out_rgb_data    : out    vl_logic_vector(23 downto 0);
        out_rgb_valid   : out    vl_logic;
        o_fft_input_ready: out    vl_logic
    );
    attribute mti_svvh_generic_type : integer;
    attribute mti_svvh_generic_type of FFT_SIZE : constant is 1;
    attribute mti_svvh_generic_type of BIN_IDX_W : constant is 1;
    attribute mti_svvh_generic_type of FRAME_COUNT : constant is 1;
    attribute mti_svvh_generic_type of FRAME_IDX_W : constant is 1;
    attribute mti_svvh_generic_type of ADDR_W : constant is 3;
    attribute mti_svvh_generic_type of MAG_SHIFT : constant is 1;
end FS_datatodisplay;
