library verilog;
use verilog.vl_types.all;
entity udp_layer is
    generic(
        LOCAL_PORT_NUM  : vl_logic_vector(0 to 15) := (Hi1, Hi1, Hi1, Hi1, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0)
    );
    port(
        udp_send_clk    : in     vl_logic;
        rstn            : in     vl_logic;
        app_data_in_valid: in     vl_logic;
        app_data_in     : in     vl_logic_vector(7 downto 0);
        app_data_length : in     vl_logic_vector(15 downto 0);
        udp_dest_port   : in     vl_logic_vector(15 downto 0);
        app_data_request: in     vl_logic;
        udp_send_ready  : out    vl_logic;
        udp_send_ack    : out    vl_logic;
        ip_send_ready   : in     vl_logic;
        ip_send_ack     : in     vl_logic;
        udp_send_request: out    vl_logic;
        udp_data_out_valid: out    vl_logic;
        udp_data_out    : out    vl_logic_vector(7 downto 0);
        udp_packet_length: out    vl_logic_vector(15 downto 0);
        udp_rx_data     : in     vl_logic_vector(7 downto 0);
        udp_rx_req      : in     vl_logic;
        ip_checksum_error: in     vl_logic;
        ip_addr_check_error: in     vl_logic;
        udp_rec_rdata   : out    vl_logic_vector(7 downto 0);
        udp_rec_data_length: out    vl_logic_vector(15 downto 0);
        udp_rec_data_valid: out    vl_logic
    );
    attribute mti_svvh_generic_type : integer;
    attribute mti_svvh_generic_type of LOCAL_PORT_NUM : constant is 1;
end udp_layer;
