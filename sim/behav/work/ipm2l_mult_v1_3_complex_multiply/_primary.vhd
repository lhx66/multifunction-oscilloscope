library verilog;
use verilog.vl_types.all;
entity ipm2l_mult_v1_3_complex_multiply is
    generic(
        ASIZE           : integer := 54;
        BSIZE           : integer := 27;
        PSIZE           : vl_notype;
        A_SIGNED        : integer := 0;
        B_SIGNED        : integer := 0;
        OPTIMAL_TIMING  : integer := 0;
        INREG_EN        : integer := 0;
        PIPEREG_EN_1    : integer := 0;
        PIPEREG_EN_2    : integer := 0;
        PIPEREG_EN_3    : integer := 0;
        OUTREG_EN       : integer := 0;
        PIPE_STATUS     : integer := 3;
        ADVANCED_BOOL   : integer := 0;
        GRS_EN          : string  := "FALSE";
        ASYNC_RST       : integer := 1
    );
    port(
        ce              : in     vl_logic;
        rst             : in     vl_logic;
        clk             : in     vl_logic;
        a               : in     vl_logic_vector;
        b               : in     vl_logic_vector;
        p               : out    vl_logic_vector
    );
    attribute mti_svvh_generic_type : integer;
    attribute mti_svvh_generic_type of ASIZE : constant is 1;
    attribute mti_svvh_generic_type of BSIZE : constant is 1;
    attribute mti_svvh_generic_type of PSIZE : constant is 3;
    attribute mti_svvh_generic_type of A_SIGNED : constant is 1;
    attribute mti_svvh_generic_type of B_SIGNED : constant is 1;
    attribute mti_svvh_generic_type of OPTIMAL_TIMING : constant is 1;
    attribute mti_svvh_generic_type of INREG_EN : constant is 1;
    attribute mti_svvh_generic_type of PIPEREG_EN_1 : constant is 1;
    attribute mti_svvh_generic_type of PIPEREG_EN_2 : constant is 1;
    attribute mti_svvh_generic_type of PIPEREG_EN_3 : constant is 1;
    attribute mti_svvh_generic_type of OUTREG_EN : constant is 1;
    attribute mti_svvh_generic_type of PIPE_STATUS : constant is 1;
    attribute mti_svvh_generic_type of ADVANCED_BOOL : constant is 1;
    attribute mti_svvh_generic_type of GRS_EN : constant is 1;
    attribute mti_svvh_generic_type of ASYNC_RST : constant is 1;
end ipm2l_mult_v1_3_complex_multiply;
