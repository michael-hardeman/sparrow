with Sparrow.Encoding; use Sparrow.Encoding;

package Sparrow.Chunked with SPARK_Mode is

   subtype Body_Size is Long_Long_Integer range 0 .. 2 ** 62;

   type Decoder_State is
     (Size_Start, Size, Extension, Size_End, Data, Data_End, Data_End_Line, Trailer_Start, Trailer,
      Trailer_Line_End, Final_Line_End, Done, Failed);

   type Decoder is record
      State         : Decoder_State := Size_Start;
      Remaining     : Body_Size := 0;
      Decoded       : Body_Size := 0;
      Framing       : Natural := 0;
      Body_Limit    : Body_Size := 0;
      Framing_Limit : Natural := 0;
      Too_Large     : Boolean := False;
   end record;

   Largest_Body : constant := Body_Size'Last - 16;

   function New_Decoder (Max_Body_Length : Body_Size; Max_Framing : Natural) return Decoder is
     ((State => Size_Start, Remaining => 0, Decoded => 0, Framing => 0, Body_Limit => Max_Body_Length,
       Framing_Limit => Max_Framing, Too_Large => False))
     with Pre => Max_Body_Length <= Largest_Body;

   function Valid (This : Decoder) return Boolean is
     (This.Body_Limit <= Largest_Body
      and then This.Decoded <= This.Body_Limit
      and then This.Framing <= This.Framing_Limit
      and then (if This.State in Extension | Size_End | Data
                then This.Remaining <= This.Body_Limit - This.Decoded)
      and then (if This.State = Data then This.Remaining > 0)
      and then (if This.State = Size then This.Remaining <= This.Body_Limit + 15));

   procedure Decode (This : in out Decoder; Received : String; Consumed : out Natural; Content : out Span)
     with Pre  => Valid (This) and then Received'Last < Positive'Last,
          Post => Valid (This)
                  and then Consumed <= Received'Length
                  and then Within (Content, Received)
                  and then (Length (Content) = 0 or else Content.Last < Received'First + Consumed)
                  and then (if This.State not in Done | Failed and then Length (Content) = 0
                            then Consumed = Received'Length)
                  and then (if This'Old.State in Done | Failed then Consumed = 0 and then This = This'Old);

end Sparrow.Chunked;
