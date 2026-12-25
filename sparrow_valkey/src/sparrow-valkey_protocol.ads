with Sparrow.Buffers; use Sparrow.Buffers;
with Sparrow.Encoding; use Sparrow.Encoding;

package Sparrow.Valkey_Protocol with SPARK_Mode is

   Max_Elements    : constant := 1_000_000;
   Max_Bulk_Length : constant := 512 * 1_048_576;

   type Element_Kind is
     (Simple_Text,
      Error_Text,
      Whole_Number,
      Bulk_Text,
      Nil,
      List,
      Incomplete,
      Malformed);

   type Element is record
      Kind   : Element_Kind := Incomplete;
      Text   : Span;
      Number : Long_Long_Integer := 0;
      Next   : Positive := 1;
   end record;

   function Element_At (Data : String; Position : Positive) return Element
      with Pre  => Data'Last < Positive'Last - 2 and then Position in Data'Range,
           Post => (if Element_At'Result.Kind not in Incomplete | Malformed
                    then Element_At'Result.Next in Position + 1 .. Data'Last + 1
                         and then Within (Element_At'Result.Text, Data)
                         and then (if Element_At'Result.Kind = List
                                   then Element_At'Result.Number in 0 .. Max_Elements));

   type Scan_Outcome is (Complete, Waiting, Refused);

   type Scan_Result (Outcome : Scan_Outcome := Waiting) is record
      case Outcome is
         when Complete => Length : Positive;
         when others   => null;
      end case;
   end record;

   function Scan (Data : String) return Scan_Result
      with Pre  => Data'First >= 1 and then Data'Last < Positive'Last - 2,
           Post => (if Scan'Result.Outcome = Complete then Scan'Result.Length <= Data'Length);

   function Header (Count : Positive) return String;
   procedure Append_Argument (To : in out Buffer; Argument : String)
      with Pre => Sparrow.Buffers.Valid (To), Post => Sparrow.Buffers.Valid (To);

end Sparrow.Valkey_Protocol;
