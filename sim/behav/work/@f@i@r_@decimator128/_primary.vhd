library verilog;
use verilog.vl_types.all;
entity FIR_Decimator128 is
    port(
        i_clk           : in     vl_logic;
        i_rstn          : in     vl_logic;
        i_axi4s_data_tdata: in     vl_logic_vector(47 downto 0);
        i_axi4s_data_tlast: in     vl_logic;
        o_axi4s_data_tready: out    vl_logic;
        i_axi4s_data_tvalid: in     vl_logic;
        o_axi4s_data_tdata: out    vl_logic_vector(71 downto 0);
        o_axi4s_data_tlast: out    vl_logic;
        i_axi4s_data_tready: in     vl_logic;
        o_axi4s_data_tvalid: out    vl_logic
    );
end FIR_Decimator128;
