library verilog;
use verilog.vl_types.all;
entity da_wave_send is
    generic(
        sine_wave_addr  : vl_logic_vector(0 to 8) := (Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0);
        square_wave_addr: vl_logic_vector(0 to 8) := (Hi0, Hi0, Hi1, Hi1, Hi0, Hi0, Hi1, Hi0, Hi0);
        triangle_wave_addr: vl_logic_vector(0 to 8) := (Hi0, Hi1, Hi1, Hi0, Hi0, Hi1, Hi0, Hi0, Hi0);
        sawtooth_wave_addr: vl_logic_vector(0 to 8) := (Hi1, Hi0, Hi0, Hi1, Hi0, Hi1, Hi1, Hi0, Hi0);
        FREQ_ADJ0       : vl_logic_vector(0 to 7) := (Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0);
        FREQ_ADJ1       : vl_logic_vector(0 to 7) := (Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi1);
        FREQ_ADJ2       : vl_logic_vector(0 to 7) := (Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi1, Hi1);
        FREQ_ADJ3       : vl_logic_vector(0 to 7) := (Hi0, Hi0, Hi0, Hi0, Hi0, Hi1, Hi1, Hi1)
    );
    port(
        clk             : in     vl_logic;
        rst_n           : in     vl_logic;
        key_wave_filter : in     vl_logic;
        key_freq_filter : in     vl_logic;
        rd_data         : in     vl_logic_vector(7 downto 0);
        rd_addr         : out    vl_logic_vector(8 downto 0);
        da_clk          : out    vl_logic;
        da_data         : out    vl_logic_vector(7 downto 0)
    );
    attribute mti_svvh_generic_type : integer;
    attribute mti_svvh_generic_type of sine_wave_addr : constant is 1;
    attribute mti_svvh_generic_type of square_wave_addr : constant is 1;
    attribute mti_svvh_generic_type of triangle_wave_addr : constant is 1;
    attribute mti_svvh_generic_type of sawtooth_wave_addr : constant is 1;
    attribute mti_svvh_generic_type of FREQ_ADJ0 : constant is 1;
    attribute mti_svvh_generic_type of FREQ_ADJ1 : constant is 1;
    attribute mti_svvh_generic_type of FREQ_ADJ2 : constant is 1;
    attribute mti_svvh_generic_type of FREQ_ADJ3 : constant is 1;
end da_wave_send;
