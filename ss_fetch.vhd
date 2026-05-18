library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.numeric_std.all;
use work.ss_package.ALL;


entity ss_fetch is
    port(
    clk      : in std_logic;
    rst      : in std_logic;
    stall    : in std_logic;
    imem_in  : in imem_t;
    
    instruction1 : out std_logic_vector(15 downto 0);
    instruction2 : out std_logic_vector(15 downto 0);
    
    pc1_out : out std_logic_vector(IMEM_ADDR-1 downto 0);
    pc2_out : out std_logic_vector(IMEM_ADDR-1 downto 0);
    
    i1_valid : out std_logic;
    i2_valid : out std_logic
    );
end ss_fetch;

architecture Behavioral_fetch of ss_fetch is

    constant LAST_ADDR_INSTR : integer := 10;

    signal pc  : unsigned(IMEM_ADDR-1 downto 0);
    signal instr1_c : std_logic_vector(15 downto 0);
    signal instr2_c : std_logic_vector(15 downto 0);
    
    signal pc1_c : std_logic_vector(IMEM_ADDR-1 downto 0);
    signal pc2_c : std_logic_vector(IMEM_ADDR-1 downto 0);
    
    signal i1_valid_c : std_logic;
    signal i2_valid_c : std_logic;
begin

    pc_update : process(clk)
    begin
    if rising_edge(clk) then 
        if rst = '1' then 
            pc <= (others => '0');
        elsif stall = '0' then
            pc <= pc + 4;
        end if;          
    end if;
    end process;

    instr1_c  <= imem_in(to_integer(pc)) & imem_in(to_integer(pc) + 1);
    instr2_c  <= imem_in(to_integer(pc) + 2) & imem_in(to_integer(pc) + 3);
    
comb_process : process(all) 
begin
    i1_valid_c <= '1';
    i2_valid_c <= '1';
    
    if instr1_c = "0000000000000000" then
        i1_valid_c <= '0';
    end if;
    if instr2_c = "0000000000000000" then
        i2_valid_c <= '0';
    end if;
end process;
    
    pc1_c <= std_logic_vector(pc);
    pc2_c <= std_logic_vector(pc + 2);
    
    fetch_buffer : process(clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                instruction1 <= (others => '0');
                pc1_out      <= (others => '0');
                i1_valid     <= '0';           
                     
                instruction2 <= (others => '0');
                pc2_out      <= (others => '0');
                i2_valid     <= '0';  
                                
            elsif stall = '0' then 
                instruction1 <= instr1_c;
                pc1_out      <= pc1_c;
                i1_valid     <= i1_valid_c;
                
                instruction2 <= instr2_c;
                pc2_out      <= pc2_c;
                i2_valid     <= i2_valid_c;  
            end if; 
        end if;
    end process;

end Behavioral_fetch;
