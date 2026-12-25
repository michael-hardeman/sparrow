with Sparrow.Chunked;
with Sparrow.Encoding; use Sparrow.Encoding;

package Sparrow.Client_Wire with SPARK_Mode is

   type Port_Number is range 0 .. 65_535;

   Max_Host_Length : constant := 255;

   type Url_Parts (Valid : Boolean := False) is record
      case Valid is
         when True =>
            Secure    : Boolean;
            Host      : Span;
            Bracketed : Boolean;
            Port      : Port_Number;
            Target    : Span;
         when False =>
            null;
      end case;
   end record;

   function Consistent (Parts : Url_Parts; Url : String) return Boolean is
     (not Parts.Valid
      or else (Length (Parts.Host) in 1 .. Max_Host_Length
               and then Within (Parts.Host, Url)
               and then Within (Parts.Target, Url)));

   function Split_Url (Url : String) return Url_Parts
      with Pre  => Url'Last < Positive'Last,
           Post => Consistent (Split_Url'Result, Url);

   Max_Headers : constant := 100;

   type Header is record
      Name  : Span;
      Value : Span;
   end record;

   type Header_Count is range 0 .. Max_Headers;
   subtype Header_Index is Header_Count range 1 .. Max_Headers;
   type Header_List is array (Header_Index) of Header;

   subtype Body_Size is Chunked.Body_Size;

   type Body_Framing is
     (No_Body,
      Sized,
      Chunks,
      Until_Close);

   subtype Status_Code is Natural range 100 .. 999;

   type Parse_Outcome is (Complete, Incomplete, Invalid);

   type Response_Head (Outcome : Parse_Outcome := Incomplete) is record
      case Outcome is
         when Complete =>
            Status        : Status_Code;
            Minor_Version : Natural range 0 .. 1;
            Headers       : Header_List;
            Header_Total  : Header_Count;
            Head_Length   : Positive;
            Framing       : Body_Framing;
            Body_Length   : Body_Size;
         when Incomplete | Invalid =>
            null;
      end case;
   end record;

   function Consistent (Head : Response_Head; Answer : String) return Boolean is
     (Head.Outcome /= Complete
      or else (Head.Head_Length <= Answer'Length
               and then (for all Index in 1 .. Head.Header_Total =>
                            Within (Head.Headers (Index).Name, Answer)
                            and then Within (Head.Headers (Index).Value, Answer))));

   function Parse_Head (Answer : String; Asked_Head : Boolean; Max_Head_Length : Positive) return Response_Head
      with Pre  => Answer'Last < Positive'Last - 4,
           Post => Consistent (Parse_Head'Result, Answer);

   function Header_Value (Answer : String; Head : Response_Head; Name : String) return Span
      with Pre  => Head.Outcome = Complete and then Consistent (Head, Answer),
           Post => Within (Header_Value'Result, Answer);

end Sparrow.Client_Wire;
