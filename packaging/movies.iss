[Setup]
AppId=org.movies.localplayer
AppName=Movies
SetupIconFile=movies.ico
AppVersion={#AppVersion}
VersionInfoVersion={#NumericVersion}
DefaultDirName={localappdata}\Programs\Movies
PrivilegesRequired=lowest
ChangesAssociations=yes
OutputDir={#OutputDir}
OutputBaseFilename={#OutputName}
UninstallDisplayIcon={app}\bin\movies.exe

[Files]
Source: "{#SourceDir}\*"; DestDir: "{app}"; Flags: recursesubdirs ignoreversion

[Icons]
Name: "{autoprograms}\Movies"; Filename: "{app}\bin\movies.exe"

[Registry]
Root: HKCU; Subkey: "Software\Classes\Movies.Video"; ValueType: string; ValueData: "Movies"; Flags: uninsdeletekey
Root: HKCU; Subkey: "Software\Classes\Movies.Video\shell\open\command"; ValueType: string; ValueData: """{app}\bin\movies.exe"" -- ""%1"""
Root: HKCU; Subkey: "Software\Classes\.mkv\OpenWithProgids"; ValueType: none; ValueName: "Movies.Video"; Flags: uninsdeletevalue
Root: HKCU; Subkey: "Software\Classes\.mp4\OpenWithProgids"; ValueType: none; ValueName: "Movies.Video"; Flags: uninsdeletevalue
Root: HKCU; Subkey: "Software\Classes\.webm\OpenWithProgids"; ValueType: none; ValueName: "Movies.Video"; Flags: uninsdeletevalue
Root: HKCU; Subkey: "Software\Classes\.avi\OpenWithProgids"; ValueType: none; ValueName: "Movies.Video"; Flags: uninsdeletevalue
Root: HKCU; Subkey: "Software\Classes\.mov\OpenWithProgids"; ValueType: none; ValueName: "Movies.Video"; Flags: uninsdeletevalue
Root: HKCU; Subkey: "Software\Classes\.gif\OpenWithProgids"; ValueType: none; ValueName: "Movies.Video"; Flags: uninsdeletevalue
