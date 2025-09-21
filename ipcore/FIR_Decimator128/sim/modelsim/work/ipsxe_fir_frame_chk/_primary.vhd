library verilog;
use verilog.vl_types.all;
entity ipsxe_fir_frame_chk is
    generic(
        DATA_WIDTH      : integer := 48;
        FILTER_TYPE     : string  := "Single Rate";
        COEF_STRUCTURE  : string  := "Asymmetric";
        DECIMATOR_RATE  : integer := 2;
        INTERPOLATOR_RATE: integer := 2
    );
    port(
        i_clk           : in     vl_logic;
        i_rstn          : in     vl_logic;
        i_axi4s_data_tvalid: in     vl_logic;
        i_axi4s_data_tdata: in     vl_logic_vector;
        i_axi4s_data_tlast: in     vl_logic;
        o_chk_over      : out    vl_logic;
        o_chk_err       : out    vl_logic
    );
    attribute mti_svvh_generic_type : integer;
    attribute mti_svvh_generic_type of DATA_WIDTH : constant is 1;
    attribute mti_svvh_generic_type of FILTER_TYPE : constant is 1;
    attribute mti_svvh_generic_type of COEF_STRUCTURE : constant is 1;
    attribute mti_svvh_generic_type of DECIMATOR_RATE : constant is 1;
    attribute mti_svvh_generic_type of INTERPOLATOR_RATE : constant is 1;
end ipsxe_fir_frame_chk;
