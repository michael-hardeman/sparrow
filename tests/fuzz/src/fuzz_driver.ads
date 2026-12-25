package Fuzz_Driver is

   generic
      with procedure Test (Input : String);
   procedure Run;

   procedure Check (Condition : Boolean; Property : String);

end Fuzz_Driver;
