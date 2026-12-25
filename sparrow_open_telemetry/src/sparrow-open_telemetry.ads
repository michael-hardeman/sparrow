package Sparrow.Open_Telemetry is

   Default_Endpoint : constant String := "http://localhost:4318/v1/traces";

   procedure Start
     (Service      : String;
      Endpoint     : String := Default_Endpoint;
      Sample_Ratio : Long_Float := 1.0;
      Headers      : String := "";
      Queue_Limit  : Positive := 4096;
      Batch_Size   : Positive := 512)
     with Pre => Sample_Ratio in 0.0 .. 1.0 and then Batch_Size <= Queue_Limit;

   procedure Start_From_Environment (Default_Service : String; Started : out Boolean);

   procedure Flush;

   procedure Stop;

   function Is_Running return Boolean;

end Sparrow.Open_Telemetry;
