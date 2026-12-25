with Arena;
with Example_Tls;
with Game_Api;
with Sparrow.IO;
with Sparrow.Http; use Sparrow.Http;
use Sparrow.Http.Routers;

procedure Blob_Game is
   Site_Root : constant String := Sparrow.IO.Process.Environment ("SITE_ROOT", Default => "blob_game/public");
   Routes : Router (Capacity => 2);
begin
   Add (Routes, Get, "/api/play",
        Websockets.Serve (new Game_Api.Players, Run => On_Reactor, Max_Message => 64), On_Reactor);
   Add (Routes, Get, "/*file", Static.Folder (Site_Root));

   Arena.Start;
   Sparrow.Http.Servers.Run (Sparrow.Http.Servers.From_Environment, Routes, Security => Example_Tls.Security);
   Arena.Stop;
end Blob_Game;
