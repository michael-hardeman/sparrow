with Hello_Pages;
with Sparrow.Http; use Sparrow.Http;
use Sparrow.Http.Routers;

procedure Hello is
   Routes : Router (Capacity => 8);
begin
   Add (Routes, Get, "/hello/:name", Hello_Pages.Greet'Access);
   Servers.Run (Servers.From_Environment, Routes);
end Hello;
