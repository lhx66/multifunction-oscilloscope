library verilog;
use verilog.vl_types.all;
entity phase_diff is
    generic(
        sample_rate     : integer := 65000000
    );
    port(
        rst_n           : in     vl_logic;
        data_clk        : in     vl_logic;
        data1           : in     vl_logic_vector(11 downto 0);
        data2           : in     vl_logic_vector(11 downto 0);
        freq_hz         : in     vl_logic_vector(31 downto 0);
        phasediff       : out    vl_logic_vector(31 downto 0);
        phasediff_valid_o: out    vl_logic
    );
    attribute mti_svvh_generic_type : integer;
    attribute mti_svvh_generic_type of sample_rate : constant is 2;
end phase_diff;
