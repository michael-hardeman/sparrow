with Sparrow.Client;
with Sparrow.Times;
private with Ada.Strings.Unbounded;

package Sparrow.S3 is

   S3_Error : exception;

   type Bucket is private;

   function Bucket_At
     (Endpoint      : String;
      Region        : String;
      Name          : String;
      Access_Key    : String;
      Secret_Key    : String;
      Session_Token : String := "";
      Using         : Client.Settings := Client.Default_Settings) return Bucket
      with Pre => Name'Length in 3 .. 63 and then Region'Length > 0;

   function Bucket_From_Environment (Name : String) return Bucket
      with Pre => Name'Length in 3 .. 63;

   procedure Put
     (Where      : Bucket;
      Key        : String;
      Content    : String;
      Media_Type : String := "application/octet-stream")
      with Pre => Key'Length in 1 .. 1024;

   function Get (Where : Bucket; Key : String) return String
      with Pre => Key'Length in 1 .. 1024;

   function Exists (Where : Bucket; Key : String) return Boolean
      with Pre => Key'Length in 1 .. 1024;

   function Size (Where : Bucket; Key : String) return Long_Long_Integer
      with Pre => Key'Length in 1 .. 1024;

   procedure Delete (Where : Bucket; Key : String)
      with Pre => Key'Length in 1 .. 1024;

   function Presigned_Get (Where : Bucket; Key : String; Lifetime : Positive := 900) return String
      with Pre => Key'Length in 1 .. 1024 and then Lifetime <= 604_800;
   function Presigned_Put
     (Where : Bucket; Key : String; Media_Type : String := ""; Lifetime : Positive := 900) return String
      with Pre => Key'Length in 1 .. 1024 and then Lifetime <= 604_800;

   package Signatures is

      function Uri_Encode (Text : String; Keep_Slash : Boolean := False) return String;

      function Amz_Date (Time : Times.Unix_Seconds) return String
         with Post => Amz_Date'Result'Length = 16;

      function Payload_Hash (Content : String) return String;

      function Signed_Headers (Headers : String) return String;

      function Canonical_Request
        (Method       : String;
         Path         : String;
         Query        : String;
         Headers      : String;
         Payload_Hash : String) return String;

      function Signature
        (Secret_Key : String;
         Region     : String;
         Service    : String;
         Stamp      : String;
         Canonical  : String) return String
         with Pre => Stamp'Length = 16;

      function Scope (Stamp : String; Region : String; Service : String) return String
         with Pre => Stamp'Length = 16;

   end Signatures;

private

   use Ada.Strings.Unbounded;

   type Bucket is record
      Scheme        : Unbounded_String;
      Host          : Unbounded_String;
      Base_Path     : Unbounded_String;
      Region        : Unbounded_String;
      Access_Key    : Unbounded_String;
      Secret_Key    : Unbounded_String;
      Session_Token : Unbounded_String;
      Using         : Client.Settings;
   end record;

end Sparrow.S3;
