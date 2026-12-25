with Interfaces; use Interfaces;

package Sparrow.Postgres_Wire with SPARK_Mode is

   Null_Length : constant := -1;

   Max_Buffer_Length : constant := 2 ** 30;

   function Framed (Data : String) return Boolean is (Data'First = 1 and then Data'Last in 0 .. Max_Buffer_Length);

   type Field is record
      Position : Positive := 1;
      Length   : Integer range Null_Length .. Integer'Last := Null_Length;
   end record;

   Null_Field : constant Field := (Position => 1, Length => Null_Length);

   function Is_Null (Item : Field) return Boolean is (Item.Length = Null_Length);

   function Inside (Data : String; Item : Field) return Boolean is
     (Item.Length >= 0 and then Item.Position >= Data'First and then Item.Length <= Data'Last - Item.Position + 1)
      with Pre => Framed (Data);

   function Word (Data : String; Position : Positive) return Unsigned_32
      with Pre => Framed (Data) and then Position <= Data'Last - 3;

   function Short (Data : String; Position : Positive) return Natural
      with Pre => Framed (Data) and then Position <= Data'Last - 1, Post => Short'Result < 2 ** 16;

   procedure Next_Column
     (Data     : String;
      Last     : Natural;
      Position : in out Positive;
      Item     : out Field;
      Valid    : out Boolean)
      with Pre  => Framed (Data) and then Last <= Data'Last,
           Post => (if Valid
                    then (Is_Null (Item) or else Inside (Data, Item))
                          and then Position <= Last + 1
                          and then Position > Position'Old
                    else Item = Null_Field and then Position = Position'Old);

   function Error_Field (Data : String; First : Positive; Last : Natural; Code : Character) return String
      with Pre => Framed (Data) and then Last <= Data'Last;

   Array_Header : constant := 20;

   function Signed_Word (Data : String; Position : Positive) return Long_Long_Integer
      with Pre => Framed (Data) and then Position <= Data'Last - 3;

   function Signed_Double_Word (Data : String; Position : Positive) return Long_Long_Integer
      with Pre => Framed (Data) and then Position <= Data'Last - 7;

   function Finite_4 (Bits : Unsigned_32) return Boolean is
     ((Shift_Right (Bits, 23) and 16#FF#) /= 16#FF#);

   function Finite_8 (Bits : Unsigned_64) return Boolean is
     ((Shift_Right (Bits, 52) and 16#7FF#) /= 16#7FF#);

   function Float_4_Value (Bits : Unsigned_32) return Long_Float
      with Post => (if not Finite_4 (Bits) then Float_4_Value'Result = 0.0);

   function Float_8_Value (Bits : Unsigned_64) return Long_Float
      with Post => (if not Finite_8 (Bits) then Float_8_Value'Result = 0.0);

   function Text (Data : String; Item : Field) return String
      with Pre  => Framed (Data),
           Post => Text'Result = (if Inside (Data, Item)
                                  then Data (Item.Position .. Item.Position + Item.Length - 1)
                                  else "");

   function Integer_Value (Data : String; Item : Field) return Long_Long_Integer
      with Pre  => Framed (Data),
           Post =>
             Integer_Value'Result =
               (if not Inside (Data, Item) then 0
                elsif Item.Length = 2 then
                  Long_Long_Integer (Short (Data, Item.Position))
                    - (if Short (Data, Item.Position) >= 2 ** 15 then 2 ** 16 else 0)
                elsif Item.Length = 4 then Signed_Word (Data, Item.Position)
                elsif Item.Length = 8 then Signed_Double_Word (Data, Item.Position)
                else 0);

   function Boolean_Value (Data : String; Item : Field) return Boolean
      with Pre  => Framed (Data),
           Post => Boolean_Value'Result =
             (Inside (Data, Item) and then Item.Length >= 1 and then Data (Item.Position) /= ASCII.NUL);

   function Float_Value (Data : String; Item : Field) return Long_Float
      with Pre  => Framed (Data),
           Post =>
             Float_Value'Result =
               (if not Inside (Data, Item) then 0.0
                elsif Item.Length = 4 then Float_4_Value (Word (Data, Item.Position))
                elsif Item.Length = 8 then
                  Float_8_Value (Shift_Left (Unsigned_64 (Word (Data, Item.Position)), 32)
                                 or Unsigned_64 (Word (Data, Item.Position + 4)))
                else 0.0);

   function Element_Count (Data : String; Item : Field) return Natural
      with Pre  => Framed (Data),
           Post =>
             Element_Count'Result =
               (if not Inside (Data, Item) or else Item.Length < Array_Header
                   or else Word (Data, Item.Position) = 0
                then 0
                else Natural (Unsigned_32'Min (Word (Data, Item.Position + 12),
                                               Unsigned_32 (Natural'Last))));

   function Element (Data : String; Item : Field; Index : Positive) return Field
      with Pre  => Framed (Data),
           Post => Is_Null (Element'Result) or else Inside (Data, Element'Result);

end Sparrow.Postgres_Wire;
