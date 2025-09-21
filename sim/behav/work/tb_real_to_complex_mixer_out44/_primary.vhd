library verilog;
use verilog.vl_types.all;
entity tb_real_to_complex_mixer_out44 is
    generic(
        FIFO_DEPTH      : integer := 4096
    );
    attribute mti_svvh_generic_type : integer;
    attribute mti_svvh_generic_type of FIFO_DEPTH : constant is 1;
end tb_real_to_complex_mixer_out44;
