with Hostkit.Host;
with Movies.Settings;
pragma Elaborate (Movies.Settings);
with Hostkit.Resources;
with Messages.Arguments;
with Messages.Program_Locale;
with Messages.Result;
with Messages.Runtime;

package body Movies.Localization is
   Catalog : Messages.Runtime.Instance;
   use type Settings.Language;
   System_Language : constant Settings.Language :=
     Settings.Identify (Messages.Program_Locale.Detected (Hostkit.Host.Native_Locale));
   Preferred : Settings.Language := Settings.Automatic with Atomic;
   function Current return Settings.Language is
      Choice : constant Settings.Language := Preferred;
   begin
      return (if Choice /= Settings.Automatic then Choice
              elsif System_Language /= Settings.Automatic then System_Language else Settings.English);
   end Current;
   function Right_To_Left return Boolean is
     (Current in Settings.Arabic | Settings.Persian | Settings.Hebrew | Settings.Urdu | Settings.Yiddish);
   procedure Select_Locale (Choice : Natural) is
   begin
      Preferred := Settings.Language'Val (Choice);
   end Select_Locale;
   function Text (Key : String) return String is
      use type Messages.Result.Render_Status;
      Args : Messages.Arguments.Arguments;
      Value : constant Messages.Result.Render_Result := Messages.Runtime.Render
        (Catalog, Settings.Language_Code (Current), Key, Args);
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
