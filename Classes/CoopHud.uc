//=============================================================================
// CoopHud: the original HUD + the buddy's name, an arrow when out of view, the "down" state.
//=============================================================================
class CoopHud extends XIIIBaseHud;

const UU_PER_METRE = 83;            // a character is 150 units tall, about 1.80 m

var CoopLink Link;
var float PageTime, PageMoved;                // when the host moved, with the opening page on screen
var string UseText[6];              // index: CoopLink.UseKind
var bool bSetup;
var bool bUse, bSentUse;            // Use key held; what the host knows

simulated function bool HasLink()
{
    local CoopLink L;

    if (Link == None || Link.Owner != PlayerOwner)
    {
        Link = None;
        foreach DynamicActors(class'CoopLink', L)
            if (L.Owner == PlayerOwner)
                Link = L;
    }
    return Link != None;
}

// A video between missions that is running, or finished and waiting for the next level.
simulated function bool Watching()
{
    if (CoopGameInfo(Level.Game) != None)
        return CoopGameInfo(Level.Game).Video != "";
    return HasLink() && (Link.bVideo || Link.bOver);
}

// In the original game the next three actions work only on the PC of whoever presses the key:
// for the guest they have to be requested from the host. The first two are called by CoopController.

function CoopHeal()
{
    if (HasLink())
        Link.ServerHeal();
}

function CoopUse()
{
    local XIIIPlayerInteraction I;
    local XIIIPlayerController PC;

    PC = XIIIPlayerController(PlayerOwner);
    I = PC.MyInteraction;
    if (I == None || !HasLink())
        return;
    if (PC.bHooked && !PC.bWeaponMode && PC.HookUsed != None)
        PC.HookUsed.Release();
    else if (I.bCanHook)
        CoopController(PC).UseItem();
    else if (I.TargetActor != None && (I.bCanDoor || I.bCantDoor || I.bCanTrigger || I.bCanBreak || I.bCanPickup))
        Link.ServerUse(I.TargetActor, I.bCanBreak);
    else
        Link.ServerUse(None, False);
}

// Use key pressed or released, see CoopKeys
function CoopHelp(bool bOn)
{
    bUse = bOn;
}

function bool Rescuing()
{
    return HasLink() && (Link.SelfDown > 0 || (Link.BuddyDown > 0 && Link.Help < 255));
}

// H key, see CoopKeys
exec function CoopTeleport()
{
    if (HasLink())
        Link.ServerTeleport();
}

// Dialogue, objectives and mission end exist only for the host: I pass them on to the guest.
simulated function LocalizedMessage(class<LocalMessage> Message, optional int Switch,
    optional PlayerReplicationInfo RelatedPRI_1, optional PlayerReplicationInfo RelatedPRI_2,
    optional Object OptionalObject, optional string CriticalString)
{
    Super.LocalizedMessage(Message, Switch, RelatedPRI_1, RelatedPRI_2, OptionalObject, CriticalString);
    if (CoopGameInfo(Level.Game) != None)
        CoopGameInfo(Level.Game).Relay(PlayerOwner, Message, Switch, Pawn(OptionalObject), CriticalString);
}

// The same goes for the boss health bar and the comic panels at the top: radio voices, distant scenes.
function AddBossBar(Pawn P)
{
    Super.AddBossBar(P);
    if (CoopGameInfo(Level.Game) != None)
        CoopGameInfo(Level.Game).Boss = P;
}

function AddHudCartoonWindow(float XPos, float YPos, float DXSize, float DYSize, BitmapMaterial Tex, float X, float Y,
    float XSize, float YSize, float Lifetime, color cBorder, int CWndAppearFX, bool bLowPrio)
{
    Super.AddHudCartoonWindow(XPos, YPos, DXSize, DYSize, Tex, X, Y, XSize, YSize, Lifetime, cBorder, CWndAppearFX, bLowPrio);
    if (CoopGameInfo(Level.Game) != None && Tex == CWndMat)
        CoopGameInfo(Level.Game).ShareWindow(XPos, YPos);
}

function EraseCartoonWindows()
{
    Super.EraseCartoonWindows();
    if (CoopGameInfo(Level.Game) != None && CoopGameInfo(Level.Game).GuestLink() != None)
        CoopGameInfo(Level.Game).GuestLink().ClientEraseWindows();
}

// Boss health does not reach the guest's PC on its own: I write it there, then the game draws the bar.
simulated function ShowBoss()
{
    Boss = Link.Boss;
    bDrawBossBar = Boss != None;
    if (Boss == None)
        return;
    Boss.PawnName = Link.BossName;
    Boss.Health = Link.BossHealth;
    Boss.Default.Health = Link.BossMax;
    if (XIIIPawn(Boss) != None)
    {
        Boss.bBoss = True;
        XIIIPawn(Boss).MaxHealth = Link.BossMax;
    }
}

