library verilog;
use verilog.vl_types.all;
entity mac_layer is
    port(
        clk             : in     vl_logic;
        rstn            : in     vl_logic;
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
        mac_data_req    : out    vl_logic;
        mac_send_end    : out    vl_logic;
        mac_tx_data     : out    vl_logic_vector(7 downto 0);
        mac_data_valid  : out    vl_logic;
        rx_en           : in     vl_logic;
        mac_rx_datain   : in     vl_logic_vector(7 downto 0);
        checksum_err    : in     vl_logic;
        ip_rx_end       : in     vl_logic;
        ip_rx_req       : out    vl_logic;
        arp_rx_end      : in     vl_logic;
        arp_rx_req      : out    vl_logic;
        mac_rx_dataout  : out    vl_logic_vector(7 downto 0);
        mac_rec_error   : out    vl_logic;
        mac_rx_dest_mac_addr: out    vl_logic_vector(47 downto 0);
        mac_rx_sour_mac_addr: out    vl_logic_vector(47 downto 0)
    );
end mac_layer;
