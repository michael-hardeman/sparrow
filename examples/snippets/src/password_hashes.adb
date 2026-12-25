with Sparrow.Crypto; use Sparrow.Crypto;

package body Password_Hashes is

   function New_Hash (Password : String) return String is
      Salt : Passwords.Salt_Bytes;
   begin
      Random.Fill (Salt);
      return Passwords.Hash (Password, Salt);
   end New_Hash;

   function Matches (Password, Stored : String) return Boolean is
     (Passwords.Verify (Password, Stored));

end Password_Hashes;
