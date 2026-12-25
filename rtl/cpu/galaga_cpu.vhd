-- Galaga for SpecNext
--
-- One Z80 that does the work of three.
--
-- This is the T80 of third_party/t80 with three sets of its registers. The
-- original has one copyright notice, below, which holds for this file too.
--
-- Each i_tick moves one of the three CPUs on by one of its clocks, and then
-- the next CPU has its turn: q has the state of the CPU of o_cpu, and s1 and
-- s2 those of the two behind it. The logic between the registers is the
-- T80's own, with T80_MCode and T80_ALU unchanged. So three CPUs take the
-- logic of one, and each keeps the timing it has as a T80 on its own. The bus
-- signals are those of T80sed.
--
-- Left out, as Galaga has no use for them: wait, bus request, I/O ports,
-- interrupt mode 0 and the bus vector of interrupt mode 2.
--
-- The outputs are for the CPU of o_cpu until the next i_tick.
--   o_read   it is in the first clock of a machine cycle. i_di has the byte
--            at o_a from the same CPU's next turn on.
--   o_write  it writes o_do to o_a, once
--
-- ****
-- T80(b) core. In an effort to merge and maintain bug fixes ....
--
--
-- Ver 300 started tidyup. Rmoved some auto_wait bits from 0247 which caused problems
--
-- MikeJ March 2005
-- Latest version from www.fpgaarcade.com (original www.opencores.org)
--
-- ****
--
-- Z80 compatible microprocessor core
--
-- Version : 0247
--
-- Copyright (c) 2001-2002 Daniel Wallner (jesus@opencores.org)
--
-- All rights reserved
--
-- Redistribution and use in source and synthezised forms, with or without
-- modification, are permitted provided that the following conditions are met:
--
-- Redistributions of source code must retain the above copyright notice,
-- this list of conditions and the following disclaimer.
--
-- Redistributions in synthesized form must reproduce the above copyright
-- notice, this list of conditions and the following disclaimer in the
-- documentation and/or other materials provided with the distribution.
--
-- Neither the name of the author nor the names of other contributors may
-- be used to endorse or promote products derived from this software without
-- specific prior written permission.
--
-- THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
-- AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO,
-- THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR
-- PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE AUTHOR OR CONTRIBUTORS BE
-- LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR
-- CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF
-- SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS
-- INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN
-- CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE)
-- ARISING IN ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF THE
-- POSSIBILITY OF SUCH DAMAGE.
--
-- Please report bugs to the author, but before you do so, please
-- make sure that this is not a derivative work and that
-- you have the latest version of this file.
--
-- The latest version of this file can be found at:
--      http://www.opencores.org/cvsweb.shtml/t80/
--
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity galaga_cpu is
   port (
      i_clk   : in  std_logic;
      i_tick  : in  std_logic;
      i_reset : in  std_logic_vector(2 downto 0);   -- one bit for each CPU
      i_int_n : in  std_logic_vector(2 downto 0);
      i_nmi_n : in  std_logic_vector(2 downto 0);

      o_cpu   : out unsigned(1 downto 0);
      o_read  : out std_logic;
      o_write : out std_logic;
      o_a     : out std_logic_vector(15 downto 0);
      o_do    : out std_logic_vector(7 downto 0);
      i_di    : in  std_logic_vector(7 downto 0)
   );
end entity;

