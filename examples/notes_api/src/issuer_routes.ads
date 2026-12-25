with Sparrow.Http; use Sparrow.Http;
use Sparrow.Http.Routers;

package Issuer_Routes is

   procedure Start;

   procedure Key_Set (Request : Http_Request; Response : in out Http_Response);

   procedure Token (Request : Http_Request; Response : in out Http_Response);

end Issuer_Routes;
