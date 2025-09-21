library verilog;
use verilog.vl_types.all;
entity mac_tx_mode is
    generic(
        IDLE            : vl_logic_vector(0 to 4) := (Hi0, Hi0, Hi0, Hi0, Hi1);
        ARP_WAIT        : vl_logic_vector(0 to 4) := (Hi0, Hi0, Hi0, Hi1, Hi0);
        ARP             : vl_logic_vector(0 to 4) := (Hi0, Hi0, Hi1, Hi0, Hi0);
        IP_WAIT         : vl_logic_vector(0 to 4) := (Hi0, Hi1, Hi0, Hi0, Hi0);
        IP              : vl_logic_vector(0 to 4) := (Hi1, Hi0, Hi0, Hi0, Hi0)
    );
    port(
        clk             : in     vl_logic;
        rstn            : in     vl_logic;
        mac_send_end    : in     vl_logic;
        arp_tx_req      : in     vl_logic;
        arp_tx_ready    : in     vl_logic;
        arp_tx_data     : in     vl_logic_vector(7 downto 0);
        arp_tx_end      : in     vl_logic;
        arp_tx_ack      : out    vl_logic;
        ip_tx_req       : in     vl_logic;
        ip_tx_ready     : in     vl_logic;
        ip_tx_data      : in     vl_logic_vector(7 downto 0);
        ip_tx_end       : in     vl_logic;
        ip_tx_ack       : out    vl_logic;
        mac_tx_ack      : in     vl_logic;
        mac_tx_req      : out    vl_logic;
        mac_tx_ready    : out    vl_logic;
        mac_tx_data     : out    vl_logic_vector(7 downto 0);
        mac_tx_end      : out    vl_logic
    );
    attribute mti_svvh_generic_type : integer;
    attribute mti_svvh_generic_type of IDLE : constant is 1;
    attribute mti_svvh_generic_type of ARP_WAIT : constant is 1;
    attribute mti_svvh_generic_type of ARP : constant is 1;
    attribute mti_svvh_generic_type of IP_WAIT : constant is 1;
    attribute mti_svvh_generic_type of IP : constant is 1;
end mac_tx_mode;
