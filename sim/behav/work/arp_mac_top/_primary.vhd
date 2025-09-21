library verilog;
use verilog.vl_types.all;
entity arp_mac_top is
    generic(
        LOCAL_MAC_ADDR  : vl_logic_vector(0 to 47) := (Hi0, Hi0, Hi1, Hi1, Hi1, Hi1, Hi0, Hi0, Hi0, Hi0, Hi1, Hi0, Hi1, Hi0, Hi1, Hi1, Hi0, Hi0, Hi0, Hi1, Hi1, Hi0, Hi1, Hi0, Hi0, Hi0, Hi0, Hi0, Hi1, Hi0, Hi0, Hi1, Hi0, Hi1, Hi0, Hi0, Hi1, Hi1, Hi0, Hi1, Hi0, Hi1, Hi0, Hi1, Hi1, Hi1, Hi1, Hi0);
        LOCAL_IP_ADDR   : vl_logic_vector(31 downto 0) := (Hi1, Hi1, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi1, Hi0, Hi1, Hi0, Hi1, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi1, Hi0)
    );
    port(
        clk             : in     vl_logic;
        rstn            : in     vl_logic;
        checksum_err    : in     vl_logic;
        ip_tx_req       : in     vl_logic;
        ip_tx_ready     : in     vl_logic;
        ip_tx_data      : in     vl_logic_vector(7 downto 0);
        ip_tx_end       : in     vl_logic;
        ip_tx_ack       : out    vl_logic;
        mac_data_req    : out    vl_logic;
        mac_send_end    : out    vl_logic;
        ip_rx_end       : in     vl_logic;
        ip_rx_req       : out    vl_logic;
        mac_rx_dataout  : out    vl_logic_vector(7 downto 0);
        mac_rx_dest_mac_addr: out    vl_logic_vector(47 downto 0);
        mac_rx_sour_mac_addr: out    vl_logic_vector(47 downto 0);
        arp_request_req : in     vl_logic;
        arp_found       : out    vl_logic;
        mac_not_exist   : out    vl_logic;
        arp_dest_mac_addr: out    vl_logic_vector(47 downto 0);
        dest_ip_addr    : in     vl_logic_vector(31 downto 0);
        mac_rec_error   : out    vl_logic;
        mac_tx_data     : out    vl_logic_vector(7 downto 0);
        mac_data_valid  : out    vl_logic;
        rx_en           : in     vl_logic;
        mac_rx_datain   : in     vl_logic_vector(7 downto 0)
    );
    attribute mti_svvh_generic_type : integer;
    attribute mti_svvh_generic_type of LOCAL_MAC_ADDR : constant is 1;
    attribute mti_svvh_generic_type of LOCAL_IP_ADDR : constant is 1;
end arp_mac_top;