architecture rtl of galaga_cpu is

   constant Flag_C : integer := 0;
   constant Flag_N : integer := 1;
   constant Flag_P : integer := 2;
   constant Flag_X : integer := 3;
   constant Flag_H : integer := 4;
   constant Flag_Y : integer := 5;
   constant Flag_Z : integer := 6;
   constant Flag_S : integer := 7;

   constant aBC    : std_logic_vector(2 downto 0) := "000";
   constant aDE    : std_logic_vector(2 downto 0) := "001";
   constant aXY    : std_logic_vector(2 downto 0) := "010";
   constant aIOA   : std_logic_vector(2 downto 0) := "100";
   constant aSP    : std_logic_vector(2 downto 0) := "101";
   constant aZI    : std_logic_vector(2 downto 0) := "110";

   -- the registers of one CPU
   type state_t is record
      PC            : unsigned(15 downto 0);
      A             : std_logic_vector(15 downto 0);
      TmpAddr       : std_logic_vector(15 downto 0);
      IR            : std_logic_vector(7 downto 0);
      ISet          : std_logic_vector(1 downto 0);
      XY_State      : std_logic_vector(1 downto 0);
      IStatus       : std_logic_vector(1 downto 0);
      MCycles       : std_logic_vector(2 downto 0);
      DO            : std_logic_vector(7 downto 0);
      ACC           : std_logic_vector(7 downto 0);
      F             : std_logic_vector(7 downto 0);
      Ap            : std_logic_vector(7 downto 0);
      Fp            : std_logic_vector(7 downto 0);
      I             : std_logic_vector(7 downto 0);
      R             : unsigned(7 downto 0);
      SP            : unsigned(15 downto 0);
      Alternate     : std_logic;
      Read_To_Reg_r : std_logic_vector(4 downto 0);
      Arith16_r     : std_logic;
      BTR_r         : std_logic;
      Z16_r         : std_logic;
      ALU_Op_r      : std_logic_vector(3 downto 0);
      Save_ALU_r    : std_logic;
      PreserveC_r   : std_logic;
      XY_Ind        : std_logic;
      RegAddrA_r    : std_logic_vector(2 downto 0);
      RegAddrB_r    : std_logic_vector(2 downto 0);
      RegAddrC      : std_logic_vector(2 downto 0);
      IncDecZ       : std_logic;
      RegBusA_r     : std_logic_vector(15 downto 0);
      BusB          : std_logic_vector(7 downto 0);
      BusA          : std_logic_vector(7 downto 0);
      INT_s         : std_logic;
      NMI_s         : std_logic;
      OldNMI_n      : std_logic;
      MCycle        : std_logic_vector(2 downto 0);
      TState        : unsigned(2 downto 0);
      Pre_XY_F_M    : std_logic_vector(2 downto 0);
      Halt_FF       : std_logic;
      NMICycle      : std_logic;
      IntCycle      : std_logic;
      IntE_FF1      : std_logic;
      IntE_FF2      : std_logic;
      No_BTR        : std_logic;
      Auto_Wait_t1  : std_logic;
      Auto_Wait_t2  : std_logic;
      MREQ_n        : std_logic;
      WR_n          : std_logic;
      DI_Reg        : std_logic_vector(7 downto 0);
   end record;

   constant RESET_STATE : state_t := (
      PC            => (others => '0'),
      A             => (others => '0'),
      TmpAddr       => (others => '0'),
      IR            => (others => '0'),
      ISet          => (others => '0'),
      XY_State      => (others => '0'),
      IStatus       => (others => '0'),
      MCycles       => (others => '0'),
      DO            => (others => '0'),
      ACC           => (others => '1'),
      F             => (others => '1'),
      Ap            => (others => '1'),
      Fp            => (others => '1'),
      I             => (others => '0'),
      R             => (others => '0'),
      SP            => (others => '1'),
      Alternate     => '0',
      Read_To_Reg_r => (others => '0'),
      Arith16_r     => '0',
      BTR_r         => '0',
      Z16_r         => '0',
      ALU_Op_r      => (others => '0'),
      Save_ALU_r    => '0',
      PreserveC_r   => '0',
      XY_Ind        => '0',
      RegAddrA_r    => (others => '0'),
      RegAddrB_r    => (others => '0'),
      RegAddrC      => (others => '0'),
      IncDecZ       => '0',
      RegBusA_r     => (others => '0'),
      BusB          => (others => '0'),
      BusA          => (others => '0'),
      INT_s         => '0',
      NMI_s         => '0',
      OldNMI_n      => '0',
      MCycle        => "001",
      TState        => (others => '0'),
      Pre_XY_F_M    => (others => '0'),
      Halt_FF       => '0',
      NMICycle      => '0',
      IntCycle      => '0',
      IntE_FF1      => '0',
      IntE_FF2      => '0',
      No_BTR        => '0',
      Auto_Wait_t1  => '0',
      Auto_Wait_t2  => '0',
      MREQ_n        => '1',
      WR_n          => '1',
      DI_Reg        => (others => '0')
   );

   signal ctx           : unsigned(1 downto 0) := "00";
   signal q, s1, s2     : state_t := RESET_STATE;

   -- q, by the T80's names
   signal PC            : unsigned(15 downto 0);
   signal A             : std_logic_vector(15 downto 0);
   signal TmpAddr       : std_logic_vector(15 downto 0);
   signal IR            : std_logic_vector(7 downto 0);
   signal ISet          : std_logic_vector(1 downto 0);
   signal XY_State      : std_logic_vector(1 downto 0);
   signal IStatus       : std_logic_vector(1 downto 0);
   signal MCycles       : std_logic_vector(2 downto 0);
   signal DO            : std_logic_vector(7 downto 0);
   signal ACC           : std_logic_vector(7 downto 0);
   signal F             : std_logic_vector(7 downto 0);
   signal Ap            : std_logic_vector(7 downto 0);
   signal Fp            : std_logic_vector(7 downto 0);
   signal I             : std_logic_vector(7 downto 0);
   signal R             : unsigned(7 downto 0);
   signal SP            : unsigned(15 downto 0);
   signal Alternate     : std_logic;
   signal Read_To_Reg_r : std_logic_vector(4 downto 0);
   signal Arith16_r     : std_logic;
   signal BTR_r         : std_logic;
   signal Z16_r         : std_logic;
   signal ALU_Op_r      : std_logic_vector(3 downto 0);
   signal Save_ALU_r    : std_logic;
   signal PreserveC_r   : std_logic;
   signal XY_Ind        : std_logic;
   signal RegAddrA_r    : std_logic_vector(2 downto 0);
   signal RegAddrB_r    : std_logic_vector(2 downto 0);
   signal RegAddrC      : std_logic_vector(2 downto 0);
   signal IncDecZ       : std_logic;
   signal RegBusA_r     : std_logic_vector(15 downto 0);
   signal BusB          : std_logic_vector(7 downto 0);
   signal BusA          : std_logic_vector(7 downto 0);
   signal INT_s         : std_logic;
   signal NMI_s         : std_logic;
   signal OldNMI_n      : std_logic;
   signal MCycle        : std_logic_vector(2 downto 0);
   signal TState        : unsigned(2 downto 0);
   signal Pre_XY_F_M    : std_logic_vector(2 downto 0);
   signal Halt_FF       : std_logic;
   signal NMICycle      : std_logic;
   signal IntCycle      : std_logic;
   signal IntE_FF1      : std_logic;
   signal IntE_FF2      : std_logic;
   signal No_BTR        : std_logic;
   signal Auto_Wait_t1  : std_logic;
   signal Auto_Wait_t2  : std_logic;
   signal MREQ_n        : std_logic;
   signal WR_n          : std_logic;
   signal DI_Reg        : std_logic_vector(7 downto 0);

   signal RegDIH        : std_logic_vector(7 downto 0);
   signal RegDIL        : std_logic_vector(7 downto 0);
   signal RegBusA       : std_logic_vector(15 downto 0);
   signal RegBusB       : std_logic_vector(15 downto 0);
   signal RegBusC       : std_logic_vector(15 downto 0);
   signal RegAddrA      : std_logic_vector(2 downto 0);
   signal RegAddrB      : std_logic_vector(2 downto 0);
   signal RegWEH        : std_logic;
   signal RegWEL        : std_logic;
   signal at_a          : std_logic_vector(4 downto 0);
   signal at_b          : std_logic_vector(4 downto 0);
   signal at_c          : std_logic_vector(4 downto 0);
   signal we_h          : std_logic;
   signal we_l          : std_logic;
   signal ID16          : signed(15 downto 0);
   signal Save_Mux      : std_logic_vector(7 downto 0);
   signal T_Res         : std_logic;
   signal NextIs_XY_Fetch : std_logic;
   signal Auto_Wait     : std_logic;
   signal ALU_Q         : std_logic_vector(7 downto 0);
   signal F_Out         : std_logic_vector(7 downto 0);

   -- micro code outputs
   signal MCycles_d     : std_logic_vector(2 downto 0);
   signal TStates       : std_logic_vector(2 downto 0);
   signal Inc_PC        : std_logic;
   signal Inc_WZ        : std_logic;
   signal IncDec_16     : std_logic_vector(3 downto 0);
   signal Prefix        : std_logic_vector(1 downto 0);
   signal Read_To_Acc   : std_logic;
   signal Read_To_Reg   : std_logic;
   signal Set_BusB_To   : std_logic_vector(3 downto 0);
   signal Set_BusA_To   : std_logic_vector(3 downto 0);
   signal ALU_Op        : std_logic_vector(3 downto 0);
   signal Save_ALU      : std_logic;
   signal PreserveC     : std_logic;
   signal Arith16       : std_logic;
   signal Set_Addr_To   : std_logic_vector(2 downto 0);
   signal Jump          : std_logic;
   signal JumpE         : std_logic;
   signal JumpXY        : std_logic;
   signal Call          : std_logic;
   signal RstP          : std_logic;
   signal LDZ           : std_logic;
   signal LDW           : std_logic;
   signal LDSPHL        : std_logic;
   signal IORQ_i        : std_logic;
   signal Special_LD    : std_logic_vector(2 downto 0);
   signal ExchangeDH    : std_logic;
   signal ExchangeRp    : std_logic;
   signal ExchangeAF    : std_logic;
   signal ExchangeRS    : std_logic;
   signal I_DJNZ        : std_logic;
   signal I_CPL         : std_logic;
   signal I_CCF         : std_logic;
   signal I_SCF         : std_logic;
   signal I_RETN        : std_logic;
   signal I_BT          : std_logic;
   signal I_BC          : std_logic;
   signal I_BTR         : std_logic;
   signal I_RLD         : std_logic;
   signal I_RRD         : std_logic;
   signal I_INRC        : std_logic;
   signal SetDI         : std_logic;
   signal SetEI         : std_logic;
   signal IMode         : std_logic_vector(1 downto 0);
   signal Halt          : std_logic;
   signal Write         : std_logic;

