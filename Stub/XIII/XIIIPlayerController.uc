// STUB of XIII.XIIIPlayerController.
class XIIIPlayerController extends PlayerController;

var bool bWeaponBlock, bPickingUp, bWeaponMode, bWaitForWeaponMode, bHooked;
var XIIIPlayerInteraction MyInteraction;
var VideoPlayer VP;
var Hook HookUsed;
var float fTyrolSpeed;
var vector vTyrolStart, vTyrolEnd, vTyrolDir;

event PlayerCalcView(out Actor ViewActor, out vector CameraLocation, out rotator CameraRotation);
event RenderOverlays(Canvas C);
exec function Grab();
exec function QuickHeal();
function SearchPawn(XIIIPawn P);
function GoTyroling(Actor StartPoint, Actor EndPoint, float TyrolSpeed);
function Powerups TryInteractWithDoor(Actor A);
function Powerups TryInteractWithTrigger(Actor A);
function Actor ReturnTrace(out vector HitLoc, out vector HitNorm, vector End, vector Start, bool bActor);
exec function Fire(optional float F);
exec function AltFire(optional float F);
exec function cNextItem();
exec function ReLoad();

state PlayingVideo
{
    function BeginState() {}
    event PlayerTick(float DeltaTime) {}
}
