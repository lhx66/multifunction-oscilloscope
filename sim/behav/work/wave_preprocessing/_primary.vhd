library verilog;
use verilog.vl_types.all;
entity wave_preprocessing is
    generic(
        DATA_W          : integer := 12
    );
    port(
        sys_clk_50m     : in     vl_logic;
        sys_rst_n       : in     vl_logic;
        ch1_initial_data: in     vl_logic_vector;
        ch2_initial_data: in     vl_logic_vector;
        ch1_gain_change : in     vl_logic_vector(1 downto 0);
        ch2_gain_change : in     vl_logic_vector(1 downto 0);
        ch1_offset_change: in     vl_logic_vector(1 downto 0);
        ch2_offset_change: in     vl_logic_vector(1 downto 0);
        ch1_display_data: out    vl_logic_vector;
        ch2_display_data: out    vl_logic_vector;
        ch1_gain_level_out: out    vl_logic_vector(4 downto 0);
        ch2_gain_level_out: out    vl_logic_vector(4 downto 0);
        ch1_offset_level_out: out    vl_logic_vector(9 downto 0);
        ch2_offset_level_out: out    vl_logic_vector(9 downto 0)
    );
    attribute mti_svvh_generic_type : integer;
    attribute mti_svvh_generic_type of DATA_W : constant is 2;
end wave_preprocessing;
