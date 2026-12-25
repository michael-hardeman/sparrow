with Sparrow.Encoding;

package body Sparrow.Proof_Of_Work is

   Prefix       : constant String := "pow1";
   Random_Bytes : constant := 16;
   Max_Nonce    : constant := 18;
   Spent_Rate   : constant Long_Float := 1.0 / Long_Float (Max_Lifetime);

   function To_Key (Secret : String; Spent : not null Stores.Bucket_Store_Access) return Key is
     ((Mac => Crypto.Macs.To_Hmac_Key (Crypto.Sha256, Secret), Spent => Spent));

   function Challenge
     (Using : Key; Difficulty : Difficulty_Bits; Now : Unix_Seconds; Lifetime : Lifetime_Seconds) return String
   is
      Random : String (1 .. Random_Bytes);
   begin
      Crypto.Random.Fill (Random);
      declare
         Body_Text : constant String :=
           Prefix & "." & Encoding.Decimal_Image (Long_Long_Integer (Difficulty)) & "."
           & Encoding.Decimal_Image (Long_Long_Integer (Now + Lifetime)) & "." & Crypto.To_Hex (Random);
      begin
         return Body_Text & "." & Crypto.To_Hex (Crypto.Macs.Hmac (Using.Mac, Body_Text));
      end;
   end Challenge;

   function Leading_Zero_Bits (Digest : String) return Natural is
      Count : Natural := 0;
   begin
      for Item of Digest loop
         declare
            Bits : Natural := Character'Pos (Item);
         begin
            if Bits = 0 then
               Count := Count + 8;
            else
               while Bits < 128 loop
                  Count := Count + 1;
                  Bits  := Bits * 2;
               end loop;
               return Count;
            end if;
         end;
      end loop;
      return Count;
   end Leading_Zero_Bits;

   function Verify (Using : Key; Solution : String; Now : Unix_Seconds; Minimum : Difficulty_Bits := 0) return Boolean
   is
      Dots  : array (1 .. 5) of Natural := [others => 0];
      Found : Natural := 0;
   begin
      if Solution'Length = 0 or else Solution'Length > Max_Solution then
         return False;
      end if;
      for Position in Solution'Range loop
         if Solution (Position) = '.' then
            if Found = Dots'Last then
               return False;
            end if;
            Found        := Found + 1;
            Dots (Found) := Position;
         end if;
      end loop;
      if Found /= Dots'Last then
         return False;
      end if;
      declare
         Body_Text  : String renames Solution (Solution'First .. Dots (4) - 1);
         Signature  : String renames Solution (Dots (4) + 1 .. Dots (5) - 1);
         Random     : String renames Solution (Dots (3) + 1 .. Dots (4) - 1);
         Nonce      : String renames Solution (Dots (5) + 1 .. Solution'Last);
         Difficulty : Long_Long_Integer;
         Expires    : Long_Long_Integer;
         Valid      : Boolean;
         Allowed    : Boolean;
         Retry      : Natural;
      begin
         if Solution (Solution'First .. Dots (1) - 1) /= Prefix
           or else Nonce'Length not in 1 .. Max_Nonce
           or else (for some Item of Nonce => Item not in '0' .. '9')
           or else not Crypto.Constant_Time_Equal (Signature, Crypto.To_Hex (Crypto.Macs.Hmac (Using.Mac, Body_Text)))
         then
            return False;
         end if;
         Encoding.Parse_Decimal (Solution (Dots (1) + 1 .. Dots (2) - 1), Difficulty, Valid);
         if not Valid or else Difficulty not in Long_Long_Integer (Minimum) .. Max_Difficulty then
            return False;
         end if;
         Encoding.Parse_Decimal (Solution (Dots (2) + 1 .. Dots (3) - 1), Expires, Valid);
         if not Valid or else Now >= Unix_Seconds (Expires) then
            return False;
         end if;
         if Leading_Zero_Bits (Crypto.Hashes.Hash (Crypto.Sha256, Solution)) < Natural (Difficulty) then
            return False;
         end if;
         Using.Spent.Take ("pow:" & Random, Spent_Rate, 1, Allowed, Retry);
         return Allowed;
      end;
   end Verify;

end Sparrow.Proof_Of_Work;
