// STUB di GUI.GUIMultiComponent: solo cio' che Coop usa. Nel gioco viene caricato il pacchetto vero.
class GUIMultiComponent extends GUIComponent;

var array<GUIComponent> Controls;
var GUIComponent FocusedControl;

event SetFocus(GUIComponent Who);
event bool NextControl(GUIComponent Sender);
event bool PrevControl(GUIComponent Sender);
function int FindComponentIndex(GUIComponent Who);
