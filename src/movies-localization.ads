--  @summary
--  Catalogue messages and localized diagnostics.

with Videolib;

package Movies.Localization is
   --  Resolve messages on the application thread using the catalogue beside the executable.
   --  Locale changes affect subsequent lookups. A missing translation falls back to the catalogue key.

   --  Choose system, English, Danish or German.
   --  @param Choice Zero for the system locale, one for English, two for Danish or three for German.
   --  @exception Constraint_Error Raised when Choice exceeds three.
   procedure Select_Locale (Choice : Natural);
   --  Return localized text or the stable key if the resource is missing.
   --  @param Key Catalogue identifier.
   --  @return Display text.
   function Text (Key : String) return String;
   --  Map a player status to localized advice.
   --  @param Code Stable engine status.
   --  @return Localized advice with a locale-independent diagnostic identifier.
   function Diagnostic (Code : Videolib.Status_Code) return String;
end Movies.Localization;
