with Interfaces.C;
with Sparrow.IO.Winsock;

package body Sparrow.IO with SPARK_Mode, Refined_State => (Kernel => null) is

   function Message (Result : Error) return String with SPARK_Mode => Off is
      use Winsock;
   begin
      return
        (case Result.Code is
            when 0               => "no error",
            when WSAEWOULDBLOCK  => "the operation would block",
            when WSAEINTR        => "interrupted",
            when WSAECONNABORTED => "connection aborted",
            when WSAECONNRESET   => "connection reset by peer",
            when WSAENOTCONN     => "not connected",
            when WSAESHUTDOWN    => "the socket was shut down",
            when WSAECONNREFUSED => "connection refused",
            when WSAETIMEDOUT    => "timed out",
            when WSAEADDRINUSE   => "address already in use",
            when WSAEACCES       => "permission denied",
            when WSAEMFILE       => "too many open sockets",
            when WSAENOBUFS      => "no buffer space available",
            when others          => "Winsock error" & Result.Code'Image);
   end Message;

   procedure Close (Item : Descriptor) with SPARK_Mode => Off is
      use Interfaces.C, Winsock;
   begin
      if Item /= No_Descriptor and then C_Closesocket (To_Handle (Item)) /= 0 then
         null;
      end if;
   end Close;

   package body Addresses is separate;
   package body Sockets is separate;
   package body Events is separate;
   package body Process is separate;

end Sparrow.IO;
