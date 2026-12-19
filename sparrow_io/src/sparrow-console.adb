with Ada.Text_IO.Text_Streams;

package body Sparrow.Console is

   procedure Put (Text : UTF8_String) is begin
      String'Write (Ada.Text_IO.Text_Streams.Stream (Ada.Text_IO.Current_Output), String (Text));
   end Put;

   procedure Put_Line (Text : UTF8_String) is begin
      Put (Text & ASCII.LF);
   end Put_Line;

end Sparrow.Console;
