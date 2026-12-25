with Example_Tls;
with Forum_Pages;
with Sparrow.Http; use Sparrow.Http;
use Sparrow.Http.Routers;
with Sparrow.IO;
with Sparrow.Valkey;

procedure Forum is
   Site_Root : constant String := Sparrow.IO.Process.Environment ("SITE_ROOT", Default => "forum/public");
   Routes   : Router (Capacity => 16);
   Shared   : constant String := Sparrow.IO.Process.Environment ("VALKEY_URL", Default => "");
   Attempts : constant Limits.Limit :=
     Limits.Per_Client
       (Rate  => 0.1,
        Burst => 5,
        Store => (if Shared = "" then null else Sparrow.Valkey.Limits.Buckets (Shared, Name => "attempts")));
begin
   Forum_Pages.Load_Views ("forum/templates");

   Add (Routes, Get, "/", Forum_Pages.Home'Access);
   Add (Routes, Get, "/boards/:id", Forum_Pages.Show_Board'Access);
   Add (Routes, Post, "/boards/:id/threads", Forum_Pages.New_Thread'Access);
   Add (Routes, Get, "/threads/:id", Forum_Pages.Show_Thread'Access);
   Add (Routes, Get, "/members", Forum_Pages.Members'Access);
   Add (Routes, Post, "/threads/:id/replies", Forum_Pages.Reply'Access);
   Add (Routes, Get, "/register", Forum_Pages.Register_Form'Access);
   Add (Routes, Post, "/register", Limits.Wrap (Attempts, Forum_Pages.Register'Access));
   Add (Routes, Get, "/login", Forum_Pages.Login_Form'Access);
   Add (Routes, Post, "/login", Limits.Wrap (Attempts, Forum_Pages.Login'Access));
   Add (Routes, Post, "/logout", Forum_Pages.Logout'Access);
   Add (Routes, Get, "/events", Forum_Pages.Events'Access, On_Reactor);
   Add (Routes, Get, "/challenge", Forum_Pages.Work_Challenge'Access);
   Add (Routes, Get, "/static/*file", Static.Folder (Site_Root, Max_Age => 3600));
   Add (Routes, Get, "/style/*file", Static.Folder (Forum_Pages.Style_Folder, Max_Age => 3600));

   Sparrow.Http.Servers.Run
     (Sparrow.Http.Servers.From_Environment, Routes,
      Hooks    => (On_Start => Forum_Pages.Open_Connection'Access, On_Stop => Forum_Pages.Close_Connection'Access),
      Security => Example_Tls.Security);
end Forum;
