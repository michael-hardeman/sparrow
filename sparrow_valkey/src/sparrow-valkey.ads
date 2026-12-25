with Sparrow.Buffers;
with Sparrow.IO;
with Sparrow.Stores;
with Sparrow.Tls;
with Sparrow.Valkey_Protocol;
private with Ada.Finalization;
private with Ada.Strings.Unbounded;

package Sparrow.Valkey is

   Connection_Error : exception;
   Command_Error    : exception;

   type Server is private;

   function Server_At (Url : String; Trust_File : String := ""; Timeout : Positive := 5_000) return Server;

   type Connection is limited private;

   function Is_Connected (This : Connection) return Boolean;

   procedure Connect (This : in out Connection; Where : Server)
      with Post => Is_Connected (This);

   procedure Close (This : in out Connection)
      with Post => not Is_Connected (This);

   function Replies_Due (This : Connection) return Natural;
   function Ready (This : Connection) return Boolean is (Is_Connected (This) and then Replies_Due (This) = 0);

   function Get (This : in out Connection; Key : String; Default : String := "") return String
      with Pre => Ready (This);

   procedure Set (This : in out Connection; Key : String; Value : String; Lifetime : Natural := 0)
      with Pre => Ready (This);

   procedure Delete (This : in out Connection; Key : String)
      with Pre => Ready (This);

   function Exists (This : in out Connection; Key : String) return Boolean
      with Pre => Ready (This);

   function Increment (This : in out Connection; Key : String; By : Long_Long_Integer := 1) return Long_Long_Integer
      with Pre => Ready (This);

   function Increment
     (This : in out Connection; Key : String; By : Long_Long_Integer := 1; Lifetime : Positive)
      return Long_Long_Integer
      with Pre => Ready (This);

   function Set_If_Absent
     (This : in out Connection; Key : String; Value : String; Lifetime : Natural := 0) return Boolean
      with Pre => Ready (This);

   function Expire (This : in out Connection; Key : String; Lifetime : Positive) return Boolean
      with Pre => Ready (This);

   procedure Start (This : in out Connection; Name : String)
      with Pre => Is_Connected (This) and then Name'Length > 0;

   procedure Add (This : in out Connection; Argument : String)
      with Pre => Is_Connected (This);
   procedure Add (This : in out Connection; Argument : Long_Long_Integer)
      with Pre => Is_Connected (This);

   procedure Flush (This : in out Connection)
      with Pre => Is_Connected (This);

   type Reply is private;

   procedure Read_Reply (This : in out Connection; Answer : out Reply)
      with Pre => Is_Connected (This) and then Replies_Due (This) > 0;

   type Reply_Kind is
     (Status,
      Error,
      Number,
      Text,
      Nil,
      List);

   function Kind (Answer : Reply) return Reply_Kind;

   function Text (This : Connection; Answer : Reply) return String
      with Pre => Kind (Answer) in Status | Error | Text;

   function Number (Answer : Reply) return Long_Long_Integer
      with Pre => Kind (Answer) = Number;

   function Count (Answer : Reply) return Natural
      with Pre => Kind (Answer) = List;

   function Item (This : Connection; Answer : Reply; Index : Positive) return Reply
      with Pre => Kind (Answer) = List and then Index <= Count (Answer);

   package Sessions is

      function Table
        (Url         : String;
         Prefix      : String := "sparrow:";
         Connections : Positive := 8;
         Trust_File  : String := "") return Stores.Session_Table_Access;

   end Sessions;

   package Limits is

      function Buckets
        (Url         : String;
         Name        : String;
         Prefix      : String := "sparrow:";
         Connections : Positive := 4;
         Trust_File  : String := "") return Stores.Bucket_Store_Access
        with Pre => Name'Length > 0;

   end Limits;

private

   use Ada.Strings.Unbounded;

   type Server is record
      Host       : Unbounded_String;
      Port       : IO.Sockets.Port_Number := 6379;
      User       : Unbounded_String;
      Password   : Unbounded_String;
      Database   : Natural := 0;
      Use_Tls    : Boolean := False;
      Trust_File : Unbounded_String;
      Timeout    : Positive := 5_000;
   end record;

   type Reply is record
      Kind : Reply_Kind := Nil;
      Item : Valkey_Protocol.Element;
   end record;

   type Connection is new Ada.Finalization.Limited_Controlled with record
      Socket       : IO.Descriptor := IO.No_Descriptor;
      Use_Tls      : Boolean := False;
      Context      : Tls.Context;
      Session      : Tls.Session;
      Name         : Unbounded_String;
      Output       : Buffers.Buffer;
      Arguments    : Buffers.Buffer;
      Argument_Sum : Natural := 0;
      Building     : Boolean := False;
      Sent         : Natural := 0;
      Input        : Buffers.Buffer;
      Taken        : Natural := 0;
   end record;

   overriding procedure Finalize (This : in out Connection);

   function Is_Connected (This : Connection) return Boolean is (IO."/=" (This.Socket, IO.No_Descriptor));

   function Replies_Due (This : Connection) return Natural is (This.Sent + (if This.Building then 1 else 0));

   function Kind (Answer : Reply) return Reply_Kind is (Answer.Kind);
   function Number (Answer : Reply) return Long_Long_Integer is (Answer.Item.Number);
   function Count (Answer : Reply) return Natural is (Natural (Answer.Item.Number));

end Sparrow.Valkey;
