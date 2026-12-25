with Sparrow.Http;
with Sparrow.IO;
with Sparrow.Valkey;

package Shared_State is

   Url : constant String :=
     Sparrow.IO.Process.Environment
       ("VALKEY_URL", Default => "valkey://localhost:6379");

   Visitors : constant Sparrow.Http.Sessions.Store :=
     Sparrow.Http.Sessions.Table_Store (Sparrow.Valkey.Sessions.Table (Url));

   Logins : constant Sparrow.Http.Limits.Limit :=
     Sparrow.Http.Limits.Per_Client
       (0.2, 5, Store => Sparrow.Valkey.Limits.Buckets (Url, "logins"));

   procedure Cache_Example;

end Shared_State;
