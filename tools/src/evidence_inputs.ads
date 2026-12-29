--  @summary
--  Input and artifact fingerprints for release verification.

package Evidence_Inputs is
   --  Run from the Movies root after resolving the application, test and tool projects.
   --  Capture the fingerprint before starting a producer and record its output only after success.
   --  The sidecar stores the input and artifact digests. File and directory access errors propagate.

   --  Hash the ordered source paths and file digests, including resolved local pins.
   --  @return SHA-256 of the current application, dependency and verification inventory.
   function Fingerprint return String;
   --  Record a successful producer run after checking its inputs have not changed.
   --  @param Artifact Output from the producer.
   --  @param Before Inventory taken before launching the producer.
   --  @exception Program_Error The inventory changed while the producer was running.
   procedure Record_Run (Artifact, Before : String);
   --  Compare the supplied digests with the artifact .inputs file. A missing file returns False.
   --  @param Artifact Output to check.
   --  @param Inputs Current build fingerprint.
   --  @param Hash Current output digest.
   --  @return True only for the recorded input and output pair.
   function Current (Artifact, Inputs, Hash : String) return Boolean;
end Evidence_Inputs;
