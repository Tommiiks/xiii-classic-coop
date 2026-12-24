// STUB of XIII.XIIIBaseHud. Both functions really exist there: Super has to pass through them.
class XIIIBaseHud extends HUD;

var bool HudCartoonSFX;
var float dt;


var HudDialog HudDlg;
var Pawn Boss;
var bool bDrawBossBar;
var RenderTargetMaterial CWndMat;

function AddBossBar(Pawn P);
function EraseCartoonWindows();
function AddHudCartoonWindow(float XPos, float YPos, float DXSize, float DYSize, BitmapMaterial Tex, float X, float Y,
    float XSize, float YSize, float Lifetime, color cBorder, int CWndAppearFX, bool bLowPrio);

simulated function LocalizedMessage(class<LocalMessage> Message, optional int Switch,
    optional PlayerReplicationInfo RelatedPRI_1, optional PlayerReplicationInfo RelatedPRI_2,
    optional Object OptionalObject, optional string CriticalString);
simulated function DrawHUD(Canvas C);
simulated function BossBarDisplay(Canvas C);
simulated function UseMediumFont(Canvas C);
event PostRender(Canvas Canvas);
