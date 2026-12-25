with Example_Tls;
with Sparrow.Http; use Sparrow.Http;
with Sparrow.IO;

procedure Static_Site is
   Site_Root : constant String := Sparrow.IO.Process.Environment ("SITE_ROOT", Default => "static_site/public");
   Routes    : Sparrow.Http.Routers.Router (Capacity => 1);
begin
   Sparrow.Http.Routers.Add (Routes, Get, "/*file", Static.Folder (Site_Root, Max_Age => 60));
   Sparrow.Http.Servers.Run (Sparrow.Http.Servers.From_Environment, Routes, Security => Example_Tls.Security);
end Static_Site;
