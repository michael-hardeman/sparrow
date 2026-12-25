private with Ada.Finalization;
private with Sparrow.Buffers;
private with Sparrow.Client_Wire;

package Sparrow.Client is

   type Path_Access is access constant String;

   type Settings is record
      Timeout          : Positive := 30_000;
      Connect_Timeout  : Positive := 10_000;
      Max_Response     : Positive := 16 * 1_048_576;
      Follow_Redirects : Boolean := False;
      Trust_File       : Path_Access := null;
   end record;

   Max_Redirects : constant := 5;

   Default_Settings : constant Settings := (others => <>);

   type Response is limited private;

   function Status (This : Response) return Natural;

   function Version (This : Response) return Natural;

   function Content (This : Response) return String;

   function Header (This : Response; Name : String) return String;

   procedure Get
     (Url      : String;
      Answer   : out Response;
      Headers  : String := "";
      Using    : Settings := Default_Settings);

   procedure Post
     (Url        : String;
      Content    : String;
      Answer     : out Response;
      Media_Type : String := "application/json";
      Headers    : String := "";
      Using      : Settings := Default_Settings);

   procedure Send
     (Method     : String;
      Url        : String;
      Answer     : out Response;
      Content    : String := "";
      Media_Type : String := "application/json";
      Headers    : String := "";
      Using      : Settings := Default_Settings);

   Request_Error : exception;

   Form_Media_Type : constant String := "application/x-www-form-urlencoded";

   function Url_Encode (Text : String) return String;

   function Form_Pair (Name, Value : String) return String is (Url_Encode (Name) & "=" & Url_Encode (Value));

private

   type Response is new Ada.Finalization.Limited_Controlled with record
      Status  : Natural := 0;
      Version : Natural := 0;
      Head    : Sparrow.Buffers.Buffer;
      Parsed  : Client_Wire.Response_Head;
      Content : Sparrow.Buffers.Buffer;
   end record;

   overriding procedure Finalize (This : in out Response);

end Sparrow.Client;
