with Sparrow; use Sparrow;
with Sparrow.Console;
with Sparrow.Migrations;

package body User_Queries is

   use Sparrow.Postgres.Queries;

   Steps : constant Sparrow.Migrations.Step_List :=
     [Sparrow.Migrations.Step
        (1, "CREATE TABLE users (id bigserial PRIMARY KEY,"
            & " email text UNIQUE, name text)")];

   Find_User : aliased constant Statement :=
     Define ("find_user", "SELECT id, name FROM users WHERE email = $1");

   procedure Open (Db : in out Connection; Url : String) is
   begin
      Connect (Db, Url);
      Postgres.Migrations.Apply (Db, Steps);
      Prepare (Db, Find_User);
   end Open;

   procedure Print_User (Db : in out Connection; Email : String) is
      Result : Statement_Result;
   begin
      Query (Db, Find_User, [+UTF8_String (Email)], Result);
      for Row in Rows (Db, Result) loop
         Console.Put_Line (Row.Text ("id") & " " & Row.Text ("name"));
      end loop;
   end Print_User;

end User_Queries;
