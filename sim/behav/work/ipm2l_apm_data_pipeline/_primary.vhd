library verilog;
use verilog.vl_types.all;
entity ipm2l_apm_data_pipeline is
    generic(
        DATA_WIDTH      : integer := 25
    );
    port(
        din             : in     vl_logic_vector;
        addr            : in     vl_logic_vector(3 downto 0);
        clk             : in     vl_logic;
        rst             : in     vl_logic;
        en              : in     vl_logic;
        dout            : out    vl_logic_vector
    );
    attribute mti_svvh_generic_type : integer;
    attribute mti_svvh_generic_type of DATA_WIDTH : constant is 1;
end ipm2l_apm_data_pipeline;
