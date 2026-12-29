--  Single Guikit window and the matching display-independent draw probe.
with Ada.Containers.Indefinite_Vectors;

package Movies.GUI is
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
   --  @param Live Exit after a frame with device output or timeout.
   --  @param Allow_Resume Apply matching saved positions on open.
   --  @return Skip if the window system cannot start.
   function Run (Paths : Files.Vector; Hold, Live, Allow_Resume : Boolean) return Outcome;
   --  Run a fixed-size 25 fps synthetic audiovisual fixture through the real presenter.
   --  @param Path A local file from soak_fixture.
   --  @param Frames Expected number of 40 ms frames.
   --  @return Pass only for a complete presentation and quiescent renderer.
   function Measure (Path : String; Frames : Positive) return Outcome;

   --  Decode one local file and build Guikit submissions at three sizes.
   --  @param Path Input name.
   --  @return Skip when no usable font is available, Fail on media or batch errors.
   function Probe (Path : String) return Outcome;
end Movies.GUI;
