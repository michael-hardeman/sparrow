with Sparrow.Http; use Sparrow.Http;
use Sparrow.Http.Routers;

package Note_Routes is

   procedure Start (Issuer, Database : String);

   procedure Open_Connection (Worker : Worker_Id);
   procedure Close_Connection (Worker : Worker_Id);

   procedure List (Request : Http_Request; Response : in out Http_Response);
   procedure Create (Request : Http_Request; Response : in out Http_Response);
   procedure Show (Request : Http_Request; Response : in out Http_Response);
   procedure Remove (Request : Http_Request; Response : in out Http_Response);

   function Database_Ready (Request : Http_Request) return Boolean;

end Note_Routes;
