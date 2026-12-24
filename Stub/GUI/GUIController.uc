// STUB of GUI.GUIController: only what Coop uses. In the game the real package is loaded.
class GUIController extends BaseGUIController;

var GUIPage ActivePage;

event bool OpenMenu(string NewMenuName, optional bool bReplace, optional string Param1, optional string Param2);
event bool OpenMenuWithClass(class<GUIPage> NewMenuClass, optional bool bReplace, optional string Param1, optional string Param2);
event bool CloseMenu(optional bool bCanceled, optional string Param1, optional string Param2);
event CloseAll(bool bCancel);
