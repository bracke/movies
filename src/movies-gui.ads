--  @summary
--  Window management and graphical verification.

with Ada.Containers.Indefinite_Vectors;

package Movies.GUI is
   --  Run the Guikit event loop on the application thread. The session owns the controller and rendering
   --  resources until shutdown. Run and Measure use a window. Probe builds draw submissions without one.
   --  Pass, Fail and Skip distinguish success, failed checks and unavailable services.

   --  Ordered local paths from the command line.
   package Files is new Ada.Containers.Indefinite_Vectors (Positive, String);
   --  Window or probe result.
   --  @enum Pass Requested check completed.
   --  @enum Fail Operation failed.
   --  @enum Skip Required display service unavailable.
   type Outcome is (Pass, Fail, Skip);
   --  Present the queue. Live smoke requires a real window, frame and audio.
   --  @param Paths Up to 1,000 ordered local names.
   --  @param Hold Prepare the first frame without starting sound.
   --  @param Live Run the live device, readback and resize checks at an initial 480 by 320 logical pixels.
   --  @param Allow_Resume Apply matching saved positions on open.
   --  @param Incoming Local transfer identifier for a detached tab.
   --  @return Pass on success, Fail on a failed probe or Skip if the window system cannot start.
   function Run (Paths : Files.Vector; Hold, Live, Allow_Resume : Boolean;
                 Incoming : String := "") return Outcome;
   --  Run a fixed-size 25 fps synthetic audiovisual fixture through the real presenter.
   --  @param Path A local file from soak_fixture.
   --  @param Frames Expected number of 40 ms frames, 75 for the short fixture or 45,000 for the sustained run.
   --  @return Pass only for a complete presentation and quiescent renderer.
   function Measure (Path : String; Frames : Positive) return Outcome;

   --  Decode one local file and build Guikit submissions at three sizes.
   --  @param Path Input name.
   --  @return Skip when no usable font is available, Fail on media or batch errors.
   function Probe (Path : String) return Outcome;
end Movies.GUI;
