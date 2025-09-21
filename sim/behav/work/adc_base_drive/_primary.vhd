library verilog;
use verilog.vl_types.all;
entity adc_base_drive is
    generic(
        ADC_BASE_WIDTH  : integer := 12
    );
    port(
        sys_clk_50M     : in     vl_logic;
        rst_n           : in     vl_logic;
        adc_mode_select : in     vl_logic;
        adc_base_db1    : in     vl_logic_vector;
        adc_base_db2    : in     vl_logic_vector;
        adc_base_data1  : out    vl_logic_vector;
        adc_base_data2  : out    vl_logic_vector;
        adc_interleave_data: out    vl_logic_vector;
        adc_base_clk1   : out    vl_logic;
        adc_base_clk2   : out    vl_logic;
        adc_interleave_clk: out    vl_logic
    );
    attribute mti_svvh_generic_type : integer;
    attribute mti_svvh_generic_type of ADC_BASE_WIDTH : constant is 1;
end adc_base_drive;
