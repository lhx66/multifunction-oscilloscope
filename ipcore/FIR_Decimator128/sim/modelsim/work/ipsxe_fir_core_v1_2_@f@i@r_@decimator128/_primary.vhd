library verilog;
use verilog.vl_types.all;
entity ipsxe_fir_core_v1_2_FIR_Decimator128 is
    generic(
        INPUT_WIDTH     : integer := 32;
        COEF_WIDTH      : integer := 24;
        COEF_SUM        : integer := 32;
        OUTPUT_WIDTH    : integer := 48;
        RELOAD_COEF     : integer := 0;
        OUTPUT_ROUNDING_MODE: string  := "Full Precision";
        DECIMATION_RATE : integer := 3;
        COEF_STRUCTURE  : string  := "Asymmetric"
    );
    port(
        i_clk           : in     vl_logic;
        i_rstn          : in     vl_logic;
        i_axi4s_data_tdata: in     vl_logic_vector;
        i_axi4s_data_tlast: in     vl_logic;
        o_axi4s_data_tready: out    vl_logic;
        i_axi4s_data_tvalid: in     vl_logic;
        o_axi4s_data_tdata: out    vl_logic_vector;
        o_axi4s_data_tlast: out    vl_logic;
        i_axi4s_data_tready: in     vl_logic;
        o_axi4s_data_tvalid: out    vl_logic
    );
    attribute mti_svvh_generic_type : integer;
    attribute mti_svvh_generic_type of INPUT_WIDTH : constant is 1;
    attribute mti_svvh_generic_type of COEF_WIDTH : constant is 1;
    attribute mti_svvh_generic_type of COEF_SUM : constant is 1;
    attribute mti_svvh_generic_type of OUTPUT_WIDTH : constant is 1;
    attribute mti_svvh_generic_type of RELOAD_COEF : constant is 1;
    attribute mti_svvh_generic_type of OUTPUT_ROUNDING_MODE : constant is 1;
    attribute mti_svvh_generic_type of DECIMATION_RATE : constant is 1;
    attribute mti_svvh_generic_type of COEF_STRUCTURE : constant is 1;
end ipsxe_fir_core_v1_2_FIR_Decimator128;
