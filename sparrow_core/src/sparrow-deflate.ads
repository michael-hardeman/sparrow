with Interfaces; use Interfaces;

package Sparrow.Deflate with SPARK_Mode is

   type State is limited private;

   procedure Compress
     (Work   : in out State;
      Input  : String;
      Output : in out String;
      Last   : out Natural;
      Fits   : out Boolean)
      with Pre  => Input'First >= 1 and then Input'Last < Positive'Last - 512 and then Input'Last >= Input'First - 1
                   and then Output'First >= 1
                   and then Output'Last < Positive'Last and then Output'Last >= Output'First - 1,
           Post => Last in Output'First - 1 .. Output'Last;

private

   Window_Size   : constant := 32_768;
   Hash_Bits     : constant := 15;
   Block_Symbols : constant := 16_384;

   type Hash_Index is mod 2 ** Hash_Bits;
   type Window_Index is mod Window_Size;

   type Chain_Offset is new Unsigned_32 with Annotate => (GNATprove, No_Bitwise_Operations);

   type Head_Table is array (Hash_Index) of Chain_Offset;
   type Chain_Table is array (Window_Index) of Unsigned_16;

   subtype Symbol_Index is Positive range 1 .. Block_Symbols;
   type Symbol_Table is array (Symbol_Index) of Unsigned_16;

   type State is limited record
      Head    : Head_Table   := [others => 0];
      Chain   : Chain_Table  := [others => 0];
      Lengths : Symbol_Table := [others => 0];
      Values  : Symbol_Table := [others => 0];
   end record;

end Sparrow.Deflate;
