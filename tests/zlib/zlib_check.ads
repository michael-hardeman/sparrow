package Zlib_Check is

   Not_Gzip : exception;

   function Inflated (Data : String; Limit : Positive := 64_000_000) return String;

end Zlib_Check;
