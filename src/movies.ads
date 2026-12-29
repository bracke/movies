--  @summary
--  Local audiovisual player.

package Movies is
   --  Movies defines the version shared by the command line and release packages.
   --  Child packages own playback, presentation and persistent state. This pure package performs no I/O.

   pragma Pure;
   --  Application and package version.
   Version : constant String := "0.1.0-dev";
end Movies;