// On the guest's PC the game does not work out the health of a boss that is not a XIIIPawn (the helicopter): the bar stays
// empty. I fill it myself, with the same measurements.
simulated function BossBarDisplay(Canvas C)
{
    local int H;

    Super.BossBarDisplay(C);
    if (Level.NetMode != NM_Client || Boss == None || Boss.bIsDead || XIIIPawn(Boss) != None || Link.BossMax <= 0)
        return;
    H = LifeDisplayHeight * 1.3;
    C.SetPos(int(C.ClipX * 0.5 - 90 - H) + H, int(C.ClipY - 122) - 5 + LifeDisplayHeight);
    C.DrawTile(Texture'Engine.WhiteSquareTexture', 180.0 * Boss.Health / Link.BossMax + 1, H - LifeDisplayHeight + 1, 0, 0, 1, 1);
}

// The game shows doors and switches only in single player: for the guest I fake single player while it looks for them,
// but not while it draws the HUD, which would otherwise stay hidden by the comic effect at the start of a level.
simulated event PostRender(Canvas Canvas)
{
    local XIIIPlayerController PC;
    local XIIIQuickSLManager Q;
    local bool bAuto;

    PC = XIIIPlayerController(PlayerOwner);
    if (!bSetup && PC != None && PC.Player != None)
    {
        bSetup = True;
        PC.Player.InteractionMaster.AddInteraction("Coop.CoopKeys", PC.Player);
        if (XIIIConsole(PC.Player.Console) != None)     // F5 and F9 would write to the single-player saves: slot taken
        {
            Q = Spawn(class'XIIIQuickSLManager');
            Q.SetDrawType(DT_None);                     // on its own it shows up as a huge editor icon
            XIIIConsole(PC.Player.Console).qsManager = Q;
        }
    }
    if (CoopGameInfo(Level.Game) != None && CoopGameInfo(Level.Game).Hold())
    {
        Black(Canvas);
        Canvas.Font = Canvas.MedFont;
        Print(Canvas, "Waiting for your friend...", Canvas.ClipX * 0.5, Canvas.ClipY * 0.42, 255, 255, 255);
        Print(Canvas, "Your network address:" @ CoopGameInfo(Level.Game).Address(), Canvas.ClipX * 0.5, Canvas.ClipY * 0.5, 255, 255, 255);
        Print(Canvas, "Enter: start without them", Canvas.ClipX * 0.5, Canvas.ClipY * 0.58, 170, 170, 170);
        return;
    }
    if (Watching())
    {
        if (class'VideoPlayer'.static.GetStatus() == 1)
            return;
        Black(Canvas);                                      // finished: hides the level left behind
        if (Level.NetMode != NM_Client)
            Level.bPlayersOnly = False;
        else if (Link.bVideo)
            Link.VideoEnded();
        return;
    }
    if (Level.NetMode != NM_Client || PC == None)
    {
        Super.PostRender(Canvas);
        return;
    }
    bAuto = PC.bAutoPickup;
    PC.bAutoPickup = False;             // the server does the picking up: here it would create ghost objects
    Level.bLonePlayer = True;
    Super.PostRender(Canvas);
    Level.bLonePlayer = False;
    PC.bAutoPickup = bAuto;
    if (Level.Pauser != None)
    {
        UseMediumFont(Canvas);
        Print(Canvas, "PAUSED", Canvas.ClipX * 0.5, Canvas.ClipY * 0.4, 255, 255, 255);
    }
}

// The comic page at the start of a level opens when the host moves, with an animation that advances with dt:
// in co-op the game does not update it and the page would stay there forever. If that is not enough, I close it myself.
function OpenPage()
{
    dt = FClamp(Level.TimeSeconds - PageTime, 0, 0.1);
    PageTime = Level.TimeSeconds;
    if (PageMoved == 0 && PawnOwner != None && PawnOwner.Velocity != vect(0,0,0))
        PageMoved = Level.TimeSeconds;
    if (PageMoved == 0 || Level.TimeSeconds - PageMoved < 5)
        return;
    Log("COOP: closing the opening page");
    Level.InitialCartoonEffect = 0;
    HudCartoonSFX = False;
    CoopGameInfo(Level.Game).MapInfo.EndCartoonEffect = True;
    TriggerEvent('EndCartoonEffect', Self, None);
}

simulated function DrawHUD(Canvas C)
{
    if (Level.NetMode == NM_Client)
    {
        Level.bLonePlayer = False;
        if (HasLink())
            ShowBoss();
    }
    else if (Level.InitialCartoonEffect != 0)
        OpenPage();
    Super.DrawHUD(C);
    if (PlayerOwner != None && PlayerOwner.Pawn != None && HasLink() && !Link.bCine && !Level.bCineFrame)
    {
        if (bSentUse != (bUse && Link.BuddyDown > 0))
        {
            bSentUse = !bSentUse;
            Link.ServerHelp(bSentUse);
        }
        DrawBuddy(C);
    }
}

