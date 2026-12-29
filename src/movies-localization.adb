with Hostkit.Host;
with Hostkit.Resources;
with Messages.Arguments;
with Messages.Program_Locale;
with Messages.Result;
with Messages.Runtime;

package body Movies.Localization is
   Catalog : Messages.Runtime.Instance;
   Locale : constant String := Messages.Program_Locale.Detected (Hostkit.Host.Native_Locale);
   Preferred : Natural range 0 .. 3 := 0 with Atomic;
   procedure Select_Locale (Choice : Natural) is
   begin
      Preferred := Choice;
   end Select_Locale;
   function Text (Key : String) return String is
      use type Messages.Result.Render_Status;
      Args : Messages.Arguments.Arguments;
      Value : constant Messages.Result.Render_Result := Messages.Runtime.Render
        (Catalog, (case Preferred is when 1 => "en", when 2 => "da", when 3 => "de", when others => Locale),
         Key, Args);
   begin
      return (if Value.Status = Messages.Result.Success then Messages.Result.Output_Text (Value.Text) else Key);
   end Text;

   function Diagnostic (Code : Videolib.Status_Code) return String is
      use Videolib;
      Key : constant String :=
        (case Code is
            when Unsupported_Status => "error.media",
            when Damage_Status => "error.damaged",
            when Over_Limit | Out_Of_Memory => "error.limit",
            when Unreadable | Io_Error => "error.io",
            when Not_Seekable | Timestamp_Unavailable | End_Of_Stream => "error.seek",
            when Cancelled => "error.cancel",
            when Timed_Out => "error.timeout",
            when others => "error.state");
   begin
      return Code'Image & "  " & Text (Key);
   end Diagnostic;
begin
   Messages.Runtime.Initialize (Catalog, Hostkit.Resources.Beside_Executable ("share/catalogs/movies.catalog"));
end Movies.Localization;
