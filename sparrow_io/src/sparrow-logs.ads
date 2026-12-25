package Sparrow.Logs is

   type Level is (Debug, Info, Warning, Error);
   type Format is (Text, Json);

   type Fields (<>) is private;
   No_Fields : constant Fields;

   function "&" (Left, Right : Fields) return Fields;

   function Field (Name : String; Value : String) return Fields;
   function Field (Name : String; Value : Long_Long_Integer) return Fields;
   function Field (Name : String; Value : Boolean) return Fields;
   function Field (Name : String; Value : Duration) return Fields;

   procedure Log (At_Level : Level; Message : String; Details : Fields := No_Fields);

   procedure Debug (Message : String; First, Second, Third, Fourth, Fifth, Sixth : Fields := No_Fields);
   procedure Info (Message : String; First, Second, Third, Fourth, Fifth, Sixth : Fields := No_Fields);
   procedure Warning (Message : String; First, Second, Third, Fourth, Fifth, Sixth : Fields := No_Fields);
   procedure Error (Message : String; First, Second, Third, Fourth, Fifth, Sixth : Fields := No_Fields);

   function Enabled (At_Level : Level) return Boolean;

   type Line_Builder (Capacity : Positive) is limited private;

   procedure Start (This : in out Line_Builder; At_Level : Level; Message : String);
   procedure Add (This : in out Line_Builder; Name : String; Value : String);
   procedure Add (This : in out Line_Builder; Name : String; Value : Long_Long_Integer);
   procedure Add (This : in out Line_Builder; Name : String; Value : Duration);
   procedure Write (This : in out Line_Builder);

   function Format_Line (At_Level : Level; Message : String; Details : Fields := No_Fields) return String;

   procedure Configure (Threshold : Level := Info; Style : Format := Text);

   type Overflow_Policy is (Wait, Drop);
   procedure Configure_Output
     (Buffered       : Boolean := True;
      Flush_Interval : Duration := 0.05;
      On_Overflow    : Overflow_Policy := Wait)
     with Pre => Flush_Interval in 0.001 .. 60.0;

   procedure Flush;

   type Sink is access procedure (Line : String);
   procedure Set_Sink (To : Sink);

private

   type Line_Builder (Capacity : Positive) is limited record
      Text      : String (1 .. Capacity);
      Last      : Natural := 0;
      At_Level  : Level := Info;
      Active    : Boolean := False;
      As_Json   : Boolean := False;
      Truncated : Boolean := False;
   end record;

   type Fields is new String;
   No_Fields : constant Fields := "";

   Field_Start  : constant Character := Character'Val (1);
   Field_Middle : constant Character := Character'Val (2);

end Sparrow.Logs;
