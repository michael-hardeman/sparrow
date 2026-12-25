with Sparrow.Http; use Sparrow.Http.Routers;

package Todo_Store is
   procedure Register (Routes : in out Router);

   function Hooks return Sparrow.Http.Servers.Worker_Hooks;
end Todo_Store;
