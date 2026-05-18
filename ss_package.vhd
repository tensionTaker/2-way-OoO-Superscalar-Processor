library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;


package ss_package is
    
    constant DATA_WIDTH : integer := 16;
    constant REG_AW     : integer := 3;
    
    constant IMEM_DEPTH : integer := 1024;
    constant IMEM_ADDR  : integer := 10;

    constant ROB_DEPTH  : integer := 32;
    constant ROB_AW     : integer := 5;
    
    constant RS_DEPTH   : integer := 8;
    constant RS_AW      : integer := 3;
    
    constant RRF_DEPTH  : integer := 32;
    constant RRF_AW     : integer := 5;
    constant ARF_DEPTH  : integer := 8;
    
    constant OP_ADD  : std_logic_vector(3 downto 0) := "0001";
    constant OP_NAND : std_logic_vector(3 downto 0) := "0010";
    constant OP_LLI  : std_logic_vector(3 downto 0) := "0011";
    constant OP_ADI  : std_logic_vector(3 downto 0) := "0000";
    
   
    type rob_entry_t is record
        busy            : std_logic;
        issue           : std_logic;
        finished        : std_logic;
        pc              : std_logic_vector(IMEM_ADDR-1 downto 0);
        rr              : std_logic_vector(RRF_AW-1 downto 0);
        -- Later Added  
        destinationArch : std_logic_vector(REG_AW-1 downto 0);
        flagArchUpd     : std_logic;
        dstArchUpd      : std_logic;
        --       
        valid           : std_logic;
    end record;

    type rob_array_t is array (0 to ROB_DEPTH-1) of rob_entry_t;

    type rs_entry_t is record
        busy        : std_logic;
        
        opcode      : std_logic_vector(3 downto 0);
        
        operand1    : std_logic_vector(DATA_WIDTH-1 downto 0);
        valid1      : std_logic;
        
        operand2    : std_logic_vector(DATA_WIDTH-1 downto 0);
        valid2      : std_logic;
        
        condition       : std_logic_vector(1 downto 0);
        conditionValid  : std_logic; -- not needed just transferring instruction
        complement       : std_logic;
        complementValid  : std_logic;-- not needed just transferring instruction 
        
        destination      : std_logic_vector(RRF_AW-1 downto 0); -- RRF destination ROB 
        
        destinationArch  : std_logic_vector(2 downto 0);
        --
        rob_idx          : std_logic_vector(ROB_AW-1 downto 0); 
        ready            : std_logic;
        
        -- old_data_handling 
        old_dest_data   : std_logic_vector(DATA_WIDTH-1 downto 0);
        old_dest_valid  : std_logic;
        old_dest_tag    : std_logic_vector(RRF_AW-1 downto 0);        
        
        -- Entries here for flag handling 
        zero_flag        : std_logic;
        zero_flag_valid  : std_logic;
        carry_flag       : std_logic;
        carry_flag_valid : std_logic;            
        flag_tag         : std_logic_vector(RRF_AW-1 downto 0);
    end record;

    type rs_array_t is array (0 to RS_DEPTH-1) of rs_entry_t;

    type arf_entry_t is record
        data : std_logic_vector(DATA_WIDTH-1 downto 0);
        busy : std_logic;
        tag  : std_logic_vector(RRF_AW-1 downto 0);
    end record;

    type arf_array_t is array (0 to ARF_DEPTH-1) of arf_entry_t;
    
    -- Architecture flag register 
    type arch_flag is record
        zero_f   : std_logic;
        carry_f  : std_logic;
        last_tag : std_logic_vector(RRF_AW-1 downto 0); 
        busy     : std_logic;
    end record;
    
    -- Look rrf_entry_t and flag_entry_t as joined as they will be treated like that in code.

    type rrf_entry_t is record
        data  : std_logic_vector(DATA_WIDTH-1 downto 0);
        valid : std_logic;
        busy  : std_logic;
    end record;

    type rrf_array_t is array (0 to RRF_DEPTH-1) of rrf_entry_t;
    
    type flag_entry_t is record
         zflag : std_logic;
         cflag : std_logic;
    end record;

    type flag_array_t is array (0 to RRF_DEPTH-1) of flag_entry_t;
    
    type imem_t is array (0 to 2047) of std_logic_vector(7 downto 0);
   
    type cdb_t is record
        valid    : std_logic;
        rr       : std_logic_vector(RRF_AW-1 downto 0);
        data     : std_logic_vector(DATA_WIDTH-1 downto 0);
        rob_idx  : std_logic_vector(ROB_AW-1 downto 0);
        c_flag   : std_logic;
        z_flag   : std_logic;
        flag_upd : std_logic;
        cond_true: std_logic; 
    end record;
      
    procedure resolve_reg(
        reg_addr : in  std_logic_vector(REG_AW-1 downto 0);
        arf      : in  arf_array_t;
        rrf      : in  rrf_array_t; 
        cdb1     : in  cdb_t;    
        cdb2     : in  cdb_t; 
        signal val      : out std_logic_vector(DATA_WIDTH-1 downto 0);
        signal rdy      : out std_logic
    ); 
    
    procedure resolve_flag(
        archFlag : arch_flag;
        rrf      : in  rrf_array_t;
        frrf     : in  flag_array_t;          
        cdb1     : in  cdb_t;    
        cdb2     : in  cdb_t; 
        signal c_flag      : out std_logic;
        signal z_flag      : out std_logic;
        signal c_flag_valid      : out std_logic;
        signal z_flag_valid      : out std_logic;
        signal rs_flag_tag       : out std_logic_vector(RRF_AW-1 downto 0)        
    );     
    
     function needs_flag(op : std_logic_vector(3 downto 0); cz : std_logic_vector(1 downto 0)) return boolean;
     function produces_flags(op : std_logic_vector(3 downto 0)) return boolean;                           
