// STUB di GUI.GUIController: solo cio' che Coop usa. Nel gioco viene caricato il pacchetto vero.
class GUIController extends BaseGUIController;

var GUIPage ActivePage;

event bool OpenMenu(string NewMenuName, optional bool bReplace, optional string Param1, optional string Param2);
event bool OpenMenuWithClass(class<GUIPage> NewMenuClass, optional bool bReplace, optional string Param1, optional string Param2);
event bool CloseMenu(optional bool bCanceled, optional string Param1, optional string Param2);
event CloseAll(bool bCancel);
