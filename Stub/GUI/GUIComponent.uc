// STUB of GUI.GUIComponent: only what Coop uses. In the game the real package is loaded.
class GUIComponent extends GUI;

var bool bNeverFocus, bHasFocus;

event SetFocus(GUIComponent Who);
event bool NextControl(GUIComponent Sender);
event bool PrevControl(GUIComponent Sender);
