library verilog;
use verilog.vl_types.all;
entity display_top is
    generic(
        ADC_BASE_WIDTH  : integer := 12
    );
    port(
        sys_clk         : in     vl_logic;
        sys_rst_n       : in     vl_logic;
        adc_base_data1  : in     vl_logic_vector;
        adc_base_data2  : in     vl_logic_vector;
        adc_base_clk    : in     vl_logic;
        sample_div_in   : in     vl_logic_vector(31 downto 0);
        trigger_level_in: in     vl_logic_vector(11 downto 0);
        acq_mode        : in     vl_logic;
        edge_sel        : in     vl_logic;
        trig_mode       : in     vl_logic_vector(1 downto 0);
        fftspring_on    : in     vl_logic;
        ch1_gain_change : in     vl_logic_vector(1 downto 0);
        ch2_gain_change : in     vl_logic_vector(1 downto 0);
        ch1_offset_change: in     vl_logic_vector(1 downto 0);
        ch2_offset_change: in     vl_logic_vector(1 downto 0);
        rstn_out        : out    vl_logic;
        hd_scl          : out    vl_logic;
        hd_sda          : inout  vl_logic;
        led_int         : out    vl_logic;
        pixclk_out      : out    vl_logic;
        vs_out          : out    vl_logic;
        hs_out          : out    vl_logic;
        de_out          : out    vl_logic;
        r_out           : out    vl_logic_vector(7 downto 0);
        g_out           : out    vl_logic_vector(7 downto 0);
        b_out           : out    vl_logic_vector(7 downto 0)
    );
    attribute mti_svvh_generic_type : integer;
    attribute mti_svvh_generic_type of ADC_BASE_WIDTH : constant is 1;
end display_top;
