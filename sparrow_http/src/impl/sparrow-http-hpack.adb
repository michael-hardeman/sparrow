with Interfaces; use Interfaces;

separate (Sparrow.Http)
package body Hpack with SPARK_Mode is

   package Hpack_Tables with SPARK_Mode is

      Static_Text : constant String :=
        ":authority:methodGET:methodPOST:path/:path/index.html:schemehttp:schemehttps:status200:sta"
        & "tus204:status206:status304:status400:status404:status500accept-charsetaccept-encodinggzip,"
        & " deflateaccept-languageaccept-rangesacceptaccess-control-allow-originageallowauthorization"
        & "cache-controlcontent-dispositioncontent-encodingcontent-languagecontent-lengthcontent-loca"
        & "tioncontent-rangecontent-typecookiedateetagexpectexpiresfromhostif-matchif-modified-sincei"
        & "f-none-matchif-rangeif-unmodified-sincelast-modifiedlinklocationmax-forwardsproxy-authenti"
        & "cateproxy-authorizationrangerefererrefreshretry-afterserverset-cookiestrict-transport-secu"
        & "ritytransfer-encodinguser-agentvaryviawww-authenticate";

      type Static_Entry is record
         Name_First, Name_Last, Value_First, Value_Last : Natural;
      end record;

      Static_Size : constant := 61;
      type Static_Index is range 1 .. Static_Size;

      Static_Entries : constant array (Static_Index) of Static_Entry :=
        [(1, 10, 11, 10), (11, 17, 18, 20), (21, 27, 28, 31), (32, 36, 37, 37), (38, 42, 43, 53), (54, 60, 61, 64),
         (65, 71, 72, 76), (77, 83, 84, 86), (87, 93, 94, 96), (97, 103, 104, 106), (107, 113, 114, 116),
         (117, 123, 124, 126), (127, 133, 134, 136), (137, 143, 144, 146), (147, 160, 161, 160), (161, 175, 176, 188),
         (189, 203, 204, 203), (204, 216, 217, 216), (217, 222, 223, 222), (223, 249, 250, 249), (250, 252, 253, 252),
         (253, 257, 258, 257), (258, 270, 271, 270), (271, 283, 284, 283), (284, 302, 303, 302), (303, 318, 319, 318),
         (319, 334, 335, 334), (335, 348, 349, 348), (349, 364, 365, 364), (365, 377, 378, 377), (378, 389, 390, 389),
         (390, 395, 396, 395), (396, 399, 400, 399), (400, 403, 404, 403), (404, 409, 410, 409), (410, 416, 417, 416),
         (417, 420, 421, 420), (421, 424, 425, 424), (425, 432, 433, 432), (433, 449, 450, 449), (450, 462, 463, 462),
         (463, 470, 471, 470), (471, 489, 490, 489), (490, 502, 503, 502), (503, 506, 507, 506), (507, 514, 515, 514),
         (515, 526, 527, 526), (527, 544, 545, 544), (545, 563, 564, 563), (564, 568, 569, 568), (569, 575, 576, 575),
         (576, 582, 583, 582), (583, 593, 594, 593), (594, 599, 600, 599), (600, 609, 610, 609), (610, 634, 635, 634),
         (635, 651, 652, 651), (652, 661, 662, 661), (662, 665, 666, 665), (666, 668, 669, 668), (669, 684, 685, 684)];

      subtype Code_Length is Positive range 5 .. 30;
      subtype Symbol is Natural range 0 .. 256;
      End_Of_String : constant Symbol := 256;

      First_Code   : constant array (Code_Length) of Natural :=
        [0, 20, 92, 248, 0, 1016, 2042, 4090, 8184, 16380, 32764, 0, 0, 0, 524272, 1048550, 2097116, 4194258, 8388568,
         16777194, 33554412, 67108832, 134217694, 268435426, 0, 1073741820];
      Code_Count   : constant array (Code_Length) of Symbol :=
        [10, 26, 32, 6, 0, 5, 3, 2, 6, 2, 3, 0, 0, 0, 3, 8, 13, 26, 29, 12, 4, 15, 19, 29, 0, 4];
      First_Symbol : constant array (Code_Length) of Symbol :=
        [0, 10, 36, 68, 0, 74, 79, 82, 84, 90, 92, 0, 0, 0, 95, 98, 106, 119, 145, 174, 186, 190, 205, 224, 0, 253];
      By_Code      : constant array (Symbol) of Symbol :=
        [48, 49, 50, 97, 99, 101, 105, 111, 115, 116, 32, 37, 45, 46, 47, 51, 52, 53, 54, 55, 56, 57, 61, 65, 95, 98,
         100, 102, 103, 104, 108, 109, 110, 112, 114, 117, 58, 66, 67, 68, 69, 70, 71, 72, 73, 74, 75, 76, 77, 78, 79,
         80, 81, 82, 83, 84, 85, 86, 87, 89, 106, 107, 113, 118, 119, 120, 121, 122, 38, 42, 44, 59, 88, 90, 33, 34, 40,
         41, 63, 39, 43, 124, 35, 62, 0, 36, 64, 91, 93, 126, 94, 125, 60, 96, 123, 92, 195, 208, 128, 130, 131, 162,
         184, 194, 224, 226, 153, 161, 167, 172, 176, 177, 179, 209, 216, 217, 227, 229, 230, 129, 132, 133, 134, 136,
         146, 154, 156, 160, 163, 164, 169, 170, 173, 178, 181, 185, 186, 187, 189, 190, 196, 198, 228, 232, 233, 1,
         135, 137, 138, 139, 140, 141, 143, 147, 149, 150, 151, 152, 155, 157, 158, 165, 166, 168, 174, 175, 180, 182,
         183, 188, 191, 197, 231, 239, 9, 142, 144, 145, 148, 159, 171, 206, 215, 225, 236, 237, 199, 207, 234, 235,
         192, 193, 200, 201, 202, 205, 210, 213, 218, 219, 238, 240, 242, 243, 255, 203, 204, 211, 212, 214, 221, 222,
         223, 241, 244, 245, 246, 247, 248, 250, 251, 252, 253, 254, 2, 3, 4, 5, 6, 7, 8, 11, 12, 14, 15, 16, 17, 18,
         19, 20, 21, 23, 24, 25, 26, 27, 28, 29, 30, 31, 127, 220, 249, 10, 13, 22, 256];

   end Hpack_Tables;

   use Hpack_Tables;

   Largest_Integer : constant := 2 ** 28;

   function Entry_At (This : Decoder; Offset : Natural) return Table_Entry is
     (This.Entries (This.Newest - Entry_Position'Mod (Offset)))
      with Pre => Offset < This.Count;

   procedure Evict_Oldest (This : in out Decoder)
      with Pre => This.Count > 0, Post => This.Count = This.Count'Old - 1
   is
      Oldest : constant Table_Entry := Entry_At (This, This.Count - 1);
      Freed  : constant Natural := Oldest.Name_Length + Oldest.Value_Length + 32;
   begin
      This.Count := This.Count - 1;
      This.Size  := (if This.Count = 0 or else This.Size < Freed then 0 else This.Size - Freed);
   end Evict_Oldest;

   procedure Make_Room (This : in out Decoder; Needed : Natural) with Post => This.Count <= This.Count'Old is
   begin
      while This.Count > 0 and then This.Size > This.Max_Size - Natural'Min (Needed, This.Max_Size) loop
         pragma Loop_Invariant (This.Count <= This.Count'Loop_Entry);
         pragma Loop_Variant (Decreases => This.Count);
         Evict_Oldest (This);
      end loop;
      if This.Count = 0 then
         This.Size := 0;
      end if;
   end Make_Room;

   procedure Insert (This : in out Decoder; Name, Value : String) is
   begin
      if Name'Length > Table_Capacity or else Value'Length > Table_Capacity - Name'Length
        or else Name'Length + Value'Length + 32 > This.Max_Size
      then
         This.Count := 0;
         This.Size  := 0;
         return;
      end if;
      declare
         Needed : constant Table_Size := Name'Length + Value'Length + 32;
      begin
         Make_Room (This, Needed);
         if This.Count = Max_Entries then
            Evict_Oldest (This);
         end if;
         This.Newest := This.Newest + 1;
         This.Entries (This.Newest) :=
           (Start => This.Next_Byte, Name_Length => Name'Length, Value_Length => Value'Length);
         for Item of Name loop
            This.Bytes (This.Next_Byte) := Item;
            This.Next_Byte := This.Next_Byte + 1;
         end loop;
         for Item of Value loop
            This.Bytes (This.Next_Byte) := Item;
            This.Next_Byte := This.Next_Byte + 1;
         end loop;
         This.Count := This.Count + 1;
         This.Size  := Table_Size'Min (This.Size + Natural'Min (Needed, Table_Capacity - This.Size), Table_Capacity);
      end;
   end Insert;

   procedure Encode_Integer (Into : in out Buffer; Value : Natural; Prefix_Bits : Positive; Flags : Natural) is
      Limit : constant Natural := 2 ** Prefix_Bits - 1;
      Rest  : Natural;
   begin
      if Value < Limit then
         Append (Into, Character'Val ((Flags + Value) mod 256));
         return;
      end if;
      Append (Into, Character'Val ((Flags + Limit) mod 256));
      Rest := Value - Limit;
      while Rest >= 128 loop
         pragma Loop_Invariant (Valid (Into));
         pragma Loop_Variant (Decreases => Rest);
         Append (Into, Character'Val (Rest mod 128 + 128));
         Rest := Rest / 128;
      end loop;
      Append (Into, Character'Val (Rest));
   end Encode_Integer;

   procedure Encode_String (Into : in out Buffer; Text : String) with Pre => Valid (Into), Post => Valid (Into) is
   begin
      Encode_Integer (Into, Text'Length, 7, 0);
      Append (Into, Text);
   end Encode_String;

   function Static_Name (Index : Static_Index) return String is
     (Static_Text (Static_Entries (Index).Name_First .. Static_Entries (Index).Name_Last))
      with Pre => Static_Entries (Index).Name_First in Static_Text'Range
                  and then Static_Entries (Index).Name_Last in Static_Text'Range;

   procedure Encode_Status (Into : in out Buffer; Status : Status_Code) is
      Index : constant Natural :=
        (case Status is
            when 200 => 8, when 204 => 9, when 206 => 10, when 304 => 11, when 400 => 12, when 404 => 13,
            when 500 => 14, when others => 0);
   begin
      if Index > 0 then
         Encode_Integer (Into, Index, 7, 128);
      else
         Encode_Integer (Into, 8, 4, 0);
         Append (Into, Character'Val (3));
         Append (Into, Character'Val (Character'Pos ('0') + Natural (Status) / 100 mod 10));
         Append (Into, Character'Val (Character'Pos ('0') + Natural (Status) / 10 mod 10));
         Append (Into, Character'Val (Character'Pos ('0') + Natural (Status) mod 10));
      end if;
   end Encode_Status;

   procedure Encode_Field (Into : in out Buffer; Name, Value : String) is
      Index : Natural := 0;
   begin
      for Candidate in Static_Index loop
         if Static_Entries (Candidate).Name_First in Static_Text'Range
           and then Static_Entries (Candidate).Name_Last in Static_Text'Range
           and then Static_Name (Candidate) = Name
         then
            Index := Natural (Candidate);
            exit;
         end if;
      end loop;
      Encode_Integer (Into, Index, 4, 0);
      if Index = 0 then
         Encode_String (Into, Name);
      end if;
      Encode_String (Into, Value);
   end Encode_Field;

   function Position_Of (Code, First_Of_Length : Unsigned_32; Total, Start : Symbol) return Natural is
     (Start + Natural (Code - First_Of_Length))
      with Pre  => Code >= First_Of_Length and then Code - First_Of_Length < Unsigned_32 (Total),
           Post => Position_Of'Result <= 2 * Symbol'Last;

   procedure Decode_Huffman (Source : String; Text : in out String; Last : in out Natural; Result : out Outcome) is
      Code   : Unsigned_32 := 0;
      Length : Natural := 0;
   begin
      Result := Decoded;
      for Byte of Source loop
         pragma Loop_Invariant (Length < 30 and then Last in Last'Loop_Entry .. Text'Last);
         for Bit in reverse 0 .. 7 loop
            pragma Loop_Invariant
              (Length < 30 and then Last in Last'Loop_Entry .. Text'Last);
            Code   := Code * 2 + Unsigned_32 (Character'Pos (Byte) / 2 ** Bit mod 2);
            Length := Length + 1;
            if Length >= Code_Length'First
              and then Code >= Unsigned_32 (First_Code (Length))
              and then Code - Unsigned_32 (First_Code (Length)) < Unsigned_32 (Code_Count (Length))
            then
               declare
                  Position : constant Natural :=
                    Position_Of (Code, Unsigned_32 (First_Code (Length)), Code_Count (Length), First_Symbol (Length));
               begin
                  if Position > Symbol'Last or else By_Code (Position) = End_Of_String then
                     Result := Malformed;
                     return;
                  elsif Last = Text'Last then
                     Result := Too_Large;
                     return;
                  end if;
                  Last        := Last + 1;
                  Text (Last) := Character'Val (By_Code (Position));
                  Code        := 0;
                  Length      := 0;
               end;
            elsif Length = 30 then
               Result := Malformed;
               return;
            end if;
         end loop;
      end loop;
      if Length > 7 or else Code /= Shift_Left (1, Length) - 1 then
         Result := Malformed;
      end if;
   end Decode_Huffman;

   procedure Decode
     (This      : in out Decoder;
      Block     : String;
      Text      : out String;
      Text_Last : out Natural;
      Fields    : out Field_Array;
      Count     : out Natural;
      Result    : out Outcome)
   is
      Position : Natural := Block'First;
      Seen     : Boolean := False;

      procedure Read_Integer (Prefix_Bits : Positive; Value : out Natural; Valid : out Boolean)
         with Pre  => Prefix_Bits <= 8 and then Position in Block'Range and then Block'Last < Positive'Last,
              Post => Value <= Largest_Integer and then Position in Position'Old + 1 .. Block'Last + 1
      is
         Limit : constant Natural := 2 ** Prefix_Bits - 1;
         Scale : constant array (0 .. 3) of Natural := [1, 2 ** 7, 2 ** 14, 2 ** 21];
         Step  : Natural range 0 .. 3 := 0;
         Byte  : Natural;
      begin
         Value    := Character'Pos (Block (Position)) mod (Limit + 1);
         Position := Position + 1;
         Valid    := True;
         if Value < Limit then
            return;
         end if;
         loop
            pragma Loop_Invariant
              (Value <= Largest_Integer and then Position in Position'Loop_Entry .. Block'Last + 1);
            if Position > Block'Last then
               Valid := False;
               return;
            end if;
            Byte     := Character'Pos (Block (Position));
            Position := Position + 1;
            declare
               Fragment : constant Natural := Byte mod 128;
               Factor   : constant Natural := Scale (Step);
            begin
               pragma Assert (Fragment <= 127 and then Factor <= 2 ** 21);
               if Fragment * Factor > Largest_Integer - Value then
                  Valid := False;
                  return;
               end if;
               Value := Value + Fragment * Factor;
            end;
            exit when Byte < 128;
            if Step = 3 then
               Valid := False;
               return;
            end if;
            Step := Step + 1;
         end loop;
      end Read_Integer;

      procedure Read_String (Status : out Outcome)
         with Pre  => Position in Block'Range and then Block'Last < Positive'Last and then Text'First = 1
                      and then Text'Last < Positive'Last and then Text_Last <= Text'Last,
              Post => Text_Last in Text_Last'Old .. Text'Last and then Position in Position'Old + 1 .. Block'Last + 1
      is
         Huffman : constant Boolean := Character'Pos (Block (Position)) >= 128;
         Length  : Natural;
         Valid   : Boolean;
      begin
         Read_Integer (7, Length, Valid);
         if not Valid or else Length > Block'Last + 1 - Position then
            Status := Malformed;
            return;
         end if;
         declare
            First : constant Positive := Position;
            Last  : constant Natural := Position + Length - 1;
         begin
            Position := Position + Length;
            if Huffman then
               Decode_Huffman (Block (First .. Last), Text, Text_Last, Status);
            elsif Length > Text'Last - Text_Last then
               Status := Too_Large;
            else
               Text (Text_Last + 1 .. Text_Last + Length) := Block (First .. Last);
               Text_Last := Text_Last + Length;
               Status    := Decoded;
            end if;
         end;
      end Read_String;

      procedure Copy_Entry (Index : Positive; Value_Part : Boolean; Status : out Outcome)
         with Pre  => Text'First = 1 and then Text'Last < Positive'Last and then Text_Last <= Text'Last,
              Post => Text_Last in Text_Last'Old .. Text'Last
      is
      begin
         if Index <= Static_Size then
            declare
               Item  : constant Static_Entry := Static_Entries (Static_Index (Index));
               First : constant Natural := (if Value_Part then Item.Value_First else Item.Name_First);
               Last  : constant Natural := (if Value_Part then Item.Value_Last else Item.Name_Last);
            begin
               if Last < First then
                  Status := Decoded;
               elsif First not in Static_Text'Range or else Last not in Static_Text'Range then
                  Status := Malformed;
               elsif Last - First + 1 > Text'Last - Text_Last then
                  Status := Too_Large;
               else
                  Text (Text_Last + 1 .. Text_Last + (Last - First + 1)) := Static_Text (First .. Last);
                  Text_Last := Text_Last + (Last - First + 1);
                  Status    := Decoded;
               end if;
            end;
         elsif Index - Static_Size > This.Count then
            Status := Malformed;
         else
            declare
               Item   : constant Table_Entry := Entry_At (This, Index - Static_Size - 1);
               Start  : constant Ring_Position :=
                 (if Value_Part then Item.Start + Ring_Position'Mod (Item.Name_Length) else Item.Start);
               Length : constant Table_Size := (if Value_Part then Item.Value_Length else Item.Name_Length);
            begin
               if Length > Text'Last - Text_Last then
                  Status := Too_Large;
                  return;
               end if;
               for Offset in 0 .. Length - 1 loop
                  pragma Loop_Invariant (Text_Last = Text_Last'Loop_Entry + Offset);
                  Text_Last := Text_Last + 1;
                  Text (Text_Last) := This.Bytes (Start + Ring_Position'Mod (Offset));
               end loop;
               Status := Decoded;
            end;
         end if;
      end Copy_Entry;

      Prefix  : Natural;
      Index   : Natural;
      Valid   : Boolean;
      Current : Field;
   begin
      Text      := [others => ' '];
      Text_Last := 0;
      Fields    := [others => (others => <>)];
      Count     := 0;
      Result    := Decoded;
      while Position in Block'Range loop
         pragma Loop_Invariant
           (Text_Last <= Text'Last and then Count <= Fields'Last
            and then (for all Item in 1 .. Count => Within (Fields (Item), Text_Last)));
         pragma Loop_Variant (Increases => Position);
         Prefix := Character'Pos (Block (Position));

         if Prefix in 32 .. 63 then
            Read_Integer (5, Index, Valid);
            if Seen or else not Valid or else Index > Table_Capacity then
               Result := Malformed;
               return;
            end if;
            This.Max_Size := Index;
            Make_Room (This, 0);
         else
            if Count = Fields'Last then
               Result := Too_Large;
               return;
            end if;
            Seen := True;
            Read_Integer ((if Prefix >= 128 then 7 elsif Prefix >= 64 then 6 else 4), Index, Valid);
            if not Valid or else (Prefix >= 128 and then Index = 0) then
               Result := Malformed;
               return;
            end if;

            Current.Name_First := Text_Last + 1;
            if Index > 0 then
               Copy_Entry (Index, Value_Part => False, Status => Result);
            elsif Position > Block'Last then
               Result := Malformed;
            else
               Read_String (Result);
            end if;
            if Result /= Decoded then
               return;
            end if;
            Current.Name_Last := Text_Last;

            Current.Value_First := Text_Last + 1;
            if Prefix >= 128 then
               Copy_Entry (Index, Value_Part => True, Status => Result);
            elsif Position > Block'Last then
               Result := Malformed;
            else
               Read_String (Result);
            end if;
            if Result /= Decoded then
               return;
            end if;
            Current.Value_Last := Text_Last;

            Count := Count + 1;
            Fields (Count) := Current;
            if Prefix in 64 .. 127 then
               Insert (This, Text (Current.Name_First .. Current.Name_Last),
                       Text (Current.Value_First .. Current.Value_Last));
            end if;
         end if;
      end loop;
   end Decode;

end Hpack;
