// STUB of GUI.GUIMultiComponent: only what Coop uses. In the game the real package is loaded.
class GUIMultiComponent extends GUIComponent;

var array<GUIComponent> Controls;
var GUIComponent FocusedControl;

event SetFocus(GUIComponent Who);
event bool NextControl(GUIComponent Sender);
event bool PrevControl(GUIComponent Sender);
function int FindComponentIndex(GUIComponent Who);
