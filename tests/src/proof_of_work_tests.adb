with Checks; use Checks;
with Sparrow.Crypto;
with Sparrow.Encoding;
with Sparrow.Http;
with Sparrow.Proof_Of_Work; use Sparrow.Proof_Of_Work;

procedure Proof_Of_Work_Tests is
   Spent  : constant Sparrow.Http.Limits.Bucket_Store_Access := new Sparrow.Http.Limits.Memory_Buckets (1_000);
   Secret : constant Key := To_Key ("test secret", Spent);

   function Image (Value : Long_Long_Integer) return String renames Sparrow.Encoding.Decimal_Image;

   function Solve (Challenge : String; Bits : Natural) return String is
   begin
      for Nonce in Long_Long_Integer range 0 .. Long_Long_Integer'Last loop
         declare
            Solution : constant String := Challenge & "." & Image (Nonce);
         begin
            if Leading_Zero_Bits (Sparrow.Crypto.Hashes.Hash (Sparrow.Crypto.Sha256, Solution)) >= Bits then
               return Solution;
            end if;
         end;
      end loop;
      return "";
   end Solve;

begin
   Check (Leading_Zero_Bits ([1 .. 32 => Character'Val (0)]) = 256, "all zero digest");
   Check (Leading_Zero_Bits (Character'Val (0) & Character'Val (16#10#)) = 11, "zero byte then 0x10");
   Check (Leading_Zero_Bits ([1 => Character'Val (16#80#)]) = 0, "high bit set");

   declare
      Puzzle   : constant String := Challenge (Secret, 12, Now => 1000, Lifetime => 60);
      Solution : constant String := Solve (Puzzle, 12);
      Tampered : String := Solution;
   begin
      Equal (Puzzle (Puzzle'First .. Puzzle'First + 7), "pow1.12.", "challenge format");
      Check (not Verify (Secret, Solution, 1060), "expired");
      Check (not Verify (To_Key ("other", Spent), Solution, 1010), "wrong key");
      Check (not Verify (Secret, Solution, 1010, Minimum => 13), "below the minimum");
      Tampered (Tampered'First + 5) := '2';
      Check (not Verify (Secret, Tampered, 1010), "tampered difficulty");
      Check (not Verify (Secret, Puzzle & ".", 1010), "empty nonce");
      Check (not Verify (Secret, Puzzle & ".1x", 1010), "nonce not digits");
      Check (not Verify (Secret, Puzzle, 1010), "no nonce");
      Check (not Verify (Secret, "", 1010), "empty");
      Check (not Verify (Secret, Solution & ".1", 1010), "extra field");
      Check (Verify (Secret, Solution, 1010, Minimum => 12), "solved");
      Check (not Verify (Secret, Solution, 1011), "replay refused");
   end;

   declare
      Puzzle   : constant String := Challenge (Secret, 20, Now => 1000, Lifetime => 60);
      Unsolved : Natural := 0;
   begin
      for Nonce in Long_Long_Integer range 0 .. 99 loop
         if not Verify (Secret, Puzzle & "." & Image (Nonce), 1010) then
            Unsolved := Unsolved + 1;
         end if;
      end loop;
      Check (Unsolved >= 99, "unsolved nonces refused");
   end;

   Finish ("proof_of_work");
end Proof_Of_Work_Tests;
