library verilog;
use verilog.vl_types.all;
entity mac_tx is
    generic(
        SEND_IDLE       : vl_logic_vector(0 to 5) := (Hi0, Hi0, Hi0, Hi0, Hi0, Hi1);
        SEND_START      : vl_logic_vector(0 to 5) := (Hi0, Hi0, Hi0, Hi0, Hi1, Hi0);
        SEND_PREAMBLE   : vl_logic_vector(0 to 5) := (Hi0, Hi0, Hi0, Hi1, Hi0, Hi0);
        SEND_DATA       : vl_logic_vector(0 to 5) := (Hi0, Hi0, Hi1, Hi0, Hi0, Hi0);
        SEND_FCS        : vl_logic_vector(0 to 5) := (Hi0, Hi1, Hi0, Hi0, Hi0, Hi0);
        SEND_END        : vl_logic_vector(0 to 5) := (Hi1, Hi0, Hi0, Hi0, Hi0, Hi0)
    );
    port(
        clk             : in     vl_logic;
        rstn            : in     vl_logic;
        mac_tx_req      : in     vl_logic;
        mac_tx_ready    : in     vl_logic;
        mac_frame_data  : in     vl_logic_vector(7 downto 0);
        mac_tx_end      : in     vl_logic;
        mac_tx_ack      : out    vl_logic;
        mac_data_req    : out    vl_logic;
        mac_send_end    : out    vl_logic;
        mac_tx_data     : out    vl_logic_vector(7 downto 0);
        mac_data_valid  : out    vl_logic
    );
    attribute mti_svvh_generic_type : integer;
    attribute mti_svvh_generic_type of SEND_IDLE : constant is 1;
    attribute mti_svvh_generic_type of SEND_START : constant is 1;
    attribute mti_svvh_generic_type of SEND_PREAMBLE : constant is 1;
    attribute mti_svvh_generic_type of SEND_DATA : constant is 1;
    attribute mti_svvh_generic_type of SEND_FCS : constant is 1;
    attribute mti_svvh_generic_type of SEND_END : constant is 1;
end mac_tx;
