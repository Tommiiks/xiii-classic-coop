// STUB di GUI.GUIComponent: solo cio' che Coop usa. Nel gioco viene caricato il pacchetto vero.
class GUIComponent extends GUI;

var bool bNeverFocus, bHasFocus;

event SetFocus(GUIComponent Who);
event bool NextControl(GUIComponent Sender);
event bool PrevControl(GUIComponent Sender);