end package ss_package;

package body ss_package is 
        procedure resolve_reg(
            reg_addr : in  std_logic_vector(REG_AW-1 downto 0);
            arf      : in  arf_array_t; 
            rrf      : in  rrf_array_t; 
            cdb1     : in  cdb_t;    
            cdb2     : in  cdb_t;     
            signal val      : out std_logic_vector(DATA_WIDTH-1 downto 0);
            signal rdy      : out std_logic
        )is
            variable idx : integer;
        begin
            idx := to_integer(unsigned(reg_addr));
            if idx = 0 then
                val <= (others => '0');
                rdy <= '1';
            elsif arf(idx).busy = '0' then
                val <= arf(idx).data;
                rdy <= '1';
            else
                if rrf(to_integer(unsigned(arf(idx).tag))).valid = '1' then
                    val <= rrf(to_integer(unsigned(arf(idx).tag))).data;
                    rdy <= '1';
                elsif cdb1.valid = '1' and cdb1.rr = arf(idx).tag then
                    val <= cdb1.data;
                    rdy <= '1';
                elsif cdb2.valid = '1' and cdb2.rr = arf(idx).tag then
                    val <= cdb2.data;
                    rdy <= '1';
                else
                    val <= "00000000000" & arf(idx).tag;
                    rdy <= '0';
                end if;
            end if;
        end procedure;
        
    procedure resolve_flag(
        archFlag : arch_flag;
        rrf      : in  rrf_array_t;
        frrf     : in  flag_array_t;          
        cdb1     : in  cdb_t;    
        cdb2     : in  cdb_t; 
        signal c_flag      : out std_logic;
        signal z_flag      : out std_logic;
        signal c_flag_valid      : out std_logic;
        signal z_flag_valid      : out std_logic;
        signal rs_flag_tag       : out std_logic_vector(RRF_AW-1 downto 0)
    ) is
        variable tag_idx : integer;
    begin
        tag_idx := to_integer(unsigned(archFlag.last_tag));
        if (archFlag.busy = '0') then
            z_flag <= archFlag.zero_f;
            c_flag <= archFlag.carry_f;
            c_flag_valid <= '1';
            z_flag_valid <= '1';
            rs_flag_tag  <= "00000"; -- Not needed, is dont care as flags are valid           
        elsif (rrf(tag_idx).valid = '1') then
            z_flag <= frrf(tag_idx).zflag;
            c_flag <= frrf(tag_idx).cflag;
            c_flag_valid <= '1';
            z_flag_valid <= '1';
            rs_flag_tag  <= "00000";                       
        elsif (cdb1.rr = archFlag.last_tag) then
            z_flag <= cdb1.z_flag;
            c_flag <= cdb1.c_flag;
            c_flag_valid <= '1';
            z_flag_valid <= '1';
            rs_flag_tag  <= "00000";                       
        elsif (cdb2.rr = archFlag.last_tag) then
            z_flag <= cdb2.z_flag;
            c_flag <= cdb2.c_flag;
            c_flag_valid <= '1';
            z_flag_valid <= '1';
            rs_flag_tag  <= "00000";                       
        else 
            z_flag <= '0';
            c_flag <= '0';
            c_flag_valid <= '0';            
            z_flag_valid <= '0';
            rs_flag_tag  <= archFlag.last_tag; -- this will help update flags later in RS                       
        end if;
    end procedure;
        
    function needs_flag(op : std_logic_vector(3 downto 0); cz : std_logic_vector(1 downto 0)) return boolean is
    begin
        if (op = OP_ADD or op = OP_NAND) and (cz = "10" or cz = "11" or cz = "01") then
            return true;
        end if;
        return false;
    end function;

    function produces_flags(op : std_logic_vector(3 downto 0)) return boolean is
    begin
        return (op = OP_ADD) or (op = OP_NAND) or (op = OP_ADI);
    end function;        
end package body ss_package;