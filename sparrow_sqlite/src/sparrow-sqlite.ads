with Ada.Iterator_Interfaces;
with Sparrow.Migrations;
with Sparrow.Times;
private with Ada.Finalization;
private with System;

package Sparrow.Sqlite is

   Database_Error       : exception;
   Constraint_Violation : exception;

   type Open_Mode is (Read_Only, Read_Write, Create);

   type Options is record
      Mode            : Open_Mode := Create;
      Busy_Timeout    : Sparrow.Times.Milliseconds := 5_000;
      Write_Ahead_Log : Boolean := True;
      Foreign_Keys    : Boolean := True;
   end record;

   Default_Options : constant Options := (others => <>);

   In_Memory : constant String := ":memory:";

   type Database is limited private;
   type Statement is limited private;

   procedure Open (This : in out Database; Path : String; Settings : Options := Default_Options);

   procedure Close (This : in out Database);

   function Is_Open (This : Database) return Boolean;

   procedure Run_Script (This : in out Database; Sql : String);

   procedure Begin_Transaction (This : in out Database; Immediate : Boolean := True);
   procedure Commit (This : in out Database);
   procedure Rollback (This : in out Database);

   function Last_Insert_Id (This : Database) return Long_Long_Integer;
   function Changes (This : Database) return Natural;

   procedure Prepare (This : in out Database; Into : in out Statement; Sql : String);

   procedure Finalize (This : in out Statement);

   function Is_Prepared (This : Statement) return Boolean;

   procedure Bind (This : in out Statement; Index : Positive; Value : UTF8_String);
   procedure Bind (This : in out Statement; Index : Positive; Value : Long_Long_Integer);
   procedure Bind (This : in out Statement; Index : Positive; Value : Long_Float);
   procedure Bind (This : in out Statement; Index : Positive; Value : Boolean);
   procedure Bind_Blob (This : in out Statement; Index : Positive; Value : String);
   procedure Bind_Null (This : in out Statement; Index : Positive);

   function Next_Row (This : in out Statement) return Boolean;

   procedure Run (This : in out Statement);

   procedure Reset (This : in out Statement);

   function Column_Count (This : Statement) return Natural;
   function Column_Name (This : Statement; Column : Positive) return String;

   function Is_Null (This : Statement; Column : Positive) return Boolean;
   function Text (This : Statement; Column : Positive) return UTF8_String;
   function Bytes (This : Statement; Column : Positive) return String;
   function Integer_Value (This : Statement; Column : Positive) return Long_Long_Integer;
   function Float_Value (This : Statement; Column : Positive) return Long_Float;
   function Boolean_Value (This : Statement; Column : Positive) return Boolean;

   function Column_Index (This : Statement; Name : String) return Natural;
   function Is_Null (This : Statement; Name : String) return Boolean;
   function Text (This : Statement; Name : String) return UTF8_String;
   function Bytes (This : Statement; Name : String) return String;
   function Integer_Value (This : Statement; Name : String) return Long_Long_Integer;
   function Float_Value (This : Statement; Name : String) return Long_Float;
   function Boolean_Value (This : Statement; Name : String) return Boolean;

   type Row is tagged private;

   function Number (This : Row) return Positive;

   function Is_Null (This : Row; Column : String) return Boolean;
   function Text (This : Row; Column : String) return UTF8_String;
   function Bytes (This : Row; Column : String) return String;
   function Integer_Value (This : Row; Column : String) return Long_Long_Integer;
   function Float_Value (This : Row; Column : String) return Long_Float;
   function Boolean_Value (This : Row; Column : String) return Boolean;

   function Is_Null (This : Row; Column : Positive) return Boolean;
   function Text (This : Row; Column : Positive) return UTF8_String;
   function Bytes (This : Row; Column : Positive) return String;
   function Integer_Value (This : Row; Column : Positive) return Long_Long_Integer;
   function Float_Value (This : Row; Column : Positive) return Long_Float;
   function Boolean_Value (This : Row; Column : Positive) return Boolean;

   function Has_Element (Position : Row) return Boolean;
   package Row_Iterators is new Ada.Iterator_Interfaces (Row, Has_Element);

   function Rows (This : in out Statement) return Row_Iterators.Forward_Iterator'Class;

   package Migrations is

      subtype Migration_Step is Sparrow.Migrations.Migration_Step;
      subtype Step_List is Sparrow.Migrations.Step_List;

      No_Steps : Step_List renames Sparrow.Migrations.No_Steps;

      function Step (Version : Positive; Sql : String) return Migration_Step renames Sparrow.Migrations.Step;

      procedure Apply (This : in out Database; Steps : Step_List);

      function Version (This : in out Database) return Natural;

   end Migrations;

   generic
      type Worker_Index is range <>;
      Path     : String;
      Settings : Options := Default_Options;
      Schema   : String := "";
      Steps    : Migrations.Step_List := Migrations.No_Steps;
   package Per_Worker is

      procedure Open (Worker : Worker_Index);
      procedure Close (Worker : Worker_Index);

      type Reference (Element : not null access Database) is limited null record
         with Implicit_Dereference => Element;

      function Connection (Worker : Worker_Index) return Reference;

   end Per_Worker;

private

   type Database_Guard (Owner : not null access Database) is new Ada.Finalization.Limited_Controlled
      with null record;
   overriding procedure Finalize (This : in out Database_Guard);

   type Statement_Guard (Owner : not null access Statement) is new Ada.Finalization.Limited_Controlled
      with null record;
   overriding procedure Finalize (This : in out Statement_Guard);

   type Database is limited record
      Handle : System.Address := System.Null_Address;
      Guard  : Database_Guard (Database'Access);
   end record;

   type Statement is limited record
      Handle  : System.Address := System.Null_Address;
      Has_Row : Boolean := False;
      Guard   : Statement_Guard (Statement'Access);
   end record;

   type Statement_View is access all Statement;

   type Row is tagged record
      Source   : Statement_View;
      Position : Natural := 0;
   end record;

end Sparrow.Sqlite;
