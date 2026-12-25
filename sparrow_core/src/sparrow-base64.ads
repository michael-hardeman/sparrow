package Sparrow.Base64 with SPARK_Mode is

   type Alphabet is (Standard, Url_Safe);

   function Encode (Data : String; Using : Alphabet := Standard) return String
      with Pre  => Data'Length <= 2 ** 30,
           Post => Encode'Result'First = 1 and then Encode'Result'Length <= (Data'Length + 2) / 3 * 4;

   function Decoded_Length (Text_Length : Natural) return Natural is ((Text_Length + 3) / 4 * 3)
      with Pre => Text_Length <= Natural'Last - 3;

   procedure Decode
     (Text  : String;
      Data  : out String;
      Last  : out Natural;
      Valid : out Boolean;
      Using : Alphabet := Standard)
      with Pre  => Data'First >= 1,
           Post => Last = Data'First - 1 or else Last in Data'Range;

end Sparrow.Base64;
