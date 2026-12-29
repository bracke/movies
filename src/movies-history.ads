--  @summary
--  Private preferences, recent files and resume positions.

with Ada.Finalization;
with Ada.Strings.Unbounded;
with Hostkit.Metadata;
with Movies.Commands;
with Movies.Settings;
with Videolib;
private with Ada.Containers.Vectors;
private with Hostkit.Locks;

package Movies.History is
   --  Initialize one store per controller. The writer holds its exclusive lock until finalization.
   --  Check ownership before publishing desktop history and inspect each write result. Recording needs
   --  consent. A path and its revision identify a bookmark. At most 50 recent paths are visible among
   --  the 500 retained positions. Settings and history reads are limited to 1 MiB and 4 MiB respectively.

   --  Maximum number of distinct resume records, including recent movies.
   Resume_Limit : constant := 500;
   --  State and writer lock for a single controller.
   type Store is limited private;
   --  Stored path or revision token.
   subtype Name is Ada.Strings.Unbounded.Unbounded_String;
   --  Bounded private documents shared by window and tab management.
   --  @enum Workspace Saved queues, only with recording and restoration enabled.
   --  @enum Location Window bounds and current transfer identifier.
   --  @enum Offer A single outgoing tab.
   type Tab_Document is (Workspace, Location, Offer);
   --  Read a bounded document without following links.
   --  @param Folder Private directory holding this document.
   --  @param Kind Document to read.
   --  @return Contents or an empty string when unavailable.
   function Fetch (Folder : String; Kind : Tab_Document) return Name;
   --  Replace a document under its writer lock or remove it when empty.
   --  @param Item Owner of the directory.
   --  @param Kind Document to publish.
   --  @param Data Contents to save.
   --  @return True on successful publication or deletion.
   function Publish (Item : Store; Kind : Tab_Document; Data : Name) return Boolean;
   --  Locate the private application state directory.
   --  @return Private application directory or empty if unavailable.
   function Directory return String;
   --  Acquire the writer lock for the lifetime of a new Store.
   --  @param Item Fresh store, disabled if storage cannot be secured.
   --  @param Folder Private configuration directory.
   procedure Initialize (Item : in out Store; Folder : String);
   --  Check whether this controller can write shared state.
   --  @param Item Open store.
   --  @return True for the instance holding the exclusive history lock.
   function Owns_History (Item : Store) return Boolean;
   --  Read current recording consent.
   --  @param Item Open store.
   --  @return Whether recording and resume are enabled.
   function Enabled (Item : Store) return Boolean;
   --  Preferences stored independently of viewing history.
   --  @field Volume Gain percentage.
   --  @field Muted Mute flag.
   --  @field Display Validated interface and playback options.
   type Preferences is record
      Volume : Natural range 0 .. 100 := 100;
      Muted : Boolean := False;
      Display : Settings.Values;
   end record;
   --  Read current preferences.
   --  @param Item Open store.
   --  @return Validated preferences or safe defaults.
   function Options (Item : Store) return Preferences;
   --  Consent is independent of audio, geometry and other preference writes.
   --  @enum Preserve Keep the existing recording choice.
   --  @enum Enable Allow recording if the history store is usable.
   --  @enum Disable Stop recording and suppress resume lookups.
   type Consent is (Preserve, Enable, Disable);
   --  Commit a settings update.
   --  @param Item Open store.
   --  @param Value Validated volume, mute and navigation preferences.
   --  @param OK False on write or pruning failure. Pruning can fail after settings have been committed.
   --  @param Recording Optional consent change in the same commit.
   procedure Configure
     (Item : in out Store; Value : Preferences; OK : out Boolean; Recording : Consent := Preserve);
   --  Change history consent.
   --  @param Item Open store.
   --  @param Value Enable or disable history.
   --  @param OK False if the change could not be committed.
   procedure Set_Enabled (Item : in out Store; Value : Boolean; OK : out Boolean);
   --  Forget all saved positions.
   --  @param Item Open store.
   --  @param OK True after replacing known-schema history with an empty list.
   procedure Clear (Item : in out Store; OK : out Boolean);
   --  Format a revision from metadata already inspected by the caller.
   --  @param Id Identity of the inspected directory entry.
   --  @param R File attributes for the same entry.
   --  @return Revision token or empty if metadata was unavailable.
   function Revision (Id : Hostkit.Metadata.Entry_Identity; R : Hostkit.Metadata.Entry_Revision) return Name;
   --  Identify an existing file and its current revision.
   --  @param Path Existing regular local file.
   --  @return Host identity and revision, empty if either is unavailable.
   function Revision (Path : String) return Name;
   --  Save a position only for an unchanged source.
   --  @param Item Open store.
   --  @param Path Local source.
   --  @param Original Identity from before preparation.
   --  @param State Last actual presentation.
   --  @param OK False on stale identity or write failure.
   procedure Record_Position
     (Item : in out Store; Path : String; Original : Name; State : Commands.Snapshot; OK : out Boolean);
   --  Find a matching resume point.
   --  @param Item Open store.
   --  @param Path Local source.
   --  @return Unknown for changed files, missing records or disabled history.
   function Resume (Item : Store; Path : String) return Commands.Time;
   --  Apply saved track choices still present in the source.
   --  @param Item Open store.
   --  @param Path Reopened source with current revision.
   --  @param State Track choices to update only for IDs still available.
   procedure Restore_Tracks (Item : Store; Path : String; State : in out Commands.Snapshot);
   --  Numbered windows registered for interprocess tab exchange.
   subtype Window_Index is Positive range 1 .. 16;
   --  Read a secondary window while session restoration is enabled.
   --  @param Folder Private application state directory.
   --  @param Index Registered window number.
   --  @return Bounded workspace data or an empty string.
   function Read_Window (Folder : String; Index : Window_Index) return Name;
   --  Check whether this secondary window joined the current session.
   --  @param Item Window's read-only preferences.
   --  @return True when consent was present at startup.
   function Joined (Item : Store) return Boolean;
   --  Save a secondary window under the session lock after rechecking consent.
   --  @param Item Store initialized by this window.
   --  @param Folder Private application state directory.
   --  @param Index Registered window number.
   --  @param Data Serialized workspace.
   --  @return False on a storage failure.
   function Save_Window (Item : Store; Folder : String; Index : Window_Index; Data : Name) return Boolean;
   --  Read a recent local path.
   --  @param Item Open store.
   --  @param Index One-based, newest first.
   --  @return Empty if missing or recording is off.
   function Recent (Item : Store; Index : Positive) return String;
private
   type Bookmark is record
      Path, Signature : Name;
      Position : Commands.Time;
      Video, Audio, Subtitles : Videolib.Track_Id;
      Saved_At : Long_Long_Integer;
   end record;
   package Lists is new Ada.Containers.Vectors (Positive, Bookmark);
   type Store is new Ada.Finalization.Limited_Controlled with record
      Guard : Hostkit.Locks.Lock;
      Root, Session_Key : Name;
      Remember, Settings_OK, History_OK : Boolean := False;
      Prefs : Preferences;
      Records : Lists.Vector;
      Visible : Natural range 0 .. 50 := 0;
   end record;
   --  Release the writer lock.
   --  @param Item Store leaving scope.
   overriding procedure Finalize (Item : in out Store);
end Movies.History;