simulated function Print(Canvas C, string S, float X, float Y, byte R, byte G, byte B)
{
    local float W, H;

    C.TextSize(S, W, H);
    X = FClamp(X - W * 0.5, 8, C.ClipX - W - 8);
    Y = FClamp(Y - H * 0.5, 8, C.ClipY - H - 8);
    C.SetDrawColor(0, 0, 0, 255);
    C.SetPos(X + 1, Y + 1);
    C.DrawText(S, False);
    C.SetDrawColor(R, G, B, 255);
    C.SetPos(X, Y);
    C.DrawText(S, False);
}

simulated function Black(Canvas C)
{
    C.Style = 1;
    C.SetDrawColor(0, 0, 0, 255);
    Box(C, 0, 0, C.ClipX, C.ClipY);
}

simulated function Box(Canvas C, float X, float Y, float W, float H)
{
    C.SetPos(X, Y);
    C.DrawTile(Texture'Engine.WhiteSquareTexture', W, H, 0, 0, 1, 1);
}

// One of you is down: who, how much time is left, what to do, how far the rescue is.
simulated function Alarm(Canvas C, string Title, string S)
{
    local float X, W, H;

    W = C.ClipX * 0.5;
    X = C.ClipX * 0.25;
    C.SetDrawColor(0, 0, 0, 170);
    Box(C, X, C.ClipY * 0.14, W, C.ClipY * 0.15);
    Print(C, Title, C.ClipX * 0.5, C.ClipY * 0.17, 255, 110, 90);
    Print(C, S, C.ClipX * 0.5, C.ClipY * 0.22, 255, 255, 255);
    if (Link.Help == 255)
        return;
    H = C.ClipY * 0.02;
    C.SetDrawColor(90, 90, 90, 255);
    Box(C, X + W * 0.1, C.ClipY * 0.255, W * 0.8, H);
    C.SetDrawColor(80, 220, 80, 255);
    Box(C, X + W * 0.1, C.ClipY * 0.255, W * 0.8 * Link.Help / 100, H);
}

simulated function DrawBuddy(Canvas C)
{
    local vector Loc, Eye, Dir, X, Y, Z, S;
    local string T;
    local byte G;

    UseMediumFont(C);
    C.Style = ERenderStyle.STY_Alpha;
    if (Link.UseKind > 0 && !Rescuing())
        Print(C, "E:" @ UseText[Link.UseKind], C.ClipX * 0.5, C.ClipY * 0.58, 255, 255, 255);
    if (Link.SelfDown > 0)
    {
        T = Link.BuddyName @ "has to reach you and revive you";
        if (Link.Help > 0 && Link.Help < 255)
            T = Link.BuddyName @ "is reviving you";
        Alarm(C, "YOU ARE DOWN:" @ Link.SelfDown @ "seconds", T);
    }
    else if (Link.BuddyDown > 0)
    {
        T = "Follow the HELP marker and revive" @ Link.BuddyName;
        if (Link.Help < 255)
            T = "Hold E to revive" @ Link.BuddyName;
        Alarm(C, Caps(Link.BuddyName) @ "IS DOWN:" @ Link.BuddyDown @ "seconds", T);
    }
    if (Link.BuddyName == "" || Link.BuddyLoc == vect(0,0,0) || (Link.BuddyDown > 0 && Link.Help < 255))
        return;

    // If the buddy is here too, their local position is smoother than the one sent by the server.
    if (Link.Buddy != None)
        Loc = Link.Buddy.Location;
    else
        Loc = Link.BuddyLoc;
    if (Link.BuddyDown == 0)
        Loc.Z += 95;
    Eye = PlayerOwner.Pawn.Location + PlayerOwner.Pawn.EyePosition();
    Dir = Loc - Eye;
    T = Link.BuddyName @ int(VSize(Dir) / UU_PER_METRE) $ "m";
    G = 255;
    if (Link.BuddyDown > 0)
    {
        T = "HELP" @ T @ "(" $ Link.BuddyDown $ ")";
        G = 40 + 160 * Abs(Sin(Level.TimeSeconds * 5));     // blinks
    }

    GetAxes(PlayerOwner.Rotation, X, Y, Z);
    if (Dir dot X > 0)
        S = PlayerOwner.Player.Console.WorldToScreen(Loc);
    // Beyond the top or bottom of the screen: Print stops it at the edge, on its own side.
    if (Dir dot X > 0 && S.X > 0 && S.X < C.ClipX)
        Print(C, T, S.X, S.Y, 255, G, 60);
    else if (Dir dot Y > 0)
        Print(C, T @ ">>", C.ClipX, C.ClipY * 0.5, 255, G, 60);
    else
        Print(C, "<<" @ T, 0, C.ClipY * 0.5, 255, G, 60);
}

defaultproperties
{
    UseText(1)="use"
    UseText(2)="take hostage"
    UseText(3)="pick up body"
    UseText(4)="zip line"
    UseText(5)="drop"
}
