library verilog;
use verilog.vl_types.all;
entity iic_dri is
    generic(
        CLK_FRE         : vl_logic_vector(0 to 26) := (Hi0, Hi1, Hi0, Hi1, Hi1, Hi1, Hi1, Hi1, Hi0, Hi1, Hi0, Hi1, Hi1, Hi1, Hi1, Hi0, Hi0, Hi0, Hi0, Hi1, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0);
        IIC_FREQ        : vl_logic_vector(0 to 19) := (Hi0, Hi1, Hi1, Hi0, Hi0, Hi0, Hi0, Hi1, Hi1, Hi0, Hi1, Hi0, Hi1, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0);
        T_WR            : vl_logic_vector(0 to 9) := (Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi1, Hi0, Hi1);
        ADDR_BYTE       : vl_logic_vector(0 to 1) := (Hi0, Hi1);
        LEN_WIDTH       : vl_logic_vector(0 to 7) := (Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi1, Hi1);
        DATA_BYTE       : vl_logic_vector(0 to 1) := (Hi0, Hi1)
    );
    port(
        clk             : in     vl_logic;
        rstn            : in     vl_logic;
        pluse           : in     vl_logic;
        device_id       : in     vl_logic_vector(7 downto 0);
        w_r             : in     vl_logic;
        byte_len        : in     vl_logic_vector;
        addr            : in     vl_logic_vector;
        data_in         : in     vl_logic_vector(7 downto 0);
        busy            : out    vl_logic;
        byte_over       : out    vl_logic;
        data_out        : out    vl_logic_vector(7 downto 0);
        scl             : out    vl_logic;
        sda_in          : in     vl_logic;
        sda_out         : out    vl_logic;
        sda_out_en      : out    vl_logic
    );
    attribute mti_svvh_generic_type : integer;
    attribute mti_svvh_generic_type of CLK_FRE : constant is 1;
    attribute mti_svvh_generic_type of IIC_FREQ : constant is 1;
    attribute mti_svvh_generic_type of T_WR : constant is 1;
    attribute mti_svvh_generic_type of ADDR_BYTE : constant is 1;
    attribute mti_svvh_generic_type of LEN_WIDTH : constant is 1;
    attribute mti_svvh_generic_type of DATA_BYTE : constant is 1;
end iic_dri;
