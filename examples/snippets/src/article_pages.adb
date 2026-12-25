with Sparrow; use Sparrow;
with Sparrow.Http; use Sparrow.Http;
with Sparrow.IO;
with Sparrow.Templates; use Sparrow.Templates; use Sparrow.Templates.Bindings;

package body Article_Pages is

   Views : Library;

   procedure Load_Views is
      Loaded, Failed : Natural;
   begin
      Load_Directory
        (Views, "templates", Loaded, Failed,
         Reload => IO.Process.Environment ("RELOAD_TEMPLATES") = "on");
      if Failed > 0 then
         raise Program_Error with Failures (Views);
      end if;
   end Load_Views;

   procedure Index
     (Request : Http_Request; Response : in out Http_Response)
   is
      pragma Unreferenced (Request);
      Data  : Binding_Set;
      Found : Boolean;

      procedure Add_Article (Title : UTF8_String) is
         Row : constant Scope := Add_Item (Data, "articles");
      begin
         Set (Data, "title", Title, Within => Row);
      end Add_Article;
   begin
      Set (Data, "title", "Articles");
      Add_Article ("Hello, Ada");
      Add_Article ("Sparrow 0.1");
      Responses.Begin_Content (Response, OK, Text_Html);
      Render (Views, "articles", Data, Response.Content, Found);
   end Index;

   procedure Register (Routes : in out Router) is
   begin
      Add (Routes, Get, "/articles", Index'Access);
   end Register;

end Article_Pages;
