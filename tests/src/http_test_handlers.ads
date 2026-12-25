with Sparrow.Http; use Sparrow.Http;
use Sparrow.Http.Routers;

package Http_Test_Handlers is

   procedure Hello (Request : Http_Request; Response : in out Http_Response);

   function Long_Text return String;
   procedure Long_Text_Route (Request : Http_Request; Response : in out Http_Response);
   procedure Kept_Text (Request : Http_Request; Response : in out Http_Response);
   procedure Echo (Request : Http_Request; Response : in out Http_Response);
   procedure Who (Request : Http_Request; Response : in out Http_Response);
   procedure Slow (Request : Http_Request; Response : in out Http_Response);
   procedure Boom (Request : Http_Request; Response : in out Http_Response);
   procedure Traced (Request : Http_Request; Response : in out Http_Response);
   procedure Moved (Request : Http_Request; Response : in out Http_Response);
   procedure Leave (Request : Http_Request; Response : in out Http_Response);

   procedure Count_Up (Request : Http_Request; Response : in out Http_Response);

   Watchers : Sparrow.Http.Streams.Group (8);
   procedure Watch (Request : Http_Request; Response : in out Http_Response);

   type Echo_Socket is new Sparrow.Http.Websockets.Endpoint with null record;
   overriding procedure On_Message
     (This : Echo_Socket; Socket : Connection_Id; Message : String; Binary : Boolean; Context : Handler_Context);
   overriding procedure On_Close (This : Echo_Socket; Socket : Connection_Id);

   protected Socket_Events is
      procedure Closed;
      function Closes return Natural;
   private
      Close_Total : Natural := 0;
   end Socket_Events;

   procedure Upload_Sum (Request : Http_Request; Response : in out Http_Response);
   procedure Upload_Part (Request : Http_Request; Response : in out Http_Response);
   procedure Upload_All (Request : Http_Request; Response : in out Http_Response);

   procedure Upload_Form (Request : Http_Request; Response : in out Http_Response);

   protected Body_Errors is
      procedure Add;
      function Total return Natural;
   private
      Count : Natural := 0;
   end Body_Errors;

   function Any_Key (Request : Http_Request) return String;

   Tight : constant Sparrow.Http.Limits.Limit := Sparrow.Http.Limits.Per_Client (Rate => 0.001, Burst => 2);

   procedure Count_Start (Worker : Worker_Id);
   procedure Count_Stop (Worker : Worker_Id);

   protected Counters is
      procedure Started;
      procedure Stopped;
      function Starts return Natural;
      function Stops return Natural;
   private
      Start_Total, Stop_Total : Natural := 0;
   end Counters;

end Http_Test_Handlers;
