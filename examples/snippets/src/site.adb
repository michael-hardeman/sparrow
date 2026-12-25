with Sparrow.Http; use Sparrow.Http;

package body Site is

   procedure Register (Routes : in out Router) is
   begin
      Add (Routes, Get, "/*file", Static.Folder ("public", Max_Age => 3600));
   end Register;

end Site;