begin

   PC            <= q.PC;
   A             <= q.A;
   TmpAddr       <= q.TmpAddr;
   IR            <= q.IR;
   ISet          <= q.ISet;
   XY_State      <= q.XY_State;
   IStatus       <= q.IStatus;
   MCycles       <= q.MCycles;
   DO            <= q.DO;
   ACC           <= q.ACC;
   F             <= q.F;
   Ap            <= q.Ap;
   Fp            <= q.Fp;
   I             <= q.I;
   R             <= q.R;
   SP            <= q.SP;
   Alternate     <= q.Alternate;
   Read_To_Reg_r <= q.Read_To_Reg_r;
   Arith16_r     <= q.Arith16_r;
   BTR_r         <= q.BTR_r;
   Z16_r         <= q.Z16_r;
   ALU_Op_r      <= q.ALU_Op_r;
   Save_ALU_r    <= q.Save_ALU_r;
   PreserveC_r   <= q.PreserveC_r;
   XY_Ind        <= q.XY_Ind;
   RegAddrA_r    <= q.RegAddrA_r;
   RegAddrB_r    <= q.RegAddrB_r;
   RegAddrC      <= q.RegAddrC;
   IncDecZ       <= q.IncDecZ;
   RegBusA_r     <= q.RegBusA_r;
   BusB          <= q.BusB;
   BusA          <= q.BusA;
   INT_s         <= q.INT_s;
   NMI_s         <= q.NMI_s;
   OldNMI_n      <= q.OldNMI_n;
   MCycle        <= q.MCycle;
   TState        <= q.TState;
   Pre_XY_F_M    <= q.Pre_XY_F_M;
   Halt_FF       <= q.Halt_FF;
   NMICycle      <= q.NMICycle;
   IntCycle      <= q.IntCycle;
   IntE_FF1      <= q.IntE_FF1;
   IntE_FF2      <= q.IntE_FF2;
   No_BTR        <= q.No_BTR;
   Auto_Wait_t1  <= q.Auto_Wait_t1;
   Auto_Wait_t2  <= q.Auto_Wait_t2;
   MREQ_n        <= q.MREQ_n;
   WR_n          <= q.WR_n;
   DI_Reg        <= q.DI_Reg;

   o_cpu   <= ctx;
   o_a     <= A;
   o_do    <= DO;
   o_read  <= '1' when TState = 1 else '0';
   o_write <= '1' when WR_n = '0' and MREQ_n = '0' and TState = 2 else '0';


   mcode : entity work.T80_MCode
      generic map(
         Mode   => 0)
      port map(
         IR          => IR,
         ISet        => ISet,
         MCycle      => MCycle,
         F           => F,
         NMICycle    => NMICycle,
         IntCycle    => IntCycle,
         MCycles     => MCycles_d,
         TStates     => TStates,
         Prefix      => Prefix,
         Inc_PC      => Inc_PC,
         Inc_WZ      => Inc_WZ,
         IncDec_16   => IncDec_16,
         Read_To_Acc => Read_To_Acc,
         Read_To_Reg => Read_To_Reg,
         Set_BusB_To => Set_BusB_To,
         Set_BusA_To => Set_BusA_To,
         ALU_Op      => ALU_Op,
         Save_ALU    => Save_ALU,
         PreserveC   => PreserveC,
         Arith16     => Arith16,
         Set_Addr_To => Set_Addr_To,
         IORQ        => IORQ_i,
         Jump        => Jump,
         JumpE       => JumpE,
         JumpXY      => JumpXY,
         Call        => Call,
         RstP        => RstP,
         LDZ         => LDZ,
         LDW         => LDW,
         LDSPHL      => LDSPHL,
         Special_LD  => Special_LD,
         ExchangeDH  => ExchangeDH,
         ExchangeRp  => ExchangeRp,
         ExchangeAF  => ExchangeAF,
         ExchangeRS  => ExchangeRS,
         I_DJNZ      => I_DJNZ,
         I_CPL       => I_CPL,
         I_CCF       => I_CCF,
         I_SCF       => I_SCF,
         I_RETN      => I_RETN,
         I_BT        => I_BT,
         I_BC        => I_BC,
         I_BTR       => I_BTR,
         I_RLD       => I_RLD,
         I_RRD       => I_RRD,
         I_INRC      => I_INRC,
         SetDI       => SetDI,
         SetEI       => SetEI,
         IMode       => IMode,
         Halt        => Halt,
         NoRead      => open,
         Write       => Write);

   alu : entity work.T80_ALU
      generic map(
         Mode   => 0)
      port map(
         Arith16 => Arith16_r,
         Z16     => Z16_r,
         ALU_Op  => ALU_Op_r,
         IR      => IR(5 downto 0),
         ISet    => ISet,
         BusA    => BusA,
         BusB    => BusB,
         F_In    => F,
         Q       => ALU_Q,
         F_Out   => F_Out);

   T_Res <= '1' when TState = unsigned(TStates) else '0';

   NextIs_XY_Fetch <= '1' when XY_State /= "00" and XY_Ind = '0' and
                     ((Set_Addr_To = aXY) or
                     (MCycle = "001" and IR = "11001011") or
                     (MCycle = "001" and IR = "00110110")) else '0';

   Save_Mux <= BusB when ExchangeRp = '1' else
      DI_Reg when Save_ALU_r = '0' else
      ALU_Q;

   Auto_Wait <= '1' when (IntCycle = '1' or NMICycle = '1') and MCycle = "001" else '0';

   process (i_clk)
      variable v : state_t;
   begin
      if rising_edge(i_clk) then
         if i_tick = '1' then
            v := q;

            -- program counter, address, accumulators and flags
            v.ALU_Op_r := "0000";
            v.Save_ALU_r := '0';
            v.Read_To_Reg_r := "00000";

            v.MCycles := MCycles_d;

            if IMode /= "11" then
               v.IStatus := IMode;
            end if;

            v.Arith16_r := Arith16;
            v.PreserveC_r := PreserveC;
            if ISet = "10" and ALU_OP(2) = '0' and ALU_OP(0) = '1' and MCycle = "011" then
               v.Z16_r := '1';
            else
               v.Z16_r := '0';
            end if;

            if MCycle = "001" and TState(2) = '0' then

               if TState = 2 then
                  v.A(7 downto 0) := std_logic_vector(R);
                  v.A(15 downto 8) := I;
                  v.R(6 downto 0) := R(6 downto 0) + 1;

                  if Jump = '0' and Call = '0' and NMICycle = '0' and IntCycle = '0' and not (Halt_FF = '1' or Halt = '1') then
                     v.PC := PC + 1;
                  end if;

                  if IntCycle = '1' and IStatus = "01" then
                     v.IR := "11111111";
                  elsif Halt_FF = '1' or (IntCycle = '1' and IStatus = "10") or NMICycle = '1' then
                     v.IR := "00000000";
                  else
                     v.IR := i_di;
                  end if;

                  v.ISet := "00";
                  if Prefix /= "00" then
                     if Prefix = "11" then
                        if IR(5) = '1' then
                           v.XY_State := "10";
                        else
                           v.XY_State := "01";
                        end if;
                     else
                        if Prefix = "10" then
                           v.XY_State := "00";
                           v.XY_Ind := '0';
                        end if;
                        v.ISet := Prefix;
                     end if;
                  else
                     v.XY_State := "00";
                     v.XY_Ind := '0';
                  end if;
               end if;

            else

               if MCycle = "110" then
                  v.XY_Ind := '1';
                  if Prefix = "01" then
                     v.ISet := "01";
                  end if;
               end if;

               if T_Res = '1' then
                  v.BTR_r := (I_BT or I_BC or I_BTR) and not No_BTR;
                  if Jump = '1' then
                     v.A(15 downto 8) := DI_Reg;
                     v.A(7 downto 0) := TmpAddr(7 downto 0);
                     v.PC(15 downto 8) := unsigned(DI_Reg);
                     v.PC(7 downto 0) := unsigned(TmpAddr(7 downto 0));
                  elsif JumpXY = '1' then
                     v.A := RegBusC;
                     v.PC := unsigned(RegBusC);
                  elsif Call = '1' or RstP = '1' then
                     v.A := TmpAddr;
                     v.PC := unsigned(TmpAddr);
                  elsif MCycle = MCycles and NMICycle = '1' then
                     v.A := "0000000001100110";
                     v.PC := "0000000001100110";
                  elsif MCycle = "011" and IntCycle = '1' and IStatus = "10" then
                     v.A(15 downto 8) := I;
                     v.A(7 downto 0) := TmpAddr(7 downto 0);
                     v.PC(15 downto 8) := unsigned(I);
                     v.PC(7 downto 0) := unsigned(TmpAddr(7 downto 0));
                  else
                     case Set_Addr_To is
                     when aXY =>
                        if XY_State = "00" then
                           v.A := RegBusC;
                        else
                           if NextIs_XY_Fetch = '1' then
                              v.A := std_logic_vector(PC);
                           else
                              v.A := TmpAddr;
                           end if;
                        end if;
                     when aIOA =>
                        v.A(15 downto 8) := ACC;
                        v.A(7 downto 0) := DI_Reg;
                     when aSP =>
                        v.A := std_logic_vector(SP);
                     when aBC =>
                        v.A := RegBusC;
                     when aDE =>
                        v.A := RegBusC;
                     when aZI =>
                        if Inc_WZ = '1' then
                           v.A := std_logic_vector(unsigned(TmpAddr) + 1);
                        else
                           v.A(15 downto 8) := DI_Reg;
                           v.A(7 downto 0) := TmpAddr(7 downto 0);
                        end if;
                     when others =>
                        v.A := std_logic_vector(PC);
                     end case;
                  end if;

                  v.Save_ALU_r := Save_ALU;
                  v.ALU_Op_r := ALU_Op;

                  if I_CPL = '1' then

                     v.ACC := not ACC;
                     v.F(Flag_Y) := not ACC(5);
                     v.F(Flag_H) := '1';
                     v.F(Flag_X) := not ACC(3);
                     v.F(Flag_N) := '1';
                  end if;
                  if I_CCF = '1' then

                     v.F(Flag_C) := not F(Flag_C);
                     v.F(Flag_Y) := ACC(5);
                     v.F(Flag_H) := F(Flag_C);
                     v.F(Flag_X) := ACC(3);
                     v.F(Flag_N) := '0';
                  end if;
                  if I_SCF = '1' then

                     v.F(Flag_C) := '1';
                     v.F(Flag_Y) := ACC(5);
                     v.F(Flag_H) := '0';
                     v.F(Flag_X) := ACC(3);
                     v.F(Flag_N) := '0';
                  end if;
               end if;

               if TState = 2 then
                  if ISet = "01" and MCycle = "111" then
                     v.IR := i_di;
                  end if;
                  if JumpE = '1' then
                     v.PC := unsigned(signed(PC) + signed(DI_Reg));
                  elsif Inc_PC = '1' then
                     v.PC := PC + 1;
                  end if;
                  if BTR_r = '1' then
                     v.PC := PC - 2;
                  end if;
                  if RstP = '1' then
                     v.TmpAddr := (others =>'0');
                     v.TmpAddr(5 downto 3) := IR(5 downto 3);
                  end if;
               end if;
               if TState = 3 and MCycle = "110" then
                  v.TmpAddr := std_logic_vector(signed(RegBusC) + signed(DI_Reg));
               end if;

               if (TState = 2) or (TState = 4 and MCycle = "001") then
                  if IncDec_16(2 downto 0) = "111" then
                     if IncDec_16(3) = '1' then
                        v.SP := SP - 1;
                     else
                        v.SP := SP + 1;
                     end if;
                  end if;
               end if;

               if LDSPHL = '1' then
                  v.SP := unsigned(RegBusC);
               end if;
               if ExchangeAF = '1' then
                  v.Ap := ACC;
                  v.ACC := Ap;
                  v.Fp := F;
                  v.F := Fp;
               end if;
               if ExchangeRS = '1' then
                  v.Alternate := not Alternate;
               end if;
            end if;

            if TState = 3 then
               if LDZ = '1' then
                  v.TmpAddr(7 downto 0) := DI_Reg;
               end if;
               if LDW = '1' then
                  v.TmpAddr(15 downto 8) := DI_Reg;
               end if;

               if Special_LD(2) = '1' then
                  case Special_LD(1 downto 0) is
                  when "00" =>
                     v.ACC := I;
                     v.F(Flag_P) := IntE_FF2;
                  when "01" =>
                     v.ACC := std_logic_vector(R);
                     v.F(Flag_P) := IntE_FF2;
                  when "10" =>
                     v.I := ACC;
                  when others =>
                     v.R := unsigned(ACC);
                  end case;
               end if;
            end if;

            if (I_DJNZ = '0' and Save_ALU_r = '1') or ALU_Op_r = "1001" then
               v.F(7 downto 1) := F_Out(7 downto 1);
                  if PreserveC_r = '0' then
                     v.F(Flag_C) := F_Out(0);
                  end if;
            end if;
            if T_Res = '1' and I_INRC = '1' then
               v.F(Flag_H) := '0';
               v.F(Flag_N) := '0';
               if DI_Reg(7 downto 0) = "00000000" then
                  v.F(Flag_Z) := '1';
               else
                  v.F(Flag_Z) := '0';
               end if;
               v.F(Flag_S) := DI_Reg(7);
               v.F(Flag_P) := not (DI_Reg(0) xor DI_Reg(1) xor DI_Reg(2) xor DI_Reg(3) xor
                  DI_Reg(4) xor DI_Reg(5) xor DI_Reg(6) xor DI_Reg(7));
            end if;

            if TState = 1 then
               v.DO := BusB;
               if I_RLD = '1' then
                  v.DO(3 downto 0) := BusA(3 downto 0);
                  v.DO(7 downto 4) := BusB(3 downto 0);
               end if;
               if I_RRD = '1' then
                  v.DO(3 downto 0) := BusB(7 downto 4);
                  v.DO(7 downto 4) := BusA(3 downto 0);
               end if;
            end if;

            if T_Res = '1' then
               v.Read_To_Reg_r(3 downto 0) := Set_BusA_To;
               v.Read_To_Reg_r(4) := Read_To_Reg;
               if Read_To_Acc = '1' then
                  v.Read_To_Reg_r(3 downto 0) := "0111";
                  v.Read_To_Reg_r(4) := '1';
               end if;
            end if;

            if TState = 1 and I_BT = '1' then
               v.F(Flag_X) := ALU_Q(3);
               v.F(Flag_Y) := ALU_Q(1);
               v.F(Flag_H) := '0';
               v.F(Flag_N) := '0';
            end if;
            if I_BC = '1' or I_BT = '1' then
               v.F(Flag_P) := IncDecZ;
            end if;

            if (TState = 1 and Save_ALU_r = '0') or
               (Save_ALU_r = '1' and ALU_OP_r /= "0111") then
               case Read_To_Reg_r is
               when "10111" =>
                  v.ACC := Save_Mux;
               when "10110" =>
                  v.DO := Save_Mux;
               when "11000" =>
                  v.SP(7 downto 0) := unsigned(Save_Mux);
               when "11001" =>
                  v.SP(15 downto 8) := unsigned(Save_Mux);
               when "11011" =>
                  v.F := Save_Mux;
               when others =>
               end case;
            end if;

            -- register addresses

               v.RegAddrA_r := Alternate & Set_BusA_To(2 downto 1);
               if XY_Ind = '0' and XY_State /= "00" and Set_BusA_To(2 downto 1) = "10" then
                  v.RegAddrA_r := XY_State(1) & "11";
               end if;

               v.RegAddrB_r := Alternate & Set_BusB_To(2 downto 1);
               if XY_Ind = '0' and XY_State /= "00" and Set_BusB_To(2 downto 1) = "10" then
                  v.RegAddrB_r := XY_State(1) & "11";
               end if;

               v.RegAddrC := Alternate & Set_Addr_To(1 downto 0);

               if (JumpXY = '1' or LDSPHL = '1') then
                  v.RegAddrC := Alternate & "10";
               end if;
               if ((JumpXY = '1' or LDSPHL = '1') and XY_State /= "00") or (MCycle = "110") then
                  v.RegAddrC := XY_State(1) & "11";
               end if;

               if I_DJNZ = '1' and Save_ALU_r = '1' then
                  v.IncDecZ := F_Out(Flag_Z);
               end if;
               if (TState = 2 or (TState = 3 and MCycle = "001")) and IncDec_16(2 downto 0) = "100" then
                  if ID16 = 0 then
                     v.IncDecZ := '0';
                  else
                     v.IncDecZ := '1';
                  end if;
               end if;

               v.RegBusA_r := RegBusA;

            -- operand buses
            case Set_BusB_To is
            when "0111" =>
               v.BusB := ACC;
            when "0000" | "0001" | "0010" | "0011" | "0100" | "0101" =>
               if Set_BusB_To(0) = '1' then
                  v.BusB := RegBusB(7 downto 0);
               else
                  v.BusB := RegBusB(15 downto 8);
               end if;
            when "0110" =>
               v.BusB := DI_Reg;
            when "1000" =>
               v.BusB := std_logic_vector(SP(7 downto 0));
            when "1001" =>
               v.BusB := std_logic_vector(SP(15 downto 8));
            when "1010" =>
               v.BusB := "00000001";
            when "1011" =>
               v.BusB := F;
            when "1100" =>
               v.BusB := std_logic_vector(PC(7 downto 0));
            when "1101" =>
               v.BusB := std_logic_vector(PC(15 downto 8));
            when "1110" =>
               v.BusB := "00000000";
            when others =>
               v.BusB := "00000000";
            end case;

            case Set_BusA_To is
            when "0111" =>
               v.BusA := ACC;
            when "0000" | "0001" | "0010" | "0011" | "0100" | "0101" =>
               if Set_BusA_To(0) = '1' then
                  v.BusA := RegBusA(7 downto 0);
               else
                  v.BusA := RegBusA(15 downto 8);
               end if;
            when "0110" =>
               v.BusA := DI_Reg;
            when "1000" =>
               v.BusA := std_logic_vector(SP(7 downto 0));
            when "1001" =>
               v.BusA := std_logic_vector(SP(15 downto 8));
            when "1010" =>
               v.BusA := "00000000";
            when others =>
               v.BusA := "00000000";
            end case;

            -- interrupt inputs
            v.INT_s := not i_int_n(to_integer(ctx));
            if NMICycle = '1' then
               v.NMI_s := '0';
            elsif i_nmi_n(to_integer(ctx)) = '0' and OldNMI_n = '1' then
               v.NMI_s := '1';
            end if;
            v.OldNMI_n := i_nmi_n(to_integer(ctx));

            -- machine cycles
            v.Auto_Wait_t1 := Auto_Wait;
            v.Auto_Wait_t2 := Auto_Wait_t1;
            v.No_BTR := (I_BT and (not IR(4) or not F(Flag_P))) or
                  (I_BC and (not IR(4) or F(Flag_Z) or not F(Flag_P))) or
                  (I_BTR and (not IR(4) or F(Flag_Z)));
            if TState = 2 then
               if SetEI = '1' then
                  v.IntE_FF1 := '1';
                  v.IntE_FF2 := '1';
               end if;
               if I_RETN = '1' then
                  v.IntE_FF1 := IntE_FF2;
               end if;
            end if;
            if TState = 3 then
               if SetDI = '1' then
                  v.IntE_FF1 := '0';
                  v.IntE_FF2 := '0';
               end if;
            end if;
            if IntCycle = '1' or NMICycle = '1' then
               v.Halt_FF := '0';
            end if;
            if T_Res = '1' then
               if Halt = '1' then
                  v.Halt_FF := '1';
               end if;
               v.TState := "001";
               if NextIs_XY_Fetch = '1' then
                  v.MCycle := "110";
                  v.Pre_XY_F_M := MCycle;
                  if IR = "00110110" then
                     v.Pre_XY_F_M := "010";
                  end if;
               elsif MCycle = "111" then
                  v.MCycle := std_logic_vector(unsigned(Pre_XY_F_M) + 1);
               elsif MCycle = MCycles or No_BTR = '1' or
                     (MCycle = "010" and I_DJNZ = '1' and IncDecZ = '1') then
                  v.MCycle := "001";
                  v.IntCycle := '0';
                  v.NMICycle := '0';
                  if NMI_s = '1' and Prefix = "00" then
                     v.NMICycle := '1';
                     v.IntE_FF1 := '0';
                  elsif IntE_FF1 = '1' and INT_s = '1' and Prefix = "00" and SetEI = '0' then
                     v.IntCycle := '1';
                     v.IntE_FF1 := '0';
                     v.IntE_FF2 := '0';
                  end if;
               else
                  v.MCycle := std_logic_vector(unsigned(MCycle) + 1);
               end if;
            elsif Auto_Wait = '0' or Auto_Wait_t2 = '1' then
               v.TState := TState + 1;
            end if;

            -- memory writes and data in
            v.WR_n := '1';
            v.MREQ_n := '1';
            if MCycle /= "001" and Write = '1' and (TState = 1 or TState = 2) then
               v.WR_n := '0';
               v.MREQ_n := IORQ_i;
            end if;
            if TState = 2 then
               v.DI_Reg := i_di;
            end if;

            if i_reset(to_integer(ctx)) = '1' then
               v := RESET_STATE;
            end if;

            s1 <= v;
            s2 <= s1;
            q  <= s2;
            if ctx = 2 then
               ctx <= "00";
            else
               ctx <= ctx + 1;
            end if;
         end if;
      end if;
   end process;

   RegAddrA <=
         -- 16 bit increment/decrement
         Alternate & IncDec_16(1 downto 0) when (TState = 2 or
            (TState = 3 and MCycle = "001" and IncDec_16(2) = '1')) and XY_State = "00" else
         XY_State(1) & "11" when (TState = 2 or
            (TState = 3 and MCycle = "001" and IncDec_16(2) = '1')) and IncDec_16(1 downto 0) = "10" else
         -- EX HL,DL
         Alternate & "10" when ExchangeDH = '1' and TState = 3 else
         Alternate & "01" when ExchangeDH = '1' and TState = 4 else
         -- Bus A / Write
         RegAddrA_r;

   RegAddrB <=
         -- EX HL,DL
         Alternate & "01" when ExchangeDH = '1' and TState = 3 else
         -- Bus B
         RegAddrB_r;

   ID16 <= signed(RegBusA) - 1 when IncDec_16(3) = '1' else
         signed(RegBusA) + 1;

   process (Save_ALU_r, Auto_Wait_t1, ALU_OP_r, Read_To_Reg_r,
         ExchangeDH, IncDec_16, MCycle, TState)
   begin
      RegWEH <= '0';
      RegWEL <= '0';
      if (TState = 1 and Save_ALU_r = '0') or
         (Save_ALU_r = '1' and ALU_OP_r /= "0111") then
         case Read_To_Reg_r is
         when "10000" | "10001" | "10010" | "10011" | "10100" | "10101" =>
            RegWEH <= not Read_To_Reg_r(0);
            RegWEL <= Read_To_Reg_r(0);
         when others =>
         end case;
      end if;

      if ExchangeDH = '1' and (TState = 3 or TState = 4) then
         RegWEH <= '1';
         RegWEL <= '1';
      end if;

      if IncDec_16(2) = '1' and ((TState = 2 and MCycle /= "001") or (TState = 3 and MCycle = "001")) then
         case IncDec_16(1 downto 0) is
         when "00" | "01" | "10" =>
            RegWEH <= '1';
            RegWEL <= '1';
         when others =>
         end case;
      end if;
   end process;

   process (Save_Mux, RegBusB, RegBusA_r, ID16,
         ExchangeDH, IncDec_16, MCycle, TState)
   begin
      RegDIH <= Save_Mux;
      RegDIL <= Save_Mux;

      if ExchangeDH = '1' and TState = 3 then
         RegDIH <= RegBusB(15 downto 8);
         RegDIL <= RegBusB(7 downto 0);
      end if;
      if ExchangeDH = '1' and TState = 4 then
         RegDIH <= RegBusA_r(15 downto 8);
         RegDIL <= RegBusA_r(7 downto 0);
      end if;

      if IncDec_16(2) = '1' and ((TState = 2 and MCycle /= "001") or (TState = 3 and MCycle = "001")) then
         RegDIH <= std_logic_vector(ID16(15 downto 8));
         RegDIL <= std_logic_vector(ID16(7 downto 0));
      end if;
   end process;

   -- The 16-bit registers: BC, DE, HL and IX or IY, two sets for each CPU. Each
   -- byte is in two memories, for three ports that read. With one memory ISE
   -- makes RAMs of four ports, and warns of the one that nothing reads.
   at_a <= std_logic_vector(ctx) & RegAddrA;
   at_b <= std_logic_vector(ctx) & RegAddrB;
   at_c <= std_logic_vector(ctx) & RegAddrC;
   we_h <= i_tick and RegWEH;
   we_l <= i_tick and RegWEL;

   regs_ab_h : entity work.galaga_pair
   generic map (ADDR_BITS => 5, DATA_BITS => 8)
   port map (
      i_clk    => i_clk,
      i_we     => we_h,
      i_addr_a => at_a,
      i_data_a => RegDIH,
      o_data_a => RegBusA(15 downto 8),
      i_addr_b => at_b,
      o_data_b => RegBusB(15 downto 8)
   );

   regs_ab_l : entity work.galaga_pair
   generic map (ADDR_BITS => 5, DATA_BITS => 8)
   port map (
      i_clk    => i_clk,
      i_we     => we_l,
      i_addr_a => at_a,
      i_data_a => RegDIL,
      o_data_a => RegBusA(7 downto 0),
      i_addr_b => at_b,
      o_data_b => RegBusB(7 downto 0)
   );

   regs_c_h : entity work.galaga_pair
   generic map (ADDR_BITS => 5, DATA_BITS => 8)
   port map (
      i_clk    => i_clk,
      i_we     => we_h,
      i_addr_a => at_a,
      i_data_a => RegDIH,
      o_data_a => open,
      i_addr_b => at_c,
      o_data_b => RegBusC(15 downto 8)
   );

   regs_c_l : entity work.galaga_pair
   generic map (ADDR_BITS => 5, DATA_BITS => 8)
   port map (
      i_clk    => i_clk,
      i_we     => we_l,
      i_addr_a => at_a,
      i_data_a => RegDIL,
      o_data_a => open,
      i_addr_b => at_c,
      o_data_b => RegBusC(7 downto 0)
   );

end architecture;
