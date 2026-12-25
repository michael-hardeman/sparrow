with Ada.Containers.Vectors;
with Ada.Strings.Unbounded;
with Sparrow.Crypto;
with Sparrow.Json;
with Sparrow.Times; use Sparrow.Times;

package Sparrow.Jwt with SPARK_Mode is

   Max_Token_Length : constant := 4096;

   type Key is private;
   function To_Key (Secret : String) return Key;

   function Sign (Using : Key; Claims : UTF8_String) return String
      with Pre  => Claims'Length <= 2048,
           Post => Sign'Result'First = 1 and then Sign'Result'Length <= Max_Token_Length;

   function Sign_Subject
     (Using : Key; Subject : UTF8_String; Now : Unix_Seconds; Lifetime : Unix_Seconds) return String
      with Pre  => Subject'Length <= 256 and then (for all Item of Subject => Item /= ASCII.NUL)
                   and then Now in 0 .. 10 ** 15 and then Lifetime in 1 .. 10 ** 15,
           Post => Sign_Subject'Result'First = 1 and then Sign_Subject'Result'Length <= Max_Token_Length;

   procedure Verify
     (Using          : Key;
      Token          : String;
      Now            : Unix_Seconds;
      Claims         : in out Json.Document;
      Valid          : out Boolean;
      Require_Expiry : Boolean := True)
      with Pre => Token'First >= 1 and then Token'Last < Positive'Last and then Claims.Text_Capacity < Positive'Last;

   function Bearer_Token (Authorization : String) return String
      with Post => Bearer_Token'Result'Length <= Authorization'Length;

   package Key_Sets with SPARK_Mode is

      use Sparrow.Crypto.Public_Keys;

      Max_Signed_Token_Length : constant := 16_384;

      type Key_Set is private;

      Empty_Set : constant Key_Set;

      function Count (Set : Key_Set) return Natural;

      function Has_Key (Set : Key_Set; Key_Id : String) return Boolean
        with Post => (if Has_Key'Result then Count (Set) > 0);

      function Key_At (Set : Key_Set; Index : Positive) return Public_Key
        with Pre  => Index <= Count (Set),
             Post => Is_Valid (Key_At'Result);

      Max_Jwks_Length : constant := 1_048_576;

      function Parse_Jwks (Text : String) return Key_Set
        with Global => null,
             Post => (if Text'Length = 0 or else Text'Length > Max_Jwks_Length
                      then Parse_Jwks'Result = Empty_Set)
                     and then (for all Index in Positive range 1 .. Count (Parse_Jwks'Result) =>
                                 Is_Valid (Key_At (Parse_Jwks'Result, Index)));

      procedure Add (Set : in out Key_Set; Key_Id : String; Key : Public_Key)
        with Pre  => Is_Valid (Key),
             Post => Count (Set) = Count (Set)'Old + 1 and then Has_Key (Set, Key_Id);

      Max_Header_Length : constant := 2_048;

      function Key_Id_Of (Token : String) return String
        with Post => Key_Id_Of'Result'First = 1
                     and then Key_Id_Of'Result'Length <= Max_Header_Length
                     and then (if Token'Length > Max_Signed_Token_Length then Key_Id_Of'Result = "");

      procedure Verify
        (Keys           : Key_Set;
         Token          : String;
         Now            : Unix_Seconds;
         Claims         : in out Json.Document;
         Valid          : out Boolean;
         Require_Expiry : Boolean := True)
        with Pre  => Claims.Text_Capacity < Positive'Last,
             Post => (if Valid then
                         Token'Length in 1 .. Max_Signed_Token_Length
                         and then (Has_Key (Keys, Key_Id_Of (Token)) or else Count (Keys) = 1)
                         and then Sparrow.Json.Is_Valid (Claims));

      function Sign (Key : Private_Key; Key_Id : String; Claims : UTF8_String) return String
        with Pre  => Is_Valid (Key) and then Key_Id'Length <= 256 and then Claims'Length <= 8192,
             Post => Sign'Result'First = 1 and then Sign'Result'Length >= 3;

      function Algorithm_Of (Kind : Key_Kind) return String
        with Pre  => Kind /= None,
             Post => Algorithm_Of'Result =
                       (case Kind is
                           when Rsa     => "RS256",
                           when Ec_P256 => "ES256",
                           when Ed25519 => "EdDSA",
                           when None    => "");

   private

      pragma SPARK_Mode (Off);

      use Ada.Strings.Unbounded;

      type Entry_Of_Set is record
         Key_Id    : Unbounded_String;
         Algorithm : Unbounded_String;
         Key       : Public_Key;
      end record;

      package Entry_Vectors is new Ada.Containers.Vectors (Positive, Entry_Of_Set);

      type Key_Set is record
         Entries : Entry_Vectors.Vector;
      end record;

      Empty_Set : constant Key_Set := (Entries => Entry_Vectors.Empty_Vector);

   end Key_Sets;

private

   type Key is record
      Mac : Crypto.Macs.Hmac_Key;
   end record;

end Sparrow.Jwt;
