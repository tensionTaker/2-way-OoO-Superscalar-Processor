library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.numeric_std.all;
use work.ss_package.ALL;

entity ss_core is 
    port(
        clk : in std_logic;
        rst : in std_logic;
        
        instr1_valid     : in  std_logic;
        instr1_opcode    : in  std_logic_vector(3 downto 0);
        instr1_ra        : in  std_logic_vector(REG_AW-1 downto 0);
        instr1_rb        : in  std_logic_vector(REG_AW-1 downto 0);
        instr1_rc        : in  std_logic_vector(REG_AW-1 downto 0);
        instr1_complement: in  std_logic;
        instr1_cz        : in  std_logic_vector(1 downto 0);
        instr1_immediate : in  std_logic_vector(DATA_WIDTH-1 downto 0);
        instr1_pc        : in  std_logic_vector(IMEM_ADDR-1 downto 0);

        instr2_valid     : in  std_logic;
        instr2_opcode    : in  std_logic_vector(3 downto 0);
        instr2_ra        : in  std_logic_vector(REG_AW-1 downto 0);
        instr2_rb        : in  std_logic_vector(REG_AW-1 downto 0);
        instr2_rc        : in  std_logic_vector(REG_AW-1 downto 0);
        instr2_complement: in  std_logic;
        instr2_cz        : in  std_logic_vector(1 downto 0);
        instr2_immediate : in  std_logic_vector(DATA_WIDTH-1 downto 0);
        instr2_pc        : in  std_logic_vector(IMEM_ADDR-1 downto 0);
        
        stall: out std_logic;
        arf_debug     : out arf_array_t;
        archFlag_debug: out arch_flag;  
        rrf_debug     : out rrf_array_t;
        frrf_debug    : out flag_array_t;
        rob_debug     : out rob_array_t; 
        rs1_debug     : out rs_array_t;
        rs2_debug     : out rs_array_t
    );
end entity;

