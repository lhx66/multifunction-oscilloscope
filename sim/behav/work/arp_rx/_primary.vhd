library verilog;
use verilog.vl_types.all;
entity arp_rx is
    generic(
        IDLE            : vl_logic_vector(0 to 3) := (Hi0, Hi0, Hi0, Hi1);
        ARP_REC_DATA    : vl_logic_vector(0 to 3) := (Hi0, Hi0, Hi1, Hi0);
        ARP_WAIT        : vl_logic_vector(0 to 3) := (Hi0, Hi1, Hi0, Hi0);
        ARP_END         : vl_logic_vector(0 to 3) := (Hi1, Hi0, Hi0, Hi0)
    );
    port(
        clk             : in     vl_logic;
        rstn            : in     vl_logic;
        local_ip_addr   : in     vl_logic_vector(31 downto 0);
        local_mac_addr  : in     vl_logic_vector(47 downto 0);
        arp_rx_data     : in     vl_logic_vector(7 downto 0);
        arp_rx_req      : in     vl_logic;
        arp_rx_end      : out    vl_logic;
        arp_reply_ack   : in     vl_logic;
        arp_reply_req   : out    vl_logic;
        arp_rec_sour_ip_addr: out    vl_logic_vector(31 downto 0);
        arp_rec_sour_mac_addr: out    vl_logic_vector(47 downto 0);
        arp_found       : out    vl_logic
    );
    attribute mti_svvh_generic_type : integer;
    attribute mti_svvh_generic_type of IDLE : constant is 1;
    attribute mti_svvh_generic_type of ARP_REC_DATA : constant is 1;
    attribute mti_svvh_generic_type of ARP_WAIT : constant is 1;
    attribute mti_svvh_generic_type of ARP_END : constant is 1;
end arp_rx;
