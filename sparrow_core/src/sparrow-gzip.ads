with Interfaces; use Interfaces;
with Sparrow.Deflate;

package Sparrow.Gzip with SPARK_Mode is

   Overhead : constant := 18;

   procedure Compress
     (Work    : in out Deflate.State;
      Input   : String;
      Output  : in out String;
      Last    : out Natural;
      Fits    : out Boolean;
      Padding : Natural := 0)
      with Pre  => Input'First >= 1 and then Input'Last < Positive'Last - 512 and then Input'Last >= Input'First - 1
                   and then Output'First >= 1
                   and then Output'Last < Positive'Last - 1 and then Output'Last >= Output'First - 1
                   and then Padding <= 255,
           Post => Last in Output'First - 1 .. Output'Last;

   function Crc_32 (Data : String; Previous : Unsigned_32 := 0) return Unsigned_32;

end Sparrow.Gzip;