architecture behav_core of ss_core is

    constant ROB_ENTRY_INIT : rob_entry_t := (
        busy     => '0', 
        issue    => '0', 
        finished => '0',
        pc       => (others => '0'), 
        rr => (others => '0'),
        destinationArch => (others => '0'),
        flagArchUpd => '0', 
        dstArchUpd => '0',
        valid => '0'
    );

    constant RS_ENTRY_INIT : rs_entry_t := (
        busy => '0', 
        opcode => (others => '0'),
        operand1 => (others => '0'), 
        valid1 => '0',
        operand2 => (others => '0'), 
        valid2 => '0',
        condition => (others => '0'), 
        conditionValid => '0',
        complement => '0', 
        complementValid => '0',
        destination => (others => '0'), 
        destinationArch => (others => '0'),
        rob_idx => (others => '0'), 
        ready => '0',
        zero_flag => '0', 
        zero_flag_valid => '1',
        carry_flag => '0', 
        carry_flag_valid => '1',
        flag_tag => (others => '0'),
        old_dest_data  => (others => '0'),
        old_dest_valid  => '0',
        old_dest_tag   => (others => '0')
    );

    constant ARF_ENTRY_INIT : arf_entry_t := (
        data => (others => '0'), busy => '0', tag => (others => '0')
    );

    constant RRF_ENTRY_INIT : rrf_entry_t := (
        data => (others => '0'), valid => '0', busy => '0'
    );

    signal arf     : arf_array_t  := (others => ARF_ENTRY_INIT);
    signal archFlag: arch_flag    := (zero_f=>'0', carry_f=>'0', last_tag=>(others=>'0'), busy=>'0');
    signal rrf     : rrf_array_t  := (others => RRF_ENTRY_INIT);
    signal frrf    : flag_array_t := (others => (zflag=>'0', cflag=>'0'));
    signal rob     : rob_array_t  := (others => ROB_ENTRY_INIT);
    signal rs1     : rs_array_t   := (others => RS_ENTRY_INIT);
    signal rs2     : rs_array_t   := (others => RS_ENTRY_INIT);

    signal instr1_opr1 : std_logic_vector(DATA_WIDTH-1 downto 0);
    signal instr1_src1 : std_logic_vector(REG_AW downto 0);
    signal instr1_opr1_valid : std_logic;
    signal instr1_opr2 : std_logic_vector(DATA_WIDTH-1 downto 0);
    signal instr1_src2 : std_logic_vector(REG_AW downto 0);
    signal instr1_opr2_valid : std_logic;
    signal instr1_dst  : std_logic_vector(REG_AW-1 downto 0);

    signal instr2_opr1 : std_logic_vector(DATA_WIDTH-1 downto 0);
    signal instr2_src1 : std_logic_vector(REG_AW downto 0);
    signal instr2_opr1_valid : std_logic;
    signal instr2_opr2 : std_logic_vector(DATA_WIDTH-1 downto 0);
    signal instr2_src2 : std_logic_vector(REG_AW downto 0);
    signal instr2_opr2_valid : std_logic;
    signal instr2_dst  : std_logic_vector(REG_AW-1 downto 0);

    signal arf_tag_c1   : std_logic_vector(RRF_AW-1 downto 0);
    signal arf_busy_c1  : std_logic;
    signal arf_tag_c2   : std_logic_vector(RRF_AW-1 downto 0);
    signal arf_busy_c2  : std_logic;
    signal rrf_valid_c1 : std_logic;
    signal rrf_busy_c1  : std_logic;
    signal rrf_valid_c2 : std_logic;
    signal rrf_busy_c2  : std_logic;

    signal free_rrf0 : integer range 0 to RRF_DEPTH;
    signal free_rrf1 : integer range 0 to RRF_DEPTH;

    signal rs1_free_idx : integer range 0 to RS_DEPTH;
    signal rs2_free_idx : integer range 0 to RS_DEPTH;
    signal rs1_has_free : std_logic;
    signal rs2_has_free : std_logic;

    signal rs_full        : boolean;
    signal rob_full       : boolean;
    signal rrf_full       : boolean;
    signal stall_internal : std_logic;

    signal i1_dispatch : boolean;
    signal i2_dispatch : boolean;

    signal issue1       : boolean;
    signal issue2       : boolean;
    signal issue_index1 : integer;
    signal issue_index2 : integer;

    signal z_flag_valid_c1, c_flag_valid_c1 : std_logic;
    signal z_flag_valid_c2, c_flag_valid_c2 : std_logic;
    signal rs1_c_flag_c, rs1_z_flag_c : std_logic;
    signal rs2_c_flag_c, rs2_z_flag_c : std_logic;
    signal rs1_flag_tag_c : std_logic_vector(RRF_AW-1 downto 0);
    signal rs2_flag_tag_c : std_logic_vector(RRF_AW-1 downto 0);

    signal cdb1 : cdb_t;
    signal cdb2 : cdb_t;

    signal issued_instr1 : rs_entry_t;
    signal issued_instr2 : rs_entry_t;

    signal arf_copy1 : arf_array_t;
    signal rrf_copy1 : rrf_array_t;
    signal arf_copy2 : arf_array_t;
    signal rrf_copy2 : rrf_array_t;

    signal i1_modifies_flag : boolean;
    signal i2_modifies_flag : boolean;
    signal i1_needs_flag    : boolean;
    signal i2_needs_flag    : boolean;

    signal arch_flag_tag_c  : std_logic_vector(RRF_AW-1 downto 0);
    signal arch_flag_busy_c : std_logic;

    signal rob_dispatch_i1_idx : std_logic_vector(ROB_AW-1 downto 0);
    signal rob_dispatch_i2_idx : std_logic_vector(ROB_AW-1 downto 0);
    signal rob_tail        : std_logic_vector(ROB_AW-1 downto 0);
    signal rob_head        : std_logic_vector(ROB_AW-1 downto 0);
    signal rob_count_free  : integer;
    signal rob_fill_idx1   : integer;
    signal rob_fill_idx2   : integer;
    signal broadcast_idx1  : integer;
    signal broadcast_idx2  : integer;

    signal commit : std_logic;

    signal instr1_old_dest_data  : std_logic_vector(DATA_WIDTH-1 downto 0);
    signal instr1_old_dest_valid : std_logic;
    signal instr1_old_dest_tag   : std_logic_vector(RRF_AW-1 downto 0);
    
    signal instr2_old_dest_data  : std_logic_vector(DATA_WIDTH-1 downto 0);
    signal instr2_old_dest_valid : std_logic;    
    signal instr2_old_dest_tag   : std_logic_vector(RRF_AW-1 downto 0);
