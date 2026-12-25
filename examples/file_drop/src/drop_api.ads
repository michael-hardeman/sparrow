with Sparrow.Http; use Sparrow.Http;
use Sparrow.Http.Routers;

package Drop_Api is

   procedure Use_Folder (Folder : String);
   procedure Use_Bucket (Bucket : String);

   function Uses_Bucket return Boolean;

   procedure List (Request : Http_Request; Response : in out Http_Response);
   procedure Upload (Request : Http_Request; Response : in out Http_Response);
   procedure Presign (Request : Http_Request; Response : in out Http_Response);
   procedure Uploaded (Request : Http_Request; Response : in out Http_Response);
   procedure Remove (Request : Http_Request; Response : in out Http_Response);
   procedure Events (Request : Http_Request; Response : in out Http_Response);
   procedure Download (Request : Http_Request; Response : in out Http_Response);

end Drop_Api;
