with Sparrow.Buffers;

package Sparrow.Metrics with SPARK_Mode => Off is

   type Labels is new String;
   No_Labels : constant Labels := "";

   function Label (Name : String; Value : String) return Labels;
   function "&" (Left, Right : Labels) return Labels;

   Invalid_Metric : exception;

   type Counter is private;
   No_Counter : constant Counter;

   function New_Counter (Name : String; Help : String; With_Labels : Labels := No_Labels) return Counter;
   procedure Add (This : Counter; Amount : Natural := 1);
   function Value (This : Counter) return Long_Long_Integer;

   type Gauge is private;
   No_Gauge : constant Gauge;

   function New_Gauge (Name : String; Help : String; With_Labels : Labels := No_Labels) return Gauge;
   procedure Set (This : Gauge; To : Long_Long_Integer);
   procedure Add (This : Gauge; Amount : Long_Long_Integer);
   function Value (This : Gauge) return Long_Long_Integer;

   type Bucket_Bounds is array (Positive range <>) of Long_Float;

   Latency_Bounds : constant Bucket_Bounds := [0.005, 0.01, 0.025, 0.05, 0.1, 0.25, 0.5, 1.0, 2.5, 5.0, 10.0];

   type Histogram is private;
   No_Histogram : constant Histogram;

   function New_Histogram
     (Name        : String;
      Help        : String;
      Bounds      : Bucket_Bounds := Latency_Bounds;
      With_Labels : Labels := No_Labels) return Histogram;
   procedure Observe (This : Histogram; Item : Long_Float);
   procedure Observe (This : Histogram; Elapsed : Duration);
   function Count (This : Histogram) return Long_Long_Integer;

   procedure Write_Text (Into : in out Buffers.Buffer);

   Text_Media_Type : constant String := "text/plain; version=0.0.4; charset=utf-8";

   Max_Families : constant := 256;
   Max_Series   : constant := 4096;
   Max_Cells    : constant := 32_768;

private

   subtype Cell_Count is Natural range 0 .. Max_Cells;

   type Counter is record
      First : Cell_Count := 0;
   end record;

   type Gauge is record
      First : Cell_Count := 0;
   end record;

   type Histogram is record
      First  : Cell_Count := 0;
      Family : Natural := 0;
   end record;

   No_Counter   : constant Counter := (First => 0);
   No_Gauge     : constant Gauge := (First => 0);
   No_Histogram : constant Histogram := (First => 0, Family => 0);

end Sparrow.Metrics;
