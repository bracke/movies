--  @summary
--  Catalogue messages and localized diagnostics.

with Videolib;

package Movies.Localization is
   --  Resolve messages on the application thread using the catalogue beside the executable.
   --  Locale changes affect subsequent lookups. A missing translation falls back to the catalogue key.

   --  Choose the system locale or an explicit interface language.
   --  @param Choice Zero for the system locale or the position in Movies.Settings.Language.
   --  @exception Constraint_Error Raised when Choice exceeds the last language index.
   procedure Select_Locale (Choice : Natural);
   --  Determine the reading direction of the selected interface language.
   --  @return True for Arabic, Persian, Hebrew, Urdu and Yiddish.
   function Right_To_Left return Boolean;
   --  Return localized text or the stable key if the resource is missing.
   --  @param Key Catalogue identifier.
   --  @return Display text.
   function Text (Key : String) return String;
   --  Map a player status to localized advice.
   --  @param Code Stable engine status.
   --  @return Localized advice with a locale-independent diagnostic identifier.
   function Diagnostic (Code : Videolib.Status_Code) return String;
end Movies.Localization;
