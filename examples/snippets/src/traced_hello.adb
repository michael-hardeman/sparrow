with Greetings;
with Sparrow.Http; use Sparrow.Http;
use Sparrow.Http.Routers;
with Sparrow.Open_Telemetry;

procedure Traced_Hello is
   Routes  : Router (Capacity => 8);
   Started : Boolean;
begin
   Greetings.Register (Routes);
   Sparrow.Open_Telemetry.Start_From_Environment ("greetings", Started);
   Servers.Run (Servers.From_Environment, Routes);
   Sparrow.Open_Telemetry.Stop;
end Traced_Hello;
