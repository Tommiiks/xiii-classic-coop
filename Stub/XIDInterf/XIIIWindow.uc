// STUB di XIDInterf.XIIIWindow: solo cio' che Coop usa. Nel gioco viene caricato il pacchetto vero.
class XIIIWindow extends GUIPage;

struct XIIILabel
{
    var float XPos, YPos, XSize, YSize;
    var string sLabel;
};
var XIIIRootWindow myRoot;
var float fScaleTo, fRatioX, fRatioY;
var bool bShowBCK, bShowSEL, bForceHelp, bCenterInGame;

function PlayerController GetPlayerOwner();
function Created();
function ShowWindow();
function Paint(Canvas C, float X, float Y);
function bool InternalOnKeyEvent(out byte Key, out byte State, float Delta);
function GUIComponent CreateControl(class<GUIComponent> CtrlClass, float X, float Y, float W, float H);
function DrawStretchedTexture(Canvas C, float X, float Y, float W, float H, Texture Tex, optional float PosTexX, optional float PosTexY, optional float FactorX, optional float FactorY);
