with Sparrow.Crypto;
with Sparrow.Stores;
with Sparrow.Times; use Sparrow.Times;

package Sparrow.Proof_Of_Work is

   Max_Difficulty : constant := 32;
   Max_Lifetime   : constant := 3_600;
   Max_Solution   : constant := 256;

   subtype Difficulty_Bits is Natural range 0 .. Max_Difficulty;
   subtype Lifetime_Seconds is Unix_Seconds range 1 .. Max_Lifetime;

   type Key is private;

   function To_Key (Secret : String; Spent : not null Stores.Bucket_Store_Access) return Key;

   function Challenge
     (Using : Key; Difficulty : Difficulty_Bits; Now : Unix_Seconds; Lifetime : Lifetime_Seconds) return String;

   function Verify (Using : Key; Solution : String; Now : Unix_Seconds; Minimum : Difficulty_Bits := 0) return Boolean;

   function Leading_Zero_Bits (Digest : String) return Natural;

private

   type Key is record
      Mac   : Crypto.Macs.Hmac_Key;
      Spent : Stores.Bucket_Store_Access;
   end record;

end Sparrow.Proof_Of_Work;
