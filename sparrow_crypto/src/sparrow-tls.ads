private with System;

package Sparrow.Tls
  with SPARK_Mode, Abstract_State => (Network with Synchronous, External), Initializes => Network
is

   type Socket_Handle is range -1 .. 2 ** 63 - 1;

   type Protocol_Version is (Tls_1_2, Tls_1_3);

   type Context is limited private;

   function Is_Open (This : Context) return Boolean;

   procedure Open_Server
     (This             : in out Context;
      Certificate_File : String;
      Key_File         : String;
      Minimum_Version  : Protocol_Version := Tls_1_2;
      Offer_Http_2     : Boolean := True)
      with Global => (In_Out => Network), Pre => not Is_Open (This);

   type Verification is
     (Full,
      Chain_Only,
      Nothing);

   procedure Open_Client
     (This            : in out Context;
      Verify          : Verification := Full;
      Trust_File      : String := "";
      Minimum_Version : Protocol_Version := Tls_1_2)
      with Global => (In_Out => Network), Pre => not Is_Open (This);

   procedure Close (This : in out Context)
      with Global => (In_Out => Network), Post => not Is_Open (This);

   function Last_Failure (This : Context) return String
      with Post => Last_Failure'Result'Length <= 200;

   type Session is limited private;

   function Is_Active (This : Session) return Boolean;

   type Outcome is
     (Done,
      Want_Read,
      Want_Write,
      Closed,
      Failed);

   procedure Start_Server (This : in out Session; Using : Context; Socket : Socket_Handle)
      with Global => (In_Out => Network), Pre => Is_Open (Using) and then not Is_Active (This);

   procedure Start_Client (This : in out Session; Using : Context; Socket : Socket_Handle; Host_Name : String)
      with Global => (In_Out => Network),
           Pre    => Is_Open (Using) and then not Is_Active (This) and then Host_Name'Length <= 255;

   procedure Handshake (This : in out Session; Result : out Outcome)
      with Global => (In_Out => Network);

   procedure Receive (This : in out Session; Into : in out String; Count : out Natural; Result : out Outcome)
      with Global => (In_Out => Network),
           Pre    => Into'Length > 0,
           Post   => Count <= Into'Length and then (if Result /= Done then Count = 0);

   function Has_Pending (This : Session) return Boolean;

   procedure Send (This : in out Session; From : String; Count : out Natural; Result : out Outcome)
      with Global => (In_Out => Network),
           Pre    => From'Length > 0,
           Post   => Count <= From'Length and then (if Result /= Done then Count = 0);

   procedure Shut_Down (This : in out Session; Result : out Outcome)
      with Global => (In_Out => Network);

   procedure Free (This : in out Session)
      with Global => (In_Out => Network), Post => not Is_Active (This);

   function Negotiated_Version (This : Session) return Protocol_Version with Pre => Is_Active (This);

   function Negotiated_Protocol (This : Session) return String
      with Pre => Is_Active (This), Post => Negotiated_Protocol'Result'Length <= 255;

   function Last_Failure (This : Session) return String
      with Post => Last_Failure'Result'Length <= 200;

private
   pragma SPARK_Mode (Off);

   subtype Failure_Text is String (1 .. 200);

   type Context is limited record
      Handle         : System.Address := System.Null_Address;
      Verify         : Verification := Full;
      Failure        : Failure_Text := [others => ' '];
      Failure_Length : Natural range 0 .. 200 := 0;
   end record;

   type Session is limited record
      Handle         : System.Address := System.Null_Address;
      Failure        : Failure_Text := [others => ' '];
      Failure_Length : Natural range 0 .. 200 := 0;
   end record;

   use type System.Address;

   function Is_Open (This : Context) return Boolean is (This.Handle /= System.Null_Address);
   function Is_Active (This : Session) return Boolean is (This.Handle /= System.Null_Address);

end Sparrow.Tls;
