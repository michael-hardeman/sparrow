with Bookmark_Api;
with Example_Tls;
with Sparrow.Crypto;
with Sparrow.Http; use Sparrow.Http;
use Sparrow.Http.Routers;
with Sparrow.IO;
with Sparrow.Logs;
with Sparrow.Open_Telemetry;

procedure Rest_Service is
   Routes  : Router (Capacity => 8);
   Secret  : String (1 .. 32);
   Tracing : Boolean;
begin
   if Sparrow.IO.Process.Environment ("API_SECRET")'Length >= 32 then
      Bookmark_Api.Set_Secret (Sparrow.IO.Process.Environment ("API_SECRET"));
   else
      Sparrow.Crypto.Random.Fill (Secret);
      Bookmark_Api.Set_Secret (Secret);
   end if;

   Sparrow.Http.Health.Add (Routes, Check => Bookmark_Api.Database_Ready'Access);
   Add (Routes, Get, "/api/bookmarks", Bookmark_Api.List'Access);
   Add (Routes, Post, "/api/bookmarks", Bookmark_Api.Create'Access);
   Add (Routes, Get, "/api/bookmarks/:id", Bookmark_Api.Show'Access);
   Add (Routes, Put, "/api/bookmarks/:id", Bookmark_Api.Replace'Access);
   Add (Routes, Delete, "/api/bookmarks/:id", Bookmark_Api.Remove'Access);

   Sparrow.Logs.Info ("a token for writes", Sparrow.Logs.Field ("token", Bookmark_Api.Demo_Token ("demo")));
   Sparrow.Open_Telemetry.Start_From_Environment ("bookmarks", Tracing);
   Sparrow.Http.Servers.Run
     (Sparrow.Http.Servers.From_Environment, Routes,
      Hooks    => (On_Start => Bookmark_Api.Open_Connection'Access, On_Stop => Bookmark_Api.Close_Connection'Access),
      Security => Example_Tls.Security);
   Sparrow.Open_Telemetry.Stop;
end Rest_Service;
