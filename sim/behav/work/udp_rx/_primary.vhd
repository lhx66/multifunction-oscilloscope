library verilog;
use verilog.vl_types.all;
entity udp_rx is
    generic(
        LOCAL_PORT      : vl_logic_vector(0 to 15) := (Hi1, Hi1, Hi1, Hi1, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0)
    );
    port(
        clk             : in     vl_logic;
        rstn            : in     vl_logic;
        udp_rx_data     : in     vl_logic_vector(7 downto 0);
        udp_rx_req      : in     vl_logic;
        ip_checksum_error: in     vl_logic;
        ip_addr_check_error: in     vl_logic;
        udp_rec_rdata   : out    vl_logic_vector(7 downto 0);
        udp_rec_data_length: out    vl_logic_vector(15 downto 0);
        udp_rec_data_valid: out    vl_logic
    );
    attribute mti_svvh_generic_type : integer;
    attribute mti_svvh_generic_type of LOCAL_PORT : constant is 1;
end udp_rx;
