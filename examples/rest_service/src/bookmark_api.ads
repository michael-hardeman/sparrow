with Sparrow; use Sparrow;
with Sparrow.Http; use Sparrow.Http;
use Sparrow.Http.Routers;

package Bookmark_Api is

   procedure Set_Secret (Secret : String);

   function Demo_Token (Subject : UTF8_String) return String;

   procedure Open_Connection (Worker : Worker_Id);
   procedure Close_Connection (Worker : Worker_Id);

   procedure List (Request : Http_Request; Response : in out Http_Response);
   procedure Show (Request : Http_Request; Response : in out Http_Response);
   procedure Create (Request : Http_Request; Response : in out Http_Response);
   procedure Replace (Request : Http_Request; Response : in out Http_Response);
   procedure Remove (Request : Http_Request; Response : in out Http_Response);

   function Database_Ready (Request : Http_Request) return Boolean;

end Bookmark_Api;
