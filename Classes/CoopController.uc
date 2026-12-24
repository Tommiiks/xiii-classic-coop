//=============================================================================
// CoopController: in the game, the grappling hook, zip lines and climbing over doors exist only in single player.
// For the guest the whole move happens on their own PC, and the host puts the character where the guest says.
//=============================================================================
class CoopController extends XIIIPlayerController;

var bool bSolo;                     // guest: move in progress
var float NextSend;
var bool bFollow;                   // host: I am following the guest's move
var float DownView;                 // 0 standing, 1 down
var vector Rope;                    // where the hook is attached; zero = nowhere

replication
{
    reliable if (Role == ROLE_Authority)
        ClientTyrol;
    reliable if (Role < ROLE_Authority)
        ServerFollowEnd, ServerHooked;
    unreliable if (Role < ROLE_Authority)
        ServerFollow;
}

simulated function bool Solo()
{
    if (Pawn == None || IsInState('NoMove') || IsInState('NoControl'))
        return False;
    return bHooked || IsInState('Tyroling') || IsInState('ClimbDoor') || IsInState('ClimbToHookNavPoint');
}

simulated function vector RopeEnd()
{
    if (bHooked && HookUsed != None)
        return HookUsed.HookPoint;
    return vect(0,0,0);
}

function ReplicateMove(float DeltaTime, vector NewAccel, EDoubleClickDir DoubleClickMove, rotator DeltaRot)
{
    local int View;

    View = ((Rotation.Pitch & 65535) << 16) + (Rotation.Yaw & 65535);
    if (Solo())
    {
        if (!bSolo && bHooked)
            ServerHooked(RopeEnd());
        bSolo = True;
        Role = ROLE_Authority;      // what ProcessMove would send to the server has to be done here
        ProcessMove(DeltaTime, NewAccel, DoubleClickMove, DeltaRot);
        Role = ROLE_AutonomousProxy;
        Pawn.AutonomousPhysics(DeltaTime);
        NextSend -= DeltaTime;
        if (NextSend <= 0)
        {
            NextSend = 0.04;
            ServerFollow(Level.TimeSeconds, Pawn.Location, Pawn.Velocity, View, RopeEnd());
        }
        return;
    }
    if (bSolo)
    {
        bSolo = False;
        CurrentTimeStamp = Level.TimeSeconds;       // corrections sent earlier are no longer valid
        if (Pawn != None)
            ServerFollowEnd(Level.TimeSeconds, Pawn.Location, Pawn.Velocity, View);
    }
    Super.ReplicateMove(DeltaTime, NewAccel, DoubleClickMove, DeltaRot);
}

// Position correction from the server: during the move the guest is in charge.
function LongClientAdjustPosition(float TimeStamp, name NewState, EPhysics NewPhysics, float NewLocX, float NewLocY, float NewLocZ,
    float NewVelX, float NewVelY, float NewVelZ, Actor NewBase, float NewFloorX, float NewFloorY, float NewFloorZ)
{
    if (!Solo())
        Super.LongClientAdjustPosition(TimeStamp, NewState, NewPhysics, NewLocX, NewLocY, NewLocZ, NewVelX, NewVelY, NewVelZ,
            NewBase, NewFloorX, NewFloorY, NewFloorZ);
}

function ServerFollow(float T, vector L, vector V, int View, vector At)
{
    local rotator R;

    if (Pawn == None || T <= CurrentTimeStamp || IsInState('NoMove') || IsInState('NoControl'))
        return;
    CurrentTimeStamp = T;           // or the next normal move would count for all the time elapsed
    ServerTimeStamp = Level.TimeSeconds;
    if (!bFollow)
    {
        bFollow = True;
        Pawn.SetCollision(True, False, False);      // becomes solid again with Unmerge
        Log("COOP: following the move of" @ Pawn);
    }
    Rope = At;
    R.Yaw = View & 65535;
    Pawn.SetRotation(R);
    R.Pitch = (View >> 16) & 65535;
    SetRotation(R);
    Pawn.SetPhysics(PHYS_Falling);
    Pawn.Velocity = V;
    Pawn.SetLocation(L);
}

function ServerFollowEnd(float T, vector L, vector V, int View)
{
    ServerFollow(T, L + vect(0,0,1), V, View, vect(0,0,0));     // positions arrive rounded: never with the feet inside the ground
    bFollow = False;
    if (Pawn != None)
        Log("COOP: end of the move of" @ Pawn @ Pawn.Location);
}

