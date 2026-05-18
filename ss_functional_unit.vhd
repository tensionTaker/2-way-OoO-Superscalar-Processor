library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.ss_package.ALL;


entity ss_functional_unit is
    Port (
        clk : in std_logic; 
        rst : in std_logic; 
        
        
        arf_p : in arf_array_t;
        rrf_p : in rrf_array_t;       
        rs_entry : in rs_entry_t;
        
        cdb      : out cdb_t                
    );
end ss_functional_unit;

architecture Behavioral of ss_functional_unit is
    signal complement_cz : std_logic_vector(2 downto 0);
    signal idx_previous  : integer;
begin

    main_combinational_block : process(all)
        variable vResult : std_logic_vector(DATA_WIDTH downto 0);
    begin
        complement_cz <= rs_entry.complement & rs_entry.condition;
        idx_previous  <= to_integer(unsigned(rs_entry.destinationArch));

        cdb.valid     <= '0';
        cdb.data      <= (others => '0');
        cdb.c_flag    <= '0';
        cdb.z_flag    <= '0';
        cdb.rr        <= (others => '0');
        cdb.rob_idx   <= (others => '0');
        cdb.flag_upd  <= '0';
        cdb.cond_true <= '0';
        if rs_entry.busy = '1' then
        case rs_entry.opcode is

            -- OP_ADD = "0001"
            when "0001" =>
                case complement_cz is

                    when "000" =>   -- unconditional ADD
                        vResult := std_logic_vector(
                            unsigned('0' & rs_entry.operand1) +
                            unsigned('0' & rs_entry.operand2));
                        cdb.valid     <= '1';
                        cdb.data      <= vResult(DATA_WIDTH-1 downto 0);
                        cdb.c_flag    <= vResult(DATA_WIDTH);
                        cdb.z_flag    <= '1' when vResult(DATA_WIDTH-1 downto 0) = (DATA_WIDTH-1 downto 0 => '0') else '0';
                        cdb.rr        <= rs_entry.destination;
                        cdb.rob_idx   <= rs_entry.rob_idx;
                        cdb.flag_upd  <= '1';
                        cdb.cond_true <= '1';

                    when "010" =>   -- ADD if caryy flag set
                        if rs_entry.carry_flag = '1' then
                            vResult := std_logic_vector(
                                unsigned('0' & rs_entry.operand1) +
                                unsigned('0' & rs_entry.operand2));
                            cdb.valid     <= '1';
                            cdb.data      <= vResult(DATA_WIDTH-1 downto 0);
                            cdb.c_flag    <= vResult(DATA_WIDTH);
                            cdb.z_flag    <= '1' when vResult(DATA_WIDTH-1 downto 0) = (DATA_WIDTH-1 downto 0 => '0') else '0';
                            cdb.rr        <= rs_entry.destination;
                            cdb.rob_idx   <= rs_entry.rob_idx;
                            cdb.flag_upd  <= '1';
                            cdb.cond_true <= '1';
                        else
                            cdb.data      <= rs_entry.old_dest_data;
                            cdb.valid     <= '1';
                            cdb.c_flag    <= rs_entry.carry_flag;
                            cdb.z_flag    <= rs_entry.zero_flag;
                            cdb.rr        <= rs_entry.destination;
                            cdb.rob_idx   <= rs_entry.rob_idx;
                            cdb.flag_upd  <= '1';
                            cdb.cond_true <= '1'; 
                        end if;
                    when "001" => -- if zero flag is set
                        if rs_entry.zero_flag = '1' then
                            vResult := std_logic_vector(
                                unsigned('0' & rs_entry.operand1) +
                                unsigned('0' & rs_entry.operand2));
                            cdb.valid     <= '1';
                            cdb.data      <= vResult(DATA_WIDTH-1 downto 0);
                            cdb.c_flag    <= vResult(DATA_WIDTH);
                            cdb.z_flag    <= '1' when vResult(DATA_WIDTH-1 downto 0) = (DATA_WIDTH-1 downto 0 => '0') else '0';
                            cdb.rr        <= rs_entry.destination;
                            cdb.rob_idx   <= rs_entry.rob_idx;
                            cdb.flag_upd  <= '1';
                            cdb.cond_true <= '1';
                        else
                            cdb.data      <= rs_entry.old_dest_data;
                            cdb.valid     <= '1';
                            cdb.c_flag    <= rs_entry.carry_flag;
                            cdb.z_flag    <= rs_entry.zero_flag;
                            cdb.rr        <= rs_entry.destination;
                            cdb.rob_idx   <= rs_entry.rob_idx;
                            cdb.flag_upd  <= '1';
                            cdb.cond_true <= '1'; -- for change    
                        end if;                        
                    when "011" =>  -- Add with Carry
                        vResult := std_logic_vector(
                            unsigned('0' & rs_entry.operand1) +
                            unsigned('0' & rs_entry.operand2) + ("0000000000000000" & rs_entry.carry_flag));
                        cdb.valid     <= '1';
                        cdb.data      <= vResult(DATA_WIDTH-1 downto 0);
                        cdb.c_flag    <= vResult(DATA_WIDTH);
                        cdb.z_flag    <= '1' when vResult(DATA_WIDTH-1 downto 0) = (DATA_WIDTH-1 downto 0 => '0') else '0';
                        cdb.rr        <= rs_entry.destination;
                        cdb.rob_idx   <= rs_entry.rob_idx;
                        cdb.flag_upd  <= '1';
                        cdb.cond_true <= '1';                                 
                    when "100" => -- reg c = reg A + comp(reg B)
                         vResult := std_logic_vector(
                            unsigned('0' & rs_entry.operand1) +
                            unsigned('0' & not(rs_entry.operand2)));
                        cdb.valid     <= '1';
                        cdb.data      <= vResult(DATA_WIDTH-1 downto 0);
                        cdb.c_flag    <= vResult(DATA_WIDTH);
                        cdb.z_flag    <= '1' when vResult(DATA_WIDTH-1 downto 0) = (DATA_WIDTH-1 downto 0 => '0') else '0';
                        cdb.rr        <= rs_entry.destination;
                        cdb.rob_idx   <= rs_entry.rob_idx;
                        cdb.flag_upd  <= '1';
                        cdb.cond_true <= '1';                         
                    when "110" => -- if carry set then reg c = reg a + comp(reg B)
                        if rs_entry.carry_flag = '1' then
                         vResult := std_logic_vector(
                            unsigned('0' & rs_entry.operand1) +
                            (unsigned('0' & not(rs_entry.operand2))));
                        cdb.valid     <= '1';
                        cdb.data      <= vResult(DATA_WIDTH-1 downto 0);
                        cdb.c_flag    <= vResult(DATA_WIDTH);
                        cdb.z_flag    <= '1' when vResult(DATA_WIDTH-1 downto 0) = (DATA_WIDTH-1 downto 0 => '0') else '0';
                        cdb.rr        <= rs_entry.destination;
                        cdb.rob_idx   <= rs_entry.rob_idx;
                        cdb.flag_upd  <= '1';
                        cdb.cond_true <= '1';  
                        else
                            cdb.data      <= rs_entry.old_dest_data;
                            cdb.valid     <= '1';
                            cdb.c_flag    <= rs_entry.carry_flag;
                            cdb.z_flag    <= rs_entry.zero_flag;
                            cdb.rr        <= rs_entry.destination;
                            cdb.rob_idx   <= rs_entry.rob_idx;
                            cdb.flag_upd  <= '1';
                            cdb.cond_true <= '1';     
                        end if;                    
                    when "101" => -- if zero flag is set 
                        if rs_entry.zero_flag = '1' then
                            vResult := std_logic_vector(
                                unsigned('0' & rs_entry.operand1) +
                                (unsigned('0' & not (rs_entry.operand2))));
                            cdb.valid     <= '1';
                            cdb.data      <= vResult(DATA_WIDTH-1 downto 0);
                            cdb.c_flag    <= vResult(DATA_WIDTH);
                            cdb.z_flag    <= '1' when vResult(DATA_WIDTH-1 downto 0) = (DATA_WIDTH-1 downto 0 => '0') else '0';
                            cdb.rr        <= rs_entry.destination;
                            cdb.rob_idx   <= rs_entry.rob_idx;
                            cdb.flag_upd  <= '1';
                            cdb.cond_true <= '1';  
                        else
                            cdb.data      <= rs_entry.old_dest_data;
                            cdb.valid     <= '1';
                            cdb.c_flag    <= rs_entry.carry_flag;
                            cdb.z_flag    <= rs_entry.zero_flag;
                            cdb.rr        <= rs_entry.destination;
                            cdb.rob_idx   <= rs_entry.rob_idx;
                            cdb.flag_upd  <= '1';
                            cdb.cond_true <= '1';         
                        end if;              
                    when "111" =>
                        vResult := std_logic_vector(
                            unsigned('0' & rs_entry.operand1) +
                            (unsigned('0' & not (rs_entry.operand2))) + ("0000000000000000" & rs_entry.carry_flag));
                        cdb.valid     <= '1';
                        cdb.data      <= vResult(DATA_WIDTH-1 downto 0);
                        cdb.c_flag    <= vResult(DATA_WIDTH);
                        cdb.z_flag    <= '1' when vResult(DATA_WIDTH-1 downto 0) = (DATA_WIDTH-1 downto 0 => '0') else '0';
                        cdb.rr        <= rs_entry.destination;
                        cdb.rob_idx   <= rs_entry.rob_idx;
                        cdb.flag_upd  <= '1';
                        cdb.cond_true <= '1';                     
                    when others =>
                        null;  
                end case;

            -- OP_NAND = "0010"
            when "0010" =>
                case complement_cz is

                    when "000" =>  
                        cdb.data      <= rs_entry.operand1 nand rs_entry.operand2;
                        cdb.valid     <= '1';
                        cdb.c_flag    <= '0';
                        cdb.z_flag    <= '1' when (rs_entry.operand1 nand rs_entry.operand2) = (DATA_WIDTH-1 downto 0 => '0') else '0';
                        cdb.rr        <= rs_entry.destination;
                        cdb.rob_idx   <= rs_entry.rob_idx;
                        cdb.flag_upd  <= '1';
                        cdb.cond_true <= '1';

                    when "010" =>   
                        if rs_entry.carry_flag = '1' then
                            cdb.data      <= rs_entry.operand1 nand rs_entry.operand2;
                            cdb.valid     <= '1';
                            cdb.c_flag    <= '0';
                            cdb.z_flag    <= '1' when (rs_entry.operand1 nand rs_entry.operand2) = (DATA_WIDTH-1 downto 0 => '0') else '0';
                            cdb.rr        <= rs_entry.destination;
                            cdb.rob_idx   <= rs_entry.rob_idx;
                            cdb.flag_upd  <= '1';
                            cdb.cond_true <= '1';
                        else
                            cdb.data      <= rs_entry.old_dest_data;
                            cdb.valid     <= '1';
                            cdb.c_flag    <= rs_entry.carry_flag;
                            cdb.z_flag    <= rs_entry.zero_flag;
                            cdb.rr        <= rs_entry.destination;
                            cdb.rob_idx   <= rs_entry.rob_idx;
                            cdb.flag_upd  <= '1';
                            cdb.cond_true <= '1';    
                        end if;
                    when "001" =>
                        if rs_entry.zero_flag = '1' then
                            cdb.data      <= rs_entry.operand1 nand rs_entry.operand2;
                            cdb.valid     <= '1';
                            cdb.c_flag    <= '0';
                            cdb.z_flag    <= '1' when (rs_entry.operand1 nand rs_entry.operand2) = (DATA_WIDTH-1 downto 0 => '0') else '0';
                            cdb.rr        <= rs_entry.destination;
                            cdb.rob_idx   <= rs_entry.rob_idx;
                            cdb.flag_upd  <= '1';
                            cdb.cond_true <= '1';
                        else
                            cdb.data      <= rs_entry.old_dest_data;
                            cdb.valid     <= '1';
                            cdb.c_flag    <= rs_entry.carry_flag;
                            cdb.z_flag    <= rs_entry.zero_flag;
                            cdb.rr        <= rs_entry.destination;
                            cdb.rob_idx   <= rs_entry.rob_idx;
                            cdb.flag_upd  <= '1';
                            cdb.cond_true <= '1';   
                        end if;                                               
                    when "100" => 
                            cdb.data      <= rs_entry.operand1 nand (not rs_entry.operand2);
                            cdb.valid     <= '1';
                            cdb.c_flag    <= '0';
                            cdb.z_flag    <= '1' when (rs_entry.operand1 nand (not rs_entry.operand2)) = (DATA_WIDTH-1 downto 0 => '0') else '0';
                            cdb.rr        <= rs_entry.destination;
                            cdb.rob_idx   <= rs_entry.rob_idx;
                            cdb.flag_upd  <= '1';
                            cdb.cond_true <= '1';                         
                    when "110" => 
                        if rs_entry.carry_flag = '1' then
                            cdb.data      <= rs_entry.operand1 nand (not rs_entry.operand2);
                            cdb.valid     <= '1';
                            cdb.c_flag    <= '0';
                            cdb.z_flag    <= '1' when (rs_entry.operand1 nand (not rs_entry.operand2)) = (DATA_WIDTH-1 downto 0 => '0') else '0';
                            cdb.rr        <= rs_entry.destination;
                            cdb.rob_idx   <= rs_entry.rob_idx;
                            cdb.flag_upd  <= '1';
                            cdb.cond_true <= '1'; 
                        else
                            cdb.data      <= rs_entry.old_dest_data;
                            cdb.valid     <= '1';
                            cdb.c_flag    <= rs_entry.carry_flag;
                            cdb.z_flag    <= rs_entry.zero_flag;
                            cdb.rr        <= rs_entry.destination;
                            cdb.rob_idx   <= rs_entry.rob_idx;
                            cdb.flag_upd  <= '1';
                            cdb.cond_true <= '1';  
                        end if;                    
                    when "101" =>
                        if rs_entry.zero_flag = '1' then
                            cdb.data      <= rs_entry.operand1 nand (not rs_entry.operand2);
                            cdb.valid     <= '1';
                            cdb.c_flag    <= '0';
                            cdb.z_flag    <= '1' when (rs_entry.operand1 nand (not rs_entry.operand2)) = (DATA_WIDTH-1 downto 0 => '0') else '0';
                            cdb.rr        <= rs_entry.destination;
                            cdb.rob_idx   <= rs_entry.rob_idx;
                            cdb.flag_upd  <= '1';
                            cdb.cond_true <= '1';  
                        else
                            cdb.data      <= rs_entry.old_dest_data;
                            cdb.valid     <= '1';
                            cdb.c_flag    <= rs_entry.carry_flag;
                            cdb.z_flag    <= rs_entry.zero_flag;
                            cdb.rr        <= rs_entry.destination;
                            cdb.rob_idx   <= rs_entry.rob_idx;
                            cdb.flag_upd  <= '1';
                            cdb.cond_true <= '1'; 
                        end if;                                 
                    when others =>
                        null;  
                end case;
                

            -- OP_LLI = "0011"
            when "0011" =>
                cdb.data      <= rs_entry.operand1;
                cdb.valid     <= '1';
                cdb.c_flag    <= rs_entry.carry_flag;
                cdb.z_flag    <= rs_entry.zero_flag;
                cdb.rr        <= rs_entry.destination;
                cdb.rob_idx   <= rs_entry.rob_idx;
                cdb.flag_upd  <= '0';
                cdb.cond_true <= '1';

            -- OP_ADI = "0000"
            when "0000" =>
                vResult := std_logic_vector(
                    unsigned('0' & rs_entry.operand1) +
                    unsigned('0' & rs_entry.operand2));
                cdb.valid     <= '1';
                cdb.data      <= vResult(DATA_WIDTH-1 downto 0);
                cdb.c_flag    <= vResult(DATA_WIDTH);
                cdb.z_flag    <= '1' when vResult(DATA_WIDTH-1 downto 0) = (DATA_WIDTH-1 downto 0 => '0') else '0';
                cdb.rr        <= rs_entry.destination;
                cdb.rob_idx   <= rs_entry.rob_idx;
                cdb.flag_upd  <= '1';
                cdb.cond_true <= '1';

            when others =>
                null;   

        end case;
        else 
            cdb.valid     <= '0';
            cdb.data      <= (others => '0');
            cdb.c_flag    <= '0';
            cdb.z_flag    <= '0';
            cdb.rr        <= (others => '0');
            cdb.rob_idx   <= (others => '0');
            cdb.flag_upd  <= '0';
            cdb.cond_true <= '0';        
        end if;
    end process;

end Behavioral;