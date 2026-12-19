--  Text to standard output, for command-line programs and tests. Servers write their log with Sparrow.Logs.
--
--  The text's bytes go out as they are. Ada.Text_IO takes a String for Latin-1 and, in a program compiled with
--  -gnatW8, encodes it as UTF-8 once more. Both write to the same file (Ada.Text_IO.Current_Output), so their
--  output stays in order. Raises what Ada.Text_IO raises when the output cannot be written.
package Sparrow.Console is

   procedure Put (Text : UTF8_String);
   procedure Put_Line (Text : UTF8_String);

end Sparrow.Console;
