with Sparrow; use Sparrow;
with Sparrow.Http; use Sparrow.Http;

package Arena is

   Max_Players : constant := 64;
   Bot_Count   : constant := 12;

   type Blob_Id is range 1 .. Max_Players + Bot_Count;
   subtype Player_Id is Blob_Id range 1 .. Max_Players;

   procedure Join (Name : UTF8_String; Socket : Connection_Id; Joined : out Boolean);

   procedure Steer (Socket : Connection_Id; X, Y : Long_Float);
   procedure Respawn (Socket : Connection_Id);
   procedure Leave (Socket : Connection_Id);

   procedure Start;
   procedure Stop;

end Arena;
