library verilog;
use verilog.vl_types.all;
entity adc_data_send_to_display is
    generic(
        DATA_W          : integer := 12;
        COLUMNS         : integer := 1024;
        RAM_OUTPUT_LATENCY: integer := 1;
        TRIG_HYST       : integer := 0;
        TRIG_DEBOUNCE   : integer := 1
    );
    port(
        sys_rst_n       : in     vl_logic;
        adc_clk         : in     vl_logic;
        adc_sample_in1  : in     vl_logic_vector;
        adc_sample_in2  : in     vl_logic_vector;
        sample_div_in   : in     vl_logic_vector(31 downto 0);
        trigger_level_in: in     vl_logic_vector;
        acq_mode        : in     vl_logic;
        trig_en         : in     vl_logic;
        edge_sel        : in     vl_logic;
        auto_trig_en    : in     vl_logic;
        trig_mode       : in     vl_logic_vector(1 downto 0);
        dpram_rd_clk    : in     vl_logic;
        hdmi_x          : in     vl_logic_vector;
        frame_start     : in     vl_logic;
        display_data1   : out    vl_logic_vector;
        display_data2   : out    vl_logic_vector
    );
    attribute mti_svvh_generic_type : integer;
    attribute mti_svvh_generic_type of DATA_W : constant is 2;
    attribute mti_svvh_generic_type of COLUMNS : constant is 2;
    attribute mti_svvh_generic_type of RAM_OUTPUT_LATENCY : constant is 2;
    attribute mti_svvh_generic_type of TRIG_HYST : constant is 2;
    attribute mti_svvh_generic_type of TRIG_DEBOUNCE : constant is 2;
end adc_data_send_to_display;
