with Ada.Iterator_Interfaces;
with Sparrow.Buffers; use Sparrow.Buffers;

package Sparrow.Json with SPARK_Mode is

   type Kind is (Null_Kind, True_Kind, False_Kind, Number_Kind, String_Kind, Array_Kind, Object_Kind);

   type Node_Count is range 0 .. 2 ** 20;
   subtype Node_Index is Node_Count range 1 .. Node_Count'Last;
   No_Node : constant Node_Count := 0;
   Root    : constant Node_Index := 1;

   Max_Depth : constant := 64;

   type Document (Node_Capacity : Node_Index; Text_Capacity : Positive) is limited private;

   type Parse_Options is record
      Allow_Nul : Boolean := False;
   end record;

   Default_Options : constant Parse_Options := (others => <>);

   procedure Parse
     (This    : in out Document;
      Source  : String;
      Valid   : out Boolean;
      Options : Parse_Options := Default_Options)
      with Pre => Source'First >= 1
                  and then Source'Last < Positive'Last
                  and then This.Text_Capacity < Positive'Last,
           Post => Is_Valid (This) = Valid;

   function Is_Valid (This : Document) return Boolean;

   function Kind_Of (This : Document; Item : Node_Count) return Kind;

   function Member (This : Document; Object : Node_Count; Name : UTF8_String) return Node_Count;

   function First_Child (This : Document; Item : Node_Count) return Node_Count
      with Post => First_Child'Result = No_Node or else First_Child'Result > Item;
   function Next_Sibling (This : Document; Item : Node_Count) return Node_Count
      with Post => Next_Sibling'Result = No_Node or else Next_Sibling'Result > Item;
   function Child_Count (This : Document; Item : Node_Count) return Natural;

   function Name (This : Document; Item : Node_Count) return UTF8_String;

   function Value (This : Document; Item : Node_Count) return UTF8_String;

   function Boolean_Value (This : Document; Item : Node_Count) return Boolean;

   procedure Get_Integer (This : Document; Item : Node_Count; Value : out Long_Long_Integer; Valid : out Boolean)
      with Post => (if not Valid then Value = 0);

   procedure Get_Float (This : Document; Item : Node_Count; Value : out Long_Float; Valid : out Boolean)
      with Post => (if not Valid then Value = 0.0);

   function Find (This : Document; Path : UTF8_String; From : Node_Count := Root) return Node_Count;

   function Has (This : Document; Path : UTF8_String; From : Node_Count := Root) return Boolean is
     (Find (This, Path, From) /= No_Node);

   function Element (This : Document; List : Node_Count; Position : Natural) return Node_Count
      with Post => Element'Result = No_Node or else Element'Result > List;

   function Text
     (This : Document; Path : UTF8_String; Default : UTF8_String := ""; From : Node_Count := Root)
      return UTF8_String;
   function Integer_Value
     (This : Document; Path : UTF8_String; Default : Long_Long_Integer := 0; From : Node_Count := Root)
      return Long_Long_Integer;
   function Float_Value
     (This : Document; Path : UTF8_String; Default : Long_Float := 0.0; From : Node_Count := Root)
      return Long_Float;
   function Boolean_Value
     (This : Document; Path : UTF8_String; Default : Boolean := False; From : Node_Count := Root) return Boolean;

   function Length (This : Document; Path : UTF8_String := ""; From : Node_Count := Root) return Natural;

   type Shape is (Text_Shape, Number_Shape, Integer_Shape, Boolean_Shape, Array_Shape, Object_Shape, Any_Shape);

   Max_Rule_Path : constant := 64;

   type Rule is private;
   type Rule_List is array (Positive range <>) of Rule;

   function Required
     (Path     : UTF8_String;
      Of_Shape : Shape;
      Shortest : Natural := 0;
      Longest  : Natural := Natural'Last;
      Least    : Long_Long_Integer := Long_Long_Integer'First;
      Most     : Long_Long_Integer := Long_Long_Integer'Last) return Rule
      with Pre => Path'Length <= Max_Rule_Path;

   function Optional
     (Path     : UTF8_String;
      Of_Shape : Shape;
      Shortest : Natural := 0;
      Longest  : Natural := Natural'Last;
      Least    : Long_Long_Integer := Long_Long_Integer'First;
      Most     : Long_Long_Integer := Long_Long_Integer'Last) return Rule
      with Pre => Path'Length <= Max_Rule_Path;

   function Problem (This : Document; Rules : Rule_List; From : Node_Count := Root) return UTF8_String;

   package Iteration with SPARK_Mode => Off is

      function Has_Element (Position : Node_Count) return Boolean is (Position /= No_Node);

      package Node_Iterators is new Ada.Iterator_Interfaces (Node_Count, Has_Element);

      function Elements
        (This : Document; Path : UTF8_String := ""; From : Node_Count := Root)
         return Node_Iterators.Forward_Iterator'Class;

      function Members
        (This : Document; Path : UTF8_String := ""; From : Node_Count := Root)
         return Node_Iterators.Forward_Iterator'Class;

   end Iteration;

   package Writers with SPARK_Mode is

      type Writer is private;

      function Well_Formed (This : Writer) return Boolean;

      function Complete (This : Writer) return Boolean;

      procedure Begin_Object (This : in out Writer; Into : in out Buffer)
         with Pre => Valid (Into), Post => Valid (Into);
      procedure End_Object (This : in out Writer; Into : in out Buffer)
         with Pre => Valid (Into), Post => Valid (Into);
      procedure Begin_Array (This : in out Writer; Into : in out Buffer)
         with Pre => Valid (Into), Post => Valid (Into);
      procedure End_Array (This : in out Writer; Into : in out Buffer)
         with Pre => Valid (Into), Post => Valid (Into);

      procedure Key (This : in out Writer; Into : in out Buffer; Name : UTF8_String)
         with Pre => Valid (Into), Post => Valid (Into);

      procedure Value (This : in out Writer; Into : in out Buffer; Text : UTF8_String)
         with Pre => Valid (Into), Post => Valid (Into);
      procedure Value (This : in out Writer; Into : in out Buffer; Number : Long_Long_Integer)
         with Pre => Valid (Into), Post => Valid (Into);
      procedure Value (This : in out Writer; Into : in out Buffer; Number : Long_Float)
         with Pre => Valid (Into), Post => Valid (Into);
      procedure Value (This : in out Writer; Into : in out Buffer; Flag : Boolean)
         with Pre => Valid (Into), Post => Valid (Into);
      procedure Null_Value (This : in out Writer; Into : in out Buffer)
         with Pre => Valid (Into), Post => Valid (Into);

      procedure Raw_Value (This : in out Writer; Into : in out Buffer; Fragment : UTF8_String)
         with Pre => Valid (Into), Post => Valid (Into);

      procedure Member (This : in out Writer; Into : in out Buffer; Name : UTF8_String; Text : UTF8_String)
         with Pre => Valid (Into), Post => Valid (Into);
      procedure Member (This : in out Writer; Into : in out Buffer; Name : UTF8_String; Number : Long_Long_Integer)
         with Pre => Valid (Into), Post => Valid (Into);
      procedure Member (This : in out Writer; Into : in out Buffer; Name : UTF8_String; Flag : Boolean)
         with Pre => Valid (Into), Post => Valid (Into);

      procedure Append_String (To : in out Buffer; Text : UTF8_String)
         with Pre  => Valid (To) and then Text'Length <= 2 ** 26 and then Text'Last < Integer'Last,
              Post => Valid (To) and then To.Length >= To.Length'Old
                      and then To.Length <= To.Length'Old + 6 * Text'Length + 2;

   private

      type Depth is range 0 .. Max_Depth;

      type Level is record
         In_Object : Boolean := False;
         Has_Items : Boolean := False;
         After_Key : Boolean := False;
      end record;

      type Level_Stack is array (Depth range 1 .. Depth'Last) of Level;

      type Writer is record
         Levels  : Level_Stack;
         Current : Depth := 0;
         Done    : Boolean := False;
         Sound   : Boolean := True;
      end record;

      function Well_Formed (This : Writer) return Boolean is (This.Sound);
      function Complete (This : Writer) return Boolean is (This.Done and then This.Current = 0);

   end Writers;

   package Builders with SPARK_Mode => Off is

      type Builder (Into : not null access Buffer) is tagged limited private;

      function Well_Formed (This : Builder) return Boolean;
      function Complete (This : Builder) return Boolean;

      procedure Begin_Object (This : in out Builder);
      procedure End_Object (This : in out Builder);
      procedure Begin_Array (This : in out Builder);
      procedure End_Array (This : in out Builder);

      procedure Key (This : in out Builder; Name : UTF8_String);

      procedure Value (This : in out Builder; Text : UTF8_String);
      procedure Value (This : in out Builder; Number : Long_Long_Integer);
      procedure Value (This : in out Builder; Number : Long_Float);
      procedure Value (This : in out Builder; Flag : Boolean);
      procedure Null_Value (This : in out Builder);

      procedure Raw_Value (This : in out Builder; Fragment : UTF8_String);

      procedure Member (This : in out Builder; Name : UTF8_String; Text : UTF8_String);
      procedure Member (This : in out Builder; Name : UTF8_String; Number : Long_Long_Integer);
      procedure Member (This : in out Builder; Name : UTF8_String; Number : Long_Float);
      procedure Member (This : in out Builder; Name : UTF8_String; Flag : Boolean);
      procedure Null_Member (This : in out Builder; Name : UTF8_String);

   private

      type Builder (Into : not null access Buffer) is tagged limited record
         State : Writers.Writer;
      end record;

   end Builders;

private

   type Rule is record
      Path        : String (1 .. Max_Rule_Path) := [others => ' '];
      Path_Length : Natural range 0 .. Max_Rule_Path := 0;
      Needed      : Boolean := True;
      Of_Shape    : Shape := Any_Shape;
      Shortest    : Natural := 0;
      Longest     : Natural := Natural'Last;
      Least       : Long_Long_Integer := Long_Long_Integer'First;
      Most        : Long_Long_Integer := Long_Long_Integer'Last;
   end record;

   type Span is record
      First : Positive := 1;
      Last  : Natural := 0;
   end record;

   type Node is record
      Of_Kind      : Kind := Null_Kind;
      Key          : Span;
      Value        : Span;
      First_Child  : Node_Count := No_Node;
      Next_Sibling : Node_Count := No_Node;
   end record;

   type Node_Array is array (Node_Index range <>) of Node;

   type Document (Node_Capacity : Node_Index; Text_Capacity : Positive) is limited record
      Nodes       : Node_Array (1 .. Node_Capacity);
      Node_Total  : Node_Count := 0;
      Text        : String (1 .. Text_Capacity) := [others => ' '];
      Text_Length : Natural := 0;
      Parsed      : Boolean := False;
   end record;

   function Is_Valid (This : Document) return Boolean is (This.Parsed);

end Sparrow.Json;
