with Example_Tls;
with Note_Routes;
with Sparrow.Http; use Sparrow.Http;
use Sparrow.Http.Routers;
with Sparrow.IO;

procedure Notes_Api is
   Routes : Router (Capacity => 8);
begin
   Note_Routes.Start
     (Issuer   => Sparrow.IO.Process.Environment ("ISSUER_URL", Default => "http://localhost:8081"),
      Database => Sparrow.IO.Process.Environment
                    ("DATABASE_URL", Default => "postgres://postgres@localhost:5432/notes"));

   Sparrow.Http.Health.Add (Routes, Check => Note_Routes.Database_Ready'Access);
   Add (Routes, Get, "/api/notes", Note_Routes.List'Access);
   Add (Routes, Post, "/api/notes", Note_Routes.Create'Access);
   Add (Routes, Get, "/api/notes/:id", Note_Routes.Show'Access);
   Add (Routes, Delete, "/api/notes/:id", Note_Routes.Remove'Access);

   Sparrow.Http.Servers.Run
     (Sparrow.Http.Servers.From_Environment, Routes,
      Hooks    => (On_Start => Note_Routes.Open_Connection'Access, On_Stop => Note_Routes.Close_Connection'Access),
      Security => Example_Tls.Security);
end Notes_Api;
