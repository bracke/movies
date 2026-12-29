separate (Package_Release)
procedure Archive (Host_OS : String) is
   Stem : constant String := "movies-" & Version & "-" & Host_OS & "-" & Machine;
   Prefix : constant String := D.Full_Name (Destination) & "/" & Stem;
   Mount : constant String := D.Full_Name (Output) & "/volume";
begin
   if Host_OS = "windows" then
      Run ("Windows ZIP", Output, Locate_Command ("7z"),
           Arguments ([+"a", +"-tzip", +(Prefix & ".zip"), +D.Simple_Name (Base)]));
      Run ("verify ZIP", ".", Locate_Command ("7z"), Arguments ([+"t", +(Prefix & ".zip")]));
   elsif Host_OS = "macos" then
      --  Archive the complete bundle, including the rewritten framework paths and MoltenVK.
      D.Create_Directory (Mount);
      Run ("mount Movies image", ".", "/usr/bin/hdiutil",
           Arguments ([+"attach", +"-readonly", +"-nobrowse", +"-mountpoint", +Mount,
                       +(Destination & "/movies-" & Version & "-" & Mac_Platform & ".dmg")]));
      begin
         Run ("bundle smoke", Mount, Mount & "/Movies.app/Contents/MacOS/movies",
              Arguments ([+"--headless-smoke"]));
         Run ("macOS archive", Mount, "/usr/bin/tar", Arguments ([+"-czf", +(Prefix & ".tar.gz"), +"Movies.app"]));
      exception
         when others =>
            --  AQ: Release the read-only disk image before propagating a failed smoke or archive.
            Run ("detach Movies image", ".", "/usr/bin/hdiutil", Arguments ([+"detach", +Mount]));
            raise;
      end;
      Run ("detach Movies image", ".", "/usr/bin/hdiutil", Arguments ([+"detach", +Mount]));
   else
      Run ("Linux archive", Output, Locate_Command ("tar"),
           Arguments ([+"-czf", +(Prefix & ".tar.gz"), +D.Simple_Name (Base)]));
   end if;
end Archive;
