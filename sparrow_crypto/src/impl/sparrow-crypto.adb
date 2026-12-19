with GNAT.OS_Lib;
with Interfaces; use Interfaces;
with Interfaces.C; use Interfaces.C;
with Interfaces.C.Strings;
with System; use System;

package body Sparrow.Crypto with SPARK_Mode is

   --  Ends the program when the OpenSSL it loaded cannot be used. Elaborated before the bodies below:
   --  Key_Derivation calls OpenSSL as it is elaborated.
   package Version_Check is
   end Version_Check;
   pragma Unreferenced (Version_Check);

   package body Version_Check with SPARK_Mode => Off is

      function OpenSSL_version_num return unsigned_long
         with Import, Convention => C, External_Name => "OpenSSL_version_num";
      function OpenSSL_version (Kind : int) return Interfaces.C.Strings.chars_ptr
         with Import, Convention => C, External_Name => "OpenSSL_version";

      Problem : constant String :=
        Version_Problem (Long_Long_Integer (OpenSSL_version_num), Interfaces.C.Strings.Value (OpenSSL_version (0)));
      Line    : constant String := "sparrow: " & Problem & ASCII.LF;
      Written : Integer;
   begin
      if Problem /= "" then
         Written := GNAT.OS_Lib.Write (GNAT.OS_Lib.Standerr, Line'Address, Line'Length);
         pragma Unreferenced (Written);
         GNAT.OS_Lib.OS_Exit (1);
      end if;
   end Version_Check;

   --  The libcrypto calls the bodies below share.
   package Libcrypto with SPARK_Mode => Off is

      --  Where Data starts; a valid pointer even for an empty string, which C code may not be given as null.
      function Start_Of (Data : String) return Address;

      --  Raise Crypto_Error naming What and libcrypto's reason, and clear its error queue.
      procedure Fail (What : String) with No_Return;

      --  Forget the reasons an expected refusal (a bad tag, a bad signature) left queued, so that they are not
      --  reported later as the cause of an unrelated failure on this thread (Sparrow.Tls reads the same queue).
      procedure Clear_Errors;

      --  The EVP_MD of an algorithm, and its name as EVP_KDF parameters spell it.
      function Digest_Of (Algorithm : Digest_Algorithm) return Address;
      function Name_Of (Algorithm : Digest_Algorithm) return String;   --  NUL-terminated

      --  OSSL_PARAM
      type Parameter is record
         Key         : Address := Null_Address;   --  a NUL-terminated name; null ends the list
         Data_Type   : unsigned := 0;
         Data        : Address := Null_Address;
         Data_Size   : size_t := 0;
         Return_Size : size_t := size_t'Last;     --  OSSL_PARAM_UNMODIFIED
      end record with Convention => C;
      type Parameter_List is array (Positive range <>) of Parameter with Convention => C;

      OSSL_PARAM_UNSIGNED_INTEGER : constant := 2;
      OSSL_PARAM_UTF8_STRING      : constant := 4;
      OSSL_PARAM_OCTET_STRING     : constant := 5;

      --  Whether the loaded providers have the EVP_KDF Name (NUL-terminated). Leaves the error queue empty.
      function Has_Kdf (Name : String) return Boolean;

      --  Length bytes from the EVP_KDF Name (NUL-terminated) with Parameters (ending with a null key).
      function Derive (Name : String; Parameters : Parameter_List; Length : Positive) return String
         with Post => Derive'Result'First = 1 and then Derive'Result'Length = Length;

      function EVP_MD_CTX_new return Address with Import, Convention => C, External_Name => "EVP_MD_CTX_new";
      procedure EVP_MD_CTX_free (Context : Address)
         with Import, Convention => C, External_Name => "EVP_MD_CTX_free";

   end Libcrypto;

   package body Libcrypto is separate;
   use Libcrypto;

   package body Random is separate;
   package body Hashes is separate;
   package body Macs is separate;
   package body Ciphers is separate;
   package body Key_Derivation is separate;
   package body Passwords is separate;
   package body Public_Keys is separate;
   package body Signatures is separate;

   function Constant_Time_Equal (Left, Right : String) return Boolean with SPARK_Mode => Off is

      function CRYPTO_memcmp (Left, Right : System.Address; Length : size_t) return int
         with Import, Convention => C, External_Name => "CRYPTO_memcmp";
   begin
      return Left'Length = Right'Length
        and then (Left'Length = 0
                  or else CRYPTO_memcmp (Left (Left'First)'Address, Right (Right'First)'Address,
                                         size_t (Left'Length)) = 0);
   end Constant_Time_Equal;

   function To_Hex (Data : String) return String with SPARK_Mode => Off is
      Hex_Digits : constant String (1 .. 16) := "0123456789abcdef";
      Result     : String (1 .. 2 * Data'Length);
   begin
      for Offset in 0 .. Data'Length - 1 loop
         Result (2 * Offset + 1) := Hex_Digits (Character'Pos (Data (Data'First + Offset)) / 16 + 1);
         Result (2 * Offset + 2) := Hex_Digits (Character'Pos (Data (Data'First + Offset)) mod 16 + 1);
      end loop;
      return Result;
   end To_Hex;

end Sparrow.Crypto;
