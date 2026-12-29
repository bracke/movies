--  Catalogue access on the application thread.
with Videolib;

package Movies.Localization is
   --  Choose system, English, Danish or German.
   --  @param Choice Index in the language setting.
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
