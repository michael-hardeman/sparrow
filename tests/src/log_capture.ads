package Log_Capture is

   procedure Keep (Line : String);

   function Find (First_Part : String; Second_Part : String := ""; Third_Part : String := "") return String;

   procedure Clear;

end Log_Capture;
