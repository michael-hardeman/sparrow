with Interfaces; use Interfaces;

private package Sparrow.IO.Socket_Storage with SPARK_Mode is

   use Addresses;

   AF_INET : constant := 2;

   type Layout is record
      Inet6_Family : Unsigned_8;
      Length_Byte  : Boolean;
   end record;

   subtype Storage is Byte_Array (1 .. 128);

   procedure Encode
     (Address : IP_Address; Port : Unsigned_16; Using : Layout; Into : out Storage; Length : out Positive)
      with Post => Length in 16 | 28;

   procedure Decode
     (From : Storage; Using : Layout; Address : out IP_Address; Port : out Unsigned_16; Known : out Boolean);

   function Family_Code (Address : IP_Address; Using : Layout) return Unsigned_8 is
     (if Family_Of (Address) = Version_4 then AF_INET else Using.Inet6_Family);

end Sparrow.IO.Socket_Storage;
