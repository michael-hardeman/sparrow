with GNAT.OS_Lib;
with Interfaces.C;
with Sparrow.IO.Posix;

package body Sparrow.IO with SPARK_Mode, Refined_State => (Kernel => null) is

   -------------
   -- Message --
   -------------

   function Message (Result : Error) return String with SPARK_Mode => Off is
      Text : constant String := GNAT.OS_Lib.Errno_Message (Result.Code);
   begin
      return (if Text'Length <= 200 then Text else Text (Text'First .. Text'First + 199));
   end Message;

   -----------
   -- Close --
   -----------

   procedure Close (Item : Descriptor) with SPARK_Mode => Off is
      use Interfaces.C;
   begin
      if Item /= No_Descriptor and then Posix.C_Close (int (Item)) /= 0 then
         null;
      end if;
   end Close;

   package body Addresses is separate;
   package body Sockets is separate;
   package body Events is separate;
   package body Process is separate;

end Sparrow.IO;
