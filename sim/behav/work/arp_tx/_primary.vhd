library verilog;
use verilog.vl_types.all;
entity arp_tx is
    generic(
        IDLE            : vl_logic_vector(0 to 7) := (Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi1);
        ARP_REQUEST_WAIT_0: vl_logic_vector(0 to 7) := (Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi1, Hi0);
        ARP_REQUEST_WAIT_1: vl_logic_vector(0 to 7) := (Hi0, Hi0, Hi0, Hi0, Hi0, Hi1, Hi0, Hi0);
        ARP_REQUEST     : vl_logic_vector(0 to 7) := (Hi0, Hi0, Hi0, Hi0, Hi1, Hi0, Hi0, Hi0);
        ARP_REPLY_WAIT_0: vl_logic_vector(0 to 7) := (Hi0, Hi0, Hi0, Hi1, Hi0, Hi0, Hi0, Hi0);
        ARP_REPLY_WAIT_1: vl_logic_vector(0 to 7) := (Hi0, Hi0, Hi1, Hi0, Hi0, Hi0, Hi0, Hi0);
        ARP_REPLY       : vl_logic_vector(0 to 7) := (Hi0, Hi1, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0);
        ARP_END         : vl_logic_vector(0 to 7) := (Hi1, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0)
    );
    port(
        clk             : in     vl_logic;
        rstn            : in     vl_logic;
        sour_mac_addr   : in     vl_logic_vector(47 downto 0);
        sour_ip_addr    : in     vl_logic_vector(31 downto 0);
        dest_mac_addr   : in     vl_logic_vector(47 downto 0);
        dest_ip_addr    : in     vl_logic_vector(31 downto 0);
        arp_request_req : in     vl_logic;
        arp_reply_req   : in     vl_logic;
        arp_reply_ack   : out    vl_logic;
        arp_rec_sour_ip_addr: in     vl_logic_vector(31 downto 0);
        arp_rec_sour_mac_addr: in     vl_logic_vector(47 downto 0);
        mac_data_req    : in     vl_logic;
        arp_tx_req      : out    vl_logic;
        mac_send_end    : in     vl_logic;
        mac_tx_ack      : in     vl_logic;
        arp_tx_ready    : out    vl_logic;
        arp_tx_data     : out    vl_logic_vector(7 downto 0);
        arp_tx_end      : out    vl_logic
    );
    attribute mti_svvh_generic_type : integer;
    attribute mti_svvh_generic_type of IDLE : constant is 1;
    attribute mti_svvh_generic_type of ARP_REQUEST_WAIT_0 : constant is 1;
    attribute mti_svvh_generic_type of ARP_REQUEST_WAIT_1 : constant is 1;
    attribute mti_svvh_generic_type of ARP_REQUEST : constant is 1;
    attribute mti_svvh_generic_type of ARP_REPLY_WAIT_0 : constant is 1;
    attribute mti_svvh_generic_type of ARP_REPLY_WAIT_1 : constant is 1;
    attribute mti_svvh_generic_type of ARP_REPLY : constant is 1;
    attribute mti_svvh_generic_type of ARP_END : constant is 1;
end arp_tx;
