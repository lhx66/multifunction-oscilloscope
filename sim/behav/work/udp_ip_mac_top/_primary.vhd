library verilog;
use verilog.vl_types.all;
entity udp_ip_mac_top is
    generic(
        LOCAL_MAC       : vl_logic_vector(0 to 47) := (Hi0, Hi0, Hi1, Hi1, Hi1, Hi1, Hi0, Hi0, Hi0, Hi0, Hi1, Hi0, Hi1, Hi0, Hi1, Hi1, Hi0, Hi0, Hi0, Hi1, Hi1, Hi0, Hi1, Hi0, Hi0, Hi0, Hi0, Hi0, Hi1, Hi0, Hi0, Hi1, Hi0, Hi1, Hi0, Hi0, Hi1, Hi1, Hi0, Hi1, Hi0, Hi1, Hi0, Hi1, Hi1, Hi1, Hi1, Hi0);
        LOCAL_IP        : vl_logic_vector(31 downto 0) := (Hi1, Hi1, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi1, Hi0, Hi1, Hi0, Hi1, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi1, Hi0, Hi1, Hi1, Hi0, Hi1, Hi1, Hi1, Hi0);
        LOCL_PORT       : vl_logic_vector(0 to 15) := (Hi1, Hi1, Hi1, Hi1, Hi0, Hi0, Hi0, Hi0, Hi1, Hi1, Hi1, Hi1, Hi0, Hi0, Hi0, Hi0);
        DEST_MAC        : vl_logic_vector(0 to 47) := (Hi0, Hi0, Hi0, Hi0, Hi0, Hi1, Hi0, Hi0, Hi1, Hi1, Hi0, Hi1, Hi1, Hi0, Hi0, Hi1, Hi1, Hi1, Hi1, Hi1, Hi0, Hi1, Hi0, Hi1, Hi1, Hi0, Hi0, Hi0, Hi1, Hi0, Hi0, Hi1, Hi0, Hi1, Hi0, Hi0, Hi0, Hi0, Hi1, Hi1, Hi0, Hi1, Hi1, Hi0, Hi0, Hi1, Hi1, Hi0);
        DEST_IP         : vl_logic_vector(31 downto 0) := (Hi1, Hi1, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi1, Hi0, Hi1, Hi0, Hi1, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi1, Hi0, Hi1, Hi1, Hi0, Hi1, Hi0, Hi0, Hi1);
        DEST_PORT       : vl_logic_vector(0 to 15) := (Hi1, Hi0, Hi1, Hi0, Hi0, Hi0, Hi0, Hi0, Hi1, Hi0, Hi1, Hi0, Hi0, Hi0, Hi0, Hi0)
    );
    port(
        rgmii_clk       : in     vl_logic;
        rstn            : in     vl_logic;
        app_data_in_valid: in     vl_logic;
        app_data_in     : in     vl_logic_vector(7 downto 0);
        app_data_length : in     vl_logic_vector(15 downto 0);
        app_data_request: in     vl_logic;
        udp_send_ack    : out    vl_logic;
        arp_req         : in     vl_logic;
        arp_found       : out    vl_logic;
        mac_not_exist   : out    vl_logic;
        mac_send_end    : out    vl_logic;
        udp_rec_rdata   : out    vl_logic_vector(7 downto 0);
        udp_rec_data_length: out    vl_logic_vector(15 downto 0);
        udp_rec_data_valid: out    vl_logic;
        mac_data_valid  : out    vl_logic;
        mac_tx_data     : out    vl_logic_vector(7 downto 0);
        rx_en           : in     vl_logic;
        mac_rx_datain   : in     vl_logic_vector(7 downto 0)
    );
    attribute mti_svvh_generic_type : integer;
    attribute mti_svvh_generic_type of LOCAL_MAC : constant is 1;
    attribute mti_svvh_generic_type of LOCAL_IP : constant is 1;
    attribute mti_svvh_generic_type of LOCL_PORT : constant is 1;
    attribute mti_svvh_generic_type of DEST_MAC : constant is 1;
    attribute mti_svvh_generic_type of DEST_IP : constant is 1;
    attribute mti_svvh_generic_type of DEST_PORT : constant is 1;
end udp_ip_mac_top;
