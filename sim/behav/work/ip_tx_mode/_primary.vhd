library verilog;
use verilog.vl_types.all;
entity ip_tx_mode is
    generic(
        IDLE            : vl_logic_vector(0 to 4) := (Hi0, Hi0, Hi0, Hi0, Hi1);
        UDP_WAIT        : vl_logic_vector(0 to 4) := (Hi0, Hi0, Hi0, Hi1, Hi0);
        UDP             : vl_logic_vector(0 to 4) := (Hi0, Hi0, Hi1, Hi0, Hi0);
        ICMP_WAIT       : vl_logic_vector(0 to 4) := (Hi0, Hi1, Hi0, Hi0, Hi0);
        ICMP            : vl_logic_vector(0 to 4) := (Hi1, Hi0, Hi0, Hi0, Hi0)
    );
    port(
        clk             : in     vl_logic;
        rstn            : in     vl_logic;
        mac_send_end    : in     vl_logic;
        udp_tx_req      : in     vl_logic;
        udp_tx_ready    : in     vl_logic;
        udp_tx_data     : in     vl_logic_vector(7 downto 0);
        udp_send_data_length: in     vl_logic_vector(15 downto 0);
        udp_tx_ack      : out    vl_logic;
        icmp_tx_req     : in     vl_logic;
        icmp_tx_ready   : in     vl_logic;
        icmp_tx_data    : in     vl_logic_vector(7 downto 0);
        icmp_send_data_length: in     vl_logic_vector(15 downto 0);
        icmp_tx_ack     : out    vl_logic;
        ip_tx_ack       : in     vl_logic;
        ip_tx_req       : out    vl_logic;
        ip_tx_ready     : out    vl_logic;
        ip_tx_data      : out    vl_logic_vector(7 downto 0);
        ip_send_type    : out    vl_logic_vector(7 downto 0);
        ip_send_data_length: out    vl_logic_vector(15 downto 0)
    );
    attribute mti_svvh_generic_type : integer;
    attribute mti_svvh_generic_type of IDLE : constant is 1;
    attribute mti_svvh_generic_type of UDP_WAIT : constant is 1;
    attribute mti_svvh_generic_type of UDP : constant is 1;
    attribute mti_svvh_generic_type of ICMP_WAIT : constant is 1;
    attribute mti_svvh_generic_type of ICMP : constant is 1;
end ip_tx_mode;
