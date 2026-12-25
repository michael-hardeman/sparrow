with Ada.Containers.Indefinite_Hashed_Maps;
with Ada.Containers.Indefinite_Ordered_Maps;
with Ada.Containers.Indefinite_Vectors;
with Ada.Finalization;
with Ada.Real_Time;
with Ada.Strings.Hash;
with Sparrow.Buffers;
with Sparrow.Chunked;
with Sparrow.Crypto;
with Sparrow.Encoding;
with Sparrow.IO;
with Sparrow.Json;
with Sparrow.Logs;
with Sparrow.Stores;
with Sparrow.Times;
with Sparrow.Tls;

package Sparrow.Http with SPARK_Mode is

   type Status_Code is range 100 .. 599;

   Switching_Protocols     : constant Status_Code := 101;
   OK                      : constant Status_Code := 200;
   Created                 : constant Status_Code := 201;
   Accepted                : constant Status_Code := 202;
   No_Content              : constant Status_Code := 204;
   Partial_Content         : constant Status_Code := 206;
   Moved_Permanently       : constant Status_Code := 301;
   Found                   : constant Status_Code := 302;
   See_Other               : constant Status_Code := 303;
   Not_Modified            : constant Status_Code := 304;
   Temporary_Redirect      : constant Status_Code := 307;
   Permanent_Redirect      : constant Status_Code := 308;
   Bad_Request             : constant Status_Code := 400;
   Unauthorized            : constant Status_Code := 401;
   Forbidden               : constant Status_Code := 403;
   Not_Found               : constant Status_Code := 404;
   Method_Not_Allowed      : constant Status_Code := 405;
   Request_Timeout         : constant Status_Code := 408;
   Conflict                : constant Status_Code := 409;
   Length_Required         : constant Status_Code := 411;
   Payload_Too_Large       : constant Status_Code := 413;
   Unsupported_Media_Type  : constant Status_Code := 415;
   Range_Not_Satisfiable   : constant Status_Code := 416;
   Unprocessable_Content   : constant Status_Code := 422;
   Upgrade_Required        : constant Status_Code := 426;
   Too_Many_Requests       : constant Status_Code := 429;
   Header_Fields_Too_Large : constant Status_Code := 431;
   Internal_Server_Error   : constant Status_Code := 500;
   Not_Implemented         : constant Status_Code := 501;
   Service_Unavailable     : constant Status_Code := 503;

   function Reason_Phrase (Status : Status_Code) return String
      with Post => Reason_Phrase'Result'First = 1 and then Reason_Phrase'Result'Length in 1 .. 40;

   type Method is (Get, Head, Post, Put, Patch, Delete, Options, Other);

   CRLF : constant String := ASCII.CR & ASCII.LF;

   Text_Plain       : constant String := "text/plain; charset=utf-8";
   Text_Html        : constant String := "text/html; charset=utf-8";
   Application_Json : constant String := "application/json";

   type Worker_Count is range 0 .. 1024;
   subtype Worker_Id is Worker_Count range 1 .. Worker_Count'Last;
   Reactor_Task : constant Worker_Count := 0;

   package Identifiers with SPARK_Mode is

      type Connection_Id is private;
      No_Connection : constant Connection_Id;

      function Connection_Of (Reactor, Slot, Generation, Stream : Natural) return Connection_Id;
      function Reactor_Of (Id : Connection_Id) return Natural;
      function Slot_Of (Id : Connection_Id) return Natural;
      function Generation_Of (Id : Connection_Id) return Natural;
      function Stream_Of (Id : Connection_Id) return Natural;

      type Trace_Context is private;
      No_Trace : constant Trace_Context;

      Request_Id_Length : constant := 64;

      function Trace_Of (Trace_Id, Parent_Id, Span_Id : String; Sampled : Boolean; Request_Id : String)
        return Trace_Context
        with Pre => Trace_Id'Length = 32 and then Parent_Id'Length = 16 and then Span_Id'Length = 16
                    and then Request_Id'Length <= Request_Id_Length;

      function With_Span (Trace : Trace_Context; Span_Id : String) return Trace_Context
        with Pre => Span_Id'Length = 16;

      function Request_Id (Trace : Trace_Context) return String;
      function Has_Request_Id (Trace : Trace_Context) return Boolean;
      function Trace_Id (Trace : Trace_Context) return String;
      function Span_Id (Trace : Trace_Context) return String;
      function Parent_Id (Trace : Trace_Context) return String;
      function Sampled (Trace : Trace_Context) return Boolean;

   private

      type Connection_Id is record
         Reactor    : Natural := 0;
         Slot       : Natural := 0;
         Generation : Natural := 0;
         Stream     : Natural := 0;
      end record;

      No_Connection : constant Connection_Id := (others => 0);

      function Connection_Of (Reactor, Slot, Generation, Stream : Natural) return Connection_Id is
        ((Reactor => Reactor, Slot => Slot, Generation => Generation, Stream => Stream));
      function Reactor_Of (Id : Connection_Id) return Natural is (Id.Reactor);
      function Slot_Of (Id : Connection_Id) return Natural is (Id.Slot);
      function Generation_Of (Id : Connection_Id) return Natural is (Id.Generation);
      function Stream_Of (Id : Connection_Id) return Natural is (Id.Stream);

      subtype Request_Id_Text is String (1 .. Request_Id_Length);

      type Trace_Context is record
         Trace_Id   : String (1 .. 32) := [others => '0'];
         Span_Id    : String (1 .. 16) := [others => '0'];
         Parent_Id  : String (1 .. 16) := [others => '0'];
         Sampled    : Boolean := False;
         Id         : Request_Id_Text := [others => ' '];
         Id_Length  : Natural range 0 .. Request_Id_Length := 0;
      end record;

      No_Trace : constant Trace_Context := (others => <>);

      function Trace_Of (Trace_Id, Parent_Id, Span_Id : String; Sampled : Boolean; Request_Id : String)
        return Trace_Context
      is ((Trace_Id   => Trace_Id,
           Parent_Id  => Parent_Id,
           Span_Id    => Span_Id,
           Sampled    => Sampled,
           Id         => [for Index in Request_Id_Text'Range =>
                             (if Index <= Request_Id'Length then Request_Id (Request_Id'First - 1 + Index) else ' ')],
           Id_Length  => Request_Id'Length));

      function With_Span (Trace : Trace_Context; Span_Id : String) return Trace_Context is
        ((Trace with delta Parent_Id => Trace.Span_Id, Span_Id => Span_Id));

      function Request_Id (Trace : Trace_Context) return String is (Trace.Id (1 .. Trace.Id_Length));
      function Has_Request_Id (Trace : Trace_Context) return Boolean is (Trace.Id_Length > 0);
      function Trace_Id (Trace : Trace_Context) return String is (Trace.Trace_Id);
      function Span_Id (Trace : Trace_Context) return String is (Trace.Span_Id);
      function Parent_Id (Trace : Trace_Context) return String is (Trace.Parent_Id);
      function Sampled (Trace : Trace_Context) return Boolean is (Trace.Sampled);

   end Identifiers;

   subtype Connection_Id is Identifiers.Connection_Id;
   No_Connection : Connection_Id renames Identifiers.No_Connection;
   function "=" (Left, Right : Connection_Id) return Boolean renames Identifiers."=";

   subtype Trace_Context is Identifiers.Trace_Context;
   No_Trace : Trace_Context renames Identifiers.No_Trace;
   function "=" (Left, Right : Trace_Context) return Boolean renames Identifiers."=";

   type Call_Context is record
      Worker     : Worker_Count := Reactor_Task;
      Now        : Sparrow.Times.Unix_Seconds := 0;
      Connection : Connection_Id := No_Connection;
      Trace      : Trace_Context := No_Trace;
   end record;

   package Parser with SPARK_Mode is

      use Sparrow.Encoding;

      Max_Headers : constant := 64;

      type Header is record
         Name  : Span;
         Value : Span;
      end record;

      type Header_Count is range 0 .. Max_Headers;
      subtype Header_Index is Header_Count range 1 .. Max_Headers;
      type Header_List is array (Header_Index) of Header;

      subtype Body_Size is Chunked.Body_Size;

      type Limits is record
         Max_Head_Length     : Positive  := 16_384;
         Max_Body_Length     : Natural   := 1_048_576;
         Max_Streamed_Length : Body_Size := 16 * 2 ** 30;
      end record;

      Default_Limits : constant Limits := (others => <>);

      type Parse_Outcome is (Complete, Incomplete, Invalid);

      type Request_Head (Outcome : Parse_Outcome := Incomplete) is record
         case Outcome is
            when Complete =>
               Verb         : Method;
               Verb_Text    : Span;
               Path         : Span;
               Query        : Span;
               Headers      : Header_List;
               Header_Total : Header_Count;
               Head_Length  : Positive;
               Body_Length  : Body_Size;
               Chunked      : Boolean;
               Keep_Alive   : Boolean;
            when Incomplete =>
               null;
            when Invalid =>
               Status : Status_Code;
         end case;
      end record;

      function Consistent (Head : Request_Head; Request : String) return Boolean is
        (Head.Outcome /= Complete
         or else (Head.Head_Length <= Request'Length
                  and then Within (Head.Verb_Text, Request)
                  and then Within (Head.Path, Request)
                  and then Within (Head.Query, Request)
                  and then (for all Index in 1 .. Head.Header_Total =>
                               Within (Head.Headers (Index).Name, Request)
                               and then Within (Head.Headers (Index).Value, Request))));

      function Parse_Head (Request : String; Within_Limits : Limits := Default_Limits) return Request_Head
         with Pre  => Request'Last < Positive'Last - 4,
              Post => Consistent (Parse_Head'Result, Request);

      function Header_Value (Request : String; Head : Request_Head; Name : String) return Span
         with Pre  => Head.Outcome = Complete and then Consistent (Head, Request),
              Post => Within (Header_Value'Result, Request);

      function Last_Header_Value (Request : String; Head : Request_Head; Name : String) return Span
         with Pre  => Head.Outcome = Complete and then Consistent (Head, Request),
              Post => Within (Last_Header_Value'Result, Request);

   end Parser;

   package Requests with SPARK_Mode is

      use Sparrow.Buffers;
      use Sparrow.Encoding;

      type Request is limited private;

      function Verb (This : Request) return Method;

      function Path (This : Request) return String;

      function Query (This : Request) return String;

      function Header (This : Request; Name : String) return String;
      function Has_Header (This : Request; Name : String) return Boolean;

      function Last_Header (This : Request; Name : String) return String;

      function Has_Content_Type (This : Request; Media_Type : String) return Boolean;

      function Content (This : Request) return String;

      function Body_Streamed (This : Request) return Boolean;

      function Json_Body (This : Request; Options : Json.Parse_Options := Json.Default_Options) return Json.Document
         with Post => (if Json.Is_Valid (Json_Body'Result) then Content (This)'Length > 0);

      function Parameter (This : Request; Name : String) return String;

      function Query_Value (This : Request; Name : String) return String;
      function Has_Query_Value (This : Request; Name : String) return Boolean;

      function Form_Value (This : Request; Name : String) return String;

      function Cookie (This : Request; Name : String) return String;

      function Parameter_Text (This : Request; Name : String; Default : UTF8_String := "") return UTF8_String;
      function Query_Text (This : Request; Name : String; Default : UTF8_String := "") return UTF8_String;
      function Form_Text (This : Request; Name : String; Default : UTF8_String := "") return UTF8_String;

      function Integer_Parameter (This : Request; Name : String; Default : Long_Long_Integer := 0)
         return Long_Long_Integer;
      function Integer_Query (This : Request; Name : String; Default : Long_Long_Integer := 0)
         return Long_Long_Integer;

      function Context (This : Request) return Call_Context;
      function Worker (This : Request) return Worker_Count;
      function Now (This : Request) return Sparrow.Times.Unix_Seconds;
      function Connection (This : Request) return Connection_Id;
      function Trace (This : Request) return Trace_Context;

      function Client_Address (This : Request) return String;

      procedure Set_Context (This : in out Request; To : Call_Context);

      Max_Parameters : constant := 8;

      procedure Load (This : in out Request; Bytes : in out Buffer; Valid : out Boolean)
         with Pre => Sparrow.Buffers.Valid (Bytes);

      procedure Load_Head (This : in out Request; Bytes : in out Buffer; Valid : out Boolean)
         with Pre => Sparrow.Buffers.Valid (Bytes);

      procedure Set_Client_Address (This : in out Request; Address : String)
         with Pre => Address'Length <= 45;

      procedure Set_Streamed (This : in out Request);
      procedure Add_Parameter (This : in out Request; Name : String; Value : Span);

      function Path_First (This : Request) return Positive;

      function Is_Empty (This : Request) return Boolean with Ghost;

      procedure Free (This : in out Request) with Post => Is_Empty (This);

   private

      subtype Parameter_Name is String (1 .. 32);

      type Captured is record
         Name        : Parameter_Name := [others => ' '];
         Name_Length : Natural range 0 .. 32 := 0;
         Value       : Span;
      end record;

      type Captured_List is array (1 .. Max_Parameters) of Captured;

      type Request is limited record
         Bytes           : Buffer;
         Head            : Parser.Request_Head;
         Parameters      : Captured_List;
         Parameter_Total : Natural range 0 .. Max_Parameters := 0;
         Called          : Call_Context;
         Streamed        : Boolean := False;
         Client          : String (1 .. 45) := [others => ' '];
         Client_Length   : Natural range 0 .. 45 := 0;
      end record;
      function Client_Address (This : Request) return String is (This.Client (1 .. This.Client_Length));
      function Body_Streamed (This : Request) return Boolean is (This.Streamed);

      function Context (This : Request) return Call_Context is (This.Called);
      function Worker (This : Request) return Worker_Count is (This.Called.Worker);
      function Now (This : Request) return Sparrow.Times.Unix_Seconds is (This.Called.Now);
      function Connection (This : Request) return Connection_Id is (This.Called.Connection);
      function Trace (This : Request) return Trace_Context is (This.Called.Trace);

      function Is_Empty (This : Request) return Boolean is (This.Bytes.Data = null);

   end Requests;

   package Bodies with SPARK_Mode => Off is

      Body_Error : exception;

      procedure Read (Request : Requests.Request; Into : out String; Last : out Natural);

      function Read_All (Request : Requests.Request; Max_Length : Positive) return String;

      function Declared_Length (Request : Requests.Request) return Long_Long_Integer;

   end Bodies;

   package Responses with SPARK_Mode is

      use Sparrow.Buffers;

      type Response_Mode is (Whole, Stream, Upgrade);

      type Response is record
         Status    : Status_Code := OK;
         Headers   : Buffer;
         Content   : aliased Buffer;
         Close     : Boolean := False;
         Mode      : Response_Mode := Whole;
         Heartbeat : Boolean := False;
         Endpoint  : Natural := 0;
      end record;

      function Valid (This : Response) return Boolean is (Valid (This.Headers) and then Valid (This.Content));

      procedure Set_Header (This : in out Response; Name, Value : String)
         with Pre => Valid (This), Post => Valid (This);

      procedure Set_Content_Type (This : in out Response; Media_Type : String)
         with Pre => Valid (This), Post => Valid (This);

      function Header (This : Response; Name : String) return String
         with Pre => Valid (This);

      procedure Remove_Header (This : in out Response; Name : String)
         with Pre => Valid (This), Post => Valid (This);

      type Same_Site_Policy is (Strict, Lax, None);

      procedure Set_Cookie
        (This      : in out Response;
         Name      : String;
         Value     : String;
         Max_Age   : Integer := 0;
         Path      : String := "/";
         Http_Only : Boolean := True;
         Secure    : Boolean := True;
         Same_Site : Same_Site_Policy := Lax)
         with Pre => Valid (This), Post => Valid (This);

      procedure Send
        (This       : in out Response;
         Status     : Status_Code;
         Text       : UTF8_String;
         Media_Type : String := Text_Plain)
         with Pre => Valid (This), Post => Valid (This);

      procedure Begin_Content (This : in out Response; Status : Status_Code; Media_Type : String)
         with Pre => Valid (This), Post => Valid (This) and then This.Content.Length = 0;

      procedure Begin_Stream (This : in out Response; Media_Type : String; Status : Status_Code := OK)
         with Pre => Valid (This), Post => Valid (This) and then This.Content.Length = 0;

      procedure Send_Bytes
        (This       : in out Response;
         Status     : Status_Code;
         Content    : String;
         Media_Type : String)
         with Pre => Valid (This), Post => Valid (This);

      procedure Fail (This : in out Response; Status : Status_Code)
         with Pre => Valid (This), Post => Valid (This);

      procedure Redirect (This : in out Response; Location : String; Status : Status_Code := See_Other)
         with Pre => Valid (This), Post => Valid (This);

      procedure Clear (This : in out Response)
         with Pre => Valid (This), Post => Valid (This);

      procedure Free (This : in out Response) with Post => Valid (This);

      procedure Write_Head
        (This       : Response;
         Into       : in out Buffer;
         Now        : Sparrow.Times.Unix_Seconds;
         Keep_Alive : Boolean)
         with Pre => Valid (This) and then Valid (Into), Post => Valid (Into);

   end Responses;

   package Compression with SPARK_Mode is

      Minimum_Length : constant := 1024;

      function Accepts_Gzip (Accept_Encoding : String) return Boolean;

      function Compressible (Media_Type : String) return Boolean;

      function Compressible_Response (Response : Responses.Response) return Boolean
         with Pre => Responses.Valid (Response);

      function Eligible (Request : Requests.Request; Response : Responses.Response) return Boolean
         with Pre => Responses.Valid (Response);

      procedure Apply (Request : Requests.Request; Response : in out Responses.Response)
         with Global => null,
              Pre    => Responses.Valid (Response),
              Post   => Responses.Valid (Response);

   end Compression;

   package Routers with SPARK_Mode => Off is

      subtype Http_Request is Requests.Request;
      subtype Http_Response is Responses.Response;
      subtype Handler_Context is Call_Context;

      type Handler is access procedure (Request : Requests.Request; Response : in out Responses.Response);

      type Route_Handler is interface;
      procedure Handle (This : Route_Handler; Request : Http_Request; Response : in out Http_Response) is abstract;

      type Route_Handler_Access is access constant Route_Handler'Class;

      type Placement is (On_Reactor, On_Worker);

      type Body_Handling is (Buffered, Streamed);

      type Router (Capacity : Positive) is limited private;

      Too_Many_Routes : exception;
      Invalid_Pattern : exception;

      procedure Add
        (This    : in out Router;
         Verb    : Method;
         Pattern : String;
         Action    : not null Handler;
         Run       : Placement := On_Worker;
         Body_Mode : Body_Handling := Buffered);

      procedure Add
        (This    : in out Router;
         Verb    : Method;
         Pattern : String;
         Action    : Route_Handler'Class;
         Run       : Placement := On_Worker;
         Body_Mode : Body_Handling := Buffered);

      procedure Set_Fallback (This : in out Router; Action : not null Handler; Run : Placement := On_Reactor);
      procedure Set_Fallback (This : in out Router; Action : Route_Handler'Class; Run : Placement := On_Reactor);

      type Route_Match is record
         Action         : Route_Handler_Access;
         Run            : Placement := On_Reactor;
         Path_Matched   : Boolean := False;
         Index          : Natural := 0;
         Body_Mode      : Body_Handling := Buffered;
      end record;

      procedure Find (This : Router; Request : in out Requests.Request; Result : out Route_Match);

      function Route_Count (This : Router) return Natural;
      function Has_Streamed_Body (This : Router) return Boolean;
      function Pattern (This : Router; Index : Positive) return String
        with Pre => Index <= Route_Count (This);
      function Verb (This : Router; Index : Positive) return Method
        with Pre => Index <= Route_Count (This);

      procedure Free (This : in out Router);

   private

      type Procedure_Route is new Route_Handler with record
         Action : Handler;
      end record;
      overriding procedure Handle (This : Procedure_Route; Request : Http_Request; Response : in out Http_Response);

      type Route is record
         Verb    : Method := Get;
         Pattern : Sparrow.Buffers.String_Access;
         Action  : Route_Handler_Access;
         Run     : Placement := On_Worker;
         Mode    : Body_Handling := Buffered;
      end record;

      type Route_List is array (Positive range <>) of Route;

      type Router (Capacity : Positive) is limited record
         Routes       : Route_List (1 .. Capacity);
         Route_Total  : Natural := 0;
         Fallback     : Route_Handler_Access;
         Fallback_Run : Placement := On_Reactor;
         Any_Streamed : Boolean := False;
      end record;

   end Routers;

   package Cors with SPARK_Mode => Off is

      use Routers;

      type Policy is tagged private;

      function Allow
        (Origins     : String;
         Methods     : String := "GET, POST, PUT, PATCH, DELETE";
         Headers     : String := "Content-Type, Authorization";
         Exposed     : String := "";
         Credentials : Boolean := False;
         Max_Age     : Natural := 600) return Policy;

      procedure Apply (This : Policy; Request : Http_Request; Response : in out Http_Response);

      type Preflight_Route is new Route_Handler with private;
      overriding procedure Handle (This : Preflight_Route; Request : Http_Request; Response : in out Http_Response);
      function Preflight (This : Policy'Class) return Preflight_Route;

      type Shared_Route is new Route_Handler with private;
      overriding procedure Handle (This : Shared_Route; Request : Http_Request; Response : in out Http_Response);
      function Share (This : Policy'Class; Action : not null Handler) return Shared_Route;

      function Listed (Origin, Allowed : String) return Boolean;

   private

      type Policy is tagged record
         Origins     : Sparrow.Buffers.String_Access;
         Methods     : Sparrow.Buffers.String_Access;
         Headers     : Sparrow.Buffers.String_Access;
         Exposed     : Sparrow.Buffers.String_Access;
         Credentials : Boolean := False;
         Max_Age     : Natural := 600;
      end record;

      type Preflight_Route is new Route_Handler with record
         Rules : Policy;
      end record;

      type Shared_Route is new Route_Handler with record
         Rules  : Policy;
         Action : Handler;
      end record;

   end Cors;

   package Streams with SPARK_Mode => Off is

      procedure Send (Target : Connection_Id; Text : UTF8_String);

      procedure Send_Bytes (Target : Connection_Id; Data : String);

      procedure Close (Target : Connection_Id);

      function Is_Open (Target : Connection_Id) return Boolean;

      type Group (Capacity : Positive) is limited private;

      procedure Add (This : in out Group; Member : Connection_Id; Added : out Boolean);
      procedure Add (This : in out Group; Member : Connection_Id);
      procedure Remove (This : in out Group; Member : Connection_Id);

      procedure Send (This : in out Group; Text : UTF8_String);
      procedure Send_Bytes (This : in out Group; Data : String);

      function Count (This : Group) return Natural;

   private

      type Member_Array is array (Positive range <>) of Connection_Id;

      protected type Member_List (Capacity : Positive) is
         procedure Add (Member : Connection_Id; Added : out Boolean);
         procedure Remove (Member : Connection_Id);
         procedure Prune;
         function Members return Member_Array;
      private
         Items : Member_Array (1 .. Capacity);
         Total : Natural := 0;
      end Member_List;

      type Group (Capacity : Positive) is limited record
         List : Member_List (Capacity);
      end record;

      function Group_Alignment return Natural is (Group'Alignment);

   end Streams;

   package Event_Streams with SPARK_Mode => Off is

      procedure Begin_Events (Response : in out Responses.Response; Retry : Natural := 0);

      function Event (Data : UTF8_String; Name : String := ""; Id : String := "") return UTF8_String;

      procedure Send (Target : Connection_Id; Data : UTF8_String; Name : String := ""; Id : String := "");
      procedure Send (Audience : in out Streams.Group; Data : UTF8_String; Name : String := ""; Id : String := "");

   end Event_Streams;

   package Frames with SPARK_Mode is

      subtype Opcode is Natural range 0 .. 15;

      Continuation : constant Opcode := 0;
      Text         : constant Opcode := 1;
      Binary       : constant Opcode := 2;
      Close        : constant Opcode := 8;
      Ping         : constant Opcode := 9;
      Pong         : constant Opcode := 10;

      Max_Head_Length : constant := 14;

      type Frame_Outcome is (Whole_Head, Short, Refused);

      type Frame_Head (Outcome : Frame_Outcome := Short) is record
         case Outcome is
            when Whole_Head =>
               Final          : Boolean;
               Kind           : Opcode;
               Payload_First  : Positive;
               Payload_Length : Natural;
            when Short =>
               null;
            when Refused =>
               Close_Code : Natural;
         end case;
      end record;

      function Total_Length (Head : Frame_Head) return Positive is (Head.Payload_First - 1 + Head.Payload_Length)
         with Pre => Head.Outcome = Whole_Head and then Head.Payload_First in 7 | 9 | 15
                     and then Head.Payload_Length <= Natural'Last - Max_Head_Length;

      function Read_Head (Data : String; Largest : Natural) return Frame_Head
         with Pre  => Data'First = 1 and then Largest <= Natural'Last - Max_Head_Length,
              Post => (case Read_Head'Result.Outcome is
                          when Whole_Head =>
                             Read_Head'Result.Payload_First in 7 | 9 | 15
                             and then Read_Head'Result.Payload_Length <= Largest
                             and then (if Read_Head'Result.Kind >= Close
                                       then Read_Head'Result.Final and then Read_Head'Result.Payload_Length <= 125),
                          when Refused    => Read_Head'Result.Close_Code in 1002 | 1009,
                          when Short      => True);

      function Unmasked (Data : String; Head : Frame_Head) return String
         with Pre  => Data'First = 1 and then Head.Outcome = Whole_Head
                      and then Head.Payload_First in 7 | 9 | 15
                      and then Head.Payload_Length <= Natural'Last - Max_Head_Length
                      and then Total_Length (Head) <= Data'Length,
              Post => Unmasked'Result'First = 1 and then Unmasked'Result'Length = Head.Payload_Length;

   end Frames;

   package Health with SPARK_Mode => Off is

      use Routers;

      procedure Live (Request : Http_Request; Response : in out Http_Response);

      procedure Metrics (Request : Http_Request; Response : in out Http_Response);

      type Readiness_Check is access function (Request : Http_Request) return Boolean;

      type Readiness (Check : Readiness_Check) is new Route_Handler with null record;
      overriding procedure Handle (This : Readiness; Request : Http_Request; Response : in out Http_Response);

      procedure Add (Routes : in out Router; Check : Readiness_Check := null);

   end Health;

   package Hpack with SPARK_Mode is

      use Sparrow.Buffers;

      Table_Capacity : constant := 4096;

      type Decoder is private;

      function New_Decoder return Decoder;

      type Field is record
         Name_First  : Positive := 1;
         Name_Last   : Natural := 0;
         Value_First : Positive := 1;
         Value_Last  : Natural := 0;
      end record;

      type Field_Array is array (Positive range <>) of Field;

      type Outcome is
        (Decoded,
         Malformed,
         Too_Large);

      function Within (Item : Field; Last : Natural) return Boolean is
        (Item.Name_First - 1 <= Item.Name_Last and then Item.Name_Last <= Last
         and then Item.Value_First - 1 <= Item.Value_Last and then Item.Value_Last <= Last);

      procedure Decode
        (This      : in out Decoder;
         Block     : String;
         Text      : out String;
         Text_Last : out Natural;
         Fields    : out Field_Array;
         Count     : out Natural;
         Result    : out Outcome)
         with Pre  => Text'First = 1 and then Text'Last in 0 .. Positive'Last - 1 and then Fields'First = 1
                      and then Fields'Last in 0 .. Positive'Last - 1
                      and then Block'First >= 1 and then Block'Last < Positive'Last,
              Post => Text_Last <= Text'Last and then Count <= Fields'Last
                      and then (for all Index in 1 .. Count => Within (Fields (Index), Text_Last));

      procedure Encode_Status (Into : in out Buffer; Status : Status_Code)
         with Pre => Valid (Into), Post => Valid (Into);

      procedure Encode_Field (Into : in out Buffer; Name, Value : String)
         with Pre => Valid (Into) and then Name'Length <= 2 ** 20 and then Value'Length <= 2 ** 24,
              Post => Valid (Into);

      procedure Encode_Integer (Into : in out Buffer; Value : Natural; Prefix_Bits : Positive; Flags : Natural)
         with Pre  => Valid (Into) and then Prefix_Bits <= 8 and then Flags < 256,
              Post => Valid (Into);

      procedure Decode_Huffman (Source : String; Text : in out String; Last : in out Natural; Result : out Outcome)
         with Pre  => Text'First = 1 and then Last <= Text'Last,
              Post => Last in Last'Old .. Text'Last;

   private

      type Ring_Position is mod Table_Capacity;
      Max_Entries : constant := Table_Capacity / 32;
      type Entry_Position is mod Max_Entries;

      subtype Table_Size is Natural range 0 .. Table_Capacity;

      type Table_Entry is record
         Start        : Ring_Position := 0;
         Name_Length  : Table_Size := 0;
         Value_Length : Table_Size := 0;
      end record;

      type Byte_Ring is array (Ring_Position) of Character;
      type Entry_Ring is array (Entry_Position) of Table_Entry;

      type Decoder is record
         Bytes     : Byte_Ring := [others => ' '];
         Next_Byte : Ring_Position := 0;
         Entries   : Entry_Ring;
         Newest    : Entry_Position := Entry_Position'Last;
         Count     : Natural range 0 .. Max_Entries := 0;
         Size      : Table_Size := 0;
         Max_Size  : Table_Size := Table_Capacity;
      end record;

      function New_Decoder return Decoder is ((others => <>));

   end Hpack;

   package Http_2 with SPARK_Mode is

      use Sparrow.Buffers;

      Preface : constant String :=
        "PRI * HTTP/2.0" & ASCII.CR & ASCII.LF & ASCII.CR & ASCII.LF & "SM" & ASCII.CR & ASCII.LF & ASCII.CR & ASCII.LF;

      Max_Streams : constant := 100;
      Frame_Size  : constant := 16_384;

      type Stream_Id is range 0 .. 2 ** 31 - 1;
      subtype Lane is Positive range 1 .. Max_Streams;

      type Session is limited private;

      procedure Start (This : in out Session; Limits : Parser.Limits; Output : in out Buffer)
         with Pre => Valid (Output), Post => Valid (Output);

      procedure Receive
        (This   : in out Session;
         Input  : String;
         Now    : Times.Milliseconds;
         Used   : out Natural;
         Output : in out Buffer)
         with Pre  => Valid (Output) and then Input'First >= 1
                      and then Input'Last in Input'First - 1 .. Positive'Last - 1,
              Post => Valid (Output) and then Used <= Input'Length;

      function Failed (This : Session) return Boolean;

      function Going_Away (This : Session) return Boolean;

      function Open_Streams (This : Session) return Natural;

      type Event_Kind is
        (No_Event,
         Head_Ready,
         Request_Ready,
         Refused,
         Body_Ready,
         Stream_Reset);

      type Event is record
         Kind   : Event_Kind := No_Event;
         Place  : Lane := 1;
         Stream : Stream_Id := 0;
         Status : Status_Code := OK;
      end record;

      procedure Next_Event (This : in out Session; Item : out Event);

      function Place_Of (This : Session; Stream : Stream_Id) return Natural
         with Post => Place_Of'Result <= Max_Streams;

      function Holds (This : Session; Place : Lane; Stream : Stream_Id) return Boolean;

      function Head (This : Session; Place : Lane) return String;

      procedure Buffer_Body (This : in out Session; Place : Lane; Output : in out Buffer)
         with Pre => Valid (Output), Post => Valid (Output);

      procedure Stream_Body (This : in out Session; Place : Lane);

      procedure Take_Request (This : in out Session; Place : Lane; Into : in out Buffer)
         with Pre => Valid (Into), Post => Valid (Into);

      function Received (This : Session; Place : Lane) return String;

      procedure Take_Body (This : in out Session; Place : Lane; Count : Natural; Output : in out Buffer)
         with Pre => Valid (Output) and then Count <= Received (This, Place)'Length, Post => Valid (Output);

      function Body_Ended (This : Session; Place : Lane) return Boolean;

      function Body_Too_Long (This : Session; Place : Lane) return Boolean;

      procedure Respond
        (This           : in out Session;
         Place          : Lane;
         Status         : Status_Code;
         Header_Lines   : String;
         Content        : in out Buffer;
         Content_Length : Long_Long_Integer;
         Finished       : Boolean;
         Output         : in out Buffer)
         with Pre  => Valid (Content) and then Valid (Output) and then Header_Lines'First >= 1
                      and then Header_Lines'Last < Positive'Last - 2,
              Post => Valid (Content) and then Valid (Output);

      procedure Push (This : in out Session; Place : Lane; Data : String);

      procedure Finish (This : in out Session; Place : Lane);

      function Pending_Data (This : Session) return Natural;

      procedure Fill (This : in out Session; Output : in out Buffer; Limit : Natural)
         with Pre => Valid (Output), Post => Valid (Output);

      procedure Go_Away (This : in out Session; Output : in out Buffer)
         with Pre => Valid (Output), Post => Valid (Output);

      procedure Free (This : in out Session);

   private

      type Body_Handling is (Undecided, Buffered, Streamed);

      subtype Held_Buffer is Buffer with Dynamic_Predicate => Valid (Held_Buffer);

      Largest_Window    : constant := 2 ** 31 - 1;
      Connection_Window : constant := 16_777_216;

      subtype Window_Size is Long_Long_Integer range -Largest_Window .. Largest_Window;
      subtype Body_Total is Long_Long_Integer range 0 .. 2 ** 62;

      type Stream_Record is record
         Id              : Stream_Id := 0;
         Receiving       : Boolean := False;
         Sending         : Boolean := False;
         Responded       : Boolean := False;
         Reported        : Boolean := False;
         Discarding      : Boolean := False;
         Handling        : Body_Handling := Undecided;
         Head            : Held_Buffer;
         Content         : Held_Buffer;
         Declared_Length : Long_Long_Integer range -1 .. 10 ** 18 := -1;
         Received_Total  : Body_Total := 0;
         Receive_Window  : Window_Size := 0;
         Send_Window     : Window_Size := 0;
         Output          : Held_Buffer;
         Output_Sent     : Natural := 0;
         End_After       : Boolean := False;
      end record;

      type Stream_Array is array (Lane) of Stream_Record;

      Max_Events : constant := 4 * Max_Streams;
      type Event_Position is mod Max_Events;
      type Event_Ring is array (Event_Position) of Event;

      type Session is limited record
         Limits             : Parser.Limits;
         Decoder            : Hpack.Decoder;
         Streams            : Stream_Array;
         Open_Count         : Natural range 0 .. Max_Streams := 0;
         Events             : Event_Ring;
         First_Event        : Event_Position := 0;
         Event_Count        : Natural range 0 .. Max_Events := 0;
         Preface_Seen       : Boolean := False;
         Settings_Seen      : Boolean := False;
         Failed             : Boolean := False;
         Going_Away         : Boolean := False;
         Last_Client_Stream : Stream_Id := 0;
         Block              : Held_Buffer;
         Block_Stream       : Stream_Id := 0;
         Block_Ends_Stream  : Boolean := False;
         Block_Is_Trailer   : Boolean := False;
         Block_Ignored      : Boolean := False;
         Receive_Window     : Window_Size := 65_535;
         Receive_Credit     : Long_Long_Integer range 0 .. Connection_Window / 2 := 0;
         Send_Window        : Window_Size := 65_535;
         Peer_Initial       : Long_Long_Integer range 0 .. Largest_Window := 65_535;
         Next_Lane          : Lane := 1;
         Reset_Window_Start : Times.Milliseconds := 0;
         Resets_In_Window   : Natural range 0 .. 1_000 := 0;
      end record;

   end Http_2;

   package Limits with SPARK_Mode => Off is

      use Routers;

      type Limit is private;

      subtype Bucket_Store is Stores.Bucket_Store;
      subtype Bucket_Store_Access is Stores.Bucket_Store_Access;

      type Memory_Buckets (Max_Keys : Positive) is limited new Bucket_Store with private;
      overriding procedure Take
        (This        : in out Memory_Buckets;
         Key         : String;
         Rate        : Long_Float;
         Burst       : Positive;
         Allowed     : out Boolean;
         Retry_After : out Natural);

      type Key_Function is access function (Request : Http_Request) return String;

      function Per_Key
        (Rate     : Long_Float;
         Burst    : Positive;
         Key      : not null Key_Function;
         Max_Keys : Positive := 100_000;
         Store    : Bucket_Store_Access := null) return Limit
        with Pre => Rate > 0.0;

      function Per_Client
        (Rate     : Long_Float;
         Burst    : Positive;
         Max_Keys : Positive := 100_000;
         Store    : Bucket_Store_Access := null) return Limit
        with Pre => Rate > 0.0;

      procedure Take (This : Limit; Key : String; Allowed : out Boolean; Retry_After : out Natural);

      procedure Check (This : Limit; Request : Http_Request; Response : in out Http_Response; Allowed : out Boolean);

      type Limited_Route is new Route_Handler with private;
      overriding procedure Handle (This : Limited_Route; Request : Http_Request; Response : in out Http_Response);
      function Wrap (This : Limit; Action : not null Handler) return Limited_Route;
      function Wrap (This : Limit; Action : Route_Handler'Class) return Limited_Route;

   private

      type Bucket is record
         Tokens  : Long_Float;
         Updated : Ada.Real_Time.Time;
      end record;

      package Bucket_Maps is new Ada.Containers.Indefinite_Hashed_Maps
        (Key_Type => String, Element_Type => Bucket, Hash => Ada.Strings.Hash, Equivalent_Keys => "=");

      protected type Shard is
         procedure Take
           (Key         : String;
            Rate        : Long_Float;
            Burst       : Positive;
            Max_Keys    : Natural;
            Allowed     : out Boolean;
            Retry_After : out Natural);
      private
         Buckets : Bucket_Maps.Map;
      end Shard;

      Shard_Count : constant := 16;
      type Shard_Array is array (0 .. Shard_Count - 1) of Shard;

      type Memory_Buckets (Max_Keys : Positive) is limited new Bucket_Store with record
         Shards : Shard_Array;
      end record;

      function Memory_Buckets_Alignment return Natural is (Memory_Buckets'Alignment);

      type Limit is record
         Rate  : Long_Float := 1.0;
         Burst : Positive := 1;
         Key   : Key_Function;
         Store : Bucket_Store_Access;
      end record;

      type Route_Handler_Holder is access constant Route_Handler'Class;

      type Limited_Route is new Route_Handler with record
         Rule             : Limit;
         Procedure_Action : Handler;
         Object_Action    : Route_Handler_Holder;
      end record;

   end Limits;

   package Log with SPARK_Mode => Off is

      use Routers;

      subtype Fields is Logs.Fields;
      No_Fields : Fields renames Logs.No_Fields;

      function "&" (Left, Right : Fields) return Fields renames Logs."&";
      function Field (Name : String; Value : String) return Fields renames Logs.Field;
      function Field (Name : String; Value : Long_Long_Integer) return Fields renames Logs.Field;
      function Field (Name : String; Value : Boolean) return Fields renames Logs.Field;
      function Field (Name : String; Value : Duration) return Fields renames Logs.Field;

      procedure Debug
        (Request : Http_Request;
         Message : String;
         First, Second, Third, Fourth, Fifth, Sixth : Fields := No_Fields);
      procedure Info
        (Request : Http_Request;
         Message : String;
         First, Second, Third, Fourth, Fifth, Sixth : Fields := No_Fields);
      procedure Warning
        (Request : Http_Request;
         Message : String;
         First, Second, Third, Fourth, Fifth, Sixth : Fields := No_Fields);
      procedure Error
        (Request : Http_Request;
         Message : String;
         First, Second, Third, Fourth, Fifth, Sixth : Fields := No_Fields);

      procedure Debug
        (Context : Handler_Context;
         Message : String;
         First, Second, Third, Fourth, Fifth, Sixth : Fields := No_Fields);
      procedure Info
        (Context : Handler_Context;
         Message : String;
         First, Second, Third, Fourth, Fifth, Sixth : Fields := No_Fields);
      procedure Warning
        (Context : Handler_Context;
         Message : String;
         First, Second, Third, Fourth, Fifth, Sixth : Fields := No_Fields);
      procedure Error
        (Context : Handler_Context;
         Message : String;
         First, Second, Third, Fourth, Fifth, Sixth : Fields := No_Fields);

      function Trace_Fields (Trace : Trace_Context) return Fields;

      function Request_Id (Request : Http_Request) return String;
      function Request_Id (Context : Handler_Context) return String;
      function Request_Id (Trace : Trace_Context) return String;
      function Trace_Id (Trace : Trace_Context) return String;
      function Span_Id (Trace : Trace_Context) return String;
      function Parent_Id (Trace : Trace_Context) return String;

      function Trace_Headers (Request : Http_Request) return String;
      function Trace_Headers (Context : Handler_Context) return String;

      function Start_Trace (Request_Id_Header, Traceparent_Header : String; Trust_Callers : Boolean := True)
        return Trace_Context;

      function Valid_Traceparent (Text : String) return Boolean;
      function Valid_Request_Id (Text : String) return Boolean;

   end Log;

   package Multipart with SPARK_Mode => Off is

      type Form is private;

      procedure Parse (Request : Requests.Request; Into : out Form; Valid : out Boolean);

      function Part_Count (This : Form) return Natural;
      function Name (This : Form; Index : Positive) return String;
      function File_Name (This : Form; Index : Positive) return String;
      function Content_Type (This : Form; Index : Positive) return String;
      function Content (This : Form; Index : Positive) return String;

      function Find (This : Form; Name : String) return Natural;

      function Field (This : Form; Name : String; Default : UTF8_String := "") return UTF8_String;

      function Has_File (This : Form; Name : String) return Boolean;

      procedure Save (This : Form; Name : String; Path : String);

      procedure Save_Stream
        (Request          : Requests.Request;
         Directory        : String;
         Into             : out Form;
         Valid            : out Boolean;
         Max_Field_Length : Positive := 65_536;
         Max_Parts        : Positive := 100);

      function Saved_Path (This : Form; Index : Positive) return String;
      function Saved_Size (This : Form; Index : Positive) return Long_Long_Integer;

      procedure Discard (This : Form);

      function Boundary_Of (Content_Type : String) return String;

   private

      type Part (Name_Length, File_Length, Type_Length, Content_Length, Path_Length : Natural) is record
         Name         : String (1 .. Name_Length);
         File_Name    : String (1 .. File_Length);
         Content_Type : String (1 .. Type_Length);
         Content      : String (1 .. Content_Length);
         Path         : String (1 .. Path_Length);
         Size         : Long_Long_Integer := 0;
      end record;

      package Part_Vectors is new Ada.Containers.Indefinite_Vectors (Positive, Part);

      type Form is record
         Parts : Part_Vectors.Vector;
      end record;

   end Multipart;

   package Multipart_Scanning with SPARK_Mode is

      use Sparrow.Encoding;

      Max_Index : constant := Positive'Last - 8;

      function Find (Text, Pattern : String) return Natural
         with Pre  => Pattern'Length > 0 and then Text'Last <= Max_Index,
              Post => Find'Result = 0
                      or else (Find'Result in Text'Range and then Find'Result <= Text'Last - Pattern'Length + 1
                               and then Text (Find'Result .. Find'Result + Pattern'Length - 1) = Pattern);

      function Parameter (Value, Key : String) return Span
         with Pre  => Value'Last <= Max_Index,
              Post => Within (Parameter'Result, Value);

      type Part_Head is record
         Name, File_Name, Kind : Span := Empty;
      end record;

      function Read_Head (Head : String) return Part_Head
         with Pre  => Head'Last <= Max_Index,
              Post => Within (Read_Head'Result.Name, Head) and then Within (Read_Head'Result.File_Name, Head)
                      and then Within (Read_Head'Result.Kind, Head);

      type Step_Kind is (Part_Found, Closed, Malformed);

      type Step is record
         Kind    : Step_Kind := Malformed;
         Head    : Span := Empty;
         Content : Span := Empty;
         Next    : Positive := 1;
      end record;

      function Next_Part (Data, Marker : String; Position : Positive) return Step
         with Pre  => Marker'Length in 1 .. 80 and then Data'Length >= Marker'Length and then Data'Last <= Max_Index
                      and then Position >= Data'First
                      and then Position <= Data'Last - Marker'Length + 1,
              Post => (if Next_Part'Result.Kind = Part_Found
                       then Within (Next_Part'Result.Head, Data) and then Within (Next_Part'Result.Content, Data)
                            and then Next_Part'Result.Next > Position
                            and then Next_Part'Result.Next <= Data'Last - Marker'Length + 1);

   end Multipart_Scanning;

   package Ranges with SPARK_Mode is

      subtype Byte_Count is Long_Long_Integer range 0 .. 2 ** 62;

      type Range_Kind is (Whole, Part, Unsatisfiable);

      type Byte_Range is record
         Kind  : Range_Kind := Whole;
         First : Byte_Count := 0;
         Last  : Byte_Count := 0;
      end record;

      function Parse (Header : String; Size : Byte_Count) return Byte_Range
         with Post => (if Parse'Result.Kind = Part
                       then Parse'Result.First <= Parse'Result.Last and then Parse'Result.Last < Size);

   end Ranges;

   package Route_Patterns with SPARK_Mode is

      use Sparrow.Encoding;

      Max_Captures : constant := Requests.Max_Parameters;

      Max_Index : constant := Positive'Last - 2;

      type Problem is
        (None,
         No_Leading_Slash,
         Bad_Capture_Name,
         Star_Not_Last,
         Too_Many_Captures,
         Repeated_Name);

      function Check (Pattern : String) return Problem
         with Pre => Pattern'Last <= Max_Index;

      function Matches (Pattern, Path : String) return Boolean
         with Pre => Pattern'First >= 1 and then Pattern'Last <= Max_Index and then Path'First >= 1
                     and then Path'Last <= Max_Index;

      type Capture is record
         Name  : Span := Empty;
         Value : Span := Empty;
      end record;

      type Capture_List is array (1 .. Max_Captures) of Capture;

      procedure Find_Captures (Pattern, Path : String; Captures : out Capture_List; Count : out Natural)
         with Pre  => Pattern'First >= 1 and then Pattern'Last <= Max_Index and then Path'First >= 1
                      and then Path'Last <= Max_Index,
              Post => Count <= Max_Captures
                      and then (for all Index in 1 .. Count =>
                                  Within (Captures (Index).Name, Pattern)
                                  and then Within (Captures (Index).Value, Path));

   end Route_Patterns;

   package Servers with SPARK_Mode => Off is

      function Default_Workers return Worker_Id is
        (Worker_Id (Integer'Min (Integer (Worker_Id'Last), Integer'Max (8, 2 * IO.Process.Processor_Count))));

      type Configuration is record
         Address           : IO.Sockets.IP_Address   := IO.Sockets.Loopback;
         Port              : IO.Sockets.Port_Number  := 8080;
         Reactors          : Natural                 := 0;
         Workers           : Worker_Id               := Default_Workers;
         Limits            : Parser.Limits           := Parser.Default_Limits;
         Max_Connections   : Positive                := 16_384;
         Idle_Timeout      : Times.Milliseconds      := 60_000;
         Handshake_Timeout : Times.Milliseconds      := 10_000;
         Queue_Limit       : Positive                := 10_000;
         Catch_Signals     : Boolean                 := True;
         Access_Log        : Boolean                 := True;
         Trust_Trace       : Boolean                 := True;
         Behind_Proxy      : Boolean                 := False;
         Http_2            : Boolean                 := True;
         Compression       : Boolean                 := True;
      end record;

      type Worker_Hook is access procedure (Worker : Worker_Id);

      type Worker_Hooks is record
         On_Start : Worker_Hook;
         On_Stop  : Worker_Hook;
      end record;

      No_Hooks : constant Worker_Hooks := (null, null);

      Start_Error : exception;

      procedure Run
        (Settings : Configuration;
         Routes   : Routers.Router;
         Hooks    : Worker_Hooks := No_Hooks;
         Security : access constant Tls.Context := null);

      procedure Stop;

      function Is_Stopping return Boolean;

      function From_Environment (Defaults : Configuration := (others => <>)) return Configuration;

   end Servers;

   package Session_Envelope with SPARK_Mode is

      use Sparrow.Encoding;

      Token_Length : constant := 24;

      Max_Index : constant := Positive'Last - Token_Length - 2;

      procedure Read_Head
        (Text   : String;
         Issued : out Long_Long_Integer;
         Token  : out Span;
         Next   : out Positive;
         Valid  : out Boolean)
         with Pre  => Text'First >= 1 and then Text'Last <= Max_Index,
              Post => (if Valid then Issued >= 0 and then Within (Token, Text) and then Length (Token) = Token_Length
                                     and then Next in Text'First .. Text'Last + 1);

      procedure Read_Field (Text : String; Position : in out Positive; Field : out Span; Valid : out Boolean)
         with Pre  => Text'Last <= Max_Index and then Position in Text'First .. Text'Last,
              Post => (if Valid then Within (Field, Text) and then Position > Position'Old
                                     and then Position <= Text'Last + 1);

   end Session_Envelope;

   package Sessions with SPARK_Mode => Off is

      type Session is private;

      function Get (This : Session; Name : String; Default : UTF8_String := "") return UTF8_String;
      function Has (This : Session; Name : String) return Boolean;

      procedure Set (This : in out Session; Name : String; Value : UTF8_String);
      procedure Remove (This : in out Session; Name : String);

      procedure Clear (This : in out Session);

      procedure Renew (This : in out Session);

      procedure Set_Generation (This : in out Session; Generation : Natural);
      function Generation (This : Session) return Natural;

      procedure Check_Generation (This : in out Session; Current : Natural);

      function Csrf_Token (This : Session) return String;

      function Csrf_Field (This : Session) return String;

      function Csrf_Valid (This : Session; Request : Requests.Request) return Boolean;

      Too_Large : exception;

      function Random_Secret return String;

      subtype Session_Table is Stores.Session_Table;
      subtype Session_Table_Access is Stores.Session_Table_Access;

      type Memory_Table is limited new Session_Table with private;
      overriding function Read (This : Memory_Table; Id : String) return String;
      overriding procedure Write
        (This : in out Memory_Table; Id : String; User : String; Data : String; Expires : Long_Long_Integer);
      overriding procedure Delete (This : in out Memory_Table; Id : String);
      overriding procedure Delete_User (This : in out Memory_Table; User : String);
      function Count (This : Memory_Table) return Natural;

      type Store is tagged private;

      function Cookie_Store
        (Secret          : String;
         Cookie_Name     : String := "session";
         Max_Age         : Positive := 14 * 24 * 60 * 60;
         Secure          : Boolean := True;
         Same_Site       : Responses.Same_Site_Policy := Responses.Lax;
         Previous_Secret : String := "") return Store;

      function Table_Store
        (Table       : not null Session_Table_Access;
         Cookie_Name : String := "session";
         Max_Age     : Positive := 14 * 24 * 60 * 60;
         Secure      : Boolean := True;
         Same_Site   : Responses.Same_Site_Policy := Responses.Lax) return Store;

      procedure Revoke_User (This : Store; User : String);

      function Load (This : Store; Request : Requests.Request) return Session;

      procedure Save (This : Store; Item : in out Session; Response : in out Responses.Response);

   private

      type Store is tagged record
         Key         : Sparrow.Crypto.Ciphers.Key_Bytes := [others => ASCII.NUL];
         Old_Key     : Sparrow.Crypto.Ciphers.Key_Bytes := [others => ASCII.NUL];
         Has_Old_Key : Boolean := False;
         Table       : Session_Table_Access;
         Cookie_Name : Sparrow.Buffers.String_Access;
         Max_Age     : Positive := 14 * 24 * 60 * 60;
         Secure      : Boolean := True;
         Same_Site   : Responses.Same_Site_Policy := Responses.Lax;
      end record;

      package Value_Maps is new Ada.Containers.Indefinite_Ordered_Maps (String, String);

      subtype Session_Id is String (1 .. 43);

      type Session is record
         Values   : Value_Maps.Map;
         Token    : String (1 .. 24) := [others => ' '];
         Issued   : Long_Long_Integer := 0;
         Changed  : Boolean := True;
         Id       : Session_Id := [others => ' '];
         Has_Id   : Boolean := False;
         Old_Id   : Session_Id := [others => ' '];
         Drop_Old : Boolean := False;
      end record;

      type Saved (User_Length, Data_Length : Natural) is record
         User    : String (1 .. User_Length);
         Data    : String (1 .. Data_Length);
         Expires : Long_Long_Integer;
      end record;

      package Saved_Maps is new Ada.Containers.Indefinite_Hashed_Maps
        (Key_Type => String, Element_Type => Saved, Hash => Ada.Strings.Hash, Equivalent_Keys => "=");

      protected type Guarded_Sessions is
         function Read (Id : String; Now : Long_Long_Integer) return String;
         procedure Write (Id : String; Item : Saved; Now : Long_Long_Integer);
         procedure Delete (Id : String);
         procedure Delete_User (User : String);
         function Count return Natural;
      private
         Sessions : Saved_Maps.Map;
         Writes   : Natural := 0;
      end Guarded_Sessions;

      type Memory_Table is limited new Session_Table with record
         Guard : Guarded_Sessions;
      end record;

      function Memory_Table_Alignment return Natural is (Memory_Table'Alignment);

   end Sessions;

   package Spans with SPARK_Mode => Off is

      use Routers;

      type Unix_Nanoseconds is new Long_Long_Integer;

      function Now return Unix_Nanoseconds;

      type Span_Kind is (Server, Internal);

      Max_Text : constant := 200;

      type Finished_Span is record
         Trace         : Trace_Context;
         Kind          : Span_Kind := Internal;
         Name          : String (1 .. Max_Text) := [others => ' '];
         Name_Length   : Natural range 0 .. Max_Text := 0;
         Started       : Unix_Nanoseconds := 0;
         Ended         : Unix_Nanoseconds := 0;
         Failed        : Boolean := False;
         Verb          : Method := Get;
         Route         : String (1 .. Max_Text) := [others => ' '];
         Route_Length  : Natural range 0 .. Max_Text := 0;
         Path          : String (1 .. Max_Text) := [others => ' '];
         Path_Length   : Natural range 0 .. Max_Text := 0;
         Status        : Natural := 0;
      end record;

      type Exporter is access procedure (Item : Finished_Span);

      procedure Set_Exporter (Export : Exporter; Sample_Ratio : Long_Float := 1.0)
        with Pre => Sample_Ratio in 0.0 .. 1.0;

      function Recording (Trace : Trace_Context) return Boolean;

      type Span is limited private;

      function Start (Request : Http_Request; Name : String) return Span;
      function Start (Context : Handler_Context; Name : String) return Span;

      procedure Fail (This : in out Span);

      function Context (This : Span) return Handler_Context;

      function Sampled_By_Ratio (Trace_Id : String) return Boolean;

      procedure Finish (Item : Finished_Span);

      procedure Put (Into : out String; Length : out Natural; Text : String)
        with Pre => Into'Length = Max_Text;

   private

      type Span is new Ada.Finalization.Limited_Controlled with record
         Within  : Call_Context;
         Item    : Finished_Span;
         Records : Boolean := False;
      end record;

      overriding procedure Finalize (This : in out Span);

      pragma Unreferenced_Objects (Span);

   end Spans;

   package Static with SPARK_Mode is

      function Media_Type_Of (File_Name : String) return String;

      function Is_Safe_Path (Relative : String) return Boolean;

      procedure Serve_File
        (Request  : Requests.Request;
         Response : in out Responses.Response;
         Root     : String;
         Relative : String;
         Max_Age  : Natural := 0)
         with Pre  => Responses.Valid (Response),
              Post => Responses.Valid (Response)
                      and then
                        (if ((Relative'Length = 0 or else Relative (Relative'Last) = '/')
                             and then Relative'Last < Positive'Last
                             and then not Is_Safe_Path (Relative & "index.html"))
                          or else (Relative'Length > 0
                                   and then Relative (Relative'Last) /= '/'
                                   and then not Is_Safe_Path (Relative))
                         then Response.Status = Not_Found);

      Max_File_Size : constant := 64 * 1024 * 1024;

      package Routes with SPARK_Mode => Off is
         type Folder_Route is new Routers.Route_Handler with private;

         overriding procedure Handle
           (This : Folder_Route; Request : Requests.Request; Response : in out Responses.Response);

         function Make (Root : String; Capture : String; Max_Age : Natural) return Folder_Route;
      private
         type Folder_Route is new Routers.Route_Handler with record
            Root    : Sparrow.Buffers.String_Access;
            Capture : Sparrow.Buffers.String_Access;
            Max_Age : Natural := 0;
         end record;
      end Routes;

      function Folder (Root : String; Capture : String := "file"; Max_Age : Natural := 0) return Routes.Folder_Route
         with SPARK_Mode => Off;

   end Static;

   package Websockets with SPARK_Mode => Off is

      use Routers;

      type Endpoint is abstract tagged limited null record;

      procedure On_Message
        (This : Endpoint; Socket : Connection_Id; Message : String; Binary : Boolean; Context : Handler_Context)
      is abstract;
      procedure On_Open (This : Endpoint; Socket : Connection_Id; Request : Http_Request);
      procedure On_Close (This : Endpoint; Socket : Connection_Id);

      type Endpoint_Access is access Endpoint'Class;

      type Upgrade is new Route_Handler with private;
      overriding procedure Handle (This : Upgrade; Request : Http_Request; Response : in out Http_Response);

      function Serve
        (Handlers        : not null Endpoint_Access;
         Run             : Placement := On_Worker;
         Max_Message     : Positive := 1_048_576;
         Allowed_Origins : String := "") return Upgrade;

      function Accept_Key (Key : String) return String;

      function Origin_Allowed (Origin, Host, Allowed : String) return Boolean;

   private

      type Upgrade is new Route_Handler with record
         Handlers        : Endpoint_Access;
         Number          : Positive := 1;
         Allowed_Origins : Sparrow.Buffers.String_Access;
      end record;

   end Websockets;

private

   package Delivery with SPARK_Mode => Off is

      use Sparrow.Buffers;

      subtype Reactor_Index is Positive;

      type Job_Kind is
        (Handle_Request,
         Push_Data,
         Push_Close,
         Socket_Message,
         Socket_Closed,
         Body_Wanted);

      type Job;
      type Job_Access is access Job;

      type Job is limited record
         Kind       : Job_Kind := Handle_Request;
         Request    : Requests.Request;
         Response   : Responses.Response;
         Action     : Routers.Route_Handler_Access;
         Data       : Buffer;
         Binary     : Boolean := False;
         Endpoint   : Natural := 0;
         Reactor    : Reactor_Index := 1;
         Slot       : Positive := 1;
         Generation : Natural := 0;
         Stream     : Natural := 0;
         Trace      : Trace_Context := No_Trace;
         Next       : Job_Access;
      end record;

      procedure Free (Item : in out Job_Access);

      function Id_Of (Item : Job) return Connection_Id;

      protected type Mailbox is
         procedure Push (Item : in out Job_Access);
         procedure Take_All (Chain : out Job_Access);
      private
         First, Last : Job_Access;
      end Mailbox;

      type Mailbox_Array is array (Reactor_Index range <>) of Mailbox;
      type Mailbox_Array_Access is access Mailbox_Array;
      type Waker_Array is array (Reactor_Index range <>) of IO.Events.Waker;
      type Waker_Array_Access is access Waker_Array;

      Mailboxes : Mailbox_Array_Access;
      Wakers    : Waker_Array_Access;

      procedure Post (Item : in out Job_Access);

      type Live_Value is new Natural with Atomic;
      type Live_Array is array (Positive range <>) of Live_Value;
      type Live_Array_Access is access Live_Array;
      type Live_Table is array (Reactor_Index range <>) of Live_Array_Access;
      type Live_Table_Access is access Live_Table;

      Live : Live_Table_Access;

      function Is_Live (Id : Connection_Id) return Boolean;

      type Endpoint_Handlers is abstract tagged limited null record;
      procedure On_Message
        (This    : Endpoint_Handlers;
         Socket  : Connection_Id;
         Message : String;
         Binary  : Boolean;
         Context : Call_Context) is abstract;
      procedure On_Close (This : Endpoint_Handlers; Socket : Connection_Id) is abstract;

      type Endpoint_Handlers_Access is access all Endpoint_Handlers'Class;

      type Endpoint_Entry is record
         Handlers    : Endpoint_Handlers_Access;
         Run         : Routers.Placement := Routers.On_Worker;
         Max_Message : Positive := 1;
      end record;

      Max_Endpoints : constant := 64;
      type Endpoint_Table is array (1 .. Max_Endpoints) of Endpoint_Entry;

      Endpoints      : Endpoint_Table;
      Endpoint_Total : Natural := 0;

      function Register (Item : Endpoint_Entry) return Positive;

      Pipe_Capacity : constant := 65_536;
      Client_Closed : constant Status_Code := 499;

      type Pipe_State is (Flowing, Finished, Broken);

      protected type Body_Pipe is
         procedure Open (Generation : Natural; Stream : Natural := 0);
         procedure Put (Data : String; Taken : out Natural);
         procedure Finish;
         procedure Break (Status : Status_Code);

         entry Take
           (Generation  : Natural;
            Stream      : Natural;
            Into        : out String;
            Last        : out Natural;
            State       : out Pipe_State;
            Status      : out Status_Code;
            Wanted_More : out Boolean);
      private
         Data        : String (1 .. Pipe_Capacity);
         First       : Positive := 1;
         Length      : Natural := 0;
         Current     : Pipe_State := Broken;
         Why         : Status_Code := Client_Closed;
         Owner       : Natural := 0;
         Owner_Stream : Natural := 0;
         Waiting     : Boolean := False;
      end Body_Pipe;

      Max_Lanes : constant := 100;

      type Lane_Stream is new Natural with Atomic;
      type Lane_Stream_Array is array (1 .. Max_Lanes) of Lane_Stream;

      type Pipe_Access is access Body_Pipe;
      type Lane_Pipe_Array is array (1 .. Max_Lanes) of Pipe_Access with Atomic_Components;

      type Lane_Record is limited record
         Streams : Lane_Stream_Array := [others => 0];
         Pipes   : Lane_Pipe_Array := [others => null];
      end record;

      function Lane_Record_Alignment return Natural is (Lane_Record'Alignment);

      type Lane_Access is access Lane_Record;
      type Lane_Slots is array (Positive range <>) of Lane_Access with Atomic_Components;
      type Lane_Slots_Access is access Lane_Slots;
      type Lane_Table is array (Reactor_Index range <>) of Lane_Slots_Access;
      type Lane_Table_Access is access Lane_Table;

      Lanes : Lane_Table_Access;

      function Lane_Of (Id : Connection_Id) return Natural;

      type Pipe_Array is array (Positive range <>) of Pipe_Access;
      type Pipe_Array_Access is access Pipe_Array;
      type Pipe_Table is array (Reactor_Index range <>) of Pipe_Array_Access;
      type Pipe_Table_Access is access Pipe_Table;

      Pipes : Pipe_Table_Access;

   end Delivery;

end Sparrow.Http;
