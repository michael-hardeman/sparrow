--  Reading and writing JSON. One "with Sparrow.Json" gives all of it: the reader here, and the packages
--  Iteration (loops over a document), Writers (writing into a Buffer, proved) and Builders (the same, bound
--  to its buffer).
--
--  A document is a flat table of nodes linked to their first child and next sibling, with storage bounded by
--  its discriminants: parsing never allocates, and a document can be parsed into again. Strings are decoded
--  (escapes resolved) into the document's own text area.
--
--  SPARK, except Iteration and Builders: no input makes the parser or the accessors raise, read outside the
--  source or the document, or loop forever. Input that is not valid JSON, is not valid UTF-8, nests past
--  Max_Depth or does not fit the document is refused. The source is bytes; what comes out of a parsed document
--  is text (UTF8_String), because the parser checked it.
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
      Allow_Nul : Boolean := False;   --  accept \u0000 inside strings (Postgres text cannot hold it)
   end record;

   Default_Options : constant Parse_Options := (others => <>);

   --  Parse Source into This; on success the top-level value is node Root.
   procedure Parse
     (This    : in out Document;
      Source  : String;
      Valid   : out Boolean;
      Options : Parse_Options := Default_Options)
      with Pre => Source'First >= 1
                  and then Source'Last < Positive'Last
                  and then This.Text_Capacity < Positive'Last,
           Post => Is_Valid (This) = Valid;

   --  Whether the last Parse of This succeeded; False for a document never parsed.
   function Is_Valid (This : Document) return Boolean;

   ---------------------------------------------------------------------------------------------------------------
   --  Reading. Every accessor is total: an absent node reads as JSON null, "", 0 or False.

   function Kind_Of (This : Document; Item : Node_Count) return Kind;

   --  The member Name of an object node; No_Node when absent or when Object is not an object.
   function Member (This : Document; Object : Node_Count; Name : UTF8_String) return Node_Count;

   --  The children of an array or object, in source order.
   function First_Child (This : Document; Item : Node_Count) return Node_Count
      with Post => First_Child'Result = No_Node or else First_Child'Result > Item;
   function Next_Sibling (This : Document; Item : Node_Count) return Node_Count
      with Post => Next_Sibling'Result = No_Node or else Next_Sibling'Result > Item;
   function Child_Count (This : Document; Item : Node_Count) return Natural;

   --  The member name of a child of an object; "" for other nodes.
   function Name (This : Document; Item : Node_Count) return UTF8_String;

   --  A string's decoded text or a number's text as written; "" for other kinds.
   function Value (This : Document; Item : Node_Count) return UTF8_String;

   function Boolean_Value (This : Document; Item : Node_Count) return Boolean;   --  True only for true

   --  A number with no fraction or exponent that fits; Valid is False (and Value 0) otherwise.
   procedure Get_Integer (This : Document; Item : Node_Count; Value : out Long_Long_Integer; Valid : out Boolean)
      with Post => (if not Valid then Value = 0);

   procedure Get_Float (This : Document; Item : Node_Count; Value : out Long_Float; Valid : out Boolean)
      with Post => (if not Valid then Value = 0.0);

   ---------------------------------------------------------------------------------------------------------------
   --  Paths. A path names a node below From: member names separated by '.', where a decimal step picks an
   --  array element by position from 0 ("items.0.title"). "" is From itself. A member whose name holds a '.'
   --  is reached with Member instead.

   --  The node at Path; No_Node when a step is missing.
   function Find (This : Document; Path : UTF8_String; From : Node_Count := Root) return Node_Count;

   function Has (This : Document; Path : UTF8_String; From : Node_Count := Root) return Boolean is
     (Find (This, Path, From) /= No_Node);

   --  The element at Position (from 0) of an array node; No_Node past its end or for other nodes.
   function Element (This : Document; List : Node_Count; Position : Natural) return Node_Count
      with Post => Element'Result = No_Node or else Element'Result > List;

   --  The value at Path, or Default when it is missing or of another kind. Text is for strings only;
   --  Integer_Value for numbers without fraction or exponent that fit; Float_Value for any number.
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

   --  The number of elements or members of the array or object at Path; 0 for anything else.
   function Length (This : Document; Path : UTF8_String := ""; From : Node_Count := Root) return Natural;

   ---------------------------------------------------------------------------------------------------------------
   --  Checking a document against a list of rules in one call.

   type Shape is (Text_Shape, Number_Shape, Integer_Shape, Boolean_Shape, Array_Shape, Object_Shape, Any_Shape);

   Max_Rule_Path : constant := 64;

   type Rule is private;
   type Rule_List is array (Positive range <>) of Rule;

   --  The value at Path must be there and have Of_Shape. For text, Shortest .. Longest bounds its length in
   --  bytes; for arrays and objects, their number of elements or members. For integers, Least .. Most bounds
   --  the value. Bounds that do not apply to the shape are not used.
   function Required
     (Path     : UTF8_String;
      Of_Shape : Shape;
      Shortest : Natural := 0;
      Longest  : Natural := Natural'Last;
      Least    : Long_Long_Integer := Long_Long_Integer'First;
      Most     : Long_Long_Integer := Long_Long_Integer'Last) return Rule
      with Pre => Path'Length <= Max_Rule_Path;

   --  The same, when the value is there.
   function Optional
     (Path     : UTF8_String;
      Of_Shape : Shape;
      Shortest : Natural := 0;
      Longest  : Natural := Natural'Last;
      Least    : Long_Long_Integer := Long_Long_Integer'First;
      Most     : Long_Long_Integer := Long_Long_Integer'Last) return Rule
      with Pre => Path'Length <= Max_Rule_Path;

   --  "" when From is an object and every rule holds; otherwise the first problem, worded for the client:
   --  "title: required", "count: must be an integer", "title: must have 1 to 200 bytes",
   --  "count: must be from 1 to 100".
   function Problem (This : Document; Rules : Rule_List; From : Node_Count := Root) return UTF8_String;

   ---------------------------------------------------------------------------------------------------------------
   --  Loops over the elements of an array or the members of an object. The loop variable is the child's node,
   --  to pass to the path accessors as From. Not SPARK (Ada iterators are not); in SPARK code, walk with
   --  First_Child and Next_Sibling.

   package Iteration with SPARK_Mode => Off is

      function Has_Element (Position : Node_Count) return Boolean is (Position /= No_Node);

      package Node_Iterators is new Ada.Iterator_Interfaces (Node_Count, Has_Element);

      --  The elements of the array at Path below From; none when it is missing or not an array. This must
      --  outlive the loop.
      function Elements
        (This : Document; Path : UTF8_String := ""; From : Node_Count := Root)
         return Node_Iterators.Forward_Iterator'Class;

      --  The members of the object at Path below From, in source order; none when it is missing or not an object.
      function Members
        (This : Document; Path : UTF8_String := ""; From : Node_Count := Root)
         return Node_Iterators.Forward_Iterator'Class;

   end Iteration;

   ---------------------------------------------------------------------------------------------------------------
   --  Writing JSON straight into a Buffer, with no tree in between. The Writer only remembers where commas and
   --  colons go; the output is the Buffer the caller passes.
   --
   --  Total: a call that does not fit the structure (a Key outside an object, nesting past Max_Depth, an End
   --  without its Begin) writes nothing and clears Well_Formed. Strings are escaped.

   package Writers with SPARK_Mode is

      type Writer is private;

      --  Whether every call so far fitted the structure. Check it (and the buffer's Overflowed) once, at the end.
      function Well_Formed (This : Writer) return Boolean;

      --  Whether every value begun has been ended.
      function Complete (This : Writer) return Boolean;

      procedure Begin_Object (This : in out Writer; Into : in out Buffer)
         with Pre => Valid (Into), Post => Valid (Into);
      procedure End_Object (This : in out Writer; Into : in out Buffer)
         with Pre => Valid (Into), Post => Valid (Into);
      procedure Begin_Array (This : in out Writer; Into : in out Buffer)
         with Pre => Valid (Into), Post => Valid (Into);
      procedure End_Array (This : in out Writer; Into : in out Buffer)
         with Pre => Valid (Into), Post => Valid (Into);

      --  A member name; the member's value comes next.
      procedure Key (This : in out Writer; Into : in out Buffer; Name : UTF8_String)
         with Pre => Valid (Into), Post => Valid (Into);

      procedure Value (This : in out Writer; Into : in out Buffer; Text : UTF8_String)
         with Pre => Valid (Into), Post => Valid (Into);
      procedure Value (This : in out Writer; Into : in out Buffer; Number : Long_Long_Integer)
         with Pre => Valid (Into), Post => Valid (Into);
      procedure Value (This : in out Writer; Into : in out Buffer; Number : Long_Float)   --  null when not finite
         with Pre => Valid (Into), Post => Valid (Into);
      procedure Value (This : in out Writer; Into : in out Buffer; Flag : Boolean)
         with Pre => Valid (Into), Post => Valid (Into);
      procedure Null_Value (This : in out Writer; Into : in out Buffer)
         with Pre => Valid (Into), Post => Valid (Into);

      --  Fragment is written as it is: a value rendered elsewhere (a cached fragment, a Postgres json column).
      procedure Raw_Value (This : in out Writer; Into : in out Buffer; Fragment : UTF8_String)
         with Pre => Valid (Into), Post => Valid (Into);

      --  Key then Value.
      procedure Member (This : in out Writer; Into : in out Buffer; Name : UTF8_String; Text : UTF8_String)
         with Pre => Valid (Into), Post => Valid (Into);
      procedure Member (This : in out Writer; Into : in out Buffer; Name : UTF8_String; Number : Long_Long_Integer)
         with Pre => Valid (Into), Post => Valid (Into);
      procedure Member (This : in out Writer; Into : in out Buffer; Name : UTF8_String; Flag : Boolean)
         with Pre => Valid (Into), Post => Valid (Into);

      --  A string literal on its own, quotes included, for code that builds JSON by hand.
      procedure Append_String (To : in out Buffer; Text : UTF8_String)
         with Pre  => Valid (To) and then Text'Length <= 2 ** 26 and then Text'Last < Integer'Last,
              Post => Valid (To) and then To.Length >= To.Length'Old
                      and then To.Length <= To.Length'Old + 6 * Text'Length + 2;   --  every byte escaped

   private

      type Depth is range 0 .. Max_Depth;

      type Level is record
         In_Object : Boolean := False;
         Has_Items : Boolean := False;   --  the next item needs a comma first
         After_Key : Boolean := False;   --  a Key was written and its value is due
      end record;

      type Level_Stack is array (Depth range 1 .. Depth'Last) of Level;

      type Writer is record
         Levels  : Level_Stack;
         Current : Depth := 0;
         Done    : Boolean := False;     --  the top-level value is finished
         Sound   : Boolean := True;
      end record;

      function Well_Formed (This : Writer) return Boolean is (This.Sound);
      function Complete (This : Writer) return Boolean is (This.Done and then This.Current = 0);

   end Writers;

   ---------------------------------------------------------------------------------------------------------------
   --  A Writer bound to the buffer it writes into, so calls name only what they write. The rules are those of
   --  Writers. Not SPARK.

   package Builders with SPARK_Mode => Off is

      type Builder (Into : not null access Buffer) is tagged limited private;

      function Well_Formed (This : Builder) return Boolean;
      function Complete (This : Builder) return Boolean;   --  one whole value written

      procedure Begin_Object (This : in out Builder);
      procedure End_Object (This : in out Builder);
      procedure Begin_Array (This : in out Builder);
      procedure End_Array (This : in out Builder);

      procedure Key (This : in out Builder; Name : UTF8_String);

      procedure Value (This : in out Builder; Text : UTF8_String);
      procedure Value (This : in out Builder; Number : Long_Long_Integer);
      procedure Value (This : in out Builder; Number : Long_Float);   --  null when not finite
      procedure Value (This : in out Builder; Flag : Boolean);
      procedure Null_Value (This : in out Builder);

      --  Already-encoded JSON, written as it is (for example a stored document).
      procedure Raw_Value (This : in out Builder; Fragment : UTF8_String);

      --  Key then Value, inside an object.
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

   --  A range of the document's text; First > Last when empty.
   type Span is record
      First : Positive := 1;
      Last  : Natural := 0;
   end record;

   type Node is record
      Of_Kind      : Kind := Null_Kind;
      Key          : Span;   --  member name, for the children of an object
      Value        : Span;   --  decoded string, or the number's text
      First_Child  : Node_Count := No_Node;
      Next_Sibling : Node_Count := No_Node;
   end record;

   type Node_Array is array (Node_Index range <>) of Node;

   type Document (Node_Capacity : Node_Index; Text_Capacity : Positive) is limited record
      Nodes       : Node_Array (1 .. Node_Capacity);
      Node_Total  : Node_Count := 0;
      Text        : String (1 .. Text_Capacity) := [others => ' '];
      Text_Length : Natural := 0;
      Parsed      : Boolean := False;   --  the last Parse succeeded
   end record;

   function Is_Valid (This : Document) return Boolean is (This.Parsed);

end Sparrow.Json;
