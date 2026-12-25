with Sparrow.Http; use Sparrow.Http;
with Sparrow.IO;
with Sparrow.Proof_Of_Work;

package body Spam_Checks is

   package Work renames Sparrow.Proof_Of_Work;

   Bits : constant := 18;

   Spent : constant Limits.Bucket_Store_Access :=
     new Limits.Memory_Buckets (Max_Keys => 100_000);

   Key : constant Work.Key :=
     Work.To_Key
       (Sparrow.IO.Process.Environment
          ("WORK_SECRET", Default => Sessions.Random_Secret),
        Spent);

   procedure Challenge
     (Request : Http_Request; Response : in out Http_Response)
   is
      Text : constant String :=
        Work.Challenge (Key, Bits, Requests.Now (Request), Lifetime => 120);
   begin
      Responses.Set_Header (Response, "Cache-Control", "no-store");
      Responses.Send_Bytes (Response, OK, Text, Text_Plain);
   end Challenge;

   procedure Comment
     (Request : Http_Request; Response : in out Http_Response)
   is
      Solution : constant String := Requests.Form_Value (Request, "work");
   begin
      if not Work.Verify
               (Key, Solution, Requests.Now (Request), Minimum => Bits)
      then
         Responses.Send (Response, Forbidden, "solve a challenge first");
         return;
      end if;
      Responses.Send (Response, Created, "thanks");
   end Comment;

   procedure Register (Routes : in out Router) is
   begin
      Add (Routes, Get, "/challenge", Challenge'Access);
      Add (Routes, Post, "/comments", Comment'Access);
   end Register;

end Spam_Checks;
