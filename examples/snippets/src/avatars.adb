with Sparrow.Http; use Sparrow.Http;
use Sparrow.Http.Multipart;

package body Avatars is

   procedure Upload
     (Request : Http_Request; Response : in out Http_Response)
   is
      Fields : Form;
      Valid  : Boolean;
   begin
      Parse (Request, Fields, Valid);
      if not Valid or else not Has_File (Fields, "avatar") then
         Responses.Fail (Response, Bad_Request);
         return;
      end if;
      Save (Fields, "avatar",
            "uploads/" & String (Field (Fields, "user")) & ".png");
      Responses.Send (Response, Created, "saved");
   end Upload;

   procedure Register (Routes : in out Router) is
   begin
      Add (Routes, Post, "/avatar", Upload'Access);
   end Register;

end Avatars;
