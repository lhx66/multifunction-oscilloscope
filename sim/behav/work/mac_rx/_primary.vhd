library verilog;
use verilog.vl_types.all;
entity mac_rx is
    generic(
        IDLE            : vl_logic_vector(0 to 7) := (Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi1);
        REC_PREAMBLE    : vl_logic_vector(0 to 7) := (Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi1, Hi0);
        REC_MAC_HEAD    : vl_logic_vector(0 to 7) := (Hi0, Hi0, Hi0, Hi0, Hi0, Hi1, Hi0, Hi0);
        REC_IDENTIFY    : vl_logic_vector(0 to 7) := (Hi0, Hi0, Hi0, Hi0, Hi1, Hi0, Hi0, Hi0);
        REC_DATA        : vl_logic_vector(0 to 7) := (Hi0, Hi0, Hi0, Hi1, Hi0, Hi0, Hi0, Hi0);
        REC_FCS         : vl_logic_vector(0 to 7) := (Hi0, Hi0, Hi1, Hi0, Hi0, Hi0, Hi0, Hi0);
        REC_ERROR       : vl_logic_vector(0 to 7) := (Hi0, Hi1, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0);
        REC_END         : vl_logic_vector(0 to 7) := (Hi1, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0)
    );
    port(
        clk             : in     vl_logic;
        rstn            : in     vl_logic;
        rx_en           : in     vl_logic;
        mac_rx_datain   : in     vl_logic_vector(7 downto 0);
        checksum_err    : in     vl_logic;
        ip_rx_end       : in     vl_logic;
        arp_rx_end      : in     vl_logic;
        ip_rx_req       : out    vl_logic;
        arp_rx_req      : out    vl_logic;
        mac_rx_dataout  : out    vl_logic_vector(7 downto 0);
        mac_rec_error   : out    vl_logic;
        mac_rx_dest_mac_addr: out    vl_logic_vector(47 downto 0);
        mac_rx_sour_mac_addr: out    vl_logic_vector(47 downto 0)
    );
    attribute mti_svvh_generic_type : integer;
    attribute mti_svvh_generic_type of IDLE : constant is 1;
    attribute mti_svvh_generic_type of REC_PREAMBLE : constant is 1;
    attribute mti_svvh_generic_type of REC_MAC_HEAD : constant is 1;
    attribute mti_svvh_generic_type of REC_IDENTIFY : constant is 1;
    attribute mti_svvh_generic_type of REC_DATA : constant is 1;
    attribute mti_svvh_generic_type of REC_FCS : constant is 1;
    attribute mti_svvh_generic_type of REC_ERROR : constant is 1;
    attribute mti_svvh_generic_type of REC_END : constant is 1;
end mac_rx;
