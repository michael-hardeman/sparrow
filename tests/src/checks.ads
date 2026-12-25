package Checks is

   procedure Check (Condition : Boolean; Name : String);
   procedure Equal (Actual, Expected : String; Name : String);

   procedure Finish (Suite : String);

end Checks;