// The event tied to the hook point exists only on the host.
function ServerHooked(vector At)
{
    local HookPoint H;

    foreach AllActors(class'HookPoint', H)
        if (VSize(H.Location - At) < 5)
        {
            TriggerEvent(H.Event, H, Pawn);
            return;
        }
}

function GoTyroling(Actor StartPoint, Actor EndPoint, float TyrolSpeed)
{
    if (NetConnection(Player) == None)
        Super.GoTyroling(StartPoint, EndPoint, TyrolSpeed);
    else
        ClientTyrol(StartPoint.Location - vect(0,0,1) * Pawn.CollisionHeight, EndPoint.Location - vect(0,0,1) * Pawn.CollisionHeight, TyrolSpeed);
}

// Same as GoTyroling.
simulated function ClientTyrol(vector S, vector E, float Speed)
{
    if (Pawn == None)
        return;
    fTyrolSpeed = Speed;
    vTyrolStart = S;
    vTyrolEnd = E;
    vTyrolDir = Normal(E - S);
    Pawn.SetPhysics(PHYS_None);
    Pawn.SetLocation(S);
    Pawn.SetRotation(rotator(vTyrolDir));
    Pawn.Velocity = vTyrolDir * 5;
    Pawn.Acceleration = vect(0,0,0);
    SetLocation(S);
    SetRotation(rotator(vTyrolDir));
    GotoState('Tyroling');
}

//------------------------------------------------------------------ down

event PlayerCalcView(out Actor ViewActor, out vector CameraLocation, out rotator CameraRotation)
{
    Super.PlayerCalcView(ViewActor, CameraLocation, CameraRotation);
    if (DownView <= 0 || Pawn == None || ViewTarget != Pawn || bBehindView)
        return;
    CameraLocation.Z -= DownView * (Pawn.EyeHeight + Pawn.CollisionHeight * 0.7);
    CameraRotation.Roll += DownView * 9000;
}

event RenderOverlays(Canvas C)
{
    if (DownView <= 0)                  // no weapon in hand while down
        Super.RenderOverlays(C);
}

//------------------------------------------------------------------ held objects

// Uses the object the guest is holding here, not on the server. The medkit is instead consumed by the host.
simulated function UseItem()
{
    local CoopLink L;

    if (Pawn == None || Pawn.SelectedItem == None)
        return;
    if (Pawn.SelectedItem.IsA('Med'))
    {
        foreach DynamicActors(class'CoopLink', L)
            if (L.Owner == Self)
                L.ServerHeal();
        return;
    }
    Role = ROLE_Authority;
    Pawn.SelectedItem.Activate();
    Role = ROLE_AutonomousProxy;
}

// Use and medkit: the guest asks the host for them. Next to a downed buddy, Use only revives them, see CoopKeys.
exec function Grab()
{
    if (CoopHud(myHUD) != None && CoopHud(myHUD).Rescuing())
        return;
    if (Level.NetMode != NM_Client)
        Super.Grab();
    else if (CoopHud(myHUD) != None)
        CoopHud(myHUD).CoopUse();
}

exec function QuickHeal()
{
    if (Level.NetMode != NM_Client)
        Super.QuickHeal();
    else if (CoopHud(myHUD) != None)
        CoopHud(myHUD).CoopHeal();
}

exec function Fire(optional float F)
{
    if (Level.NetMode != NM_Client)
        Super.Fire(F);
    else if (Pawn == None)
        return;
    else if (bWeaponMode)
    {
        if (Pawn.Weapon != None)
            Pawn.Weapon.Fire(F);
    }
    else if (Hook(Pawn.SelectedItem) == None)
        UseItem();
    else
    {
        Role = ROLE_Authority;
        Super.Fire(F);
        Role = ROLE_AutonomousProxy;
    }
}

exec function AltFire(optional float F)
{
    if (Level.NetMode != NM_Client || !bHooked)
    {
        Super.AltFire(F);
        return;
    }
    Role = ROLE_Authority;
    Super.AltFire(F);
    Role = ROLE_AutonomousProxy;
}

//------------------------------------------------------------------ videos between missions

// Alone, same as the original; with two players CoopGameInfo decides when to change level.
state PlayingVideo
{
    function BeginState()
    {
        Super.BeginState();
        CoopGameInfo(Level.Game).StartVideo();
    }

    event PlayerTick(float DeltaTime)
    {
        if (CoopGameInfo(Level.Game).Video == "")
            Super.PlayerTick(DeltaTime);
    }
}

defaultproperties
{
}
