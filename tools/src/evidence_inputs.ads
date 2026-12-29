--  Tie verification results to both their byte contents and their build inputs.
package Evidence_Inputs is
   --  @return SHA-256 of the current application, dependency and verification inventory.
   function Fingerprint return String;
   --  Record a successful producer run after checking its inputs have not changed.
   --  @param Artifact Output from the producer.
   --  @param Before Inventory taken before launching the producer.
   procedure Record_Run (Artifact, Before : String);
   --  @param Artifact Output to check.
   --  @param Inputs Current build fingerprint.
   --  @param Hash Current output digest.
   --  @return True only for the recorded input and output pair.
   function Current (Artifact, Inputs, Hash : String) return Boolean;
end Evidence_Inputs;
