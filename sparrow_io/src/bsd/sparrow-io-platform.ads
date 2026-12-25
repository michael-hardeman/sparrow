with Interfaces; use Interfaces;
with Interfaces.C; use Interfaces.C;
with Sparrow_Io_Config;
with Sparrow.IO.Socket_Storage;
with System;

private package Sparrow.IO.Platform is

   Mac : constant Boolean := Sparrow_Io_Config.Alire_Host_OS = "macos";

   type Int_Access is access all int with Convention => C;
   function Errno_Location return Int_Access
      with Import, Convention => C, External_Name => "__error";

   EPERM        : constant := 1;
   EINTR        : constant := 4;
   ENOMEM       : constant := 12;
   EACCES       : constant := 13;
   ENFILE       : constant := 23;
   EMFILE       : constant := 24;
   EPIPE        : constant := 32;
   EAGAIN       : constant := 35;
   EINPROGRESS  : constant := 36;
   EADDRINUSE   : constant := 48;
   ECONNABORTED : constant := 53;
   ECONNRESET   : constant := 54;
   ENOBUFS      : constant := 55;
   ENOTCONN     : constant := 57;
   ETIMEDOUT    : constant := 60;
   ECONNREFUSED : constant := 61;

   O_NONBLOCK : constant := 4;

   SOL_SOCKET   : constant := 16#FFFF#;
   SO_REUSEADDR : constant := 16#0004#;
   SO_SNDTIMEO  : constant := 16#1005#;
   SO_RCVTIMEO  : constant := 16#1006#;
   SO_NOSIGPIPE : constant int := (if Mac then 16#1022# else 0);

   SO_SHARE_PORT  : constant int := (if Mac then 16#0200# else 16#0001_0000#);
   Balances_Ports : constant Boolean := not Mac;

   AF_INET6       : constant := (if Mac then 30 else 28);
   IPV6_V6ONLY    : constant := 27;
   Storage_Layout : constant Socket_Storage.Layout := (Inet6_Family => AF_INET6, Length_Byte => True);

   type Address_Info;
   type Address_Info_Access is access all Address_Info with Convention => C;
   type Address_Info is record
      Flags          : int := 0;
      Family         : int := 0;
      Socket_Type    : int := 0;
      Protocol       : int := 0;
      Address_Length : unsigned := 0;
      Canonical_Name : System.Address := System.Null_Address;
      Address        : System.Address := System.Null_Address;
      Next           : Address_Info_Access;
   end record with Convention => C;

   CLOCK_REALTIME_FAST  : constant int := (if Mac then 0 else 10);
   CLOCK_MONOTONIC_FAST : constant int := (if Mac then 6 else 12);
   RLIMIT_NOFILE        : constant := 8;
   Max_Descriptor_Limit : constant := 10_240;

end Sparrow.IO.Platform;
