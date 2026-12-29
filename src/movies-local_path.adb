--  Check local path syntax without opening the file or resolving symbolic links.
--  @param Value Candidate UTF-8 path, measured in bytes.
--  @return True for 1 to 4,096 bytes without ASCII controls, URL syntax or a network path prefix.

with Ada.Strings.Fixed;
with Guikit.Utf8;

function Movies.Local_Path (Value : String) return Boolean is
begin
   return (Value'Length in 1 .. 4_096 and then Guikit.Utf8.Is_Valid (Value)
      and then (for all C of Value => C >= ' ' and C /= ASCII.DEL)
      and then Ada.Strings.Fixed.Index (Value, "://") = 0
      and then Ada.Strings.Fixed.Index (Value, "//") /= Value'First
      and then Ada.Strings.Fixed.Index (Value, "\\") /= Value'First);
end Movies.Local_Path;