begin

        arf_debug       <= arf;    
        archFlag_debug  <= archFlag;
        rrf_debug       <= rrf;
        frrf_debug      <= frrf;
        rob_debug       <= rob;
        rs1_debug       <= rs1;
        rs2_debug       <= rs2;
    instr1_old_dest_tag <= instr1_old_dest_data(RRF_AW-1 downto 0);
    instr2_old_dest_tag <= instr2_old_dest_data(RRF_AW-1 downto 0);
    
    -- Free-entry search: RRF
    rrf_free_entries : process(all)
        variable f0, f1 : integer range 0 to RRF_DEPTH;
        variable ok0, ok1 : boolean;
    begin
        f0 := RRF_DEPTH; f1 := RRF_DEPTH;
        ok0 := false;    ok1 := false;
        for i in 0 to RRF_DEPTH-1 loop
            if rrf(i).busy = '0' then
                if not ok0 then 
                    f0 := i; ok0 := true;
                elsif not ok1 then 
                    f1 := i; ok1 := true;
                end if;
            end if;
        end loop;
        free_rrf0 <= f0; free_rrf1 <= f1;
    end process;

    -- Free-entry search: RS1
    rs1_free_index : process(all)
        variable idx : integer range 0 to RS_DEPTH;
        variable ok  : boolean;
    begin
        idx := RS_DEPTH; ok := false;
        for i in 0 to RS_DEPTH-1 loop
            if rs1(i).busy = '0' and not ok then idx := i; ok := true; end if;
        end loop;
        rs1_free_idx <= idx;
        if ok then rs1_has_free <= '1'; else rs1_has_free <= '0'; end if;
    end process;

    -- Free-entry search: RS2
    rs2_free_index : process(all)
        variable idx : integer range 0 to RS_DEPTH;
        variable ok  : boolean;
    begin
        idx := RS_DEPTH; 
        ok := false;
        for i in 0 to RS_DEPTH-1 loop
            if rs2(i).busy = '0' and not ok then 
                idx := i; 
                ok := true; 
            end if;
        end loop;
        rs2_free_idx <= idx;
        if ok then 
            rs2_has_free <= '1'; 
        else 
            rs2_has_free <= '0'; 
        end if;
    end process;

    rs_full   <= true when (rs1_has_free = '0' or rs2_has_free = '0') else false;
    rrf_full  <= true when (free_rrf0 = RRF_DEPTH or free_rrf1 = RRF_DEPTH) else false;
    rob_full  <= true when (rob_count_free < 2) else false;

    stall_internal <= '1' when (rs_full or rrf_full or rob_full) else '0';
    stall <= stall_internal;

    -- Source / destination decode
    src_dst_sel_1 : process(all)
    begin
        if instr1_opcode = OP_LLI then
            instr1_dst <= instr1_ra; 
            instr1_src1 <= "1000"; 
            instr1_src2 <= "1000";
        elsif instr1_opcode = OP_ADI then
            instr1_dst <= instr1_rb; 
            instr1_src1 <= '0' & instr1_ra;
            instr1_src2 <= "1000";
        elsif instr1_opcode = OP_ADD or instr1_opcode = OP_NAND then
            instr1_dst <= instr1_rc; 
            instr1_src1 <= '0' & instr1_ra; 
            instr1_src2 <= '0' & instr1_rb;
        else
            instr1_dst <= (others=>'0'); 
            instr1_src1 <= "1000"; 
            instr1_src2 <= "1000";
        end if;
    end process;

    src_dst_sel_2 : process(all)
    begin
        if instr2_opcode = OP_LLI then
            instr2_dst <= instr2_ra; 
            instr2_src1 <= "1000"; 
            instr2_src2 <= "1000";
        elsif instr2_opcode = OP_ADI then
            instr2_dst <= instr2_rb; 
            instr2_src1 <= '0' & instr2_ra; 
            instr2_src2 <= "1000";
        elsif instr2_opcode = OP_ADD or instr2_opcode = OP_NAND then
            instr2_dst <= instr2_rc; 
            instr2_src1 <= '0' & instr2_ra; 
            instr2_src2 <= '0' & instr2_rb;
        else
            instr2_dst <= (others=>'0'); 
            instr2_src1 <= "1000"; 
            instr2_src2 <= "1000";
        end if;
    end process;

    -- Register rename / source read
    source_read_rename : process(all)
    begin
        if instr1_valid = '1' then
            -- Resolving instr1 sources
            if instr1_src1 /= "1000" then
                resolve_reg(instr1_src1(2 downto 0), arf, rrf, cdb1, cdb2, instr1_opr1, instr1_opr1_valid);
            else
                instr1_opr1 <= instr1_immediate; 
                instr1_opr1_valid <= '1';
            end if;
            if instr1_src2 /= "1000" then
                resolve_reg(instr1_src2(2 downto 0), arf, rrf, cdb1, cdb2, instr1_opr2, instr1_opr2_valid);
            else
                instr1_opr2 <= instr1_immediate; 
                instr1_opr2_valid <= '1';
            end if;
            
            if i1_needs_flag then
                resolve_reg(instr1_dst, arf, rrf, cdb1, cdb2, instr1_old_dest_data, instr1_old_dest_valid);
            else 
                instr1_old_dest_data <= (others => '0');
                instr1_old_dest_valid <= '1';    
            end if;
            
            arf_tag_c1  <= std_logic_vector(to_unsigned(free_rrf0, RRF_AW));
            arf_busy_c1 <= '1';
            rrf_valid_c1 <= '0';
            rrf_busy_c1  <= '1';

            if instr2_valid = '1' then
                if instr1_dst = instr2_src1(2 downto 0) and instr1_dst = instr2_src2(2 downto 0) then
                    instr2_opr1 <= "00000000000" & arf_tag_c1; 
                    instr2_opr1_valid <= '0';
                    instr2_opr2 <= "00000000000" & arf_tag_c1; 
                    instr2_opr2_valid <= '0';
                elsif instr1_dst = instr2_src1(2 downto 0) then
                    instr2_opr1 <= "00000000000" & arf_tag_c1; 
                    instr2_opr1_valid <= '0';
                    if instr2_src2 /= "1000" then
                        resolve_reg(instr2_src2(2 downto 0), arf, rrf, cdb1, cdb2, instr2_opr2, instr2_opr2_valid);
                    else
                        instr2_opr2 <= instr2_immediate; 
                        instr2_opr2_valid <= '1';
                    end if;
                elsif instr1_dst = instr2_src2(2 downto 0) then
                    instr2_opr2 <= "00000000000" & arf_tag_c1; 
                    instr2_opr2_valid <= '0';
                    if instr2_src1 /= "1000" then
                        resolve_reg(instr2_src1(2 downto 0), arf, rrf, cdb1, cdb2, instr2_opr1, instr2_opr1_valid);
                    else
                        instr2_opr1 <= instr2_immediate; 
                        instr2_opr1_valid <= '1';
                    end if;
                else
                    if instr2_src1 /= "1000" then
                        resolve_reg(instr2_src1(2 downto 0), arf, rrf, cdb1, cdb2, instr2_opr1, instr2_opr1_valid);
                    else
                        instr2_opr1 <= instr2_immediate; 
                        instr2_opr1_valid <= '1';
                    end if;
                    if instr2_src2 /= "1000" then
                        resolve_reg(instr2_src2(2 downto 0), arf, rrf, cdb1, cdb2, instr2_opr2, instr2_opr2_valid);
                    else
                        instr2_opr2 <= instr2_immediate; 
                        instr2_opr2_valid <= '1';
                    end if;
                end if;
                if i2_needs_flag then
                    if instr1_dst = instr2_dst then
                        instr2_old_dest_data <= "00000000000" & arf_tag_c1;
                        instr2_old_dest_valid <= '0';
                    else
                        resolve_reg(instr2_dst, arf, rrf, cdb1, cdb2, instr2_old_dest_data, instr2_old_dest_valid);
                    end if;
                else
                    instr2_old_dest_data <= (others => '0');
                    instr2_old_dest_valid <= '1';                                  
                end if;  
                arf_tag_c2  <= std_logic_vector(to_unsigned(free_rrf1, RRF_AW));
                arf_busy_c2 <= '1';
                rrf_busy_c2 <= '1';
                rrf_valid_c2 <= '0';
            else
                instr2_opr1 <= (others=>'0'); instr2_opr1_valid <= '0';
                instr2_opr2 <= (others=>'0'); instr2_opr2_valid <= '0';
                arf_tag_c2  <= (others=>'0');
                arf_busy_c2 <= '0';
                rrf_busy_c2 <= '0';
                rrf_valid_c2 <= '0';
            end if;
        else
            instr1_opr1 <= (others=>'0'); instr1_opr1_valid <= '0';
            instr1_opr2 <= (others=>'0'); instr1_opr2_valid <= '0';
            arf_tag_c1  <= (others=>'0'); arf_busy_c1 <= '0';
            rrf_valid_c1 <= '0'; rrf_busy_c1 <= '0';
            instr2_opr1 <= (others=>'0'); instr2_opr1_valid <= '0';
            instr2_opr2 <= (others=>'0'); instr2_opr2_valid <= '0';
            arf_tag_c2  <= (others=>'0'); arf_busy_c2 <= '0';
            rrf_busy_c2 <= '0'; rrf_valid_c2 <= '0';
        end if;
    end process;

    -- RRF process
    rrf_process : process(clk, rst)
    begin
        if rst = '1' then
            rrf <= (others => RRF_ENTRY_INIT);
        elsif rising_edge(clk) then
            if i1_dispatch then
                rrf(free_rrf0).busy  <= '1';
                rrf(free_rrf0).valid <= '0';
            end if;
            if i2_dispatch then
                rrf(free_rrf1).busy  <= '1';
                rrf(free_rrf1).valid <= '0';
            end if;
            if cdb1.valid = '1' then
                for i in 0 to RRF_DEPTH-1 loop
                    if rrf(i).busy = '1' and to_integer(unsigned(cdb1.rr)) = i then
                        rrf(i).data  <= cdb1.data;
                        rrf(i).valid <= '1';
                    end if;
                end loop;
            end if;
            if cdb2.valid = '1' then
                for i in 0 to RRF_DEPTH-1 loop
                    if rrf(i).busy = '1' and to_integer(unsigned(cdb2.rr)) = i then
                        rrf(i).data  <= cdb2.data;
                        rrf(i).valid <= '1';
                    end if;
                end loop;
            end if;
            if commit = '1' then
                rrf(to_integer(unsigned(rob(to_integer(unsigned(rob_head))).rr))) <= RRF_ENTRY_INIT;
            end if;
        end if;
    end process;

    -- Flag RRF process
    frrf_process : process(clk, rst)
    begin
        if rst = '1' then
            frrf <= (others => (cflag=>'0', zflag=>'0'));
        elsif rising_edge(clk) then
            if cdb1.valid = '1' then
                for i in 0 to RRF_DEPTH-1 loop
                    if rrf(i).busy = '1' and to_integer(unsigned(cdb1.rr)) = i then
                        frrf(i).cflag <= cdb1.c_flag;
                        frrf(i).zflag <= cdb1.z_flag;
                    end if;
                end loop;
            end if;
            if cdb2.valid = '1' then
                for i in 0 to RRF_DEPTH-1 loop
                    if rrf(i).busy = '1' and to_integer(unsigned(cdb2.rr)) = i then
                        frrf(i).cflag <= cdb2.c_flag;
                        frrf(i).zflag <= cdb2.z_flag;
                    end if;
                end loop;
            end if;
        end if;
    end process;


    i1_needs_flag    <= needs_flag(instr1_opcode, instr1_cz);
    i1_modifies_flag <= produces_flags(instr1_opcode);
    i2_needs_flag    <= needs_flag(instr2_opcode, instr2_cz);
    i2_modifies_flag <= produces_flags(instr2_opcode);

    determining_rs_flag_valids : process(all)
    begin
        if i1_needs_flag then
            resolve_flag(archFlag, rrf, frrf, cdb1, cdb2,
                         rs1_c_flag_c, rs1_z_flag_c, c_flag_valid_c1, z_flag_valid_c1, rs1_flag_tag_c);
            if i2_needs_flag then
                rs2_c_flag_c    <= '0'; 
                rs2_z_flag_c    <= '0';
                c_flag_valid_c2 <= '0'; 
                z_flag_valid_c2 <= '0';
                rs2_flag_tag_c  <= arf_tag_c1;
            else
                rs2_c_flag_c    <= '0'; 
                rs2_z_flag_c    <= '0';
                c_flag_valid_c2 <= '1'; 
                z_flag_valid_c2 <= '1';
                rs2_flag_tag_c  <= arf_tag_c1;
            end if;
        elsif i2_needs_flag then
            if i1_modifies_flag then
                rs1_c_flag_c    <= '0'; rs1_z_flag_c    <= '0';
                c_flag_valid_c1 <= '1'; z_flag_valid_c1 <= '1';
                rs1_flag_tag_c  <= arf_tag_c1;
                rs2_c_flag_c    <= '0'; rs2_z_flag_c    <= '0';
                c_flag_valid_c2 <= '0'; z_flag_valid_c2 <= '0';
                rs2_flag_tag_c  <= arf_tag_c1;
            else
                resolve_flag(archFlag, rrf, frrf, cdb1, cdb2,
                             rs2_c_flag_c, rs2_z_flag_c, c_flag_valid_c2, z_flag_valid_c2, rs2_flag_tag_c);
                rs1_c_flag_c    <= '0'; 
                rs1_z_flag_c    <= '0';
                c_flag_valid_c1 <= '1'; 
                z_flag_valid_c1 <= '1';
                rs1_flag_tag_c  <= arf_tag_c1;
            end if;
        else
            rs1_c_flag_c    <= '0'; 
            rs1_z_flag_c    <= '0';
            c_flag_valid_c1 <= '1'; 
            z_flag_valid_c1 <= '1';
            rs1_flag_tag_c  <= arf_tag_c1;
            rs2_c_flag_c    <= '0'; 
            rs2_z_flag_c    <= '0';
            c_flag_valid_c2 <= '1'; 
            z_flag_valid_c2 <= '1';
            rs2_flag_tag_c  <= arf_tag_c1;
        end if;
    end process;

    determining_arch_tag : process(all)
    begin
        if i2_modifies_flag and instr2_valid = '1' then
            arch_flag_tag_c <= arf_tag_c2; 
            arch_flag_busy_c <= '1';
        elsif i1_modifies_flag and instr1_valid = '1' then
            arch_flag_tag_c <= arf_tag_c1; 
            arch_flag_busy_c <= '1';
        else
            arch_flag_tag_c  <= archFlag.last_tag;
            arch_flag_busy_c <= archFlag.busy;
        end if;
    end process;

    -- Arch flag process
    arch_flag_process : process(clk, rst)
    begin
        if rst = '1' then
            archFlag <= (zero_f=>'0', carry_f=>'0', last_tag=>(others=>'0'), busy=>'0');
        elsif rising_edge(clk) then
            if commit = '1' then
                if archFlag.last_tag = rob(to_integer(unsigned(rob_head))).rr
                   and rob(to_integer(unsigned(rob_head))).flagArchUpd = '1' then
                    archFlag.busy    <= '0';
                    archFlag.zero_f  <= frrf(to_integer(unsigned(rob(to_integer(unsigned(rob_head))).rr))).zflag;
                    archFlag.carry_f <= frrf(to_integer(unsigned(rob(to_integer(unsigned(rob_head))).rr))).cflag;
                end if;
            end if;
            if i1_dispatch then
                archFlag.busy     <= arch_flag_busy_c;
                archFlag.last_tag <= arch_flag_tag_c;
            end if;
        end if;
    end process;


    arf_process : process(clk, rst)
        variable idx_arf1 : integer;
        variable idx_arf2 : integer;
        variable commit_dst : integer;
        variable commit_rr  : integer;
    begin
        if rst = '1' then
            arf <= (others => ARF_ENTRY_INIT);
        elsif rising_edge(clk) then            
            if commit = '1' then
                commit_dst := to_integer(unsigned(rob(to_integer(unsigned(rob_head))).destinationArch));
                commit_rr  := to_integer(unsigned(rob(to_integer(unsigned(rob_head))).rr));
                if rob(to_integer(unsigned(rob_head))).dstArchUpd = '1' then
                
                    arf(commit_dst).data <= rrf(commit_rr).data;
                    
                    if arf(commit_dst).tag = rob(to_integer(unsigned(rob_head))).rr then
                        arf(commit_dst).busy <= '0';
                        arf(commit_dst).tag  <= (others => '0');
                    end if;
                end if;
            end if;        
            if i1_dispatch then
                idx_arf1 := to_integer(unsigned(instr1_dst));
                arf(idx_arf1).busy <= arf_busy_c1;
                arf(idx_arf1).tag  <= arf_tag_c1;
                arf(0).data        <= "000000" & instr1_pc;
            end if;
            if i2_dispatch then
                idx_arf2 := to_integer(unsigned(instr2_dst));
                arf(idx_arf2).busy <= arf_busy_c2;
                arf(idx_arf2).tag  <= arf_tag_c2;
                arf(0).data        <= "000000" & instr2_pc;                
            end if;
        end if;
    end process;

 
    issue_process_c1 : process(all)
        variable flag : boolean;
    begin
        issue_index1 <= RS_DEPTH; 
        issue1 <= false; 
        flag := false;
        for i in RS_DEPTH-1 downto 0 loop
            if rs1(i).busy = '1' and rs1(i).valid1 = '1' and rs1(i).valid2 = '1'
               and rs1(i).carry_flag_valid = '1' and rs1(i).zero_flag_valid = '1'and rs1(i).old_dest_valid = '1' 
               and not flag then
                issue_index1 <= i; 
                flag := true; 
                issue1 <= true;
            end if;
        end loop;
    end process;

    issue_process_c2 : process(all)
        variable flag : boolean;
    begin
        issue_index2 <= RS_DEPTH; 
        issue2 <= false; 
        flag := false;
        for i in RS_DEPTH-1 downto 0 loop
            if rs2(i).busy = '1' and rs2(i).valid1 = '1' and rs2(i).valid2 = '1'
               and rs2(i).carry_flag_valid = '1' and rs2(i).zero_flag_valid = '1' and rs2(i).old_dest_valid = '1'
               and not flag then
                issue_index2 <= i; 
                flag := true; 
                issue2 <= true;
            end if;
        end loop;
    end process;

    i1_dispatch <= (instr1_valid = '1') and (stall_internal = '0');
    i2_dispatch <= (instr2_valid = '1') and (stall_internal = '0');

    -- RS process: dispatch + wake-up + issue/clear
    rs_process : process(clk, rst)
    begin
        if rst = '1' then
            rs1 <= (others => RS_ENTRY_INIT);
            rs2 <= (others => RS_ENTRY_INIT);
        elsif rising_edge(clk) then      
            -- CDB1 wake-up
            if cdb1.valid = '1' then
                for i in 0 to RS_DEPTH-1 loop
                    if rs1(i).busy = '1' then
                        if rs1(i).valid1 = '0' and rs1(i).operand1(RRF_AW-1 downto 0) = cdb1.rr then
                            rs1(i).valid1 <= '1'; 
                            rs1(i).operand1 <= cdb1.data;
                        end if;
                        if rs1(i).valid2 = '0' and rs1(i).operand2(RRF_AW-1 downto 0) = cdb1.rr then
                            rs1(i).valid2 <= '1'; 
                            rs1(i).operand2 <= cdb1.data;
                        end if;
                        if rs1(i).zero_flag_valid = '0' and rs1(i).flag_tag = cdb1.rr then
                            rs1(i).zero_flag <= cdb1.z_flag; 
                            rs1(i).zero_flag_valid <= '1';
                            rs1(i).carry_flag <= cdb1.c_flag; 
                            rs1(i).carry_flag_valid <= '1';
                        end if;
                        if rs1(i).old_dest_valid = '0' and rs1(i).old_dest_tag = cdb1.rr then
                            rs1(i).old_dest_valid <= '1';
                            rs1(i).old_dest_data  <= cdb1.data;
                        end if;                        
                    end if;
                    if rs2(i).busy = '1' then
                        if rs2(i).valid1 = '0' and rs2(i).operand1(RRF_AW-1 downto 0) = cdb1.rr then
                            rs2(i).valid1 <= '1'; 
                            rs2(i).operand1 <= cdb1.data;
                        end if;
                        if rs2(i).valid2 = '0' and rs2(i).operand2(RRF_AW-1 downto 0) = cdb1.rr then
                            rs2(i).valid2 <= '1'; 
                            rs2(i).operand2 <= cdb1.data;
                        end if;
                        if rs2(i).zero_flag_valid = '0' and rs2(i).flag_tag = cdb1.rr then
                            rs2(i).zero_flag <= cdb1.z_flag; 
                            rs2(i).zero_flag_valid <= '1';
                            rs2(i).carry_flag <= cdb1.c_flag; 
                            rs2(i).carry_flag_valid <= '1';
                        end if;
                        if rs2(i).old_dest_valid = '0' and rs2(i).old_dest_tag = cdb1.rr then
                            rs2(i).old_dest_valid <= '1';
                            rs2(i).old_dest_data  <= cdb1.data;
                        end if;                        
                    end if;
                end loop;
            end if;

            -- CDB2 wake-up
            if cdb2.valid = '1' then
                for i in 0 to RS_DEPTH-1 loop
                    if rs1(i).busy = '1' then
                        if rs1(i).valid1 = '0' and rs1(i).operand1(RRF_AW-1 downto 0) = cdb2.rr then
                            rs1(i).valid1 <= '1'; 
                            rs1(i).operand1 <= cdb2.data;
                        end if;
                        if rs1(i).valid2 = '0' and rs1(i).operand2(RRF_AW-1 downto 0) = cdb2.rr then
                            rs1(i).valid2 <= '1'; 
                            rs1(i).operand2 <= cdb2.data;
                        end if;
                        if rs1(i).zero_flag_valid = '0' and rs1(i).flag_tag = cdb2.rr then
                            rs1(i).zero_flag <= cdb2.z_flag; 
                            rs1(i).zero_flag_valid <= '1';
                            rs1(i).carry_flag <= cdb2.c_flag; 
                            rs1(i).carry_flag_valid <= '1';
                        end if;
                        if rs1(i).old_dest_valid = '0' and rs1(i).old_dest_tag = cdb2.rr then
                            rs1(i).old_dest_valid <= '1';
                            rs1(i).old_dest_data  <= cdb2.data;
                        end if;                        
                    end if;
                    if rs2(i).busy = '1' then
                        if rs2(i).valid1 = '0' and rs2(i).operand1(RRF_AW-1 downto 0) = cdb2.rr then
                            rs2(i).valid1 <= '1'; 
                            rs2(i).operand1 <= cdb2.data;
                        end if;
                        if rs2(i).valid2 = '0' and rs2(i).operand2(RRF_AW-1 downto 0) = cdb2.rr then
                            rs2(i).valid2 <= '1'; 
                            rs2(i).operand2 <= cdb2.data;
                        end if;
                        if rs2(i).zero_flag_valid = '0' and rs2(i).flag_tag = cdb2.rr then
                            rs2(i).zero_flag <= cdb2.z_flag; 
                            rs2(i).zero_flag_valid <= '1';
                            rs2(i).carry_flag <= cdb2.c_flag; 
                            rs2(i).carry_flag_valid <= '1';
                        end if;
                        if rs2(i).old_dest_valid = '0' and rs2(i).old_dest_tag = cdb2.rr then
                            rs2(i).old_dest_valid <= '1';
                            rs2(i).old_dest_data  <= cdb2.data;
                        end if;                        
                    end if;
                end loop;
            end if;
            
            if i1_dispatch then
                rs1(rs1_free_idx) <= (
                    busy => '1',
                    opcode => instr1_opcode,
                    operand1 => instr1_opr1, 
                    valid1 => instr1_opr1_valid,
                    
                    operand2 => instr1_opr2,                    
                    valid2 => instr1_opr2_valid,
                    
                    condition => instr1_cz, conditionValid => '1',
                    complement => instr1_complement, complementValid => '1',
                    
                    old_dest_data  => instr1_old_dest_data,
                    old_dest_valid => instr1_old_dest_valid,
                    old_dest_tag   => instr1_old_dest_tag,
                    
                    destinationArch => instr1_dst, destination => arf_tag_c1,
                    
                    rob_idx => rob_dispatch_i1_idx,
                    ready => instr1_opr1_valid and instr1_opr2_valid and z_flag_valid_c1 and c_flag_valid_c1 and instr1_old_dest_valid,
                    
                    zero_flag => rs1_z_flag_c, zero_flag_valid => z_flag_valid_c1,
                    carry_flag => rs1_c_flag_c, carry_flag_valid => c_flag_valid_c1,
                    flag_tag => rs1_flag_tag_c
                );
            end if;
            if i2_dispatch then
                rs2(rs2_free_idx) <= (
                    busy => '1', 
                    opcode => instr2_opcode,
                    
                    operand1 => instr2_opr1, 
                    valid1 => instr2_opr1_valid,
                    
                    operand2 => instr2_opr2, 
                    valid2 => instr2_opr2_valid,
                    
                    condition => instr2_cz, conditionValid => '1',
                    complement => instr2_complement, complementValid => '1',
                    
                    old_dest_data  => instr2_old_dest_data,
                    old_dest_valid => instr2_old_dest_valid,
                    old_dest_tag   => instr2_old_dest_tag,                    
                    
                    destinationArch => instr2_dst, 
                    destination => arf_tag_c2,
                    
                    rob_idx => rob_dispatch_i2_idx,
                    
                    ready => instr2_opr1_valid and instr2_opr2_valid and z_flag_valid_c2 and c_flag_valid_c2 and instr2_old_dest_valid,
                    zero_flag => rs2_z_flag_c, zero_flag_valid => z_flag_valid_c2,
                    carry_flag => rs2_c_flag_c, carry_flag_valid => c_flag_valid_c2,
                    flag_tag => rs2_flag_tag_c
                );
            end if;

            -- Issue / clear RS entries
            if issue1 then
                issued_instr1 <= rs1(issue_index1);
                arf_copy1     <= arf;
                rrf_copy1     <= rrf;
                rs1(issue_index1) <= RS_ENTRY_INIT;
            
                --
            end if;
                      
            if issue2 then
                issued_instr2 <= rs2(issue_index2);
                arf_copy2     <= arf;
                rrf_copy2     <= rrf;
                rs2(issue_index2) <= RS_ENTRY_INIT;
            end if;
        end if;
    end process;

    -- Functional units
    fu1_inst : entity work.ss_functional_unit
        port map(clk=>clk, 
                rst=>rst, 
                arf_p=>arf_copy1, -- useless after change in approach 
                rrf_p=>rrf_copy1,
                rs_entry=>issued_instr1, 
                cdb=>cdb1
                );

    fu2_inst : entity work.ss_functional_unit
        port map(clk=>clk, 
                 rst=>rst, 
                 arf_p=>arf_copy2, 
                 rrf_p=>rrf_copy2,
                 rs_entry=>issued_instr2, 
                 cdb=>cdb2);

    -- Commit signal
    commit_gen_combinational : process(all)
        variable h : integer;
    begin
        h := to_integer(unsigned(rob_head));
        if rob(h).finished='1' and rob(h).busy='1' and rob(h).valid='1' and rob(h).issue='1' then
            commit <= '1';
        else
            commit <= '0';
        end if;
    end process;

    process(all)
    begin
        rob_dispatch_i1_idx <= rob_tail;
        rob_dispatch_i2_idx <= std_logic_vector(to_unsigned(to_integer(unsigned(rob_tail))+1, ROB_AW));
    end process;

    process(all)
    begin
        rob_fill_idx1 <= to_integer(unsigned(rob_tail));
        rob_fill_idx2 <= to_integer(unsigned(rob_tail)+1);
    end process;

  
    process(all)
    begin
        broadcast_idx1 <= to_integer(unsigned(cdb1.rob_idx));
        broadcast_idx2 <= to_integer(unsigned(cdb2.rob_idx));
    end process;


    commit_process : process(clk, rst)
        variable rob_count_dec : integer;
        variable rob_count_inc : integer;
    begin
        rob_count_dec := 0;
        rob_count_inc := 0;
        if rst = '1' then
            rob           <= (others => ROB_ENTRY_INIT);
            rob_tail      <= (others => '0');
            rob_head      <= (others => '0');
            rob_count_free <= ROB_DEPTH;
        elsif rising_edge(clk) then
            if commit = '1' then
                rob_head <= std_logic_vector(unsigned(rob_head) + 1);
                rob(to_integer(unsigned(rob_head))) <= ROB_ENTRY_INIT;
                rob_count_inc := rob_count_inc + 1;
            end if;
            -- Dispatch into ROB
            if i1_dispatch then
                rob(rob_fill_idx1).busy     <= '1';
                rob(rob_fill_idx1).issue    <= '0';
                rob(rob_fill_idx1).finished <= '0';
                rob(rob_fill_idx1).pc       <= instr1_pc;
                rob(rob_fill_idx1).rr       <= arf_tag_c1;
                rob(rob_fill_idx1).valid    <= '1';
                rob(rob_fill_idx1).destinationArch <= instr1_dst;
                rob(rob_fill_idx1).flagArchUpd     <= '0';
                rob(rob_fill_idx1).dstArchUpd      <= '0';
                rob_count_dec := rob_count_dec + 1;
            end if;
            if i2_dispatch then
                rob(rob_fill_idx2).busy     <= '1';
                rob(rob_fill_idx2).issue    <= '0';
                rob(rob_fill_idx2).finished <= '0';
                rob(rob_fill_idx2).pc       <= instr2_pc;
                rob(rob_fill_idx2).rr       <= arf_tag_c2;
                rob(rob_fill_idx2).valid    <= '1';
                rob(rob_fill_idx2).destinationArch <= instr2_dst;
                rob(rob_fill_idx2).flagArchUpd     <= '0';
                rob(rob_fill_idx2).dstArchUpd      <= '0';
                rob_count_dec := rob_count_dec + 1;
            end if;
            if i1_dispatch and i2_dispatch then
                rob_tail <= std_logic_vector(unsigned(rob_tail) + 2);
            elsif i1_dispatch or i2_dispatch then
                rob_tail <= std_logic_vector(unsigned(rob_tail) + 1);
            end if;

            if issue1 then
                rob(to_integer(unsigned(rs1(issue_index1).rob_idx))).issue <= '1';
            end if;
            if issue2 then
                rob(to_integer(unsigned(rs2(issue_index2).rob_idx))).issue <= '1';
            end if;

            if cdb1.valid = '1' then
                rob(broadcast_idx1).finished   <= '1';
                rob(broadcast_idx1).flagArchUpd <= cdb1.flag_upd;
                rob(broadcast_idx1).dstArchUpd  <= cdb1.cond_true;
            end if;
            if cdb2.valid = '1' then
                rob(broadcast_idx2).finished   <= '1';
                rob(broadcast_idx2).flagArchUpd <= cdb2.flag_upd;
                rob(broadcast_idx2).dstArchUpd  <= cdb2.cond_true;
            end if;
            rob_count_free <= rob_count_free - rob_count_dec + rob_count_inc;
        end if;
    end process;

end behav_core;