separate (Movies.GUI)
function Build_Palette (S : Snapshot; P : Popup_State; Width, Height : Positive) return Palette_Frame is
   L : constant Popup_Layout := Layout (P, Width, Height);
   Viewport : Panel.Palette;
   Entries : Panel.Command_Vectors.Vector;
   Icons : D.Icon_Command_Vectors.Vector;
   Result : Palette_Frame;
   procedure Render is
   begin
      Panel.Build_Frame (Viewport, L.X, L.Y, L.W, L.H, Width, Height, True, -1, -1,
                         Result.Boxes, Result.Labels, Icons, Result.Nodes);
   end Render;
begin
   --  Populate has already ranked the commands used by keyboard and pointer dispatch.
   Panel.Set_Configuration
     (Viewport, (Line_Height => Line_Size, Show_Icons => False, Show_Shortcuts => True,
                 Overlay => True, Wrap_Selection => True, Filter => False,
                 Title => To_Unbounded_String (Text ("commands")),
                 Empty_State => To_Unbounded_String (Text ("palette.empty")),
                 Close_Label => To_Unbounded_String (Text ("close")), others => <>));
   for I in 1 .. P.Items.Last_Index loop
      declare
         Item : Search.Item renames P.Items (I);
      begin
         Entries.Append (Panel.Command'(Item.Id, Item.Identifier, Item.Label, Item.Description,
                                        Item.Shortcut, Selectable (S, P, I), Panel.No_Icon));
      end;
   end loop;
   Panel.Set_Commands (Viewport, Entries);
   Panel.Set_Query (Viewport, To_String (P.Query));
   if L.First > 1 and P.Index /= L.Last then
      --  Anchor the last visible row before restoring selection within the scrolled page.
      Panel.Move_Selection (Viewport, L.Last - 1);
      Render;
   end if;
   Panel.Move_Selection (Viewport, P.Index - Panel.Selected_Index (Viewport));
   Render;
   return Result;
end Build_Palette;
