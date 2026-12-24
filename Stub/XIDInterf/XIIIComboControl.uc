// STUB of XIDInterf.XIIIComboControl: only what Coop uses. In the game the real package is loaded.
class XIIIComboControl extends XIIIGUIBaseButton;

var bool bArrows, bCalculateSize;
var float FirstBoxWidth;
var int Index;
var array<string> Items;

function AddItem(string NewItem, optional string NewItem2);
function SetSelectedIndex(int Ind);
function Clear();
