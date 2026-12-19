--  Mustache templates (logic-less): compiled once, rendered into a Buffer.
--
--     {{name}}        the value, HTML-escaped          {{{name}}} or {{&name}}   the value as it is
--     {{#name}}..{{/name}}   a section: once per item of a list, once for an object or a true value
--     {{^name}}..{{/name}}   an inverted section: when the value is absent, false or an empty list
--     {{! comment}}   {{> partial}}   {{a.b.c}} dotted names   {{.}} the current item
--
--  Not supported: lambdas, changing the delimiters, template inheritance.
--
--  The engine does not own a data model. It asks a Data_Source for values by name, so data can come from a
--  Sparrow.Json document (Json_Data), from values set by hand or database rows (Bindings), or straight from an
--  application's own records by implementing the interface.
with Ada.Finalization;
with Sparrow.Buffers; use Sparrow.Buffers;
with Sparrow.Json;

package Sparrow.Templates is

   ---------------------------------------------------------------------------------------------------------------
   --  Where values come from.

   --  A place in the data where names are looked up: the top, an object, or one item of a list. What the
   --  numbers mean is the Data_Source's business.
   type Scope is new Natural;

   type Value_Kind is
     (Absent,        --  no such name here: the engine looks in the enclosing scopes
      False_Value,   --  false or null
      True_Value,
      Scalar,        --  text or a number: something Append_Value can write
      List,
      Object);

   type Data_Source is limited interface;

   --  The scope rendering starts in.
   function Top (This : Data_Source) return Scope is abstract;

   --  What Name is inside Within. Name is a single name, never dotted; "." is Within itself.
   function Kind_Of (This : Data_Source; Within : Scope; Name : UTF8_String) return Value_Kind is abstract;

   --  Append a Scalar's text to To, unescaped (the engine escapes it); nothing for other kinds.
   procedure Append_Value (This : Data_Source; Within : Scope; Name : UTF8_String; To : in out Buffer) is abstract;

   --  How many items a List has; 1 for an Object.
   function Item_Count (This : Data_Source; Within : Scope; Name : UTF8_String) return Natural is abstract;

   --  The scope of a List's Index-th item (from 1), or of an Object (Index = 1).
   function Item (This : Data_Source; Within : Scope; Name : UTF8_String; Index : Positive) return Scope is abstract;

   ---------------------------------------------------------------------------------------------------------------
   --  Templates.

   type Template is limited private;

   --  Compile Source (bytes, as read from a file). Valid is False when it is not UTF-8, for an unclosed tag,
   --  and for a section closed under another name or never closed.
   procedure Compile (This : in out Template; Source : String; Valid : out Boolean);

   --  Where the first error is in the source last compiled (a character position; 0 when it compiled).
   function Error_Position (This : Template) return Natural;

   --  The same for people, as "line 3: a section that is never closed"; "" when it compiled.
   function Error_Message (This : Template) return String;

   --  Append the rendering to Into. Partials render as nothing (there is no Library to find them in); a
   --  template that did not compile renders as nothing.
   procedure Render (This : Template; Data : Data_Source'Class; Into : in out Buffer);

   procedure Free (This : in out Template);

   ---------------------------------------------------------------------------------------------------------------
   --  Named templates, which can include each other as partials. Build a Library at start-up, then only
   --  render from it: tasks share it without locking.

   type Library is limited private;

   --  Compile Source under Name, replacing a template already there.
   procedure Add (This : in out Library; Name : UTF8_String; Source : String; Valid : out Boolean);

   --  Add every file of Directory ending in Extension, named by its file name without the extension
   --  ("layout.mustache" is "layout"). Loaded counts those that compiled, Failed those that did not or could
   --  not be read; Failures says why.
   --
   --  Reload is for development: every Render then reads Directory again, so a changed or added file shows at
   --  once. While a file does not compile, Render gives the failures instead of the page, as HTML.
   procedure Load_Directory
     (This      : in out Library;
      Directory : String;
      Loaded    : out Natural;
      Failed    : out Natural;
      Extension : String := ".mustache";
      Reload    : Boolean := False);

   --  What Load_Directory could not add, a line for each: the file and the reason. "" when nothing failed.
   function Failures (This : Library) return String;

   function Contains (This : Library; Name : UTF8_String) return Boolean;

   --  Render the template Name; Found is False (and nothing is appended) when there is none. A partial that
   --  is missing renders as nothing; partials nested deeper than Max_Partial_Depth stop there.
   procedure Render
     (This  : Library;
      Name  : String;
      Data  : Data_Source'Class;
      Into  : in out Buffer;
      Found : out Boolean);

   Max_Partial_Depth : constant := 32;

   procedure Free (This : in out Library);

   ---------------------------------------------------------------------------------------------------------------
   --  For HTML written by hand: Text with & < > " ' escaped.

   procedure Append_Html_Escaped (To : in out Buffer; Text : UTF8_String);

   ---------------------------------------------------------------------------------------------------------------
   --  Template data set by hand: names bound to text, flags, and lists of items that hold bindings of their own.
   --
   --  Meant for a page's worth of values: lookups scan the bindings. Declare one in the handler (it frees itself
   --  when it goes out of scope), or keep one per worker and Clear it for each response.

   package Bindings is

      type Binding_Set is limited new Data_Source with private;

      Top_Scope : constant Scope := 0;

      --  Bind Name inside Within, replacing what it was bound to.
      procedure Set (This : in out Binding_Set; Name : UTF8_String; Value : UTF8_String; Within : Scope := Top_Scope);
      procedure Set
        (This : in out Binding_Set; Name : UTF8_String; Value : Long_Long_Integer; Within : Scope := Top_Scope);
      procedure Set (This : in out Binding_Set; Name : UTF8_String; Value : Boolean; Within : Scope := Top_Scope);

      --  Append an item to the list Name inside Within (making the list on first use); the result is the item's
      --  scope, to Set its values in.
      function Add_Item (This : in out Binding_Set; Name : UTF8_String; Within : Scope := Top_Scope) return Scope;

      --  Bind Name to an empty list, so a section over it renders nothing and its inverted section renders.
      procedure Set_Empty_List (This : in out Binding_Set; Name : UTF8_String; Within : Scope := Top_Scope);

      --  Bind Name to an object; the result is its scope.
      function Add_Object (This : in out Binding_Set; Name : UTF8_String; Within : Scope := Top_Scope) return Scope;

      --  Forget every binding, keeping the storage.
      procedure Clear (This : in out Binding_Set);

      --  Release the storage (done anyway when it goes out of scope).
      procedure Free (This : in out Binding_Set);

      overriding function Top (This : Binding_Set) return Scope is (Top_Scope);
      overriding function Kind_Of (This : Binding_Set; Within : Scope; Name : UTF8_String) return Value_Kind;
      overriding procedure Append_Value (This : Binding_Set; Within : Scope; Name : UTF8_String; To : in out Buffer);
      overriding function Item_Count (This : Binding_Set; Within : Scope; Name : UTF8_String) return Natural;
      overriding function Item (This : Binding_Set; Within : Scope; Name : UTF8_String; Index : Positive) return Scope;

      --  Database rows as a list: every row an item, every column a name in it. Instantiate at library level.
      --
      --  The formals match Sparrow.Sqlite.Statement as they are, and Sparrow.Postgres.Queries.Result_Reader; any
      --  other source of rows works the same way. Values become text; a NULL becomes false, so a flag column reads
      --  as a section when written nullif(flag, 0) (SQLite) or nullif(flag, false) (Postgres). Rows are copied, so
      --  the statement can be reset or finalized before rendering. Name is bound to an empty list when there are
      --  no rows.
      generic
         type Rows (<>) is limited private;
         with function Next_Row (From : in out Rows) return Boolean is <>;
         with function Column_Count (From : Rows) return Natural is <>;
         with function Column_Name (From : Rows; Column : Positive) return String is <>;
         with function Is_Null (From : Rows; Column : Positive) return Boolean is <>;
         with function Text (From : Rows; Column : Positive) return UTF8_String is <>;
      procedure Add_Rows
        (This : in out Binding_Set; Name : UTF8_String; From : in out Rows; Within : Scope := Top_Scope);

   private

      type Binding_Kind is (Text_Binding, Flag_Binding, Item_Binding, Object_Binding, Empty_List_Binding);

      --  One name in one scope. A list is its Item_Bindings, in order; each item's Child is the item's scope.
      type Binding is record
         Owner : Scope := Top_Scope;
         Name  : String_Access;
         Kind  : Binding_Kind := Text_Binding;
         Text  : String_Access;
         Flag  : Boolean := False;
         Child : Scope := Top_Scope;
      end record;

      type Binding_List is array (Positive range <>) of Binding;
      type Binding_List_Access is access Binding_List;

      type Set_Guard (Owner : not null access Binding_Set) is new Ada.Finalization.Limited_Controlled
         with null record;
      overriding procedure Finalize (This : in out Set_Guard);   --  frees Owner

      type Binding_Set is limited new Data_Source with record
         Items       : Binding_List_Access;
         Total       : Natural := 0;
         Scope_Total : Scope := Top_Scope;   --  the last scope handed out
         Guard       : Set_Guard (Binding_Set'Access);
      end record;

   end Bindings;

   ---------------------------------------------------------------------------------------------------------------
   --  Template data read from a parsed JSON document: objects are scopes, arrays are lists, strings and numbers
   --  are scalars. A scope is a node of the document.

   package Json_Data is

      type Json_Source (Document : not null access constant Json.Document) is limited new Data_Source with record
         Start : Json.Node_Index := Json.Root;   --  the node rendering starts in
      end record;

      overriding function Top (This : Json_Source) return Scope is (Scope (This.Start));
      overriding function Kind_Of (This : Json_Source; Within : Scope; Name : UTF8_String) return Value_Kind;
      overriding procedure Append_Value (This : Json_Source; Within : Scope; Name : UTF8_String; To : in out Buffer);
      overriding function Item_Count (This : Json_Source; Within : Scope; Name : UTF8_String) return Natural;
      overriding function Item (This : Json_Source; Within : Scope; Name : UTF8_String; Index : Positive) return Scope;

   end Json_Data;

private

   type Operation_Kind is
     (Literal,            --  source text as it is
      Variable,           --  {{name}}
      Raw_Variable,       --  {{{name}}}
      Section_Open,       --  {{#name}}
      Inverted_Open,      --  {{^name}}
      Section_Close,      --  {{/name}}
      Partial);           --  {{> name}}

   type Operation is record
      Kind    : Operation_Kind := Literal;
      First   : Positive := 1;   --  Source (First .. Last): the literal's text, or the tag's name
      Last    : Natural := 0;
      Partner : Natural := 0;    --  a section's opening and closing operations name each other
   end record;

   type Operation_List is array (Positive range <>) of Operation;
   type Operation_List_Access is access Operation_List;

   type Compile_Error is
     (No_Error, Not_Utf_8, Unclosed_Tag, Delimiter_Change, Unnamed_Tag, Nested_Too_Deep, Mismatched_Close,
      Unclosed_Section);

   type Template is limited record
      Source          : String_Access;
      Operations      : Operation_List_Access;
      Operation_Total : Natural := 0;
      Error_At        : Natural := 0;
      Error           : Compile_Error := No_Error;
   end record;

   type Template_Access is access Template;

   type Named_Template is record
      Name : String_Access;
      Item : Template_Access;
   end record;

   type Named_Template_List is array (Positive range <>) of Named_Template;
   type Named_Template_List_Access is access Named_Template_List;

   --  A directory to read again for every Render.
   type Reloaded_Directory;
   type Reloaded_Directory_Access is access Reloaded_Directory;
   type Reloaded_Directory is record
      Path, Extension : String_Access;
      Next            : Reloaded_Directory_Access;
   end record;

   type Library is limited record
      Items    : Named_Template_List_Access;
      Total    : Natural := 0;
      Failures : Buffer;
      Reloaded : Reloaded_Directory_Access;   --  in the order they were loaded
   end record;

end Sparrow.Templates;
