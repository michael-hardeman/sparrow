with Drop_Api;
with Example_Tls;
with Sparrow.Http; use Sparrow.Http;
use Sparrow.Http.Routers;
with Sparrow.IO;

procedure File_Drop is
   Site_Root : constant String := Sparrow.IO.Process.Environment ("SITE_ROOT", Default => "file_drop/public");
   Bucket : constant String := Sparrow.IO.Process.Environment ("S3_BUCKET");
   Folder : constant String := Sparrow.IO.Process.Environment ("UPLOADS", Default => "file_drop/uploads");
   Routes : Router (Capacity => 12);
begin
   if Bucket /= "" then
      Drop_Api.Use_Bucket (Bucket);
   else
      Drop_Api.Use_Folder (Folder);
   end if;

   Add (Routes, Get, "/api/files", Drop_Api.List'Access, On_Reactor);
   Add (Routes, Post, "/api/files", Drop_Api.Upload'Access, Body_Mode => Streamed);
   Add (Routes, Post, "/api/uploads", Drop_Api.Presign'Access);
   Add (Routes, Post, "/api/uploads/:name/done", Drop_Api.Uploaded'Access);
   Add (Routes, Delete, "/api/files/:name", Drop_Api.Remove'Access);
   Add (Routes, Get, "/api/events", Drop_Api.Events'Access, On_Reactor);
   if Drop_Api.Uses_Bucket then
      Add (Routes, Get, "/files/*file", Drop_Api.Download'Access, On_Reactor);
   else
      Add (Routes, Get, "/files/*file", Static.Folder (Folder));
   end if;
   Add (Routes, Get, "/*file", Static.Folder (Site_Root, Max_Age => 60));

   Sparrow.Http.Servers.Run (Sparrow.Http.Servers.From_Environment, Routes, Security => Example_Tls.Security);
end File_Drop;
