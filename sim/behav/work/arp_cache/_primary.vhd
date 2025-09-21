library verilog;
use verilog.vl_types.all;
entity arp_cache is
    port(
        clk             : in     vl_logic;
        rst_n           : in     vl_logic;
        arp_found       : in     vl_logic;
        arp_rec_source_ip_addr: in     vl_logic_vector(31 downto 0);
        arp_rec_source_mac_addr: in     vl_logic_vector(47 downto 0);
        dest_ip_addr    : in     vl_logic_vector(31 downto 0);
        dest_mac_addr   : out    vl_logic_vector(47 downto 0);
        mac_not_exist   : out    vl_logic
    );
end arp_cache;
