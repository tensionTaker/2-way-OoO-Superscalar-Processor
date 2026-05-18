library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

use work.ss_package.ALL;

entity tb_ss_top is
end entity;

architecture tb of tb_ss_top is

    signal clk : std_logic := '0';
    signal rst : std_logic := '1';

    signal arf_debug     : arf_array_t;
    signal archFlag_debug: arch_flag;  
    signal rrf_debug     : rrf_array_t;
    signal frrf_debug    : flag_array_t;
    signal rob_debug     : rob_array_t; 
    signal rs1_debug     : rs_array_t;
    signal rs2_debug     : rs_array_t;

    constant CLK_PERIOD : time := 10 ns;


signal imem : imem_t := (

    ----------------------------------------------------------------
   -- LLI R1, 5
    0  => x"32",
    1  => x"05",
   --LLI R2, 3 
    2  => x"34",
    3  => x"03",
   --LLI R3, 7
    4  => x"36",
    5  => x"07",
   -- LLI R4, 1
    6  => x"38",
    7  => x"01",



 --RAW Dependency
   -- R5 = R1 + R2
   -- R6 = R5 + R3
 
   -- ADA R5, R1, R2
    8  => x"12",
    9  => x"A8",
  -- ADA R6, R5, R3
    10 => x"1A",
    11 => x"F0",

-- WAW Style Scenario
  --ADA R1, R2, R3
    12 => x"14",
    13 => x"C8",
 -- ADA R1, R4, R5
    14 => x"19",
    15 => x"48",

  --WAR Style Scenario
   -- ADA R7, R2, R1
    16 => x"14",
    17 => x"78",
  -- ADA R2, R3, R4
    18 => x"17",
    19 => x"10",
    -- 0x0014 : LLI R5, 0
    20 => x"3A",
    21 => x"00",
    -- ADA R6, R5, R5
    -- result = 0
    -- should set Z flag
    22 => x"1B",
    23 => x"70",
    -- ADC R7, R6, R1
    -- dependent on previous flags
    24 => x"1C",
    25 => x"79",

    -- NAND R1 R5 R6
    -- 0010 101 110 001 000
    26 => x"2B",
    27 => x"88",
    
    -- ADI R2(rb) r1 1
    28 => x"02",
    29 => x"81",
    -- ACW R5 R3 R4
    30 => x"17",
    31 => x"2f",
    -- NDZ
    32 => x"27",
    33 => x"31",   
-- NCC
   34 => x"27",
   35 => x"36", 
     
    others => x"00"
);
begin


    dut : entity work.ss_top
        port map(
            clk     => clk,
            rst     => rst,
            imem_in => imem,
            arf_debug     => arf_debug,
            archFlag_debug=> archFlag_debug,  
            rrf_debug     => rrf_debug,
            frrf_debug    => frrf_debug,
            rob_debug     => rob_debug, 
            rs1_debug     => rs1_debug,
            rs2_debug     => rs2_debug              
        );


    clk_process : process
    begin

        while true loop

            clk <= '0';
            wait for CLK_PERIOD/2;

            clk <= '1';
            wait for CLK_PERIOD/2;

        end loop;

    end process;


    reset_process : process
    begin

        rst <= '1';

        wait for 30 ns;

        rst <= '0';

        wait for 1000 ns;

    end process;

end architecture;