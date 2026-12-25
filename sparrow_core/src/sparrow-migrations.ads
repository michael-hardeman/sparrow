package Sparrow.Migrations with SPARK_Mode => Off is

   type Migration_Step is private;
   type Step_List is array (Positive range <>) of Migration_Step;

   No_Steps : constant Step_List;

   function Step (Version : Positive; Sql : String) return Migration_Step;

   function Version (Of_Step : Migration_Step) return Positive;
   function Sql (Of_Step : Migration_Step) return String;

   procedure Check_Order (Steps : Step_List);

private

   type Text_Access is access constant String;

   type Migration_Step is record
      Version : Positive := 1;
      Sql     : Text_Access;
   end record;

   No_Steps : constant Step_List (1 .. 0) := [others => <>];

end Sparrow.Migrations;
