with Sparrow; use Sparrow;
with Sparrow.Http; use Sparrow.Http;
use Sparrow.Http.Routers;

package Game_Api is

   type Players is new Sparrow.Http.Websockets.Endpoint with null record;

   overriding procedure On_Open (This : Players; Socket : Connection_Id; Request : Http_Request);
   overriding procedure On_Message
     (This : Players; Socket : Connection_Id; Message : String; Binary : Boolean; Context : Handler_Context);
   overriding procedure On_Close (This : Players; Socket : Connection_Id);

end Game_Api;
