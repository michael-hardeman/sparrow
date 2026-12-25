package Sparrow.Encoding with SPARK_Mode is

   type Span is record
      First : Positive := 1;
      Last  : Natural := 0;
   end record;

   Empty : constant Span := (First => 1, Last => 0);

   function Length (Item : Span) return Natural is (if Item.Last < Item.First then 0 else Item.Last - Item.First + 1);

   function Within (Item : Span; Source : String) return Boolean is
     (Length (Item) = 0 or else (Item.First >= Source'First and then Item.Last <= Source'Last));

   function Slice (Source : String; Item : Span) return String
      with Pre  => Within (Item, Source),
           Post => Slice'Result'Length = Length (Item);

   procedure Next_Line (Source : String; Position : in out Positive; Line : out Span; Found : out Boolean)
      with Pre  => Position >= Source'First and then Source'Last < Positive'Last,
           Post => Within (Line, Source)
                   and then Found = (Position'Old <= Source'Last)
                   and then (if Found then Position in Position'Old + 1 .. Source'Last + 1
                             else Position = Position'Old);

   function Trimmed (Source : UTF8_String) return UTF8_String
      with Post => Trimmed'Result'First = 1 and then Trimmed'Result'Length <= Source'Length;

   function Valid_Utf8 (Source : String) return Boolean;

   function To_UTF8 (Source : String) return UTF8_String
      with Pre  => Valid_Utf8 (Source),
           Post => String (To_UTF8'Result) = Source;

   function To_Bytes (Source : UTF8_String) return String
      with Post => To_Bytes'Result = String (Source);

   function From_Unicode (Source : Wide_Wide_String) return UTF8_String
      with Pre  => Source'Length <= Natural'Last / 4,
           Post => From_Unicode'Result'Length <= 4 * Source'Length;

   function Encode_Latin_1 (Source : String) return UTF8_String
      with Pre  => Source'Length <= Natural'Last / 2,
           Post => Encode_Latin_1'Result'Length in Source'Length .. 2 * Source'Length;

   procedure Decode_Latin_1 (Source : UTF8_String; Into : out String; Last : out Natural; Valid : out Boolean)
      with Pre  => Into'First >= 1,
           Post => Last = Into'First - 1 or else Last in Into'Range;

   function Decimal_Image (Value : Long_Long_Integer) return String
      with Post => Decimal_Image'Result'First = 1 and then Decimal_Image'Result'Length in 1 .. 20;

   procedure Parse_Decimal (Source : String; Value : out Long_Long_Integer; Valid : out Boolean)
      with Post => (if not Valid then Value = 0);

   function Equal_Ignoring_Case (Left, Right : String) return Boolean;

   procedure Percent_Decode
     (Source        : String;
      Into          : out String;
      Last          : out Natural;
      Valid         : out Boolean;
      Plus_Is_Space : Boolean := False)
      with Pre  => Into'First >= 1,
           Post => Last = Into'First - 1 or else Last in Into'Range;

   function Query_Value (Query : String; Name : String) return Span
      with Post => Within (Query_Value'Result, Query);

end Sparrow.Encoding;
