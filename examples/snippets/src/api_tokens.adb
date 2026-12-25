with Sparrow; use Sparrow;
with Sparrow.Http; use Sparrow.Http;
use Sparrow.Http.Requests;
with Sparrow.IO;
with Sparrow.Json;
with Sparrow.Jwt;

package body Api_Tokens is

   Signing : constant Jwt.Key :=
     Jwt.To_Key (Sparrow.IO.Process.Environment ("JWT_SECRET"));

   procedure Issue
     (Request : Http_Request; Response : in out Http_Response)
   is
      Token : constant String :=
        Jwt.Sign_Subject
          (Signing, Subject => "user-42", Now => Now (Request),
           Lifetime => 3600);
   begin
      Responses.Send (Response, OK, UTF8_String (Token));
   end Issue;

   procedure Private_Page
     (Request : Http_Request; Response : in out Http_Response)
   is
      Token  : constant String :=
        Jwt.Bearer_Token (Header (Request, "Authorization"));
      Claims : Json.Document (Node_Capacity => 64, Text_Capacity => 4096);
      Valid  : Boolean;
   begin
      Jwt.Verify (Signing, Token, Now (Request), Claims, Valid);
      if not Valid then
         Responses.Set_Header (Response, "WWW-Authenticate", "Bearer");
         Responses.Fail (Response, Unauthorized);
         return;
      end if;
      Responses.Send (Response, OK, "Hello, " & Json.Text (Claims, "sub"));
   end Private_Page;

   procedure Register (Routes : in out Router) is
   begin
      Add (Routes, Post, "/token", Issue'Access);
      Add (Routes, Get, "/private", Private_Page'Access);
   end Register;

end Api_Tokens;
