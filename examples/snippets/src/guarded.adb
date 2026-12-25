with Sparrow.Http; use Sparrow.Http;

package body Guarded is

   Logins : constant Limits.Limit :=
     Limits.Per_Client (Rate => 0.2, Burst => 5);

   Api : constant Cors.Policy := Cors.Allow ("https://app.example");

   procedure Log_In
     (Request : Http_Request; Response : in out Http_Response)
   is
      pragma Unreferenced (Request);
   begin
      Responses.Send (Response, OK, "welcome");
   end Log_In;

   procedure Items
     (Request : Http_Request; Response : in out Http_Response)
   is
      pragma Unreferenced (Request);
   begin
      Responses.Send (Response, OK, "[]", Media_Type => Application_Json);
   end Items;

   procedure Register (Routes : in out Router) is
   begin
      Add (Routes, Post, "/login", Limits.Wrap (Logins, Log_In'Access));
      Add (Routes, Options, "/api/*rest", Cors.Preflight (Api),
           Run => On_Reactor);
      Add (Routes, Get, "/api/items", Cors.Share (Api, Items'Access));
   end Register;

end Guarded;
