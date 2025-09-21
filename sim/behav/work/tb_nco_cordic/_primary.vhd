library verilog;
use verilog.vl_types.all;
entity tb_nco_cordic is
    generic(
        TB_CLK          : integer := 100000000
    );
    attribute mti_svvh_generic_type : integer;
    attribute mti_svvh_generic_type of TB_CLK : constant is 2;
end tb_nco_cordic;
