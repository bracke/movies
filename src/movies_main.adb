--  Process options before constructing a window or opening a sound device.

with Hostkit.Process;
with Movies.Playback;
with Ada.Command_Line; use Ada.Command_Line;
with Ada.Text_IO; use Ada.Text_IO;
with Movies.Commands;
with Movies.GUI; use Movies.GUI;
with Movies.Localization; use Movies.Localization;
with Videolib.Capabilities;

procedure Movies_Main is
   --  Run the player or a command line probe.

   Paths : Files.Vector;
   Hold, Literal : Boolean := False;
   Allow_Resume : Boolean := True;
   Mode : Outcome;
   Restore : constant String := "--restore-window=";
   Transfer : constant String := "--receive-tab=";
   type Operation is (Window, Headless, Audio, Live);
   Op : Operation := Window;

   procedure Usage is
   begin
      Put_Line (Standard_Error, Text ("help"));
      Set_Exit_Status (Failure);
   end Usage;

   procedure Report (Result : Outcome) is
   begin
      Put_Line (Result'Image);
      Set_Exit_Status (case Result is when Pass => Success, when Fail => Failure, when Skip => 77);
   end Report;

   procedure Formats is
   begin
      for Container in Videolib.Container_Kind loop
         for Codec in Videolib.Codec_Id loop
            if Videolib.Capabilities.Is_Supported (Container, Codec) then
               Put_Line (Container'Image & " | " & Codec'Image & " | " &
                         Videolib.Capabilities.Verified_Profile (Container, Codec));
            end if;
         end loop;
      end loop;
   end Formats;
begin
   for I in 1 .. Argument_Count loop
      declare
         A : constant String := Argument (I);
      begin
         if not Literal and then A'Length > 0 and then A (A'First) = '-' then
            if A = "--" then
               Literal := True;
            elsif A = "--help" and Argument_Count = 1 then
               Put_Line (Text ("help"));
               Put_Line (Text ("keys"));
               return;
            elsif A = "--homepage" and Argument_Count = 1 then
               if not Hostkit.Process.Open_Native ("https://github.com/bracke/movies") then
                  Put_Line (Standard_Error, Text ("homepage.error"));
                  Set_Exit_Status (Failure);
               end if;
               return;
            elsif A = "--version" and Argument_Count = 1 then
               Put_Line (Text ("title") & " " & Movies.Version);
               return;
            elsif A = "--formats" and Argument_Count = 1 then
               Formats;
               return;
            elsif A = "--headless-smoke" and Argument_Count = 1 then
               Report (if Movies.Commands.Smoke then Pass else Fail);
               return;
            elsif Argument_Count = 1 and then A'Length in Restore'Length + 1 .. Restore'Length + 2
              and then A (1 .. Restore'Length) = Restore
              and then (for all Ch of A (Restore'Length + 1 .. A'Last) => Ch in '0' .. '9')
              and then Natural'Value (A (Restore'Length + 1 .. A'Last)) in 1 .. 16
            then
               Mode := Run (Paths, True, False, True, "W" & A (Restore'Length + 1 .. A'Last));
               if Mode /= Pass then
                  Set_Exit_Status (Failure);
               end if;
               return;
            elsif Argument_Count = 1 and then A'Length in Transfer'Length + 1 .. 80
              and then A (1 .. Transfer'Length) = Transfer
              and then (for all Ch of A (Transfer'Length + 1 .. A'Last) => Ch in '0' .. '9' | '-')
            then
               Mode := Run (Paths, True, False, False, A (Transfer'Length + 1 .. A'Last));
               if Mode /= Pass then
                  Set_Exit_Status (Failure);
               end if;
               return;
            elsif A = "--paused" then
               Hold := True;
            elsif A = "--no-resume" then
               Allow_Resume := False;
            elsif A = "--headless-gui" and Op = Window then
               Op := Headless;
            elsif A = "--audio-smoke" and Op = Window then
               Op := Audio;
            elsif A = "--live-smoke" and Op = Window then
               Op := Live;
            else
               Usage;
               return;
            end if;
         elsif A'Length not in 1 .. 4_096 or Paths.Last_Index = 1_000 then
            Usage;
            return;
         else
            Paths.Append (A);
         end if;
      end;
   end loop;
   if Op /= Window and then (Paths.Last_Index /= 1 or Hold) then
      Usage;
   elsif Op = Audio then
      Report (if Movies.Playback.Audio_Probe (Paths.First_Element) then Pass else Fail);
   elsif Op = Headless then
      Report (Probe (Paths.First_Element));
   else
      Mode := Run (Paths, Hold, Op = Live, Allow_Resume);
      if Op = Live then
         Report (Mode);
      elsif Mode /= Pass then
         Put_Line (Standard_Error, Text ("window"));
         Set_Exit_Status (Failure);
      end if;
   end if;
end Movies_Main;
