library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.numeric_std.all;
use work.ss_package.ALL;

entity ss_decode is 
    port(
        clk   : in std_logic;
        rst   : in std_logic;
        stall : in std_logic;
        
        instr1 : in std_logic_vector(15 downto 0);
        instr2 : in std_logic_vector(15 downto 0);
        
        pc1 : in std_logic_vector(IMEM_ADDR-1 downto 0);
        pc2 : in std_logic_vector(IMEM_ADDR-1 downto 0);
        
        i1_valid : in std_logic;
        i2_valid : in std_logic;
        
        
        instr1_ra        : out std_logic_vector(REG_AW-1 downto 0);
        instr1_rb        : out std_logic_vector(REG_AW-1 downto 0);
        instr1_rc        : out std_logic_vector(REG_AW-1 downto 0);
        instr1_immediate : out std_logic_vector(DATA_WIDTH-1 downto 0);
        instr1_opcode    : out std_logic_vector(3 downto 0);
        instr1_complement: out std_logic;
        instr1_cz        : out std_logic_vector(1 downto 0);
        
        instr1_pc        : out std_logic_vector(IMEM_ADDR-1 downto 0);
        decode_valid1    : out std_logic;

        instr2_ra        : out std_logic_vector(REG_AW-1 downto 0);
        instr2_rb        : out std_logic_vector(REG_AW-1 downto 0);
        instr2_rc        : out std_logic_vector(REG_AW-1 downto 0);
        instr2_immediate : out std_logic_vector(DATA_WIDTH-1 downto 0);
        instr2_opcode    : out std_logic_vector(3 downto 0);
        instr2_complement: out std_logic;
        instr2_cz        : out std_logic_vector(1 downto 0);
        
        instr2_pc        : out std_logic_vector(IMEM_ADDR-1 downto 0);
        decode_valid2    : out std_logic
        ); 
end entity;


architecture behav_decode of ss_decode is
    procedure decode_instr(
        instr            : in  std_logic_vector(DATA_WIDTH-1 downto 0);
        signal opcode    : out std_logic_vector(3 downto 0);
        signal ra        : out std_logic_vector(REG_AW-1 downto 0);
        signal rb        : out std_logic_vector(REG_AW-1 downto 0);
        signal rc        : out std_logic_vector(REG_AW-1 downto 0);
        signal complement: out std_logic;
        signal cz        : out std_logic_vector(1 downto 0);
        signal immediate : out std_logic_vector(DATA_WIDTH-1 downto 0)
    ) is
        variable op  : std_logic_vector(3 downto 0);
        variable imm9: std_logic_vector(8 downto 0);
        variable imm6: std_logic_vector(5 downto 0);
    begin
        op   := instr(15 downto 12);
        imm9 := instr(8 downto 0);
        imm6 := instr(5 downto 0);

        opcode     <= op;
        ra         <= instr(11 downto 9);
        rb         <= instr(8 downto 6);
        rc         <= instr(5 downto 3);
        complement <= instr(2);
        cz         <= instr(1 downto 0);

        if op = OP_LLI then
            immediate <= (15 downto 9 => '0') & imm9;
        else
            immediate <= (15 downto 6 => imm6(5)) & imm6;
        end if;
    end procedure;
    
    signal c1_opcode    : std_logic_vector(3 downto 0);
    signal c1_ra        : std_logic_vector(REG_AW-1 downto 0);
    signal c1_rb        : std_logic_vector(REG_AW-1 downto 0);
    signal c1_rc        : std_logic_vector(REG_AW-1 downto 0);
    signal c1_complement: std_logic;
    signal c1_cz        : std_logic_vector(1 downto 0);
    signal c1_immediate : std_logic_vector(DATA_WIDTH-1 downto 0);

    signal c2_opcode    : std_logic_vector(3 downto 0);
    signal c2_ra        : std_logic_vector(REG_AW-1 downto 0);
    signal c2_rb        : std_logic_vector(REG_AW-1 downto 0);
    signal c2_rc        : std_logic_vector(REG_AW-1 downto 0);
    signal c2_complement: std_logic;
    signal c2_cz        : std_logic_vector(1 downto 0);
    signal c2_immediate : std_logic_vector(DATA_WIDTH-1 downto 0);    

begin

    decode_instr(instr1,
        c1_opcode, c1_ra, c1_rb, c1_rc,
        c1_complement, c1_cz, c1_immediate);

    decode_instr(instr2,
        c2_opcode, c2_ra, c2_rb, c2_rc,
        c2_complement, c2_cz, c2_immediate);  
    
    pipe_reg : process(clk) begin
        if rising_edge(clk) then
            if rst = '1' then
                instr1_opcode     <= (others => '0');
                instr1_ra         <= (others => '0');
                instr1_rb         <= (others => '0');
                instr1_rc         <= (others => '0');
                instr1_complement <= '0';
                instr1_cz         <= (others => '0');
                instr1_immediate  <= (others => '0');
                instr1_pc         <= (others => '0');
                decode_valid1     <= '0';
                instr2_opcode     <= (others => '0');
                instr2_ra         <= (others => '0');
                instr2_rb         <= (others => '0');
                instr2_rc         <= (others => '0');
                instr2_complement <= '0';
                instr2_cz         <= (others => '0');
                instr2_immediate  <= (others => '0');
                instr2_pc         <= (others => '0');
                decode_valid2     <= '0';
            elsif stall = '0' then
                instr1_opcode     <= c1_opcode;
                instr1_ra         <= c1_ra;
                instr1_rb         <= c1_rb;
                instr1_rc         <= c1_rc;
                instr1_complement <= c1_complement;
                instr1_cz         <= c1_cz;
                instr1_immediate  <= c1_immediate;
                instr1_pc         <= pc1;
                decode_valid1     <= i1_valid;
                instr2_opcode     <= c2_opcode;
                instr2_ra         <= c2_ra;
                instr2_rb         <= c2_rb;
                instr2_rc         <= c2_rc;
                instr2_complement <= c2_complement;
                instr2_cz         <= c2_cz;
                instr2_immediate  <= c2_immediate;
                instr2_pc         <= pc2;
                decode_valid2     <= i2_valid;
            end if;
        end if;
    end process;    
end behav_decode;