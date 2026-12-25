with Ada.Iterator_Interfaces;
with Ada.Strings.Unbounded;
with Interfaces; use Interfaces;
with Sparrow.Buffers; use Sparrow.Buffers;
with Sparrow.Migrations;
with Sparrow.Postgres_Wire;
with Sparrow.Times; use Sparrow.Times;
private with System;

pragma Warnings (Off, """Exceptional_Cases"" is not a valid aspect identifier");

package Sparrow.Postgres
  with SPARK_Mode, Abstract_State => (Server with Synchronous, External), Initializes => Server
is

   Connection_Error : exception;

   type Type_Oid is new Unsigned_32;
   Bool_Oid        : constant Type_Oid := 16;
   Bytea_Oid       : constant Type_Oid := 17;
   Int8_Oid        : constant Type_Oid := 20;
   Int2_Oid        : constant Type_Oid := 21;
   Int4_Oid        : constant Type_Oid := 23;
   Text_Oid        : constant Type_Oid := 25;
   Json_Oid        : constant Type_Oid := 114;
   Float4_Oid      : constant Type_Oid := 700;
   Float8_Oid      : constant Type_Oid := 701;
   Timestamptz_Oid : constant Type_Oid := 1184;
   Bool_Array_Oid  : constant Type_Oid := 1000;
   Int4_Array_Oid  : constant Type_Oid := 1007;
   Text_Array_Oid  : constant Type_Oid := 1009;
   Int8_Array_Oid  : constant Type_Oid := 1016;

   type Type_Oid_Array is array (Positive range <>) of Type_Oid;

   No_Parameters : constant Type_Oid_Array (1 .. 0) := [others => 0];

   subtype Parameter_Total is Natural range 0 .. 2 ** 16 - 1;

   type Statement (Name_Length, Text_Length : Positive; Parameter_Count : Parameter_Total) is record
      Name            : String (1 .. Name_Length);
      Text            : String (1 .. Text_Length);
      Parameter_Types : Type_Oid_Array (1 .. Parameter_Count);
   end record;

   function Define (Name, Text : String; Parameter_Types : Type_Oid_Array := No_Parameters) return Statement is
     (Name_Length     => Name'Length,
      Text_Length     => Text'Length,
      Parameter_Count => Parameter_Types'Length,
      Name            => Name,
      Text            => Text,
      Parameter_Types => Parameter_Types)
      with Pre => Name'Length > 0 and then Text'Length > 0 and then Parameter_Types'Length <= Parameter_Total'Last;

   type Statement_Access is access constant Statement;
   type Statement_List is array (Positive range <>) of Statement_Access;

   subtype Sql_State is String (1 .. 5);
   No_State              : constant Sql_State := "     ";
   Unique_Violation      : constant Sql_State := "23505";
   Foreign_Key_Violation : constant Sql_State := "23503";
   Not_Null_Violation    : constant Sql_State := "23502";
   Check_Violation       : constant Sql_State := "23514";
   Serialization_Failure : constant Sql_State := "40001";

   type Statement_Result is record
      Succeeded     : Boolean   := False;
      State         : Sql_State := No_State;
      First_Field   : Positive  := 1;
      Row_Count     : Natural   := 0;
      Column_Count  : Natural   := 0;
      Affected_Rows : Natural   := 0;
      First_Name    : Natural   := 0;
      As_Text       : Boolean   := False;
   end record;

   type Result_Array is array (Positive range <>) of Statement_Result;

   type Field is private;
   type Connection is limited private;

   procedure Connect (This : in out Connection; Url : String)
      with Global            => (In_Out => Server),
           Exceptional_Cases => (Connection_Error => True);

   procedure Disconnect (This : in out Connection) with Global => (In_Out => Server);

   function Is_Connected (This : Connection) return Boolean;

   procedure Prepare (This : in out Connection; Query : Statement)
      with Global => (In_Out => Server), Exceptional_Cases => (Connection_Error => True);

   procedure Prepare (This : in out Connection; Queries : Statement_List)
      with Global => (In_Out => Server), Exceptional_Cases => (Connection_Error => True);

   procedure Run_Script (This : in out Connection; Sql : String; Result : out Statement_Result)
      with Global => (In_Out => Server), Exceptional_Cases => (Connection_Error => True);

   procedure Bind (This : in out Connection; Query : Statement);

   procedure Add_Parameter (This : in out Connection; Value : UTF8_String);
   procedure Add_Parameter (This : in out Connection; Value : Long_Long_Integer);
   procedure Add_Parameter (This : in out Connection; Value : Boolean);
   procedure Add_Parameter (This : in out Connection; Value : Long_Float);
   procedure Add_Bytes (This : in out Connection; Value : String);
   procedure Add_Timestamp (This : in out Connection; Value : Unix_Microseconds);
   procedure Add_Null (This : in out Connection);

   procedure Begin_Array (This : in out Connection; Element_Type : Type_Oid; Count : Natural);
   procedure Add_Element (This : in out Connection; Value : UTF8_String);
   procedure Add_Element (This : in out Connection; Value : Long_Long_Integer);
   procedure End_Array (This : in out Connection);

   procedure Execute (This : in out Connection);
   procedure Sync (This : in out Connection);

   procedure Flush (This : in out Connection)
      with Global => (In_Out => Server), Exceptional_Cases => (Connection_Error => True);

   procedure Discard_Unsent (This : in out Connection);

   procedure Read_Results (This : in out Connection; Results : out Result_Array; Keep_Earlier : Boolean := False)
      with Global => (In_Out => Server), Exceptional_Cases => (Connection_Error => True);

   procedure Fetch (This : in out Connection; Result : out Statement_Result)
      with Global => (In_Out => Server), Exceptional_Cases => (Connection_Error => True);

   procedure Try_Flush (This : in out Connection; Sent : out Boolean) with Global => (In_Out => Server);
   procedure Try_Read_Results
     (This : in out Connection; Results : out Result_Array; Received : out Boolean; Keep_Earlier : Boolean := False)
      with Global => (In_Out => Server);

   function Last_Failure (This : Connection) return String
      with Post => Last_Failure'Result'Length <= 512;

   function Field_At (This : Connection; Result : Statement_Result; Row, Column : Positive) return Field with Inline;

   function Column_Of (This : Connection; Result : Statement_Result; Name : String) return Natural
      with Post => Column_Of'Result <= Result.Column_Count;

   function Column_Name (This : Connection; Result : Statement_Result; Column : Positive) return String;

   function Column_Type (This : Connection; Result : Statement_Result; Column : Positive) return Type_Oid;

   function Field_At (This : Connection; Result : Statement_Result; Row : Positive; Column : String) return Field
      with Pre => Column_Of (This, Result, Column) /= 0;

   function Is_Null (Item : Field) return Boolean;
   function Text (This : Connection; Item : Field) return UTF8_String;
   function Bytes (This : Connection; Item : Field) return String;
   function Integer_Value (This : Connection; Item : Field) return Long_Long_Integer;
   function Boolean_Value (This : Connection; Item : Field) return Boolean;
   function Float_Value (This : Connection; Item : Field) return Long_Float;
   function Timestamp_Value (This : Connection; Item : Field) return Unix_Microseconds;

   function Element_Count (This : Connection; Item : Field) return Natural;
   function Element (This : Connection; Item : Field; Index : Positive) return Field;

   package Queries with SPARK_Mode => Off is

      type Parameter is private;
      type Parameter_List is array (Positive range <>) of Parameter;

      No_Parameter_Values : constant Parameter_List;

      function "+" (Value : UTF8_String) return Parameter;
      function "+" (Value : Long_Long_Integer) return Parameter;
      function "+" (Value : Integer) return Parameter;
      function "+" (Value : Boolean) return Parameter;
      function "+" (Value : Long_Float) return Parameter;
      function Bytes (Value : String) return Parameter;
      function Timestamp (Value : Unix_Microseconds) return Parameter;
      function Null_Value return Parameter;

      procedure Query
        (This : in out Connection; Prepared : Statement; Parameters : Parameter_List; Result : out Statement_Result)
        with Global            => (In_Out => Sparrow.Postgres.Server),
             Exceptional_Cases => (Connection_Error => True),
             Post              => (if not Result.Succeeded then Result.Row_Count = 0
                                   and then Result.Affected_Rows = 0);

      procedure Query (This : in out Connection; Prepared : Statement; Result : out Statement_Result)
        with Global            => (In_Out => Sparrow.Postgres.Server),
             Exceptional_Cases => (Connection_Error => True),
             Post              => (if not Result.Succeeded then Result.Row_Count = 0
                                   and then Result.Affected_Rows = 0);

      type Row is tagged private;

      function Number (This : Row) return Positive;

      function Field (This : Row; Column : String) return Postgres.Field;
      function Field (This : Row; Column : Positive) return Postgres.Field;

      function Is_Null (This : Row; Column : String) return Boolean
        with Post => Is_Null'Result = Sparrow.Postgres.Is_Null (Field (This, Column));
      function Text (This : Row; Column : String) return UTF8_String
        with Post => (if Is_Null (This, Column) then Text'Result = "");
      function Bytes (This : Row; Column : String) return String
        with Post => (if Is_Null (This, Column) then Bytes'Result = "");
      function Integer_Value (This : Row; Column : String) return Long_Long_Integer
        with Post => (if Is_Null (This, Column) then Integer_Value'Result = 0);
      function Boolean_Value (This : Row; Column : String) return Boolean
        with Post => (if Is_Null (This, Column) then not Boolean_Value'Result);
      function Float_Value (This : Row; Column : String) return Long_Float
        with Post => (if Is_Null (This, Column) then Float_Value'Result = 0.0);
      function Timestamp_Value (This : Row; Column : String) return Unix_Microseconds
        with Post => (if Is_Null (This, Column) then Timestamp_Value'Result = 0);

      function Is_Null (This : Row; Column : Positive) return Boolean
        with Post => Is_Null'Result = Sparrow.Postgres.Is_Null (Field (This, Column));
      function Text (This : Row; Column : Positive) return UTF8_String
        with Post => (if Is_Null (This, Column) then Text'Result = "");
      function Bytes (This : Row; Column : Positive) return String
        with Post => (if Is_Null (This, Column) then Bytes'Result = "");
      function Integer_Value (This : Row; Column : Positive) return Long_Long_Integer
        with Post => (if Is_Null (This, Column) then Integer_Value'Result = 0);
      function Boolean_Value (This : Row; Column : Positive) return Boolean
        with Post => (if Is_Null (This, Column) then not Boolean_Value'Result);
      function Float_Value (This : Row; Column : Positive) return Long_Float
        with Post => (if Is_Null (This, Column) then Float_Value'Result = 0.0);
      function Timestamp_Value (This : Row; Column : Positive) return Unix_Microseconds
        with Post => (if Is_Null (This, Column) then Timestamp_Value'Result = 0);

      function Has_Element (Position : Row) return Boolean;
      package Row_Iterators is new Ada.Iterator_Interfaces (Row, Has_Element);

      function Rows (This : Connection; Result : Statement_Result) return Row_Iterators.Forward_Iterator'Class;

      type Result_Reader (<>) is limited private;

      function Column_Count (From : Result_Reader) return Natural;
      function On_Row (From : Result_Reader) return Boolean;

      function Reader (This : Connection; Result : Statement_Result) return Result_Reader
        with Post => not On_Row (Reader'Result) and then Column_Count (Reader'Result) = Result.Column_Count;

      function Next_Row (From : in out Result_Reader) return Boolean
        with Post => (if Next_Row'Result then On_Row (From));

      function Is_Null (From : Result_Reader; Column : Positive) return Boolean
        with Post => (if not On_Row (From) then Is_Null'Result);

      function Text (From : Result_Reader; Column : Positive) return UTF8_String
        with Post => (if not On_Row (From) then Text'Result = "");

      function Column_Name (From : Result_Reader; Column : Positive) return String;

   private

      type Parameter_Kind is (Text_Kind, Integer_Kind, Boolean_Kind, Float_Kind, Bytes_Kind, Timestamp_Kind,
                              Null_Kind);

      type Parameter is record
         Kind    : Parameter_Kind := Null_Kind;
         Content : Ada.Strings.Unbounded.Unbounded_String;
         Whole   : Long_Long_Integer := 0;
         Flag    : Boolean := False;
         Real    : Long_Float := 0.0;
      end record;

      No_Parameter_Values : constant Parameter_List (1 .. 0) := [others => <>];

      type Connection_View is access constant Connection;

      type Row is tagged record
         Db       : Connection_View;
         Result   : Statement_Result;
         Position : Natural := 0;
      end record;

      type Result_Reader is limited record
         Db       : Connection_View;
         Result   : Statement_Result;
         Position : Natural := 0;
      end record;

   end Queries;

   package Migrations with SPARK_Mode => Off is

      Migration_Error : exception;

      subtype Migration_Step is Sparrow.Migrations.Migration_Step;
      subtype Step_List is Sparrow.Migrations.Step_List;

      No_Steps : Step_List renames Sparrow.Migrations.No_Steps;

      function Step (Version : Positive; Sql : String) return Migration_Step renames Sparrow.Migrations.Step;

      procedure Apply (This : in out Connection; Steps : Step_List)
        with Global            => (In_Out => Sparrow.Postgres.Server),
             Exceptional_Cases => (Program_Error => True, Migration_Error => True, Connection_Error => True),
             Post              => Is_Connected (This);

      function Version (This : in out Connection) return Natural
        with Global => (In_Out => Sparrow.Postgres.Server),
             Post   => Is_Connected (This);

   end Migrations;

private

   type Field is new Postgres_Wire.Field;

   function Is_Null (Item : Field) return Boolean is (Postgres_Wire.Is_Null (Postgres_Wire.Field (Item)));

   type Field_Array is array (Positive range <>) of Field;
   type Field_Array_Access is access Field_Array;
   type Type_Oid_Array_Access is access Type_Oid_Array;

   type Connection is limited record
      Handle             : System.Address := System.Null_Address;
      Outgoing           : Buffer;
      Incoming           : Buffer;
      Fields             : Field_Array_Access;
      Field_Count        : Natural := 0;
      Array_Start        : Positive := 1;
      Parameters_Missing : Natural := 0;
      Bound_Types        : Type_Oid_Array_Access;
      Bound_Count        : Natural := 0;
      Element_Type       : Type_Oid := 0;
      Elements_Missing   : Natural := 0;
      Reason             : String (1 .. 512) := [others => ' '];
      Reason_Length      : Natural range 0 .. 512 := 0;
      Described          : Buffer;
   end record
   with Type_Invariant => Valid (Connection);

   function Valid (This : Connection) return Boolean is
     (Buffers.Valid (This.Outgoing) and then Buffers.Valid (This.Incoming) and then Buffers.Valid (This.Described)
      and then (if This.Fields = null then This.Field_Count = 0
                else This.Fields'First = 1 and then This.Field_Count <= This.Fields'Last)
      and then (if This.Bound_Types = null then This.Bound_Count = 0
                else This.Bound_Types'First = 1 and then This.Bound_Count <= This.Bound_Types'Last));

   use type System.Address;
   function Is_Connected (This : Connection) return Boolean is (This.Handle /= System.Null_Address);

end Sparrow.Postgres;
