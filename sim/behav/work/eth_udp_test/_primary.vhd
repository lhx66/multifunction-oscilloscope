library verilog;
use verilog.vl_types.all;
entity eth_udp_test is
    generic(
        LOCAL_MAC       : vl_logic_vector(0 to 47) := (Hi0, Hi0, Hi0, Hi1, Hi0, Hi0, Hi0, Hi1, Hi0, Hi0, Hi0, Hi1, Hi0, Hi0, Hi0, Hi1, Hi0, Hi0, Hi0, Hi1, Hi0, Hi0, Hi0, Hi1, Hi0, Hi0, Hi0, Hi1, Hi0, Hi0, Hi0, Hi1, Hi0, Hi0, Hi0, Hi1, Hi0, Hi0, Hi0, Hi1, Hi0, Hi0, Hi0, Hi1, Hi0, Hi0, Hi0, Hi1);
        LOCAL_IP        : vl_logic_vector(31 downto 0) := (Hi1, Hi1, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi1, Hi0, Hi1, Hi0, Hi1, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi1, Hi0, Hi1, Hi1, Hi0, Hi1, Hi1, Hi1, Hi0);
        LOCL_PORT       : vl_logic_vector(0 to 15) := (Hi1, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi1, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0);
        DEST_IP         : vl_logic_vector(31 downto 0) := (Hi1, Hi1, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi1, Hi0, Hi1, Hi0, Hi1, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi1, Hi0, Hi1, Hi1, Hi0, Hi1, Hi0, Hi0, Hi1);
        DEST_PORT       : vl_logic_vector(0 to 15) := (Hi1, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi1, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0)
    );
    port(
        rgmii_clk       : in     vl_logic;
        rstn            : in     vl_logic;
        gmii_rx_dv      : in     vl_logic;
        gmii_rxd        : in     vl_logic_vector(7 downto 0);
        gmii_tx_en      : out    vl_logic;
        gmii_txd        : out    vl_logic_vector(7 downto 0);
        udp_tx_start    : in     vl_logic;
        udp_tx_data     : in     vl_logic_vector(7 downto 0);
        udp_tx_data_length: in     vl_logic_vector(15 downto 0);
        udp_rec_data_valid: out    vl_logic;
        udp_rec_rdata   : out    vl_logic_vector(7 downto 0);
        udp_rec_data_length: out    vl_logic_vector(15 downto 0)
    );
    attribute mti_svvh_generic_type : integer;
    attribute mti_svvh_generic_type of LOCAL_MAC : constant is 1;
    attribute mti_svvh_generic_type of LOCAL_IP : constant is 1;
    attribute mti_svvh_generic_type of LOCL_PORT : constant is 1;
    attribute mti_svvh_generic_type of DEST_IP : constant is 1;
    attribute mti_svvh_generic_type of DEST_PORT : constant is 1;
end eth_udp_test;
