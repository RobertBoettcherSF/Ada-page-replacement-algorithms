--  Randomised check of Page_Replacement against brute-force reference simulators (seed 6502).
--  Exact fault/replacement counts are compared for FIFO, LRU, Clock (second chance) and Optimal. For NRU and
--  Random the invariants that every correct algorithm must meet are checked:
--    faults >= Optimal, faults >= distinct pages, faults - replacements = frames that were ever filled,
--    hits are not faults.
with Ada.Text_IO; use Ada.Text_IO;
with Ada.Command_Line;
with Page_Replacement; use Page_Replacement;
procedure Check_Page_Replacement is
   type U64 is mod 2**64;
   Rng_State : U64 := 6502;
   function Rand (N : Positive) return Natural is
   begin
      Rng_State := Rng_State * 6364136223846793005 + 1442695040888963407;
      return Natural ((Rng_State / 2**33) mod U64 (N));
   end Rand;

   Bad : array (Algorithm_Type) of Natural := [others => 0];
   Bad_Inv, Runs : Natural := 0;

   --  reference simulators: frames as a plain array of page numbers (-1 = free)
   type Ref_Result is record Faults, Repl : Natural; end record;

   function Reference_Sim (Refs : Reference_String_Type; N : Positive; Alg : Algorithm_Type) return Ref_Result is
      Mem   : array (1 .. N) of Integer := [others => -1];
      Loaded, Used : array (1 .. N) of Natural := [others => 0];
      Refbit : array (1 .. N) of Boolean := [others => False];
      Hand  : Positive := 1;
      R     : Ref_Result := (0, 0);
      Slot  : Natural;
      Victim : Positive;
   begin
      for I in Refs'Range loop
         Slot := 0;
         for S in Mem'Range loop if Mem (S) = Integer (Refs (I)) then Slot := S; end if; end loop;
         if Slot > 0 then
            Used (Slot) := I; Refbit (Slot) := True;
         else
            R.Faults := R.Faults + 1;
            for S in reverse Mem'Range loop if Mem (S) = -1 then Slot := S; end if; end loop;
            if Slot = 0 then
               R.Repl := R.Repl + 1;
               case Alg is
                  when FIFO =>
                     Victim := 1;
                     for S in Mem'Range loop if Loaded (S) < Loaded (Victim) then Victim := S; end if; end loop;
                  when LRU =>
                     Victim := 1;
                     for S in Mem'Range loop if Used (S) < Used (Victim) then Victim := S; end if; end loop;
                  when Clock =>
                     while Refbit (Hand) loop
                        Refbit (Hand) := False; Hand := (Hand mod N) + 1;
                     end loop;
                     Victim := Hand; Hand := (Hand mod N) + 1;
                  when Optimal =>
                     declare
                        Best : Natural := 0;
                     begin
                        Victim := 1;
                        for S in Mem'Range loop
                           declare Next : Natural := Natural'Last; begin
                              for K in I + 1 .. Refs'Last loop
                                 if Integer (Refs (K)) = Mem (S) then Next := K; exit; end if;
                              end loop;
                              if Next > Best then Best := Next; Victim := S; end if;
                           end;
                        end loop;
                     end;
                  when others => Victim := 1;
               end case;
               Slot := Victim;
            end if;
            Mem (Slot) := Integer (Refs (I)); Loaded (Slot) := I; Used (Slot) := I; Refbit (Slot) := True;
         end if;
      end loop;
      return R;
   end Reference_Sim;

   procedure One_Run is
      Len : constant Positive := 1 + Rand (60);
      Pages : constant Positive := 1 + Rand (12);
      N : constant Positive := 1 + Rand (8);
      Refs : Reference_String_Type (1 .. Len) := [others => 0];
      Distinct : Natural := 0;
      Seen : array (0 .. 1000) of Boolean := [others => False];
      Opt : Algorithm_Statistics;
   begin
      for I in Refs'Range loop
         if I > 1 and then Rand (3) = 0 then
            Refs (I) := Refs (I - 1);
         else
            Refs (I) := Page_Number (Rand (Pages));
         end if;
         if not Seen (Natural (Refs (I))) then Seen (Natural (Refs (I))) := True; Distinct := Distinct + 1; end if;
      end loop;
      Simulate (Refs, Frame_Number (N), Optimal, Opt);
      for A in Algorithm_Type loop
         declare
            S : Algorithm_Statistics;
            Filled : constant Natural := Natural'Min (N, Distinct);
         begin
            Simulate (Refs, Frame_Number (N), A, S);
            if A in FIFO | LRU | Clock | Optimal then
               declare E : constant Ref_Result := Reference_Sim (Refs, N, A); begin
                  if Natural (S.Page_Faults) /= E.Faults or else Natural (S.Page_Replacements) /= E.Repl then
                     Bad (A) := Bad (A) + 1;
                  end if;
               end;
            end if;
            if Natural (S.Page_Faults) < Distinct or else S.Page_Faults < Opt.Page_Faults
              or else Natural (S.Page_Faults) - Natural (S.Page_Replacements) /= Filled
            then
               Bad_Inv := Bad_Inv + 1;
            end if;
         end;
      end loop;
   end One_Run;
begin
   for I in 1 .. 1000 loop Runs := Runs + 1; One_Run; end loop;
   Put_Line ("runs" & Natural'Image (Runs) & " (random reference strings, 1..8 frames)");
   for A in Algorithm_Type loop
      if A in FIFO | LRU | Clock | Optimal then
         Put_Line ("runs where " & Algorithm_Name (A) & " differs from the reference simulator:" & Natural'Image (Bad (A)));
      end if;
   end loop;
   Put_Line ("invariant violations (any algorithm):" & Natural'Image (Bad_Inv));
   declare Total : Natural := Bad_Inv; begin
      for A in Algorithm_Type loop Total := Total + Bad (A); end loop;
      if Total > 0 then Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure); end if;
   end;
end Check_Page_Replacement;
