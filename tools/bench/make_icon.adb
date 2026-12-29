with Ada.Streams.Stream_IO;
with Imagelib.Encoding;

--  Rebuild the Windows and macOS resources from the same artwork as the window.
procedure Make_Icon is
   use Ada.Streams;
   package IO renames Stream_IO;
   Source, Target : IO.File_Type;
begin
   IO.Open (Source, IO.In_File, "share/icons/hicolor/scalable/apps/org.movies.localplayer.svg");
   declare
      SVG : Stream_Element_Array (1 .. Stream_Element_Offset (IO.Size (Source)));
      Last : Stream_Element_Offset;
   begin
      IO.Read (Source, SVG, Last);
      IO.Close (Source);
      declare
         Icon : constant Stream_Element_Array := Imagelib.Encoding.Mac_Icon (SVG (1 .. Last));
      begin
         IO.Create (Target, IO.Out_File, "packaging/movies.icns");
         IO.Write (Target, Icon);
         IO.Close (Target);
      end;
      declare
         Icon : constant Stream_Element_Array := Imagelib.Encoding.Windows_Icon (SVG (1 .. Last));
      begin
         IO.Create (Target, IO.Out_File, "packaging/movies.ico");
         IO.Write (Target, Icon);
         IO.Close (Target);
      end;
   end;
end Make_Icon;
