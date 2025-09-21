library verilog;
use verilog.vl_types.all;
entity ipm2l_rom_v1_8_colormap_table_rom is
    generic(
        c_CAS_MODE      : string  := "18K";
        c_ADDR_WIDTH    : integer := 10;
        c_DATA_WIDTH    : integer := 32;
        c_OUTPUT_REG    : integer := 0;
        c_FAB_REG       : integer := 0;
        c_RD_OCE_EN     : integer := 0;
        c_CLK_EN        : integer := 0;
        c_ADDR_STROBE_EN: integer := 0;
        c_RESET_TYPE    : string  := "ASYNC_RESET";
        c_POWER_OPT     : integer := 0;
        c_CLK_OR_POL_INV: integer := 0;
        c_INIT_FILE     : string  := "NONE";
        c_INIT_FORMAT   : string  := "BIN"
    );
    port(
        addr            : in     vl_logic_vector;
        rd_data         : out    vl_logic_vector;
        clk             : in     vl_logic;
        clk_en          : in     vl_logic;
        addr_strobe     : in     vl_logic;
        rst             : in     vl_logic;
        rd_oce          : in     vl_logic
    );
    attribute mti_svvh_generic_type : integer;
    attribute mti_svvh_generic_type of c_CAS_MODE : constant is 1;
    attribute mti_svvh_generic_type of c_ADDR_WIDTH : constant is 1;
    attribute mti_svvh_generic_type of c_DATA_WIDTH : constant is 1;
    attribute mti_svvh_generic_type of c_OUTPUT_REG : constant is 1;
    attribute mti_svvh_generic_type of c_FAB_REG : constant is 1;
    attribute mti_svvh_generic_type of c_RD_OCE_EN : constant is 1;
    attribute mti_svvh_generic_type of c_CLK_EN : constant is 1;
    attribute mti_svvh_generic_type of c_ADDR_STROBE_EN : constant is 1;
    attribute mti_svvh_generic_type of c_RESET_TYPE : constant is 1;
    attribute mti_svvh_generic_type of c_POWER_OPT : constant is 1;
    attribute mti_svvh_generic_type of c_CLK_OR_POL_INV : constant is 1;
    attribute mti_svvh_generic_type of c_INIT_FILE : constant is 1;
    attribute mti_svvh_generic_type of c_INIT_FORMAT : constant is 1;
end ipm2l_rom_v1_8_colormap_table_rom;
