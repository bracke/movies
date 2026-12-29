--  File boundary and immutable presentation data.
with Ada.Strings.Unbounded;
with Guikit.Shared_Bytes;
with Imagelib;
with Movies.Commands;
with Movies.Settings;
with Videolib.Frames;
with Videolib.Limits;
with Videolib.Rendering;

package Movies.Media is
   --  Limits shared by inspection and playback.
   Bounds : constant Videolib.Limits.Limit_Set :=
     (Regular_Only => True, Max_Frame_Pixels => 8_388_608, Max_Output_Queue_Frames => 32,
      Max_Metadata_Bytes => 1_048_576, Max_Subtitle_Bytes => 4_194_304, others => <>);
   --  Build the engine limits for a new session.
   --  @param Prefs Validated user reductions.
   --  @return Limits capped at the application defaults.
   function Budget (Prefs : Settings.Values) return Videolib.Limits.Limit_Set;
   --  Aspect preserving frame conversion settings.
   Options : constant Videolib.Rendering.Render_Options :=
     (Mode => Videolib.Rendering.Fit_Within, Width => 8_192, Height => 8_192, others => <>);
   --  Immutable RGBA buffer shared with the renderer.
   --  @field Width Pixels across.
   --  @field Height Pixels down.
   --  @field Pixels Packed image data.
   type Picture is record
      Width, Height : Natural := 0;
      Pixels : Guikit.Shared_Bytes.Bytes;
   end record;
   --  Render directly into a new immutable presentation buffer under Bounds.
   --  @param Frame Retained source from the player.
   --  @param Result Empty on failure. Owns the RGBA bytes on success.
   --  @param Status Geometry, resource or renderer status.
   procedure Present (Frame : Videolib.Frames.Frame; Result : out Picture; Status : out Videolib.Status_Code)
     with Pre => not Videolib.Frames.Is_Null (Frame);
   --  Reject URLs, nonregular files, oversized paths and final links.
   --  @param Path Name to check.
   --  @return True if Hostkit opens a regular file.
   function Regular (Path : String) return Boolean;
   --  Inspect and decode the first frame under Bounds before replacing playback.
   --  @param Path Source name.
   --  @param S Candidate status including any failure.
   --  @param Track First embedded text track or No_Track.
   --  @param Image Owned first frame on success.
   --  @param Token Cooperative cancellation for inspection and decoding.
   --  @param Budget_Set Limits for both inspection and initial decoding.
   procedure Prepare
     (Path : String; S : out Commands.Snapshot; Track : out Videolib.Track_Id; Image : out Imagelib.Image;
      Token : Videolib.Limits.Cancellation_Token := Videolib.Limits.No_Token;
      Budget_Set : Videolib.Limits.Limit_Set := Bounds);
   --  Position a temporary silent navigator at an adjacent frame while paused.
   --  @param Path Current local source.
   --  @param Current Last presented timestamp.
   --  @param Forward True for next, false for previous.
   --  @param Actual Timestamp of the frame returned.
   --  @param Image Owned display pixels on success.
   --  @param Status Upstream result, including stream boundaries.
   --  @param Budget_Set Active media limits.
   procedure Step
     (Path : String; Current : Videolib.Tick; Forward : Boolean; Actual : out Commands.Time;
      Image : out Imagelib.Image; Status : out Videolib.Status_Code;
      Budget_Set : Videolib.Limits.Limit_Set := Bounds);
   --  Copy a fitted RGBA image into a shareable Guikit frame.
   --  @param Image Straight RGBA from Videolib.
   --  @param Turns Clockwise quarter turns after aspect and orientation correction.
   --  @return Retained frame independent of the source.
   function Share (Image : Imagelib.Image; Turns : Natural := 0) return Picture
     with Pre => Turns <= 3 and Image.Width in 1 .. 8_192 and Image.Height in 1 .. 8_192
       and Image.Width * Image.Height <= 8_388_608;
   --  Inspect a possible PNG replacement without following a final link.
   --  @param Path User-selected destination.
   --  @return Revision to confirm or an empty string for ineligible files.
   function PNG_Revision (Path : String) return Ada.Strings.Unbounded.Unbounded_String;
   --  Publish exclusively, optionally replacing the exact PNG confirmed by the user.
   --  @param Path Explicit local destination.
   --  @param Image Display pixels without UI.
   --  @param Confirmed Expected PNG revision or empty for a new file.
   --  @return Ok after write, sync, close and publication.
   function Save
     (Path : String; Image : Imagelib.Image;
      Confirmed : Ada.Strings.Unbounded.Unbounded_String := Ada.Strings.Unbounded.Null_Unbounded_String)
      return Videolib.Status_Code;
end Movies.Media;
