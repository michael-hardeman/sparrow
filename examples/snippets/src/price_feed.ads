with Sparrow.Http; use Sparrow.Http.Routers;

package Price_Feed is
   procedure Register (Routes : in out Router);
   procedure Publish (Price : Integer);
end Price_Feed;
