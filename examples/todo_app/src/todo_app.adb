with Example_Tls;
with Sparrow.IO;
with Sparrow.Http; use Sparrow.Http;
use Sparrow.Http.Routers;
with Todo_Pages;

procedure Todo_App is
   Site_Root : constant String := Sparrow.IO.Process.Environment ("SITE_ROOT", Default => "todo_app/public");
   Routes : Router (Capacity => 8);
begin
   Todo_Pages.Load_Views ("todo_app/templates");

   Add (Routes, Get, "/", Todo_Pages.Home'Access);
   Add (Routes, Get, "/todos", Todo_Pages.List'Access);
   Add (Routes, Post, "/todos", Todo_Pages.Add'Access);
   Add (Routes, Post, "/todos/clear", Todo_Pages.Clear_Done'Access);
   Add (Routes, Patch, "/todos/:id/toggle", Todo_Pages.Toggle'Access);
   Add (Routes, Delete, "/todos/:id", Todo_Pages.Remove'Access);
   Add (Routes, Get, "/static/*file", Static.Folder (Site_Root, Max_Age => 3600));

   Sparrow.Http.Servers.Run
     (Sparrow.Http.Servers.From_Environment, Routes,
      Hooks    => (On_Start => Todo_Pages.Open_Connection'Access, On_Stop => Todo_Pages.Close_Connection'Access),
      Security => Example_Tls.Security);
end Todo_App;
