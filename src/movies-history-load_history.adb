separate (Movies.History)
procedure Load_History (Item : in out Store; Data : String) is
   use Jsonlib.Documents;
   D : Document;
   E : Jsonlib.Errors.Error_Info;
   Entries, Older : Node;
   Extra : Natural := 0;
begin
   Jsonlib.Parsers.Parse (Data, D, E, (Max_Depth => 5, Max_Length => 4_194_304, others => <>));
   if Jsonlib.Errors.Failed (E) or else D.As_Integer (D.Member (D.Root, "schema")) /= 1 then
      return;
   end if;
   Entries := D.Member (D.Root, "recent");
   if D.Kind (Entries) /= Array_Value or else D.Length (Entries) > 50 then
      return;
   end if;
   if D.Has_Member (D.Root, "resume") then
      Older := D.Member (D.Root, "resume");
      if D.Kind (Older) /= Array_Value or else D.Length (Older) > Resume_Limit - D.Length (Entries) then
         return;
      end if;
      Extra := D.Length (Older);
   else
      Older := Entries;
   end if;
   Item.Visible := D.Length (Entries);
   for I in 1 .. Item.Visible + Extra loop
      declare
         Obj : constant Node := (if I <= Item.Visible then D.Element (Entries, I)
                                 else D.Element (Older, I - Item.Visible));
         Path : constant String := D.As_String (D.Member (Obj, "path"));
         Signature : constant String := D.As_String (D.Member (Obj, "revision"));
         PTS : constant Videolib.Tick := Videolib.Tick (D.As_Integer (D.Member (Obj, "ns")));
         function Optional (Key : String) return Long_Long_Integer is
           (if D.Has_Member (Obj, Key) then D.As_Integer (D.Member (Obj, Key)) else 0);
         function Track (Key : String) return Videolib.Track_Id is (Videolib.Track_Id (Optional (Key)));
      begin
         if Path'Length not in 1 .. 4_096 or Signature'Length not in 1 .. 256 or PTS < 0 then
            return;
         end if;
         Item.Records.Append (Bookmark'(To_Unbounded_String (Path), To_Unbounded_String (Signature),
                                        (PTS > 0, PTS), Track ("video"), Track ("audio"),
                                        Track ("subtitle"), Optional ("saved_at")));
      end;
   end loop;
   Item.History_OK := True;
exception
   when Constraint_Error | Kind_Error => Item.History_OK := False;
end Load_History;
