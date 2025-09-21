library verilog;
use verilog.vl_types.all;
entity hdmi_drive is
    generic(
        X_WIDTH         : vl_logic_vector(0 to 3) := (Hi1, Hi1, Hi0, Hi0);
        Y_WIDTH         : vl_logic_vector(0 to 3) := (Hi1, Hi1, Hi0, Hi0);
        V_TOTAL         : vl_logic_vector(0 to 11) := (Hi0, Hi1, Hi0, Hi0, Hi0, Hi1, Hi1, Hi0, Hi0, Hi1, Hi0, Hi1);
        V_FP            : vl_logic_vector(0 to 11) := (Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi1, Hi0, Hi0);
        V_BP            : vl_logic_vector(0 to 11) := (Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi1, Hi0, Hi0, Hi1, Hi0, Hi0);
        V_SYNC          : vl_logic_vector(0 to 11) := (Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi1, Hi0, Hi1);
        V_ACT           : vl_logic_vector(0 to 11) := (Hi0, Hi1, Hi0, Hi0, Hi0, Hi0, Hi1, Hi1, Hi1, Hi0, Hi0, Hi0);
        H_TOTAL         : vl_logic_vector(0 to 11) := (Hi1, Hi0, Hi0, Hi0, Hi1, Hi0, Hi0, Hi1, Hi1, Hi0, Hi0, Hi0);
        H_FP            : vl_logic_vector(0 to 11) := (Hi0, Hi0, Hi0, Hi0, Hi0, Hi1, Hi0, Hi1, Hi1, Hi0, Hi0, Hi0);
        H_BP            : vl_logic_vector(0 to 11) := (Hi0, Hi0, Hi0, Hi0, Hi1, Hi0, Hi0, Hi1, Hi0, Hi1, Hi0, Hi0);
        H_SYNC          : vl_logic_vector(0 to 11) := (Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi1, Hi0, Hi1, Hi1, Hi0, Hi0);
        H_ACT           : vl_logic_vector(0 to 11) := (Hi0, Hi1, Hi1, Hi1, Hi1, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0);
        HV_OFFSET       : vl_logic_vector(0 to 11) := (Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0, Hi0)
    );
    port(
        sys_clk         : in     vl_logic;
        rstn_out        : out    vl_logic;
        hd_scl          : out    vl_logic;
        hd_sda          : inout  vl_logic;
        led_int         : out    vl_logic;
        pixclk_out      : out    vl_logic;
        vs_out          : out    vl_logic;
        hs_out          : out    vl_logic;
        de_out          : out    vl_logic;
        r_out           : out    vl_logic_vector(7 downto 0);
        g_out           : out    vl_logic_vector(7 downto 0);
        b_out           : out    vl_logic_vector(7 downto 0);
        pixclk_in       : in     vl_logic;
        vs_in           : in     vl_logic;
        hs_in           : in     vl_logic;
        de_in           : in     vl_logic;
        r_in            : in     vl_logic_vector(7 downto 0);
        g_in            : in     vl_logic_vector(7 downto 0);
        b_in            : in     vl_logic_vector(7 downto 0)
    );
    attribute mti_svvh_generic_type : integer;
    attribute mti_svvh_generic_type of X_WIDTH : constant is 1;
    attribute mti_svvh_generic_type of Y_WIDTH : constant is 1;
    attribute mti_svvh_generic_type of V_TOTAL : constant is 1;
    attribute mti_svvh_generic_type of V_FP : constant is 1;
    attribute mti_svvh_generic_type of V_BP : constant is 1;
    attribute mti_svvh_generic_type of V_SYNC : constant is 1;
    attribute mti_svvh_generic_type of V_ACT : constant is 1;
    attribute mti_svvh_generic_type of H_TOTAL : constant is 1;
    attribute mti_svvh_generic_type of H_FP : constant is 1;
    attribute mti_svvh_generic_type of H_BP : constant is 1;
    attribute mti_svvh_generic_type of H_SYNC : constant is 1;
    attribute mti_svvh_generic_type of H_ACT : constant is 1;
    attribute mti_svvh_generic_type of HV_OFFSET : constant is 1;
end hdmi_drive;
