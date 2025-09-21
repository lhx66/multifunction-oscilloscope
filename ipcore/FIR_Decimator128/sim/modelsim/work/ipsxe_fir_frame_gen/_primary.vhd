library verilog;
use verilog.vl_types.all;
entity ipsxe_fir_frame_gen is
    generic(
        INPUT_WIDTH     : integer := 25;
        COEF_WIDTH      : integer := 18;
        CFG_WIDTH       : integer := 8;
        COEF_SUM        : integer := 16
    );
    port(
        i_clk           : in     vl_logic;
        i_rstn          : in     vl_logic;
        o_axi4s_data_tdata: out    vl_logic_vector;
        o_axi4s_data_tlast: out    vl_logic;
        i_axi4s_data_tready: in     vl_logic;
        o_axi4s_data_tvalid: out    vl_logic;
        o_axi4s_reload_tdata: out    vl_logic_vector;
        o_axi4s_reload_tlast: out    vl_logic;
        i_axi4s_reload_tready: in     vl_logic;
        o_axi4s_reload_tvalid: out    vl_logic;
        o_axi4s_cfg_tdata: out    vl_logic_vector;
        i_axi4s_cfg_tready: in     vl_logic;
        o_axi4s_cfg_tvalid: out    vl_logic
    );
    attribute mti_svvh_generic_type : integer;
    attribute mti_svvh_generic_type of INPUT_WIDTH : constant is 1;
    attribute mti_svvh_generic_type of COEF_WIDTH : constant is 1;
    attribute mti_svvh_generic_type of CFG_WIDTH : constant is 1;
    attribute mti_svvh_generic_type of COEF_SUM : constant is 1;
end ipsxe_fir_frame_gen;
