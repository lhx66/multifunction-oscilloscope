library verilog;
use verilog.vl_types.all;
entity ms7210_ctl is
    generic(
        IDLE            : vl_logic_vector(0 to 5) := (Hi0, Hi0, Hi0, Hi0, Hi0, Hi1);
        CONECT          : vl_logic_vector(0 to 5) := (Hi0, Hi0, Hi0, Hi0, Hi1, Hi0);
        INIT            : vl_logic_vector(0 to 5) := (Hi0, Hi0, Hi0, Hi1, Hi0, Hi0);
        \WAIT\          : vl_logic_vector(0 to 5) := (Hi0, Hi0, Hi1, Hi0, Hi0, Hi0);
        SETING          : vl_logic_vector(0 to 5) := (Hi0, Hi1, Hi0, Hi0, Hi0, Hi0);
        STA_RD          : vl_logic_vector(0 to 5) := (Hi1, Hi0, Hi0, Hi0, Hi0, Hi0)
    );
    port(
        clk             : in     vl_logic;
        rstn            : in     vl_logic;
        init_over       : out    vl_logic;
        device_id       : out    vl_logic_vector(7 downto 0);
        iic_trig        : out    vl_logic;
        w_r             : out    vl_logic;
        addr            : out    vl_logic_vector(15 downto 0);
        data_in         : out    vl_logic_vector(7 downto 0);
        busy            : in     vl_logic;
        data_out        : in     vl_logic_vector(7 downto 0);
        byte_over       : in     vl_logic
    );
    attribute mti_svvh_generic_type : integer;
    attribute mti_svvh_generic_type of IDLE : constant is 1;
    attribute mti_svvh_generic_type of CONECT : constant is 1;
    attribute mti_svvh_generic_type of INIT : constant is 1;
    attribute mti_svvh_generic_type of \WAIT\ : constant is 1;
    attribute mti_svvh_generic_type of SETING : constant is 1;
    attribute mti_svvh_generic_type of STA_RD : constant is 1;
end ms7210_ctl;
