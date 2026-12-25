package Sparrow.Times with SPARK_Mode is

   type Unix_Seconds is new Long_Long_Integer;
   type Unix_Microseconds is new Long_Long_Integer;

   type Milliseconds is new Long_Long_Integer;

   function To_Seconds (Time : Unix_Microseconds) return Unix_Seconds;
   function To_Microseconds (Time : Unix_Seconds) return Unix_Microseconds
      with Pre => Time in -(10 ** 12) .. 10 ** 12;

   subtype Rfc3339_Text is String (1 .. 24);
   function Rfc3339 (Time : Unix_Microseconds) return Rfc3339_Text;

   procedure Parse_Rfc3339 (Source : String; Time : out Unix_Microseconds; Valid : out Boolean)
      with Post => (if not Valid then Time = 0);

   subtype Http_Date_Text is String (1 .. 29);
   function Http_Date (Time : Unix_Seconds) return Http_Date_Text;

end Sparrow.Times;
