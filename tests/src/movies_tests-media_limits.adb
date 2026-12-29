separate (Movies_Tests)
procedure Media_Limits (T : in out Context) is
   pragma Unreferenced (T);
   package Sub renames Videolib.Subtitles;
   use type Hostkit.Fs.Delete_Tree_Outcome;
   Folder : constant String := Hostkit.Fs.Create_Temporary_Directory ("movies-input");
   Path : constant String := Hostkit.Fs.Join (Folder, "probe");
   File : Ada.Text_IO.File_Type;
   Status : Videolib.Status_Code;
   Cues : Sub.Cue_Track;
   LF : constant Character := ASCII.LF;
   Timing : constant String := "1" & LF & "00:00:00,000 --> 00:00:01,000" & LF;
   procedure Write (Content : String) is
   begin
      Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, Path);
      Ada.Text_IO.Put_Line (File, Content);
      Ada.Text_IO.Close (File);
   end Write;
   procedure Reject (Header : String; Expected : Videolib.Status_Code) is
      S : Snapshot;
      Track : Videolib.Track_Id;
      Image : Imagelib.Image;
   begin
      Write (Header);
      Movies.Media.Prepare (Path, S, Track, Image);
      Assert (S.Error = Expected and not S.Has_Frame and S.State = Failed,
              "bad media " & S.Error'Image & " expected " & Expected'Image);
   end Reject;
   procedure Parse (Content : String; Expected : Videolib.Status_Code) is
   begin
      Write (Content);
      Sub.Parse_File (Path, Sub.SRT, Cues, Status, Bounds => Movies.Media.Bounds);
      Assert (Status = Expected, "subtitle " & Status'Image & " expected " & Expected'Image);
      if Expected /= Videolib.Ok then
         Assert (Sub.Length (Cues) = 0, "partial cues escaped");
      end if;
   end Parse;
begin
   Reject ("YUV4MPEG2 W32 H24 F25:1 C420jpeg" & LF & "FRAME" & LF & "partial", Videolib.Truncated);
   Reject ("YUV4MPEG2 W0 H24 F25:1 C420jpeg", Videolib.Malformed);
   Reject ("YUV4MPEG2 W8192 H8192 F25:1 C420jpeg", Videolib.Over_Limit);
   Reject ("YUV4MPEG2 W32 H24 F25:1 Cunknown", Videolib.Unsupported_Profile);
   Reject ("GIF89a", Videolib.Truncated);
   Reject ("RIFF", Videolib.Unknown_Format);
   Parse (Timing & "first" & LF & LF & "2" & LF & "00:00:00,500 --> 00:00:02,000" & LF &
          "<b>second</b>", Videolib.Ok);
   Assert (Natural (Sub.Active (Cues, 499_999_999).Length) = 1 and
           Natural (Sub.Active (Cues, 500_000_000).Length) = 2 and
           Natural (Sub.Active (Cues, 1_000_000_000).Length) = 1 and
           Sub.Active (Cues, 2_000_000_000).Is_Empty, "half-open overlapping cues");
   Assert (Sub.Element (Cues, 2).Text = "second", "strip markup");
   declare
      Painter : Sub.Drawing.Painter;
      Prefix : constant String := "Æøå Grüße שלום مرحبا";
      Long : constant String := Prefix & String'[1 .. 4_000 => 'x'];
   begin
      Parse (Timing & "<blink>" & Long & "</blink>", Videolib.Ok);
      Assert (Sub.Element (Cues, 1).Text = Long, "unsupported styling stripped");
      Painter.Use_Script (Sub.Scripts.From_Cues (Cues, Sub.SRT));
      Assert (Painter.Active_Text (0, 4_096) = Long, "long mixed direction caption");
      Assert (Painter.Active_Text (0, 1) = "" and Painter.Active_Text (0, 3) = "Æ",
              "do not split a UTF-8 character");
      Assert (Painter.Active_Text (1_000_000_000, 4_096) = "", "cue expires at end");
   end;
   Parse (Timing & "https://example.invalid/", Videolib.Ok);
   Assert (Sub.Element (Cues, 1).Text = "https://example.invalid/", "link remains inert text");
   Parse ("1" & LF & "00:00:02,000 --> 00:00:01,000" & LF & "backwards", Videolib.Malformed);
   Parse ("1" & LF & "00:00:00,000 --> 99999999999999999:00:00,000" & LF & "huge", Videolib.Malformed);
   Parse (Timing & String'[1 .. 16_385 => 'a'], Videolib.Over_Limit);
   Assert (Hostkit.Fs.Delete_Tree_No_Follow (Folder) = Hostkit.Fs.Tree_Deleted, "cleanup");
exception
   when others =>  --  AQ: audited exception boundary, clean up test files and propagate
      if Ada.Text_IO.Is_Open (File) then
         Ada.Text_IO.Close (File);
      end if;
      if Ada.Directories.Exists (Folder) then
         Assert (Hostkit.Fs.Delete_Tree_No_Follow (Folder) = Hostkit.Fs.Tree_Deleted, "failure cleanup");
      end if;
      raise;
end Media_Limits;
