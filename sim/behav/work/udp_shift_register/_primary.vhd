library verilog;
use verilog.vl_types.all;
entity udp_shift_register is
    port(
        din             : in     vl_logic_vector(7 downto 0);
        clk             : in     vl_logic;
        rst             : in     vl_logic;
        dout            : out    vl_logic_vector(7 downto 0)
    );
end udp_shift_register;
