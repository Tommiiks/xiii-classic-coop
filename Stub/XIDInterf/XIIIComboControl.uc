// STUB di XIDInterf.XIIIComboControl: solo cio' che Coop usa. Nel gioco viene caricato il pacchetto vero.
class XIIIComboControl extends XIIIGUIBaseButton;

var bool bArrows, bCalculateSize;
var float FirstBoxWidth;
var int Index;
var array<string> Items;

function AddItem(string NewItem, optional string NewItem2);
function SetSelectedIndex(int Ind);
function Clear();
