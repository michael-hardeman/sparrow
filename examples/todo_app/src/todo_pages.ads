with Sparrow; use Sparrow;
with Sparrow.Http; use Sparrow.Http;
use Sparrow.Http.Routers;

package Todo_Pages is

   procedure Load_Views (Directory : String);

   procedure Open_Connection (Worker : Worker_Id);
   procedure Close_Connection (Worker : Worker_Id);

   procedure Home (Request : Http_Request; Response : in out Http_Response);
   procedure List (Request : Http_Request; Response : in out Http_Response);
   procedure Add (Request : Http_Request; Response : in out Http_Response);
   procedure Toggle (Request : Http_Request; Response : in out Http_Response);
   procedure Remove (Request : Http_Request; Response : in out Http_Response);
   procedure Clear_Done (Request : Http_Request; Response : in out Http_Response);

end Todo_Pages;
