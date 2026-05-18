library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use work.ss_package.ALL;

entity ss_top is
    port(
        clk  : in  std_logic;
        rst  : in  std_logic;

        -- instruction memory comes from testbench
        imem_in : in imem_t;
        arf_debug     : out arf_array_t;
        archFlag_debug: out arch_flag;  
        rrf_debug     : out rrf_array_t;
        frrf_debug    : out flag_array_t;
        rob_debug     : out rob_array_t; 
        rs1_debug     : out rs_array_t;
        rs2_debug     : out rs_array_t
    );
end entity;

architecture structural of ss_top is


    signal instruction1_f : std_logic_vector(15 downto 0);
    signal instruction2_f : std_logic_vector(15 downto 0);

    signal pc1_f : std_logic_vector(IMEM_ADDR-1 downto 0);
    signal pc2_f : std_logic_vector(IMEM_ADDR-1 downto 0);

    signal i1_valid_f : std_logic;
    signal i2_valid_f : std_logic;


    signal instr1_ra_d         : std_logic_vector(REG_AW-1 downto 0);
    signal instr1_rb_d         : std_logic_vector(REG_AW-1 downto 0);
    signal instr1_rc_d         : std_logic_vector(REG_AW-1 downto 0);
    signal instr1_immediate_d  : std_logic_vector(DATA_WIDTH-1 downto 0);
    signal instr1_opcode_d     : std_logic_vector(3 downto 0);
    signal instr1_complement_d : std_logic;
    signal instr1_cz_d         : std_logic_vector(1 downto 0);
    signal instr1_pc_d         : std_logic_vector(IMEM_ADDR-1 downto 0);
    signal decode_valid1_d     : std_logic;

    signal instr2_ra_d         : std_logic_vector(REG_AW-1 downto 0);
    signal instr2_rb_d         : std_logic_vector(REG_AW-1 downto 0);
    signal instr2_rc_d         : std_logic_vector(REG_AW-1 downto 0);
    signal instr2_immediate_d  : std_logic_vector(DATA_WIDTH-1 downto 0);
    signal instr2_opcode_d     : std_logic_vector(3 downto 0);
    signal instr2_complement_d : std_logic;
    signal instr2_cz_d         : std_logic_vector(1 downto 0);
    signal instr2_pc_d         : std_logic_vector(IMEM_ADDR-1 downto 0);
    signal decode_valid2_d     : std_logic;


    signal stall_core : std_logic;    

begin


    u_fetch : entity work.ss_fetch
        port map(
            clk          => clk,
            rst          => rst,
            stall        => stall_core,
            imem_in      => imem_in,

            instruction1 => instruction1_f,
            instruction2 => instruction2_f,

            pc1_out      => pc1_f,
            pc2_out      => pc2_f,

            i1_valid     => i1_valid_f,
            i2_valid     => i2_valid_f
        );


    u_decode : entity work.ss_decode
        port map(
            clk   => clk,
            rst   => rst,
            stall => stall_core,

            instr1 => instruction1_f,
            instr2 => instruction2_f,

            pc1 => pc1_f,
            pc2 => pc2_f,

            i1_valid => i1_valid_f,
            i2_valid => i2_valid_f,


            instr1_ra         => instr1_ra_d,
            instr1_rb         => instr1_rb_d,
            instr1_rc         => instr1_rc_d,
            instr1_immediate  => instr1_immediate_d,
            instr1_opcode     => instr1_opcode_d,
            instr1_complement => instr1_complement_d,
            instr1_cz         => instr1_cz_d,
            instr1_pc         => instr1_pc_d,
            decode_valid1     => decode_valid1_d,

 
            instr2_ra         => instr2_ra_d,
            instr2_rb         => instr2_rb_d,
            instr2_rc         => instr2_rc_d,
            instr2_immediate  => instr2_immediate_d,
            instr2_opcode     => instr2_opcode_d,
            instr2_complement => instr2_complement_d,
            instr2_cz         => instr2_cz_d,
            instr2_pc         => instr2_pc_d,
            decode_valid2     => decode_valid2_d
        );


    u_core : entity work.ss_core
        port map(
            clk => clk,
            rst => rst,


            instr1_valid      => decode_valid1_d,
            instr1_opcode     => instr1_opcode_d,
            instr1_ra         => instr1_ra_d,
            instr1_rb         => instr1_rb_d,
            instr1_rc         => instr1_rc_d,
            instr1_complement => instr1_complement_d,
            instr1_cz         => instr1_cz_d,
            instr1_immediate  => instr1_immediate_d,
            instr1_pc         => instr1_pc_d,


            instr2_valid      => decode_valid2_d,
            instr2_opcode     => instr2_opcode_d,
            instr2_ra         => instr2_ra_d,
            instr2_rb         => instr2_rb_d,
            instr2_rc         => instr2_rc_d,
            instr2_complement => instr2_complement_d,
            instr2_cz         => instr2_cz_d,
            instr2_immediate  => instr2_immediate_d,
            instr2_pc         => instr2_pc_d,

            stall => stall_core,
            
            arf_debug     => arf_debug,
            archFlag_debug=> archFlag_debug,  
            rrf_debug     => rrf_debug,
            frrf_debug    => frrf_debug,
            rob_debug     => rob_debug, 
            rs1_debug     => rs1_debug,
            rs2_debug     => rs2_debug            
        );

end architecture;