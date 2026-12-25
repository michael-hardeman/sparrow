with Interfaces;
with Sparrow.Times; use Sparrow.Times;

package Sparrow.IO
  with SPARK_Mode, Abstract_State => (Kernel with Synchronous, External), Initializes => (Kernel, Process.Start_Up)
is

   type Descriptor is range -1 .. 2 ** 63 - 1;
   No_Descriptor : constant Descriptor := -1;

   type Error_Kind is
     (None,
      Would_Block,
      Interrupted,
      Connection_Closed,
      Connection_Refused,
      Timed_Out,
      Address_In_Use,
      Not_Permitted,
      Out_Of_Descriptors,
      Out_Of_Memory,
      Other);

   type Error is record
      Kind : Error_Kind := None;
      Code : Integer := 0;
   end record;

   No_Error : constant Error := (Kind => None, Code => 0);

   function Succeeded (Result : Error) return Boolean is (Result.Kind = None);

   function Message (Result : Error) return String
      with Global => null, Post => Message'Result'Length <= 200;

   procedure Close (Item : Descriptor) with Global => (In_Out => Kernel);

   package Addresses with SPARK_Mode is

      use Interfaces;

      type Address_Family is (Version_4, Version_6);

      type Byte_Array is array (Positive range <>) of Unsigned_8;

      type IP_Address is private;

      Any_IPv4      : constant IP_Address;
      Any_IPv6      : constant IP_Address;
      Loopback      : constant IP_Address;
      Loopback_IPv6 : constant IP_Address;

      function Family_Of (Address : IP_Address) return Address_Family;

      function IPv4 (First, Second, Third, Fourth : Unsigned_8) return IP_Address
         with Post => Family_Of (IPv4'Result) = Version_4;

      function Bytes (Address : IP_Address) return Byte_Array
         with Post => Bytes'Result'First = 1
                      and then Bytes'Result'Length = (if Family_Of (Address) = Version_4 then 4 else 16);

      function From_Bytes (Raw : Byte_Array) return IP_Address
         with Pre  => Raw'Length in 4 | 16,
              Post => Family_Of (From_Bytes'Result) = (if Raw'Length = 4 then Version_4 else Version_6);

      function Is_Any (Address : IP_Address) return Boolean;

      function Unmapped (Address : IP_Address) return IP_Address;

      procedure Parse_Address (Text : String; Address : out IP_Address; Valid : out Boolean)
         with Global => null;

      function Image (Address : IP_Address) return String
         with Post => Image'Result'First = 1 and then Image'Result'Length <= 39;

   private

      subtype Sixteen_Bytes is Byte_Array (1 .. 16);

      type IP_Address is record
         Family : Address_Family := Version_4;
         Raw    : Sixteen_Bytes := [others => 0];
      end record;

      Any_IPv4      : constant IP_Address := (Family => Version_4, Raw => [others => 0]);
      Any_IPv6      : constant IP_Address := (Family => Version_6, Raw => [others => 0]);
      Loopback      : constant IP_Address := (Family => Version_4, Raw => [1 => 127, 4 => 1, others => 0]);
      Loopback_IPv6 : constant IP_Address := (Family => Version_6, Raw => [16 => 1, others => 0]);

      function Family_Of (Address : IP_Address) return Address_Family is (Address.Family);

   end Addresses;

   package Sockets with SPARK_Mode is

      subtype IP_Address is Addresses.IP_Address;
      subtype Address_Family is Addresses.Address_Family;
      function Version_4 return Address_Family renames Addresses.Version_4;
      function Version_6 return Address_Family renames Addresses.Version_6;
      function "=" (Left, Right : IP_Address) return Boolean renames Addresses."=";
      function "=" (Left, Right : Address_Family) return Boolean renames Addresses."=";

      Any_IPv4      : IP_Address renames Addresses.Any_IPv4;
      Any_IPv6      : IP_Address renames Addresses.Any_IPv6;
      Loopback      : IP_Address renames Addresses.Loopback;
      Loopback_IPv6 : IP_Address renames Addresses.Loopback_IPv6;

      procedure Parse_Address (Text : String; Address : out IP_Address; Valid : out Boolean)
         renames Addresses.Parse_Address;
      function Image (Address : IP_Address) return String renames Addresses.Image;
      function Family_Of (Address : IP_Address) return Address_Family renames Addresses.Family_Of;

      type Port_Number is range 0 .. 65_535;

      procedure Resolve (Host : String; Address : out IP_Address; Found : out Boolean)
         with Global => (In_Out => Kernel), Pre => Host'Length in 1 .. 255;

      type Address_List is array (Positive range <>) of IP_Address;

      procedure Resolve_All (Host : String; Addresses : out Address_List; Count : out Natural)
         with Global => (In_Out => Kernel),
              Pre    => Host'Length in 1 .. 255 and then Addresses'Length > 0,
              Post   => Count <= Addresses'Length;

      function Shares_Ports return Boolean with Global => null;

      procedure Open_Listener
        (Address    : IP_Address;
         Port       : Port_Number;
         Listener   : out Descriptor;
         Failure    : out Error;
         Share_Port : Boolean := True;
         Backlog    : Positive := 4096)
         with Global => (In_Out => Kernel),
              Post   => (Listener = No_Descriptor) = (not Succeeded (Failure));

      procedure Accept_Client (Listener : Descriptor; Socket : out Descriptor; Failure : out Error)
         with Global => (In_Out => Kernel),
              Post   => (Socket = No_Descriptor) = (not Succeeded (Failure));

      procedure Accept_Client
        (Listener : Descriptor; Socket : out Descriptor; Peer : out IP_Address; Failure : out Error)
         with Global => (In_Out => Kernel),
              Post   => (Socket = No_Descriptor) = (not Succeeded (Failure));

      procedure Connect
        (Address : IP_Address;
         Port    : Port_Number;
         Socket  : out Descriptor;
         Failure : out Error;
         Timeout : Milliseconds := 0)
         with Global => (In_Out => Kernel),
              Pre    => Timeout in 0 .. 3_600_000,
              Post   => (Socket = No_Descriptor) = (not Succeeded (Failure));

      procedure Set_Timeout (Socket : Descriptor; Timeout : Milliseconds)
         with Global => (In_Out => Kernel), Pre => Timeout in 0 .. 3_600_000;

      procedure Receive (Socket : Descriptor; Into : in out String; Count : out Integer; Failure : out Error)
         with Global => (In_Out => Kernel),
              Pre    => Into'Length > 0,
              Post   => Count in -1 .. Into'Length and then (Count >= 0) = Succeeded (Failure);

      procedure Send (Socket : Descriptor; From : String; Count : out Integer; Failure : out Error)
         with Global => (In_Out => Kernel),
              Pre    => From'Length > 0,
              Post   => Count in -1 .. From'Length and then (Count >= 0) = Succeeded (Failure);

      procedure Send_Pair (Socket : Descriptor; Head, Content : String; Count : out Integer; Failure : out Error)
         with Global => (In_Out => Kernel),
              Pre    => Head'Length > 0 and then Content'Length <= Integer'Last - Head'Length,
              Post   => Count in -1 .. Head'Length + Content'Length and then (Count >= 0) = Succeeded (Failure);

   end Sockets;

   package Events with SPARK_Mode is

      function Reports_Changes return Boolean with Global => null;

      type Interest is record
         Readable : Boolean := True;
         Writable : Boolean := False;
      end record;

      type Event is record
         Item     : Descriptor := No_Descriptor;
         Readable : Boolean := False;
         Writable : Boolean := False;
         Closed   : Boolean := False;
      end record;

      type Event_Array is array (Positive range <>) of Event;

      type Poller is limited private;

      function Is_Open (This : Poller) return Boolean;

      procedure Open (This : in out Poller; Failure : out Error)
         with Global => (In_Out => Kernel),
              Pre    => not Is_Open (This),
              Post   => Is_Open (This) = Succeeded (Failure);

      procedure Close (This : in out Poller)
         with Global => (In_Out => Kernel), Post => not Is_Open (This);

      procedure Watch (This : in out Poller; Item : Descriptor; Wanted : Interest := (others => <>))
         with Global => (In_Out => Kernel), Pre => Is_Open (This), Post => Is_Open (This);

      procedure Rewatch (This : in out Poller; Item : Descriptor; Wanted : Interest)
         with Global => (In_Out => Kernel), Pre => Is_Open (This), Post => Is_Open (This);

      procedure Unwatch (This : in out Poller; Item : Descriptor)
         with Global => (In_Out => Kernel), Pre => Is_Open (This), Post => Is_Open (This);

      procedure Wait (This : in out Poller; Into : in out Event_Array; Timeout : Milliseconds; Count : out Natural)
         with Global => (In_Out => Kernel),
              Pre    => Is_Open (This) and then Into'Length in 1 .. 4096,
              Post   => Is_Open (This) and then Count <= Into'Length;

      type Waker is limited private;

      function Is_Open (This : Waker) return Boolean;

      procedure Open (This : in out Waker; Failure : out Error)
         with Global => (In_Out => Kernel),
              Pre    => not Is_Open (This),
              Post   => Is_Open (This) = Succeeded (Failure);

      procedure Close (This : in out Waker)
         with Global => (In_Out => Kernel), Post => not Is_Open (This);

      function Watched_End (This : Waker) return Descriptor;

      procedure Signal (This : Waker) with Global => (In_Out => Kernel);

      procedure Drain (This : Waker) with Global => (In_Out => Kernel);

      procedure Signal_On_Termination (This : Waker)
         with Global => (In_Out => Kernel), Pre => Is_Open (This);

   private
      pragma SPARK_Mode (Off);

      type Watch_List;
      type Watch_List_Access is access Watch_List;

      type Poller is limited record
         Handle  : Descriptor := No_Descriptor;
         Watched : Watch_List_Access;
         Open    : Boolean := False;
      end record;

      type Waker is limited record
         Read_End  : Descriptor := No_Descriptor;
         Write_End : Descriptor := No_Descriptor;
      end record;

      function Is_Open (This : Poller) return Boolean is (This.Open);
      function Is_Open (This : Waker) return Boolean is (This.Read_End /= No_Descriptor);
      function Watched_End (This : Waker) return Descriptor is (This.Read_End);

   end Events;

   package Process
     with SPARK_Mode, Abstract_State => Start_Up, Initializes => Start_Up
   is

      procedure Read_Clock (Now : out Unix_Seconds)
         with Global => (In_Out => Kernel), Post => Now in 0 .. 10 ** 15;

      procedure Read_Clock (Now : out Unix_Microseconds)
         with Global => (In_Out => Kernel), Post => Now in 0 .. 10 ** 18;

      procedure Read_Monotonic (Now : out Milliseconds)
         with Global => (In_Out => Kernel), Post => Now in 0 .. 2 ** 62;

      procedure Sleep (Time : Milliseconds) with Global => (In_Out => Kernel);

      subtype Environment_Text is String
         with Dynamic_Predicate => Environment_Text'First = 1 and then Environment_Text'Length <= 65_536;
      function Environment (Name : String) return Environment_Text with Global => Start_Up;
      function Environment (Name : String; Default : String) return Environment_Text
         with Global => Start_Up, Pre => Default'First = 1 and then Default'Length <= 65_536;

      function Processor_Count return Positive with Global => Start_Up;

      procedure Prepare_Networking (Ready : out Boolean) with Global => (In_Out => Kernel);

      procedure Raise_Descriptor_Limit (Limit : out Natural) with Global => (In_Out => Kernel);

      procedure Log (Message : String) with Global => (In_Out => Kernel);

      procedure Write_Error (Data : String) with Global => (In_Out => Kernel);

      procedure Stop (Code : Integer) with Global => (In_Out => Kernel), No_Return;

   end Process;

end Sparrow.IO;
