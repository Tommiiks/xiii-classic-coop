//=============================================================================
// CoopGameInfo: the original campaign for two, with the single-player rules.
// The host opens the map with ?listen; the guest joins with the address.
//=============================================================================
class CoopGameInfo extends XIIIGameInfo;

const DOWN_TIME = 30;           // seconds to rescue a downed player
const RESCUE_TIME = 4;          // seconds of holding Use to revive them
const FRIEND_HURT = 0.5;        // damage you do to each other
const RESCUE_DIST = 230;         // the body on the ground stretches away from its centre
const CALM_TIME = 5;            // teleport only if neither player was hit recently
// Balance, valid only while both of you are standing (alone or with one down: same as the original).
const ENEMY_TOUGH = 0.6;        // damage you do to enemies; head shots and hits from behind stay at full damage
const ENEMY_HURT = 1.25;        // damage enemies do to you
const LOOK_TIME = 4;            // how many seconds before a talking character turns from one player to the other

var bool bRestoreLone;
var float NextScan;
var float RestartAt;
var bool bEaseListed;
var EscortManager Escort;
var array<Actor> Ease;          // objects that can be used without aiming straight at them (bEaseInteract)
var array<Mover> Movers;        // doors and lifts, and whether they are moving: so the guest can hear them
var array<byte> Moving;
var array<name> DoorState;      // the state (locked or not) that the guest knows for each door
var CoopLink DoorsFor;
struct Fume                         // an effect that the guest would not see on their own
{
    var Actor A;
    var class<Actor> C;             // None: finished
    var vector Loc;
    var rotator Rot;
    var bool bMap;                  // it was already in the map
    var int Off;                    // which emitters are off, one bit each
    var bool bSent, bBased;
    var float Next;
};
const FUME_REMOVED = -1;
struct Look                         // a fixed object of the map: how it was in the map and what I last told the guest
{
    var Actor A;
    var StaticMesh SM, MapSM;
    var vector Loc, Sent;           // pickups only: where it was at the last check, where the guest thinks it is
    var Sound Amb;                  // continuous sound
    var int F, MapF;                // 1 hidden, 2 can be touched, 4 and 8 block movement
};
var array<Look> Looks;
var CoopLink LooksFor;
var float LooksAgain;
var array<vector> SlideLoc;         // see ClientSlide
var array<rotator> SlideRot;
var array<float> SlideEnd;
var array<rotator> DoorRot, DoorMap;    // which way each door opens: the last thing told to the guest, and the map's own value
var int LookAtNow;
var array<Fume> Fumes;
var CoopLink FumesFor;
struct Mime
{
    var Pawn P;
    var name Seq[3];
    var float Frame[3];
    var name Stance;
    var bool bHeld, bNew;
};
var array<Mime> Mimes;          // the characters the guest can see and the last gesture I reported for each
var array<Controller> Shouted;  // enemies that have already shouted "there he is"
var float LastCry;
var Actor Seen;                 // what the guest is looking at, found by UseTarget
var array<HookPoint> Hooks;     // hook points and what the guest already knows about them
var array<vector> HookLoc;
var array<byte> HookOn;
var CoopLink HooksFor;
var CoopLink Links[2];
var string MapName;
var string From;                // the point to resume from (a line of CoopSave.Points); empty = start of the mission, never played
var bool bArmed, bKitDone;
var Sound ResumeMusic;
var Pawn Boss;                  // the boss with the health bar
var float NextAim;
var array<Actor> Stars;         // who appears in the comic panels
var float NextStars;
var bool bStars;
var HudDialog Line;             // the speech box on the host's screen
var bool bLine;
var CWndOnTrigger LastWindow;
var string Video;               // the video you are both watching
var float VideoOver;            // how long ago it ended on the host's PC
var bool bStarted;              // see Hold
var string MyAddress;
var string Keep[11];            // what is kept for each object

event InitGame(string Options, out string Error)
{
    local int i;
    local Cine2 N;
    local Pawn P;
    local class<Actor> Mark;

    Super.InitGame(Options, Error);
    BaseMutator.AddMutator(Spawn(class'CoopBirths'));
    class'CoopBirths'.static.SkipNames();
    Mark = class<Actor>(DynamicLoadObject("XIDPawn.exclamation", class'Class'));     // "!" and "?" above enemies: this way they pass through CoopBirths
    Mark.Default.bGameRelevant = False;
    Mark = class<Actor>(DynamicLoadObject("XIDPawn.interro", class'Class'));
    Mark.Default.bGameRelevant = False;
    foreach AllActors(class'Cine2', N)          // before each player creates their own director
        if (N.CineControllerClass == class'CineController2')
            N.CineControllerClass = class'CoopCine';
    foreach AllActors(class'Pawn', P)
        if (P.ControllerClass == class'JohanssonController')
            P.ControllerClass = class'CoopJohansson';
    MapName = Level.GetLocalURL();
    i = InStr(MapName, "?");
    if (i >= 0)
        MapName = Left(MapName, i);
    i = InStr(MapName, "/");
    if (i >= 0)
        MapName = Mid(MapName, i + 1);
    i = InStr(MapName, ".");
    if (i >= 0)
        MapName = Left(MapName, i);
    if (class'CoopSave'.static.Field(class'CoopSave'.Default.Next, 0) ~= MapName)
        From = class'CoopSave'.static.Point(class'CoopSave'.Default.Next);
    class'CoopSave'.Default.Next = "";
    Log("COOP: level" @ MapName @ "from" @ From);
}

event PostBeginPlay()
{
    local Actor A;
    local TriggerSound T;
    local CoopEar E;
    local CoopProp P;

    Super.PostBeginPlay();
    foreach AllActors(class'Actor', A)
    {
        if (A.Default.bNoDelete && !A.bNoDelete && !A.bStatic)      // see CoopProp
        {
            A.RemoteRole = ROLE_None;
            if (Mover(A) != None && A.StaticMesh != None)
            {
                P = Spawn(class'CoopProp',,, A.Location, A.Rotation);
                if (P != None)
                {
                    P.SetDrawType(DT_StaticMesh);
                    P.StaticMesh = A.StaticMesh;
                    P.SetDrawScale(A.DrawScale);
                    P.SetDrawScale3D(A.DrawScale3D);
                    P.PrePivot = A.PrePivot;
                    P.Src = Mover(A);
                }
                Log("COOP: copy for the guest of" @ A @ P);
            }
        }
        else if (Mover(A) != None)
        {
            Movers[Movers.Length] = Mover(A);
            Moving[Moving.Length] = 0;
        }
    }
    foreach AllActors(class'Actor', A)
        if (HookPoint(A) != None)
            Hooks[Hooks.Length] = HookPoint(A);
    foreach AllActors(class'TriggerSound', T)
        if ((T.hTriggeredSound != None || T.hTriggeredMusic != None) && T.Tag != '')
        {
            E = Spawn(class'CoopEar',, T.Tag, T.Location);
            if (E != None)
                E.Src = T;
        }
}

// The server writes LONE=Level.bLonePlayer in its welcome. With LONE=1 whoever joins believes they are in
// single player and opens a game of their own. So: False only while answering the login, then True
// again, because the campaign's enemies, damage and weapons depend on that value.
event PreLogin(string Options, string Address, out string Error, out string FailCode)
{
    // A player who rejoins after losing the connection takes the place of the one left standing still.
    if (GuestLink() != None)
    {
        PCOf(GuestLink()).Destroy();
        UpdateLinks();
    }
    Super.PreLogin(Options, Address, Error, FailCode);
    if (Error == "")
    {
        Level.bLonePlayer = False;
        bRestoreLone = True;
    }
}

// The level is held until the guest joins, or they would miss the opening scene. CoopHud calls this every frame,
// because Tick does not run while paused.
function bool Hold()
{
    local Controller C;

    RestoreLone();
    for (C = Level.ControllerList; C != None && !bStarted; C = C.nextController)
        if (PlayerController(C) != None && NetConnection(PlayerController(C).Player) != None)
            Start();
    if (!bStarted && Level.Pauser == None && Host() != None)
        Level.Pauser = Host().PlayerReplicationInfo;
    return !bStarted;
}

function Start()
{
    bStarted = True;
    Level.Pauser = None;
    Log("COOP: starting" @ GuestLink());
}

function string Address()
{
    local UdpLink L;
    local InternetLink.IpAddr A;

    if (MyAddress == "")
    {
        L = Spawn(class'UdpLink');
        L.GetLocalIP(A);
        MyAddress = L.IpAddrToString(A);
        L.Destroy();
        if (InStr(MyAddress, ":") >= 0)
            MyAddress = Left(MyAddress, InStr(MyAddress, ":"));
    }
    return MyAddress;
}

function RestoreLone()
{
    if (bRestoreLone)
        Level.bLonePlayer = True;
    bRestoreLone = False;
}

event Tick(float DeltaTime)
{
    RestoreLone();
    if (Level.NextURL != "")
        return;                     // already changing level
    if (bLine && (Line == None || Line.bDeleteMe))
    {
        bLine = False;              // line finished, or cut short: the speaker is dead or has noticed you
        if (GuestLink() != None)
            GuestLink().ClientHush();
    }
    if (RestartAt > 0)
    {
        if (GuestLink() != None)
        {
            SyncMimes(GuestLink());     // whoever just died has to fall on the guest's side too
            SyncFumes(GuestLink());
        }
        if (Level.TimeSeconds > RestartAt)
        {
            RestartAt = 0;
            class'CoopSave'.Default.Next = class'CoopSave'.Default.Last;
            Level.ServerTravel("?restart", False);
        }
        return;
    }
    if (Video != "")
    {
        UpdateVideo(DeltaTime);
        return;
    }

    NextScan -= DeltaTime;
    if (NextScan <= 0)
    {
        NextScan = 0.25;
        UpdateLinks();
        AimAI();
        AimBosses();
        ShowStars();
        ShowGoals(GuestLink());
        if (Links[0] != None && Links[1] != None)
        {
            if (!GuestLink().bLootReady && PCOf(GuestLink()).Pawn != None)
                ToGuest(ResumeMusic, 1, PCOf(OtherLink(GuestLink())).Pawn);
            ShareLoot(Links[0], Links[1]);
            ShareLoot(Links[1], Links[0]);
            GuestLink().ClientRun();
            LookForUse(GuestLink());
            SyncHooks(GuestLink());
            DropDeco(PCOf(GuestLink()).Pawn);
            ShowNear(PCOf(GuestLink()).Pawn);
            SyncHeld(Links[0]);
            SyncHeld(Links[1]);
            LookAtBoth(GuestLink());
            if (!GuestLink().bCine)
            {
                Unmerge(PCOf(Links[0]).Pawn, PCOf(Links[1]).Pawn);
                Unmerge(PCOf(Links[1]).Pawn, PCOf(Links[0]).Pawn);
            }
            if (MapName ~= "Plage00" && int(class'CoopSave'.static.Field(From, 1)) == 0 && !bGameEnded && !class'CoopSave'.Default.bIntro && PCOf(GuestLink()).Pawn != None)
                Intro();
        }
    }
    if (Links[0] == None || Links[1] == None)
        return;
    ShareInfo(Links[0], Links[1]);
    ShareInfo(Links[1], Links[0]);
    UpdateCine();
    EscortBoth();
    SyncSounds(GuestLink());
    SyncMimes(GuestLink());
    SyncFumes(GuestLink());
    SyncLooks(GuestLink());
    ShareBoss(GuestLink());
    UpdateDown(Links[0], Links[1], DeltaTime);
    UpdateDown(Links[1], Links[0], DeltaTime);
}

//------------------------------------------------------------------ videos between missions

// The original plays the opening video in the menu, where the guest is not present yet. Here it starts once you are both in,
// then the first mission starts over for both.
function Intro()
{
    local XIIIPlayerController PC;

    class'CoopSave'.Default.bIntro = True;
    if (!class'VideoPlayer'.static.Open("cine00"))
        return;
    Video = "cine00";
    PCOf(GuestLink()).GotoState('NoMove');
    PC = XIIIPlayerController(PCOf(OtherLink(GuestLink())));
    PC.VP = new class'VideoPlayer';
    PC.GotoState('PlayingVideo');
}

// The video has just started for the host: it starts for the guest too.
function StartVideo()
{
    if (GuestLink() == None)
        return;
    if (Video == "")
        Video = MapInfo.EndMapVideo;
    Log("COOP: video" @ Video @ Level.TimeSeconds);
    GuestLink().bWatching = True;
    GuestLink().ClientVideo(Video);
    Level.bPlayersOnly = True;
}

// During the video the level is held on both PCs (bPlayersOnly): no sounds underneath, and it does not
// slow down a weak PC. At the end CoopHud resumes it and we get here: the level changes when the guest has finished too.
function UpdateVideo(float DeltaTime)
{
    if (class'VideoPlayer'.static.GetStatus() == 1)
        return;
    VideoOver += DeltaTime;
    if (GuestLink() != None && GuestLink().bWatching && VideoOver < 30)
        return;
    Log("COOP: video finished, waiting" @ VideoOver @ Level.TimeSeconds);
    UpdateLinks();
    if (Video == "cine00")
        RestartAt = Level.TimeSeconds;
    else
        Level.ServerTravel(MapInfo.NextMapLevelWithUnr, True);
}

function SkipVideo()
{
    Log("COOP: video skipped");
    class'VideoPlayer'.static.Stop();
    if (GuestLink() != None)
        GuestLink().ClientVideo("");
}

//------------------------------------------------------------------ sounds for the guest

function ToGuest(Sound S, byte Kind, Actor At, optional int A, optional int B, optional int C)
{
    if (S != None && At != None && GuestLink() != None)
        GuestLink().ClientSound(S, Kind, At, At.Location, A, B, C);
}

function SyncSounds(CoopLink G)
{
    local int i;
    local CoopProp P;

    for (i = 0; i < Min(3, Level.MusicVars.Length); i++)
        G.Mood[i] = Clamp(Level.MusicVars[i].Value, 0, 255);
    // State is not replicated: a door opened with the key would stay "locked" for the guest.
    for (i = 0; i < Movers.Length; i++)
        if (Movers[i] != None)
        {
            if (i >= DoorMap.Length)
                DoorMap[i] = Movers[i].KeyRot[1];
            if (i >= DoorState.Length || DoorsFor != G)
            {
                DoorState[i] = Movers[i].InitialState;
                DoorRot[i] = DoorMap[i];
            }
            if (DoorRot[i] != Movers[i].KeyRot[1])
            {
                DoorRot[i] = Movers[i].KeyRot[1];
                G.ClientSwing(Movers[i], Movers[i].KeyPos[1], DoorRot[i]);
            }
            if (DoorState[i] == Movers[i].GetStateName())
                continue;
            DoorState[i] = Movers[i].GetStateName();
            G.ClientDoor(Movers[i], DoorState[i]);
        }
    DoorsFor = G;
    // The cable car in Hual04a, and the doors and panels attached to it, are moved by code that runs only here.
    for (i = 0; i < Movers.Length; i++)
        if (Movers[i] != None)
        {
            if (i >= SlideLoc.Length)
            {
                SlideLoc[i] = Movers[i].Location;
                SlideRot[i] = Movers[i].Rotation;
                SlideEnd[i] = 0;
            }
            if (Movers[i].Location != SlideLoc[i] || Movers[i].Rotation != SlideRot[i])
            {
                SlideLoc[i] = Movers[i].Location;
                SlideRot[i] = Movers[i].Rotation;
                if (!Movers[i].bInterpolating || !Movers[i].bNoDelete || Movers[i].IsA('Telepherique'))   // deletable = recreated on the guest without its path
                    SlideEnd[i] = Level.TimeSeconds + 1;    // one more second after it stops: a message can get lost
            }
            if (Level.TimeSeconds < SlideEnd[i])
                G.ClientSlide(Movers[i], Movers[i].Location, Movers[i].Rotation.Pitch, Movers[i].Rotation.Yaw, Movers[i].Rotation.Roll);
        }
    for (i = 0; i < Movers.Length; i++)
        if (Movers[i] != None && Movers[i].bInterpolating != (Moving[i] > 0))
        {
            if (Moving[i] > 0)
            {
                G.ClientMover(Movers[i], Moving[i]);        // 1 open, 3 closed
                Moving[i] = 0;
            }
            else
            {
                Moving[i] = 3;
                if (Movers[i].bOpening)
                    Moving[i] = 1;
                G.ClientMover(Movers[i], Moving[i] - 1);    // 0 opening, 2 closing
            }
        }
    foreach DynamicActors(class'CoopProp', P)               // the host already sees the original
        if (P.Owner != PCOf(OtherLink(G)).Pawn)
            P.SetOwner(PCOf(OtherLink(G)).Pawn);
}

//------------------------------------------------------------------ effects: see CoopBirths
function Born(Actor A)
{
    local int i;

    if (Level.bStartup)
    {
        if (Projector(A) != None && !A.IsA('CorpseBlood') || A.bNoDelete || A.bStatic)
            return;                             // the guest already has the map's fixed stains
        i = Fumes.Length;
        Fumes.Length = i + 1;
        Fumes[i].bMap = True;
    }
    // Shots fired by the guest are already drawn by their PC. Those of others would be only partly redone, so I send them.
    else if (ShadowProjector(A) != None || A.IsA('Shells') || GuestLink() != None && A.Instigator != None && A.Instigator == PCOf(GuestLink()).Pawn && !A.IsA('BloodShotEmitter') && (A.IsA('ImpactEmitter') || A.IsA('BulletScorch')))
        return;
    else
    {
        for (i = 0; i < Fumes.Length; i++)
            if (Fumes[i].C == None)
                break;                          // slot of a finished one
        if (i >= Fumes.Length)
            Fumes.Length = i + 1;
        Fumes[i].bMap = False;
        Fumes[i].bSent = False;
        Fumes[i].Off = 0;
        Fumes[i].Next = 0;
    }
    Fumes[i].A = A;
    Fumes[i].C = A.Class;
    Fumes[i].Loc = A.Location;
    Fumes[i].Rot = A.Rotation;
}

// The engine sends only what differs from the class default: a wall hidden in the map that later appears,
// or a window that breaks, never reached the guest.
function Watch(Actor A)
{
    local int i;

    i = Looks.Length;
    Looks.Length = i + 1;
    Looks[i].A = A;
    Looks[i].MapSM = A.StaticMesh;
    Looks[i].Amb = A.AmbientSound;
    Looks[i].MapF = LookOf(A);
    if (!A.bNoDelete)
        Looks[i].MapF = -1;                     // recreated from scratch on the guest: I always send the values set in the map
}

function int LookOf(Actor A)
{
    local int F;

    if (A.bHidden || A.DrawType == DT_Mesh && A.Mesh == None)
        F = 1;
    if (A.bCollideActors)
        F = F | 2;
    if (A.bBlockActors)
        F = F | 4;
    if (A.bBlockPlayers)
        F = F | 8;
    return F;
}

function SyncLooks(CoopLink G)
{
    local int i, n, k, F;
    local float Sc;

    if (LooksFor != G || LooksAgain > 0 && Level.TimeSeconds > LooksAgain)
    {
        LooksAgain = 0;                         // a second time after 5 seconds: at first some objects may not have arrived yet
        if (LooksFor != G)
            LooksAgain = Level.TimeSeconds + 5;
        LooksFor = G;
        for (i = 0; i < Looks.Length; i++)
        {
            Looks[i].F = Looks[i].MapF;
            Looks[i].SM = Looks[i].MapSM;
            if (LooksAgain > 0 && Looks[i].A != None)
                Looks[i].Sent = Looks[i].A.Location;
        }
    }
    for (n = 0; n < Min(25, Looks.Length); n++)
    {
        LookAtNow = (LookAtNow + 1) % Looks.Length;
        i = LookAtNow;
        if (Looks[i].A == None || Looks[i].A.bDeleteMe)
            continue;
        if (Looks[i].A.AmbientSound != Looks[i].Amb)
        {
            Looks[i].Amb = Looks[i].A.AmbientSound;
            G.ClientAmbient(Looks[i].A, Looks[i].Amb);
        }
        // Resting in a drawer or on a shelf that moves: the engine sends its position only when it is created.
        if (Pickup(Looks[i].A) != None)
        {
            if (Looks[i].Loc != Looks[i].A.Location)
                Looks[i].Loc = Looks[i].A.Location;     // still moving
            else if (VSize(Looks[i].Loc - Looks[i].Sent) > 4)
            {
                Looks[i].Sent = Looks[i].Loc;
                G.ClientPut(Looks[i].A, Looks[i].Loc, Looks[i].A.Rotation);
            }
        }
        F = LookOf(Looks[i].A);
        if (F == Looks[i].F && Looks[i].A.StaticMesh == Looks[i].SM)
            continue;
        Looks[i].F = F;
        Looks[i].SM = Looks[i].A.StaticMesh;
        Sc = 0;
        if (!Looks[i].A.bNoDelete)
            Sc = Looks[i].A.DrawScale;
        G.ClientLook(Looks[i].A, Looks[i].SM, F, Sc);
        if (++k > 2)
            return;                             // a few at a time: the connection queues at most 128
    }
}

function int OffMask(Emitter E)
{
    local int i, M;

    if (E != None)
        for (i = 0; i < Min(E.Emitters.Length, 16); i++)
            if (E.Emitters[i] != None && E.Emitters[i].Disabled)
                M = M | (1 << i);
    return M;
}

function SyncFumes(CoopLink G)
{
    local int i, N, M;
    local bool bGone;
    local Actor B;
    local name Bone;
    local string S;
    local class<Actor> C;
    local Emitter E;
    local float Sc;

    if (FumesFor != G)
    {
        FumesFor = G;
        for (i = 0; i < Fumes.Length; i++)
            Fumes[i].bSent = False;
    }
    for (i = 0; i < Fumes.Length; i++)
    {
        if (Fumes[i].C == None)
            continue;
        bGone = Fumes[i].A == None || Fumes[i].A.bDeleteMe;
        if (!Fumes[i].bSent)
        {
            if (Fumes[i].bMap && N++ > 3)
                continue;                       // the map's own ones, a few at a time
            Fumes[i].bSent = True;
            B = None;
            Bone = '';
            if (!bGone)
            {
                Fumes[i].Loc = Fumes[i].A.Location;
                Fumes[i].Rot = Fumes[i].A.Rotation;
                if (Fumes[i].A.Base != None && (Pawn(Fumes[i].A.Base) != None || !Fumes[i].A.Base.bStatic && !Fumes[i].A.Base.bWorldGeometry && LevelInfo(Fumes[i].A.Base) == None))
                {
                    B = Fumes[i].A.Base;
                    Bone = Fumes[i].A.AttachmentBone;
                }
                Fumes[i].Off = OffMask(Emitter(Fumes[i].A));
            }
            else if (Fumes[i].bMap)
            {
                Fumes[i].C = None;              // from the map and already removed
                continue;
            }
            Fumes[i].bBased = B != None;
            S = "";
            C = Fumes[i].C;
            if (Fumes[i].bMap && Emitter(Fumes[i].A) != None)
            {
                E = Emitter(Fumes[i].A);
                for (M = 0; M < E.Emitters.Length; M++)
                    if (E.Emitters[M] != None && Left(string(E.Emitters[M]), Len(MapName) + 1) ~= (MapName $ "."))
                        S = S $ string(E.Emitters[M]) $ ",";
                if (S != "")
                    C = class'Emitter';         // I decide when it switches on: its own scripts are not needed there
            }
            M = Fumes[i].Off;
            if (Fumes[i].bMap && M == 0)
                M = -2;                         // not a duplicate of something they already have
            Sc = 1;
            if (!bGone)
                Sc = Fumes[i].A.DrawScale;
            if (Fumes[i].bMap || PCOf(G).Pawn == None || VSize(PCOf(G).Pawn.Location - Fumes[i].Loc) < 6000)
            {
                G.ClientFume(i + 1, C, Fumes[i].Loc, Fumes[i].Rot, B, Bone, S, M, Sc);
                if (!bGone && Fumes[i].A.AmbientSound != None)
                    G.ClientFumeSound(i + 1, Fumes[i].A.AmbientSound);
            }
            if (bGone)
                Fumes[i].C = None;
            continue;
        }
        if (bGone)
        {
            G.ClientFumeSet(i + 1, FUME_REMOVED, False);
            Fumes[i].C = None;
            continue;
        }
        M = OffMask(Emitter(Fumes[i].A));
        if (M != Fumes[i].Off)
        {
            Fumes[i].Off = M;
            G.ClientFumeSet(i + 1, M, Fumes[i].A.GetPropertyText("ForceParticlesSpawn") ~= "True");
        }
        if (!Fumes[i].bBased && Level.TimeSeconds > Fumes[i].Next && VSize(Fumes[i].A.Location - Fumes[i].Loc) > 4)
        {
            Fumes[i].Next = Level.TimeSeconds + 0.08;
            Fumes[i].Loc = Fumes[i].A.Location;
            Fumes[i].Rot = Fumes[i].A.Rotation;
            G.ClientFumeMove(i + 1, Fumes[i].Loc, Fumes[i].Rot);
        }
    }
    while (Fumes.Length > 0 && Fumes[Fumes.Length - 1].C == None)
        Fumes.Length = Fumes.Length - 1;
}

// The engine sends the guest only what is in view: when turning a corner, enemies appeared a moment late.
function ShowNear(Pawn Me)
{
    local Pawn P;

    if (Me != None)
        foreach DynamicActors(class'Pawn', P)
            P.bAlwaysRelevant = IsPlayer(P) || VSize(P.Location - Me.Location) < 1500;
}

// The chair the guest dropped by switching weapon themselves: the game would remove it only on their PC.
function DropDeco(Pawn P)
{
    local Inventory Inv;

    if (P == None || DecoWeapon(P.Weapon) != None || DecoWeapon(P.PendingWeapon) != None)
        return;
    for (Inv = P.Inventory; Inv != None; Inv = Inv.Inventory)
        if (DecoWeapon(Inv) != None && !Inv.IsInState('DownWeapon'))
        {
            if (DecoWeapon(Inv).AmmoType != None)
                DecoWeapon(Inv).AmmoType.Destroy();
            Inv.Destroy();
            return;
        }
}

// The guest has just seen P appear on their PC, without the animations set in the map and without knowing what it is doing.
function Know(CoopLink G, Pawn P)
{
    local int i;

    if (P == None || P.bDeleteMe)
        return;
    if (BaseSoldier(P) != None)
        for (i = 0; i < BaseSoldier(P).SpecificAnimations.Length; i++)
            G.ClientSkel(P, BaseSoldier(P).SpecificAnimations[i]);
    if (Cine2(P) != None)
        for (i = 0; i < Cine2(P).SpecificAnimations.Length; i++)
            G.ClientSkel(P, Cine2(P).SpecificAnimations[i]);
    for (i = 0; i < P.Skins.Length; i++)
        if (P.Skins[i] != None)
            G.ClientSkin(P, i, P.Skins[i]);
    for (i = 0; i < Mimes.Length; i++)
        if (Mimes[i].P == P)
            break;
    if (i >= Mimes.Length)
        Mimes.Length = i + 1;
    Mimes[i].P = P;
    Mimes[i].bNew = True;
    Mimes[i].bHeld = False;
    Mimes[i].Stance = P.Default.AnimStatus;
}

// The engine sends the guest only walking and aiming. Scripted gestures, hits taken and deaths happen here and I report them:
// channel 0 whole body (when a script drives it), 15 gestures, 16 hits and deaths.
function SyncMimes(CoopLink G)
{
    local int i, c;
    local byte Ch, Mode;
    local name Seq;
    local float F, R;
    local bool bDead, bAgain;
    local Pawn P;

    for (i = Mimes.Length - 1; i >= 0; i--)
    {
        P = Mimes[i].P;
        if (P == None || P.bDeleteMe)
        {
            Mimes.Remove(i, 1);
            continue;
        }
        bDead = P.Health <= 0 || P.bIsDead;
        if (Mimes[i].bHeld && P.bPhysicsAnimUpdate && !bDead)
            G.ClientAct(P, 15, '', 1, 0);           // finished: goes back to moving on its own
        Mimes[i].bHeld = !P.bPhysicsAnimUpdate;
        if (Mimes[i].Stance != P.AnimStatus)
        {
            Mimes[i].Stance = P.AnimStatus;
            G.ClientStance(P, P.AnimStatus);
        }
        for (c = 0; c < 3; c++)
        {
            Ch = c;
            if (c > 0)
                Ch = 14 + c;
            Mode = 2 * byte(bDead);
            if (c == 0 && P.bPhysicsAnimUpdate && !bDead)
            {
                Mimes[i].Seq[0] = '';
                continue;
            }
            Seq = '';
            P.GetAnimParams(Ch, Seq, F, R);
            if (c == 0 && P.SimAnim.bAnimLoop)
                Mode = Mode | 1;
            bAgain = F < Mimes[i].Frame[c] - 0.01 && (Mode & 1) == 0;
            Mimes[i].Frame[c] = F;
            if (Seq == '' || Seq == 'None' || (Seq == Mimes[i].Seq[c] && !bAgain && !Mimes[i].bNew))
                continue;
            Mimes[i].Seq[c] = Seq;
            if (F <= 0 || R <= 0)
                R = -1;                             // still blending from the previous pose: that is the speed of the blend
            if (Mimes[i].bNew && (Mode & 1) == 0)
            {
                if (c > 0 && (P.bPhysicsAnimUpdate || F > 0.95))
                    continue;                       // a gesture that has already ended
                if (F > 0.3)
                    R = 0;                          // halfway or finished: go straight to the final pose
            }
            G.ClientAct(P, Ch, Seq, R, Mode);
        }
        Mimes[i].bNew = False;
    }
}

// What: see CoopLink.ClientCry.
function Cry(Pawn P, byte What)
{
    if (BaseSoldier(P) != None && GuestLink() != None)
        GuestLink().ClientCry(P, What, BaseSoldier(P).CodeMesh, BaseSoldier(P).NumeroTimbre);
}

function Killed(Controller Killer, Controller Killed, Pawn KilledPawn, class<DamageType> DamageType)
{
    if (DamageType != None && DamageType.Default.bDieInSilencePlease)
        Cry(KilledPawn, 3);
    else
        Cry(KilledPawn, 2);
    // Otherwise the engine cuts the body off the network before the guest sees it fall: it would stay standing for them.
    if (KilledPawn != None && !IsPlayer(KilledPawn))
        KilledPawn.bPhysicsAnimUpdate = False;
    Super.Killed(Killer, Killed, KilledPawn, DamageType);
}

//------------------------------------------------------------------ players

function CoopLink LinkOf(Controller C)
{
    if (C != None && Links[0] != None && Links[0].Owner == C)
        return Links[0];
    if (C != None && Links[1] != None && Links[1].Owner == C)
        return Links[1];
    return None;
}

function CoopLink OtherLink(CoopLink L)
{
    if (L == Links[0])
        return Links[1];
    return Links[0];
}

// The guest's; None while playing alone.
function CoopLink GuestLink()
{
    if (Links[0] == None || Links[1] == None)
        return None;
    if (NetConnection(PCOf(Links[0]).Player) != None)
        return Links[0];
    return Links[1];
}

function PlayerController PCOf(CoopLink L)
{
    return PlayerController(L.Owner);
}

function UpdateLinks()
{
    local Controller C;
    local int i;

    for (i = 0; i < 2; i++)
        if (Links[i] != None && (Links[i].Owner == None || Links[i].Owner.bDeleteMe))
        {
            Links[i].Destroy();
            Links[i] = None;
        }
    for (C = Level.ControllerList; C != None; C = C.nextController)
        if (PlayerController(C) != None && !C.bDeleteMe && LinkOf(C) == None)
            for (i = 0; i < 2; i++)
                if (Links[i] == None)
                {
                    Links[i] = Spawn(class'CoopLink', C);
                    break;
                }
}

function ShareInfo(CoopLink Me, CoopLink Other)
{
    Me.Buddy = PCOf(Other).Pawn;
    if (Me.Buddy != None)
        Me.BuddyLoc = Me.Buddy.Location;
    if (Me != GuestLink() && Me.Buddy != None && PCOf(Me).Pawn != None && Me.Buddy.Mesh != PCOf(Me).Pawn.Mesh)
        Me.Buddy.Mesh = PCOf(Me).Pawn.Mesh;         // the host put on a disguise (SSH101a): the guest gets it too
    if (PCOf(Other).PlayerReplicationInfo != None)
        Me.BuddyName = PCOf(Other).PlayerReplicationInfo.PlayerName;
    Me.BuddyRope = CoopController(PCOf(Other)).Rope;
    if (PCOf(Other).Player != None && NetConnection(PCOf(Other).Player) == None)
        Me.BuddyRope = CoopController(PCOf(Other)).RopeEnd();
    Me.bBuddyHangs = CoopController(PCOf(Other)).bFollow || CoopController(PCOf(Other)).Solo();
    Me.SelfDown = DownLeft(Me);
    Me.BuddyDown = DownLeft(Other);
}

// The standing player closest to Ref, except Skip.
function Pawn Player(Actor Ref, Pawn Skip)
{
    local Controller C;
    local Pawn Best;

    for (C = Level.ControllerList; C != None; C = C.nextController)
        if (PlayerController(C) != None && C.Pawn != None && C.Pawn != Skip && C.Pawn.Health > 0 && !IsDown(LinkOf(C))
            && (Best == None || VSize(C.Pawn.Location - Ref.Location) < VSize(Best.Location - Ref.Location)))
            Best = C.Pawn;
    return Best;
}

// The AI knows a single player (IAController.XIII): I point it to the closest one each time. If you are close
// to each other the enemies split up: odd-numbered ones take the other player, as long as they can see them.
function AimAI()
{
    local Controller C;
    local Pawn P, Q;

    for (C = Level.ControllerList; C != None; C = C.nextController)
        if (IAController(C) != None && C.Pawn != None && IAController(C).XIII != None)
        {
            if (C.IsInState('Acquisition') && !HasShouted(C))
                Cry(C.Pawn, 1);
            P = Player(C.Pawn, None);
            if (P == None)
                continue;
            if (int(Right(string(C.Name), 1)) % 2 == 1)
            {
                Q = Player(C.Pawn, P);
                if (Q != None && VSize(Q.Location - C.Pawn.Location) < 1.5 * VSize(P.Location - C.Pawn.Location)
                    && FastTrace(Q.Location, C.Pawn.Location))
                    P = Q;
            }
            IAController(C).XIII = P;
        }
}

function bool HasShouted(Controller C)
{
    local int i;

    for (i = 0; i < Shouted.Length; i++)
        if (Shouted[i] == C)
            return True;
    Shouted[i] = C;
    return False;
}

function bool IsPlayer(Actor A)
{
    return Pawn(A) != None && LinkOf(Pawn(A).Controller) != None;
}

// Characters in dialogue look only at the host: from time to time I turn them to the other player. G also gets
// the list of characters near the guest, to turn their heads on the guest's screen.
function LookAtBoth(CoopLink G)
{
    local Controller C;
    local CineController2 CC;
    local Cine2 N;
    local Pawn T, Q;
    local int i, k;

    for (C = Level.ControllerList; C != None; C = C.nextController)
    {
        CC = CineController2(C);
        if (CC == None || Cine2(C.Pawn) == None || C.Pawn.Health <= 0)
            continue;
        N = Cine2(C.Pawn);
        k++;
        if (IsPlayer(N.PeeredActor) || IsPlayer(CC.LockedActor) || IsPlayer(CC.Focus))
        {
            T = PCOf(OtherLink(G)).Pawn;            // in cutscenes there is only him
            if (!G.bCine)
            {
                T = Player(N, None);
                if (T != None && (int(Level.TimeSeconds / LOOK_TIME) + k) % 2 == 1)
                {
                    Q = Player(N, T);
                    if (Q != None && VSize(Q.Location - N.Location) < 1200 && FastTrace(Q.Location, N.Location))
                        T = Q;
                }
            }
            if (T != None)
            {
                if (IsPlayer(N.PeeredActor))
                    N.PeeredActor = T;
                if (IsPlayer(CC.LockedActor))
                    CC.LockedActor = T;
                if (IsPlayer(CC.Focus))
                    CC.Focus = T;
            }
        }
        if (i < 4 && N.PeeredActor != None && !N.bHidden && PCOf(G).Pawn != None && VSize(N.Location - PCOf(G).Pawn.Location) < 2000)
        {
            G.Looker[i] = N;
            G.LookAt[i] = N.PeeredActor;
            i++;
        }
    }
    for (i = i; i < 4; i++)
    {
        G.Looker[i] = None;
        G.LookAt[i] = None;
    }
}

// Prison: the guards with batons know a single prisoner. They push whoever falls behind or
// walks into the guard in front. No switching during a blow, or whoever was hit would stay stuck.
function EscortBoth()
{
    local Pawn P, Q;

    if (Escort == None || Escort.PlayerPawn == None || Escort.PawnMaton1 == None || Escort.PawnMaton2 == None
        || Escort.IsInState('STA_Matraquage') || (Escort.bPauseMaton1 && !Escort.bAttendSonPote && !Escort.bOuvrePorte))
        return;
    P = Player(Escort.PawnMaton2, None);
    if (P == None)
        return;
    Q = Player(Escort.PawnMaton2, P);
    if (Q != None && VSize((Q.Location - Escort.PawnMaton1.Location) * vect(1,1,0)) < Q.CollisionRadius + Escort.PawnMaton1.CollisionRadius + 5)
        P = Q;
    if (P != Escort.PlayerPawn)
        Log("COOP: the guards follow" @ P);
    Escort.PlayerPawn = P;
}

// A point next to P. i goes from 0 to 31.
function vector Beside(Pawn P, int i)
{
    local rotator R;

    R.Yaw = P.Rotation.Yaw + 32768 + (i % 8) * 8192;
    return P.Location + vector(R) * (90 + 60 * ((i / 8) % 2));
}

// The point V next to P where Me can be placed (None = new character). Never through a wall; when possible on flat
// ground at the same height, since players slide down slopes (the last 16 tries accept less).
// Never where a character already stands: appearing on top of someone kills them, and a dead civilian fails the mission.
function bool Spot(Pawn P, int i, Pawn Me, out vector V)
{
    local vector HitLoc, N;
    local Pawn Q;
    local bool bGround;

    V = Beside(P, i);
    if (!FastTrace(V, P.Location))
        return False;
    foreach CollidingActors(class'Pawn', Q, 150, V)
        if (Q != Me && Q.Health > 0 && VSize((Q.Location - V) * vect(1,1,0)) < Q.CollisionRadius + P.CollisionRadius + 10
            && Abs(Q.Location.Z - V.Z) < Q.CollisionHeight + P.CollisionHeight + 10)
            return False;
    if (P.PhysicsVolume.bWaterVolume)
        return True;
    bGround = Trace(HitLoc, N, V - vect(0,0,1) * (P.CollisionHeight + 50), V, False) != None && N.Z > 0.3;
    // Placed just above the ground: snow and soil are solid only from above, and with the feet inside you fall through.
    if (bGround)
        V.Z = HitLoc.Z + P.Default.CollisionHeight + P.CollisionRadius * (Abs(N.X) + Abs(N.Y)) / N.Z + 3;
    return i >= 16 || (bGround && N.Z > 0.75);
}

function bool PutBeside(Pawn P, Pawn Buddy)
{
    local int i;
    local vector V;

    P.Velocity = vect(0,0,0);
    for (i = 0; i < 32; i++)
        if (Spot(Buddy, i, P, V) && P.SetLocation(V))
            return True;
    P.SetCollision(True, False, False);         // no room (hiding place, tunnel): inside the other player, see Unmerge
    if (P.SetLocation(Buddy.Location))
        return True;
    P.SetCollision(True, True, True);
    return False;
}

// A player created inside the other becomes solid again once they separate.
function Unmerge(Pawn P, Pawn Buddy)
{
    if (P != None && Buddy != None && !P.bBlockPlayers && !CoopController(P.Controller).bFollow
        && (VSize((P.Location - Buddy.Location) * vect(1,1,0)) > P.CollisionRadius + Buddy.CollisionRadius + 2
            || Abs(P.Location.Z - Buddy.Location.Z) > P.CollisionHeight + Buddy.CollisionHeight + 2))
        P.SetCollision(True, True, True);
}

function RestartPlayer(Controller aPlayer)
{
    local Pawn Buddy, P;
    local class<Pawn> PC;
    local int i;
    local vector V;

    Buddy = Player(aPlayer, aPlayer.Pawn);
    if (Buddy == None)                          // first player: everything as in the original
    {
        ArmChecks();
        Super.RestartPlayer(aPlayer);
        return;
    }
    if (aPlayer.Pawn != None && aPlayer.Pawn.Health > 0)
        return;

    // Second player: next to the first, and without firing the level start event again.
    PC = class<Pawn>(DynamicLoadObject(DefaultPlayerClassName, class'Class'));
    for (i = 0; i < 32 && P == None; i++)
        if (Spot(Buddy, i, None, V))
            P = Spawn(PC,,, V, Buddy.Rotation);
    if (P == None)                              // no room nearby: inside the other player, see Unmerge
    {
        Buddy.SetCollision(True, False, False);
        P = Spawn(PC,,, Buddy.Location, Buddy.Rotation);
        Buddy.SetCollision(True, True, True);
        if (P != None)
            P.SetCollision(True, False, False);
    }
    if (P == None)
    {
        Log("COOP: no free place next to" @ Buddy);
        return;                                 // try again at the next RestartPlayer
    }
    if (PlayerController(aPlayer) != None)
        PlayerController(aPlayer).bAutoPickup = True;       // the host's option applies here, not the guest's
    aPlayer.Pawn = P;
    aPlayer.PawnClass = PC;
    aPlayer.Possess(P);
    aPlayer.ClientSetRotation(P.Rotation);
    AcceptInventory(P);
    if (MapInfo != None)
        MapInfo.SetUpInitialInventory(XIIIPawn(P));
    Log("COOP: joined" @ aPlayer.PlayerReplicationInfo.PlayerName @ P @ P.Location @ Buddy.Location @ Buddy.Physics @ Buddy.Base);
}

//------------------------------------------------------------------ saves

function XIIISaveGameTrigger FromTrigger()
{
    local XIIISaveGameTrigger T;

    if (From != "")
        foreach AllActors(class'XIIISaveGameTrigger', T)
            if (string(T.Name) ~= class'CoopSave'.static.Field(From, 2))
                return T;
    return None;
}

function ArmChecks()
{
    local XIIISaveGameTrigger T, F;
    local CoopCheck C;

    if (bArmed)
        return;
    bArmed = True;
    F = FromTrigger();
    foreach AllActors(class'XIIISaveGameTrigger', T)
    {
        T.GotoState('');                        // the original must no longer react: it saves in the single-player slot
        if (T == F)
            continue;
        C = Spawn(class'CoopCheck',, T.Tag, T.Location);
        if (C == None)
            continue;
        C.Src = T;
        C.SetCollisionSize(T.CollisionRadius, T.CollisionHeight);
        C.SetCollision(T.bCollideActors, False, False);
    }
}

function NavigationPoint FindPlayerStart(Controller Player, optional byte InTeam, optional string incomingName)
{
    local XIIISaveGameTrigger T;
    local NavigationPoint N;

    T = FromTrigger();
    if (T != None)
        for (N = Level.NavigationPointList; N != None; N = N.nextNavigationPoint)
            if (string(N.Tag) ~= T.TeleporterName)
                return N;
    return Super.FindPlayerStart(Player, InTeam, incomingName);
}

// The host's inventory: carried over from the previous mission, or stored in the point you resume from.
event AcceptInventory(Pawn PlayerPawn)
{
    local bool bHost;

    bHost = !bKitDone && PlayerPawn.Controller == Host();
    bKitDone = bKitDone || bHost;
    if (bHost && From != "")
    {
        EmptyBag(PlayerPawn);
        GiveKit(PlayerPawn);
    }
    else if (bHost)
        Record(0, None);
    Super.AcceptInventory(PlayerPawn);
    if (bHost && From != "")
        Resume(PlayerPawn);
}

// Bosses, frogmen and others that are not IAController pick their target only once, the host, and keep it in
// a variable of their own. Here it switches every 8 seconds, if the next player is standing and reachable.
function AimBosses()
{
    local Controller C;
    local Pawn T, Other;
    local string S;
    local int i;
    local bool bHostOnly, bTurn;

    if (Links[0] == None || Links[1] == None)
        return;
    i = int(Level.TimeSeconds / 8) % 2;
    bTurn = Level.TimeSeconds > NextAim;
    if (bTurn)
        NextAim = Level.TimeSeconds + 4;        // no more often, or it keeps changing its mind in front of a column
    for (C = Level.ControllerList; C != None; C = C.nextController)
    {
        if (IAController(C) != None || PlayerController(C) != None || C.Pawn == None || C.Pawn.Health <= 0)
            continue;
        if (CineController2(C) != None)
        {
            if (C.IsA('MangousteSSH1Controller'))
                AimMangouste(C, PCOf(Links[i]), PCOf(Links[1 - i]));
            continue;
        }
        S = C.GetPropertyText("XIII");
        if (S == "" || S == "None")
            continue;
        T = PCOf(Links[i]).Pawn;
        Other = PCOf(Links[1 - i]).Pawn;
        // Johansson shows the health bar on his target's screen, and his syringe drugs only the host.
        bHostOnly = C.IsA('JohanssonController') && (Boss != C.Pawn || C.IsInState('Piquouse'));
        if (bHostOnly)
        {
            T = Host().Pawn;
            Other = PCOf(GuestLink()).Pawn;
        }
        else if (!bTurn && (Standing(T) || !Standing(Other)) && (Standing(Other) || !Standing(T)))
            continue;                           // both standing, or both down
        if (!GoodTarget(C.Pawn, T) && (!bHostOnly && GoodTarget(C.Pawn, Other) || Standing(Other) && !Standing(T)))
            T = Other;
        if (T != None && InStr(S $ "'", string(T) $ "'") < 0)
        {
            C.SetPropertyText("XIII", string(T));
            Log("COOP: target of" @ C @ C.GetStateName() @ Level.TimeSeconds @ S @ "->" @ C.GetPropertyText("XIII"));
        }
    }
}

function bool Standing(Pawn P)
{
    return P != None && P.Health > 0 && !IsDown(LinkOf(P.Controller));
}

function bool GoodTarget(Pawn Me, Pawn P)
{
    return Standing(P) && P.PhysicsVolume.bWaterVolume == Me.PhysicsVolume.bWaterVolume && FastTrace(P.Location, Me.Location);
}

// Mangouste follows one player (PC) in scenes too, where he freezes them: the guest only while he is really fighting.
function AimMangouste(Controller C, PlayerController T, PlayerController Other)
{
    local string S;

    if (!C.IsInState('STA_Phase01_B_FastAttack') && !C.IsInState('STA_Phase02_D_FastAttack') && !C.IsInState('STA_Phase03_B_FreeFight'))
        T = Host();
    else if (!GoodTarget(C.Pawn, T.Pawn) && Standing(Other.Pawn))
        T = Other;
    S = C.GetPropertyText("PC");
    if (T == None || T.Pawn == None || InStr(S $ "'", string(T) $ "'") >= 0)
        return;
    C.SetPropertyText("PC", string(T));
    Log("COOP: target of" @ C @ C.GetStateName() @ Level.TimeSeconds @ S @ "->" @ C.GetPropertyText("PC"));
    if (T == Host() && PCOf(GuestLink()).IsInState('NoControl'))        // the final scene had already started with the guest
    {
        PCOf(GuestLink()).GotoState('PlayerWalking');
        T.GotoState('NoControl');
        XIIIBaseHud(T.myHUD).AddBossBar(None);
    }
}

function ShareBoss(CoopLink L)
{
    if (Boss != None && (Boss.bDeleteMe || Boss.bIsDead || Boss.Health <= 0))
        Boss = None;
    L.Boss = Boss;
    if (!Host().IsInState('GameEndedFalling'))
    {
        L.Tint = Host().FilterColorWanted;
        L.TintSpeed = Host().FilterColorSpeed;
    }
    if (Boss == None)
        return;
    Boss.bAlwaysRelevant = True;
    L.BossName = Boss.PawnName;
    L.BossHealth = Boss.Health;
    L.BossMax = Boss.Default.Health;
    if (Boss.bBoss && XIIIPawn(Boss) != None)
        L.BossMax = XIIIPawn(Boss).MaxHealth;
}

// Objectives come out in the level's first instant, when the guest has no screen yet: I show them myself.
function ShowGoals(CoopLink L)
{
    local int i;

    if (L == None || L.Buddy == None || L.GoalsWait > 8 || ++L.GoalsWait <= 8)     // two seconds to open your eyes
        return;
    for (i = 0; i < MapInfo.Objectif.Length; i++)
        if (MapInfo.Objectif[i].bPrimary && (!MapInfo.Objectif[i].bCompleted || MapInfo.Objectif[i].bAntiGoal)
            && MapInfo.Objectif[i].GoalText != "")
            L.ClientHudMessage(class<LocalMessage>(DynamicLoadObject("XIII.XIIIGoalMessage", class'Class')),
                2 * int(MapInfo.Objectif[i].bAntiGoal), None, MapInfo.Objectif[i].GoalText);
}

// Whoever appears in the comic panels is often far away, and would be missing on the guest's PC: the panel would stay empty.
function ShowStars()
{
    local CWndSFXTrigger W;
    local Pawn P;
    local int i;

    if (!bStars)
    {
        bStars = True;
        foreach AllActors(class'CWndSFXTrigger', W)
            for (i = 0; i < 4; i++)
                if (W.CamTarget[i] != None)
                    Stars[Stars.Length] = W.CamTarget[i];
    }
    if (Level.TimeSeconds < NextStars)
        return;
    NextStars = Level.TimeSeconds + 2;
    foreach DynamicActors(class'Pawn', P)
        for (i = 0; i < Stars.Length && !P.bAlwaysRelevant; i++)
            if (Stars[i] != None && (P == Stars[i].Instigator || VSize(P.Location - Stars[i].Location) < 300))
                P.bAlwaysRelevant = True;
}

// Called while the game puts the panel on the host's screen.
function ShareWindow(float X, float Y)
{
    local CWndOnTrigger W;
    local CoopLink L;
    local vector Pos, Size, OnoPos, OnoSize;
    local float Moving;
    local int Look, i;
    local string Text;

    L = GuestLink();
    if (L == None)
        return;
    foreach DynamicActors(class'CWndOnTrigger', W)
    {
        if (W == LastWindow || W.iPhase != 1 || W.vScrPosX != int(X) || W.vScrPosY != int(Y) || W.Cam == None || W.Tar == None)
            continue;
        LastWindow = W;
        Pos.X = X;
        Pos.Y = Y;
        Pos.Z = W.CWndFOV * 10;
        Size.X = W.CWndSizeX;
        Size.Y = W.CWndSizeY;
        Size.Z = W.HighLight * 100;
        if (W.bAnimatedInRealtime)
            Moving = W.animationDuration;
        Look = W.CWndAppearFX + W.CWndSoundType * 256;
        if (W.bSeeXIII)
            Look += 65536;
        for (i = 0; i < W.OverlayMsg.Length; i++)
            Text = Text $ W.OverlayMsg[i] $ "|";
        OnoPos.X = W.OnoPosX;
        OnoPos.Y = W.OnoPosY;
        OnoSize.X = W.OnoSize;
        OnoSize.Y = W.OnoSizeY;
        if (Pawn(W.Tar) != None)
            W.Tar.bAlwaysRelevant = True;
        L.ClientWindow(W.Cam.Location, W.Tar, W.Tar.Location + W.vTarOffset, Pos, Size, W.CWndDuration, Moving,
            W.CWndBorderColor, W.FilterColor, W.FilterTexture, Look, Text, W.OnoTexture, OnoPos, OnoSize);
        Log("COOP: comic panel" @ W.Tar @ Pos @ Size @ W.CWndDuration);
        return;
    }
}

function PlayerController Host()
{
    local Controller C;

    for (C = Level.ControllerList; C != None; C = C.nextController)
        if (PlayerController(C) != None && NetConnection(PlayerController(C).Player) == None)
            return PlayerController(C);
    return None;
}

// Like the original checkpoint, for two: a character that either of you sees or carries does not disappear.
function Checkpoint(CoopCheck C, Pawn P)
{
    local XIIISaveGameTrigger T;
    local Pawn Q;
    local int i;

    T = C.Src;
    C.Destroy();
    if (T == None || T.bDeleteMe || RestartAt > 0)
        return;
    CheckpointNumber++;
    Q = Player(P, P);
    if (Q != None)
        for (i = 0; i < T.ActorsToDestroy.Length; i++)
            if (XIIIPawn(T.ActorsToDestroy[i]) != None && (Q.Controller.CanSee(Pawn(T.ActorsToDestroy[i]))
                || (XIIIPawn(Q).LHand != None && XIIIPawn(Q).LHand.pOnShoulder == T.ActorsToDestroy[i])))
                T.ActorsToDestroy[i] = None;
    T.P = XIIIPlayerPawn(P);
    T.CleanMap();
    if (Host() != None)                         // CoopHud passes it on to the guest too
        Host().ReceiveLocalizedMessage(class<LocalMessage>(DynamicLoadObject("XIII.XIIISaveMessage", class'Class')), 1);
    // Some levels fire one before XIII even gets his weapons: it is the start of the mission, already saved.
    if (bKitDone && T.TeleporterName != "" && !(T.TeleporterName ~= "None"))
        Record(CheckpointNumber, T);
    T.Destroy();
}

function Record(int N, XIIISaveGameTrigger T)
{
    local Pawn P, Q;
    local Inventory Inv;
    local array<string> Items;
    local string S, Trig;
    local int i;

    P = Host().Pawn;
    if (P == None)
        return;
    Q = Player(P, P);
    for (Inv = P.Inventory; Inv != None; Inv = Inv.Inventory)
        if (Shareable(Inv))
        {
            Items[Items.Length] = Pack(Inv, Q);
            if (Weapon(Inv) != None && Weapon(Inv).bHaveSlave)
                Items[Items.Length] = Pack(Inv, None);      // given twice it becomes a double weapon
        }
    if (Q != None)                              // medkits the host has run out of and the guest has not
        for (Inv = Q.Inventory; Inv != None; Inv = Inv.Inventory)
            if (Shareable(Inv) && InStr(IdOf(Inv), "/") < 0 && FindLoot(P, IdOf(Inv)) == None)
                Items[Items.Length] = Pack(Inv, None);
    if (T != None)
    {
        Trig = string(T.Name);
        for (i = 0; i < MapInfo.Objectif.Length; i++)
            S = S $ (int(MapInfo.Objectif[i].bCompleted) + 2 * int(MapInfo.Objectif[i].bPrimary) + 4 * int(MapInfo.Objectif[i].bAntiGoal));
    }
    S = Trig $ "|" $ P.Health $ "|" $ P.SpeedFactorLimit $ "|" $ S $ "|";
    if (P.Weapon != None)
        S = S $ P.Weapon.Class.Name;
    if (N > 0)
        class'CoopSave'.Default.bIntro = True;      // mission already under way: no going back to the start
    class'CoopSave'.static.Put(MapName $ "|" $ N, S, Items);
    Log("COOP: saved" @ MapName @ N @ S @ Items.Length @ "objects");
}

// One line per object; for ammo the larger of the two supplies counts, for medkits the average.
function string Pack(Inventory Inv, Pawn Other)
{
    local Inventory B;
    local string S, V;
    local int i;

    if (Other != None)
        B = FindLoot(Other, IdOf(Inv));
    S = string(Inv.Class);
    for (i = 0; i < ArrayCount(Keep); i++)
    {
        V = Inv.GetPropertyText(Keep[i]);
        if (B != None && Keep[i] == "AmmoAmount" && Ammunition(Inv) != None)
            V = string(Max(AmountOf(Inv), AmountOf(B)));
        if (Keep[i] == "Charge" && Inv.IsA('Med') && Other != None && B != None)
            V = string((Inv.Charge + B.Charge + 1) / 2);
        else if (Keep[i] == "Charge" && Inv.IsA('Med') && Links[1] != None)
            V = string((Inv.Charge + 1) / 2);   // only one of you has it
        S = S $ "|" $ V;
    }
    return S;
}

function Unpack(Inventory Inv, string S)
{
    local int i;
    local string V;

    for (i = 0; i < ArrayCount(Keep); i++)
    {
        V = class'CoopSave'.static.Field(S, 3 + i);
        if (V != "")
            Inv.SetPropertyText(Keep[i], V);
    }
}

// Missions that XIII starts without his earlier gear (NextMapKeepInventory of the previous map).
function bool BareStart()
{
    return MapName ~= "Banque01" || MapName ~= "Kello01a" || MapName ~= "SSH101a" || MapName ~= "Sanc01" || MapName ~= "Bateau01";
}

// On restart the engine gives back the bag you entered the level with: added to the saved one, it doubled medkits and ammo.
function EmptyBag(Pawn P)
{
    local array<Inventory> Bag;
    local Inventory Inv;
    local int i;

    for (Inv = P.Inventory; Inv != None; Inv = Inv.Inventory)
        if (Shareable(Inv) || Weapon(Inv) != None)
            Bag[Bag.Length] = Inv;
    for (i = 0; i < Bag.Length; i++)
        if (Bag[i] != None && !Bag[i].bDeleteMe)
            Bag[i].Destroy();
    P.Weapon = None;
}

// Skills and ammo first, then the weapons, which look for them.
function GiveKit(Pawn P)
{
    local class<Inventory> C;
    local Inventory Inv;
    local string S, Key;
    local int i, Turn;

    Key = class'CoopSave'.static.Field(From, 0) $ "|" $ class'CoopSave'.static.Field(From, 1);
    if (int(class'CoopSave'.static.Field(From, 1)) == 0 && BareStart())
        return;                                 // saves made before 24 December 2026 have the wrong weapons here
    for (Turn = 0; Turn < 2; Turn++)
        for (i = 0; i < class'CoopSave'.Default.Kit.Length; i++)
        {
            S = class'CoopSave'.Default.Kit[i];
            if (!class'CoopSave'.static.Under(S, Key))
                continue;
            C = class<Inventory>(DynamicLoadObject(class'CoopSave'.static.Field(S, 2), class'Class'));
            if (C == None || ClassIsChildOf(C, class'Weapon') != (Turn == 1))
                continue;
            Inv = Spawn(C, P,, P.Location);
            if (Inv == None)
                continue;
            Unpack(Inv, S);
            if (XIIIItems(Inv) != None)
                XIIIItems(Inv).EventCausedOnPick = '';
            if (Weapon(Inv) != None)
                Weapon(Inv).PickupAmmoCount = 0;
            Inv.GiveTo(P);
            if (!Inv.bDeleteMe)
                Unpack(Inv, S);                 // GiveTo resets some values to their defaults
            if (Inv.IsA('Med'))
                Inv.Charge = Min(Inv.Charge, 5);    // ponytail: saves made with the old doubling bug hold dozens of them
        }
    for (Inv = P.Inventory; Inv != None; Inv = Inv.Inventory)
        if (Weapon(Inv) != None && !Weapon(Inv).bIsSlave && string(Inv.Class.Name) ~= class'CoopSave'.static.Field(From, 6))
            P.Weapon = Weapon(Inv);
}

function Resume(Pawn P)
{
    local XIIISaveGameTrigger T;
    local MapInfo M;
    local string S;
    local int i, N;

    P.Health = Max(P.Default.Health * 0.25 + 1, int(class'CoopSave'.static.Field(From, 3)));
    T = FromTrigger();
    Log("COOP: resumed from" @ From @ T @ P.Location);
    if (T == None)
        return;
    P.SpeedFactorLimit = float(class'CoopSave'.static.Field(From, 4));
    CheckpointNumber = int(class'CoopSave'.static.Field(From, 1));
    foreach AllActors(class'MapInfo', M)
        break;
    if (M != None)
        M.InitialInv.Length = 0;                // the mission's starting kit is already in the saved one
    S = class'CoopSave'.static.Field(From, 5);
    for (i = 0; M != None && i < Min(Len(S), M.Objectif.Length); i++)
    {
        N = int(Mid(S, i, 1));
        M.Objectif[i].bCompleted = (N & 1) != 0;
        M.Objectif[i].bPrimary = (N & 2) != 0;
        M.Objectif[i].bAntiGoal = (N & 4) != 0;
    }
    ResumeMusic = T.SoundToLaunch;
    if (ResumeMusic != None)
        PlayMusic(ResumeMusic);
    T.CleanMap();
    T.Destroy();
}

// From the host's pause menu.
function RestartFromLast()
{
    if (RestartAt == 0 && Level.NextURL == "")
        RestartAt = FMax(0.01, Level.TimeSeconds);
}

// Freezes or frees a player, here and on their computer.
function Freeze(PlayerController PC, bool bOn)
{
    local name S;

    S = 'PlayerWalking';
    if (bOn)
        S = 'NoMove';
    else if (PC.Pawn != None && PC.Pawn.PhysicsVolume.bWaterVolume)
        S = 'PlayerSwimming';
    CoopController(PC).bWeaponBlock = bOn;
    CoopController(PC).bFollow = False;
    CoopController(PC).Rope = vect(0,0,0);
    PC.GotoState(S);
    if (NetConnection(PC.Player) != None)
        PC.ClientGotoState(S, '');
}

//------------------------------------------------------------------ the guest's switches, level change

// What the game does for the host (XIIIPlayerInteraction), but from the server and with the guest's view.
function Actor UseTarget(XIIIPlayerController PC)
{
    local Actor A;
    local vector Eye, L, N;
    local int i;

    if (PC == None || PC.Pawn == None)
        return None;
    Eye = PC.Pawn.Location + PC.Pawn.EyePosition();
    A = PC.ReturnTrace(L, N, Eye + vector(PC.Rotation) * 160, Eye, True);
    Seen = A;
    if (Switchable(A) || Graspable(XIIIPawn(PC.Pawn), XIIIPawn(A), L, VSize(L - Eye)))
        return A;
    if (!bEaseListed)
    {
        bEaseListed = True;
        foreach AllActors(class'EscortManager', Escort)
            break;
        foreach AllActors(class'Actor', A)
            if (A.bEaseInteract)
                Ease[Ease.Length] = A;
    }
    for (i = 0; i < Ease.Length; i++)
        if (Switchable(Ease[i]) && VSize(Ease[i].Location - Eye) < 160
            && Normal(Ease[i].Location - Eye) dot vector(PC.Rotation) > 0.8 && FastTrace(Ease[i].Location, Eye))
            return Ease[i];
    return None;
}

// The guest already sees doors and breakable objects on their own.
function bool Switchable(Actor A)
{
    return XIIITriggers(A) != None && !A.bDeleteMe && XIIITriggers(A).bCanBeLocked && !A.IsA('CamViewTrigger');
}

// The game's conditions (XIIIPlayerInteraction) for picking up a body, or a hostage from behind.
function bool Graspable(XIIIPawn Me, XIIIPawn P, vector HitLoc, float Dist)
{
    if (Me == None || P == None || P.bDeleteMe || IsPlayer(P) || Me.LHand == None || Me.LHand.pOnShoulder != None)
        return False;
    if (P.bIsDead)
        return P.bSearchable && Me.CanGrabCorpse(P);
    return Dist < 100 && Me.CanTakePrisonner(P) && P.GetDamageSide(HitLoc) >= 6;
}

function LookForUse(CoopLink G)
{
    local XIIIPlayerController PC;
    local XIIIPawn P;
    local Actor A;

    G.UseKind = 0;
    PC = XIIIPlayerController(PCOf(G));
    if (G.bCine || IsDown(G) || XIIIPawn(PC.Pawn) == None || CoopController(PC).bFollow)
        return;
    A = UseTarget(PC);
    P = XIIIPawn(Seen);
    if (P != None && P.bIsDead && P.bSearchable && P.Inventory != None)
        PC.SearchPawn(P);                       // same as for the host: looking at the body is enough
    if (A != None && A.IsA('TyrolTrigger'))
        G.UseKind = 4;
    else if (XIIIPawn(A) != None)
        G.UseKind = 2 + byte(XIIIPawn(A).bIsDead);
    else if (A != None)
        G.UseKind = 1;
    else if (XIIIPawn(PC.Pawn).LHand != None && XIIIPawn(PC.Pawn).LHand.pOnShoulder != None)
        G.UseKind = 5;
}

//------------------------------------------------------------------ hostages, bodies, grappling hook

function Take(CoopLink L, XIIIPawn P)
{
    local XIIIPawn Me;

    Me = XIIIPawn(PCOf(L).Pawn);
    if (Me == None || Me.LHand == None || Me.LHand.pOnShoulder != None)
        return;
    Log("COOP: picks up" @ P @ P.bIsDead);
    Me.LHand.GrabPawn(P);
    Me.CheckMaluses();
    SyncHeld(L);
}

function Drop(CoopLink L)
{
    local XIIIPawn Me;

    Me = XIIIPawn(PCOf(L).Pawn);
    if (Me == None || Me.LHand == None || Me.LHand.pOnShoulder == None || Me.LHand.IsInState('UnGrabbing'))
        return;
    Me.LHand.UnGrabPawn();
    SyncHeld(L);
}

// What a player carries, as seen by the other. The first-person arm stays visible only to its owner.
function SyncHeld(CoopLink L)
{
    local XIIIPawn Me;
    local XIIILeftHand H;

    Me = XIIIPawn(PCOf(L).Pawn);
    if (Me != None)
    {
        Me.bCanBeGrabbed = False;               // or you could take each other hostage
        H = Me.LHand;
    }
    if (L.Held != None && H != None && H.IsInState('UnGrabbing'))
        L.Held.bDrop = True;
    else if (H == None || H.pOnShoulder == None)
    {
        if (L.Held != None)
            L.Held.Destroy();
        L.Held = None;
    }
    else if (L.Held == None || L.Held.bDrop)
    {
        if (L.Held != None)
            L.Held.Destroy();
        L.Held = Spawn(class'CoopHeld', Me,, Me.Location);
        if (L.Held != None)
        {
            L.Held.Mesh = H.pOnShoulder.Mesh;
            L.Held.SetDrawScale(H.pOnShoulder.DrawScale);
            L.Held.bCorpse = H.pOnShoulder.bIsDead;
            L.Held.From = H.pOnShoulder.Location;
            if (!L.Held.bCorpse)
            {
                L.Held.Source = H.pOnShoulder;
                H.pOnShoulder.bAlwaysRelevant = True;       // or, once dropped, it does not reappear for the guest
            }
            if (H.pOnShoulder.Skins.Length > 0)
                L.Held.Skin = H.pOnShoulder.Skins[0];
        }
    }
    if (L.Held != None)
        L.SetHidden(L.Held, Me.bHidden);
    if (H == None || H.TheHeldBody == None)
        return;
    H.TheHeldBody.RemoteRole = ROLE_None;
    if (L != GuestLink())
        return;
    L.SetHidden(H.TheHeldBody, True);
    // If the animation of the guest's arm does not advance here, I finish it.
    if (H.IsInState('Holding'))
        L.Stuck = 0;
    else if (++L.Stuck > 6)
    {
        L.Stuck = 0;
        H.AnimEnd(0);
    }
}

function SyncHooks(CoopLink G)
{
    local int i;

    for (i = 0; i < Hooks.Length; i++)
    {
        if (Hooks[i] == None || (HooksFor == G && HookLoc[i] == Hooks[i].Location && (HookOn[i] == 1) == Hooks[i].bInteractive))
            continue;
        HookLoc[i] = Hooks[i].Location;
        HookOn[i] = byte(Hooks[i].bInteractive);
        G.ClientHookPoint(i, Hooks[i].Location, Hooks[i].RopeLength, Hooks[i].ClimbableHookNavPoint, Hooks[i].bInteractive);
    }
    HooksFor = G;
}

// Same as the original, but the guest leaves first with a message of their own (see ClientGo) and the host
// waits until it has arrived. If the level takes the gear away, it does so for both.
// The guest arrives empty-handed and gets the host's kit (ShareLoot), so nothing is doubled.
function ProcessServerTravel(string URL, bool bItems)
{
    local CoopLink G;
    local Inventory Inv;

    G = GuestLink();
    if (G == None)
    {
        Super.ProcessServerTravel(URL, bItems);
        return;
    }
    Log("COOP: level change" @ URL);
    G.ClientGo();
    PCOf(OtherLink(G)).PreClientTravel();
    if (MapInfo != None && !MapInfo.NextMapKeepInventory)
    {
        // Not by walking the inventory chain: a destroyed weapon takes its ammo with it, and the chain breaks.
        foreach DynamicActors(class'Inventory', Inv)
            if (IsPlayer(Pawn(Inv.Owner)) && (Weapon(Inv) != None || Armor(Inv) != None || Ammunition(Inv) != None || XIIIItems(Inv) != None))
                Inv.Destroy();
    }
    else if (bItems)
        EvenMeds(OtherLink(G), G);
    Level.NextSwitchCountdown = 1.5;
}

// The original starts cutscene and level change for each player: once is enough, from the host.
// Mission failed (objective lost, hostage dead...) or defeat: instead of the menu, restart from the last checkpoint.
function EndGame(PlayerReplicationInfo Winner, string Reason)
{
    Super.EndGame(Winner, Reason);
    if (!bGameEnded)
        return;
    if (GuestLink() != None)
        PCOf(GuestLink()).GotoState('NoMove');
    if (Left(Reason, 12) != "GoalComplete" && RestartAt == 0)
        RestartAt = Level.TimeSeconds + 3.5;
}

//------------------------------------------------------------------ shared loot

// What one player finds (on the ground, on bodies, from an event) also reaches the other: ammo and
// medkits in the same amount, weapons, keys and mission items once. Using something does not take it from the other.
function ShareLoot(CoopLink Me, CoopLink Other)
{
    local bool bGave;
    local Inventory Inv, Next;
    local int i, N;

    if (PCOf(Me).Pawn == None || PCOf(Other).Pawn == None || PCOf(Other).Pawn.Health <= 0)
        return;
    for (Inv = PCOf(Me).Pawn.Inventory; Inv != None; Inv = Next)
    {
        Next = Inv.Inventory;
        if (!Shareable(Inv))
            continue;
        N = AmountOf(Inv);
        i = Me.LootIndex(IdOf(Inv));
        if (N > Me.LootAmount[i] && Inv.IsA('Med') && Me.bLootReady)
            N = SplitMed(Me, Other, Inv, N - Me.LootAmount[i]);
        else if (N > Me.LootAmount[i])
        {
            GiveLoot(Other, Inv, N - Me.LootAmount[i], !Me.bLootReady);
            bGave = True;
        }
        Me.LootAmount[i] = N;
    }
    // Used up or removed: the next one found counts as new. Mission items (with "/") instead
    // stay marked, or one used by a player would come back from the other.
    for (i = 0; i < Me.LootId.Length; i++)
        if (InStr(Me.LootId[i], "/") < 0 && FindLoot(PCOf(Me).Pawn, Me.LootId[i]) == None)
            Me.LootAmount[i] = 0;
    Me.bLootReady = True;
    LoadGuns(PCOf(Other).Pawn, bGave);
}

// Medkits are not doubled: a found one goes to whoever has fewer.
function int SplitMed(CoopLink Me, CoopLink Other, Inventory Inv, int Found)
{
    local Inventory B;
    local int Had;

    B = FindLoot(PCOf(Other).Pawn, IdOf(Inv));
    if (B != None)
        Had = B.Charge;
    Found = Min(Found, (Inv.Charge - Had) / 2);
    if (Found <= 0)
        return Inv.Charge;
    GiveLoot(Other, Inv, Found, False);
    Inv.Charge -= Found;
    return Inv.Charge;
}

// Only the host travels between missions, and the guest gets the same gear: the average each, not the maximum.
function EvenMeds(CoopLink A, CoopLink B)
{
    local Inventory Inv, Mine;

    if (PCOf(A).Pawn == None || PCOf(B).Pawn == None)
        return;
    for (Inv = PCOf(B).Pawn.Inventory; Inv != None; Inv = Inv.Inventory)
        if (Inv.IsA('Med') && FindLoot(PCOf(A).Pawn, IdOf(Inv)) == None && Inv.Charge > 1)
            GiveLoot(A, Inv, Inv.Charge / 2, False);
    for (Inv = PCOf(A).Pawn.Inventory; Inv != None; Inv = Inv.Inventory)
        if (Inv.IsA('Med'))
        {
            Mine = FindLoot(PCOf(B).Pawn, IdOf(Inv));
            if (Mine == None)
                Inv.Charge = (Inv.Charge + 1) / 2;
            else if (Mine.Charge != Inv.Charge)
                Inv.Charge = (Inv.Charge + Mine.Charge + 1) / 2;
        }
}

// The guest would think that a weapon given empty is loaded: at the first shot the count (a byte) would drop below zero and
// the host would no longer let them fire. So it arrives loaded; the total ammo stays the same.
function LoadGuns(Pawn P, bool bNew)
{
    local Inventory Inv;
    local Weapon W, S;

    for (Inv = P.Inventory; Inv != None; Inv = Inv.Inventory)
    {
        W = Weapon(Inv);
        if (W == None || W.bIsSlave || W.AmmoType == None)
            continue;
        S = W.MySlave;
        if (W.ReloadCount > W.Default.ReloadCount || (bNew && W.ReloadCount == 0))
            W.ReloadCount = Min(W.Default.ReloadCount, W.AmmoType.AmmoAmount);
        if (S != None && (S.ReloadCount > S.Default.ReloadCount || (bNew && S.ReloadCount == 0)))
            S.ReloadCount = Clamp(W.AmmoType.AmmoAmount - W.ReloadCount, 0, S.Default.ReloadCount);
    }
}

function bool Shareable(Inventory Inv)
{
    if (Left(string(Inv.Class.Name), 4) ~= "Deco" || Left(string(Inv.Class.Name), 5) ~= "Fists")
        return False;
    if (Weapon(Inv) != None)
        return !Weapon(Inv).bIsSlave;
    return Ammunition(Inv) != None || Armor(Inv) != None || (Powerups(Inv) != None && !Inv.IsA('XIIIThingsToSave'));
}

// Keys all share one class: the name tells them apart.
function string IdOf(Inventory Inv)
{
    if (Keys(Inv) != None)
        return Inv.Class.Name $ "/" $ Inv.ItemName $ "/" $ Keys(Inv).KeyCodeName;
    if (XIIIItems(Inv) != None && !Inv.IsA('Med'))
        return Inv.Class.Name $ "/" $ Inv.ItemName;
    return string(Inv.Class.Name);
}

function int AmountOf(Inventory Inv)
{
    if (Ammunition(Inv) != None)
        return Ammunition(Inv).AmmoAmount;
    if (Inv.IsA('Med') || Armor(Inv) != None)
        return Inv.Charge;
    return 1;
}

function Inventory FindLoot(Pawn P, string Id)
{
    local Inventory Inv;

    for (Inv = P.Inventory; Inv != None; Inv = Inv.Inventory)
        if (Shareable(Inv) && IdOf(Inv) == Id)
            return Inv;
    return None;
}

// The same on-screen notice as when you pick something up.
function Notice(CoopLink To, Inventory Src)
{
    if (Src.PickupClass != None)
        PCOf(To).ReceiveLocalizedMessage(Src.PickupClass.Default.MessageClass, 0,,, Src.PickupClass);
}

function GiveLoot(CoopLink To, Inventory Src, int Extra, bool bFirst)
{
    local Inventory Copy;
    local Pawn P;
    local string Id;
    local int i, Before;

    P = PCOf(To).Pawn;
    Id = IdOf(Src);
    i = To.LootIndex(Id);
    Copy = FindLoot(P, Id);
    if (Copy != None)
    {
        Before = AmountOf(Copy);
        if (bFirst)                             // starting kit: made equal, not added up
        {
            Extra = AmountOf(Src) - Before;
            if (Extra <= 0)
                return;
        }
        if (Ammunition(Copy) != None)
            Ammunition(Copy).AddAmmo(Extra);
        else if (Copy.IsA('Med'))
            Copy.Charge += Extra;
        else if (Armor(Copy) != None)
            Copy.Charge = Max(Copy.Charge, Src.Charge);
        else
            return;
        To.LootAmount[i] += AmountOf(Copy) - Before;
        if (AmountOf(Copy) > Before && !bFirst)
            Notice(To, Src);
        return;
    }
    if (InStr(Id, "/") >= 0 && To.LootAmount[i] > 0)
        return;                                 // already had it and used it
    Copy = Spawn(Src.Class, P,, P.Location);
    if (Copy == None)
        return;
    Copy.ItemName = Src.ItemName;
    Copy.Event = Src.Event;
    Copy.Tag = Src.Tag;
    if (XIIIItems(Copy) != None)
        XIIIItems(Copy).EventCausedOnPick = '';     // the pickup event has already fired
    if (Keys(Copy) != None)
        Keys(Copy).KeyCodeName = Keys(Src).KeyCodeName;
    if (Weapon(Copy) != None)                       // ammo is counted separately
    {
        Weapon(Copy).PickupAmmoCount = 0;
        Weapon(Copy).ReloadCount = 0;
    }
    else if (Ammunition(Copy) != None)
        Ammunition(Copy).AmmoAmount = Extra;
    else if (Copy.IsA('Med') || Armor(Copy) != None)
        Copy.Charge = Extra;
    Copy.GiveTo(P);
    To.LootAmount[i] += Max(1, Extra);
    if (!bFirst)
        Notice(To, Src);
    Log("COOP: shared" @ Id @ Extra @ "with" @ To.BuddyName);
}

//------------------------------------------------------------------ cutscenes

function UpdateCine()
{
    local CoopLink H, G;            // host, guest
    local Pawn P;
    local Actor A;
    local vector L;
    local rotator R;
    local bool bNow;

    G = GuestLink();
    H = OtherLink(G);
    P = PCOf(G).Pawn;
    bNow = PCOf(H).IsInState('NoControl');
    if (bNow)
    {
        PCOf(H).PlayerCalcView(A, L, R);
        G.CamLoc = L;
        G.CamPitch = R.Pitch;
        G.CamYaw = R.Yaw;
        G.CamRoll = R.Roll;
        G.CamFOV = PCOf(H).FOVAngle;
    }
    // The guest disappears during cutscenes and when the host ends up inside them.
    G.HideBody(0, P, bNow || G.Inside(PCOf(H).Pawn, P));
    // Where there is no opening cutscene the engine leaves the guest waiting for a shot that never comes here.
    if (!bNow && !IsDown(G) && P != None && PCOf(G).IsInState('WaitForFirstDisplay'))
        Freeze(PCOf(G), False);
    if (bNow == G.bCine)
        return;
    G.bCine = bNow;
    if (!IsDown(G))
        Freeze(PCOf(G), bNow);
    if (P != None)
    {
        // During a cutscene the guest does not block: otherwise the two bodies end up inside each other.
        P.SetCollision(!bNow, !bNow, !bNow);
        // A cutscene can move XIII, even on top of the guest: at the end the guest reappears next to him.
        if (!bNow && G.Buddy != None && (!NearBuddy(G) || VSize(G.Buddy.Location - P.Location) < 80))
            PutBeside(P, G.Buddy);
    }
    Log("COOP: cutscene" @ bNow);
}

function bool NearBuddy(CoopLink L)
{
    return VSize(L.Buddy.Location - PCOf(L).Pawn.Location) < 600 && FastTrace(L.Buddy.Location, PCOf(L).Pawn.Location);
}

function Relay(PlayerController From, class<LocalMessage> M, int Switch, Pawn Speaker, string Text)
{
    local CoopLink L;

    if (M == None || (M.Name != 'XIIIDialogMessage' && M.Name != 'XIIIGoalMessage'
        && M.Name != 'XIIISaveMessage' && M.Name != 'XIIIEndGameMessage' && M.Name != 'XIIIMissionCompletedMessage'))
        return;
    if (M.Name == 'XIIIDialogMessage' && Switch >= 4)
        return;                     // "cannot carry any more": concerns only the host
    L = LinkOf(From);
    if (L == None)
        return;
    if (NetConnection(From.Player) != None)
    {
        L.ClientHudMessage(M, Switch, Speaker, Text);   // written on the guest's screen, which is a fake one here: the "?!!" of whoever notices them
        return;
    }
    L = OtherLink(L);
    if (L == None)
        return;
    L.ClientHudMessage(M, Switch, Speaker, Text);
    if (M.Name == 'XIIIDialogMessage')
    {
        SendVoice(L, Text);
        Line = XIIIBaseHud(From.myHUD).HudDlg;
        bLine = Line != None;
    }
}

// I build the voice file's name the way DialogueManager.Speak does: level_character_number.
function SendVoice(CoopLink L, string Text)
{
    local DialogueManager D;
    local Actor Talker;
    local int s, t;
    local string Who, Num;

    foreach AllActors(class'DialogueManager', D)
    {
        if (D.LineIndex < 0 || D.LineIndex >= D.Lines.Length)
            continue;
        s = D.Lines[D.LineIndex].SpeakerIndex;
        t = D.Lines[D.LineIndex].SentenceIndex;
        if (s < 0 || t < 0 || s >= D.Speakers.Length || t >= D.Speakers[s].Sentences.Length || D.Speakers[s].Sentences[t] != Text)
            continue;
        Who = D.Speakers[s].PawnName;
        if (Left(Who, 2) ~= "HF")
            Who = Mid(Who, 2);
        else if (Left(Who, 4) ~= "NORM")
            Who = Mid(Who, 4);
        Num = string(t);
        if (t < 10)
            Num = "0" $ Num;
        Talker = D.Speakers[s].Pawn;
        if (Talker != None && Talker.IsA('gennmi'))
            Talker = Talker.Instigator;     // soldier created during the mission
        L.ClientVoice(Level.Title $ "_" $ Who $ "_" $ Num, Talker);
        return;
    }
}

//------------------------------------------------------------------ down, rescue, defeat

function bool IsDown(CoopLink L)
{
    return L != None && L.DownUntil > 0;
}

function bool BothUp()
{
    return Links[0] != None && Links[1] != None && !IsDown(Links[0]) && !IsDown(Links[1]);
}

function byte DownLeft(CoopLink L)
{
    if (!IsDown(L))
        return 0;
    return Max(1, int(L.DownUntil - Level.TimeSeconds));
}

// The rescuer stays exposed: they can barely move and cannot shoot, and if they fall too you have lost.
function UpdateDown(CoopLink Me, CoopLink Other, float DeltaTime)
{
    local Pawn P;

    P = PCOf(Other).Pawn;
    if (!IsDown(Me) || PCOf(Me).Pawn == None || P == None)
        return;
    Me.Help = 255;
    if (!IsDown(Other) && VSize(PCOf(Me).Pawn.Location - P.Location) < RESCUE_DIST)
    {
        if (Other.bHelp && (P.Weapon == None || !P.Weapon.IsInState('NormalFire')))
        {
            Me.Rescue += DeltaTime;
            Me.DownUntil += DeltaTime;          // the timer stops while they are being helped
        }
        else
            Me.Rescue = 0;
        Me.Help = Clamp(100 * Me.Rescue / RESCUE_TIME, 0, 100);
    }
    else
        Me.Rescue = 0;
    Other.Help = Me.Help;
    if (Me.Rescue >= RESCUE_TIME)
    {
        Me.DownUntil = 0;
        PCOf(Me).Pawn.Health = PCOf(Me).Pawn.Default.Health * 0.4;
        if (!Me.bCine)
            Freeze(PCOf(Me), False);
        Log("COOP: revived" @ PCOf(Me).Pawn);
    }
    else if (Level.TimeSeconds > Me.DownUntil)
        Lose(Me);
}

// One lost, both lost: you restart together from the last checkpoint.
function Lose(CoopLink L)
{
    if (RestartAt > 0 || Level.NextURL != "")
        return;
    Log("COOP: defeat" @ PCOf(L).Pawn);
    RestartAt = Level.TimeSeconds + 3.5;        // before the game over menu, which comes after 4 seconds
    EndGame(PCOf(L).PlayerReplicationInfo, "PlayerKilled");
}

function bool PreventDeath(Pawn Killed, Controller Killer, class<DamageType> DamageType, vector HitLocation)
{
    local CoopLink Me, Other;

    Me = LinkOf(Killed.Controller);
    if (Me != None)
        Other = OtherLink(Me);
    if (Me == None || Other == None || PCOf(Other).Pawn == None)
        return Super.PreventDeath(Killed, Killer, DamageType, HitLocation);

    if (DamageType == class'Gibbed' && Killer != None && Killer != Killed.Controller && LinkOf(Killer) != None)
        return True;                            // the two bodies overlapped: the engine would kill the other player
    Killed.Health = 1;
    if (IsDown(Me) || RestartAt > 0 || Level.NextURL != "")
        return True;
    if (IsDown(Other))
    {
        Lose(Me);
        return True;
    }
    Me.DownUntil = Level.TimeSeconds + DOWN_TIME;
    Me.Rescue = 0;
    Other.bHelp = False;                        // the key has to be pressed from now on
    if (Killer == None || (Killer == Killed.Controller && DamageType != None && InStr(Caps(DamageType.Name), "FELL") >= 0))   // where they are they could not be reached
        PutBeside(Killed, PCOf(Other).Pawn);
    Drop(Me);
    Freeze(PCOf(Me), True);
    Log("COOP: down" @ Killed @ DamageType @ Killer @ Killed.Location @ PCOf(Other).Pawn.Location);
    return True;
}

function int ReduceDamage(int Damage, Pawn injured, Pawn instigatedBy, vector HitLocation, vector Momentum, class<DamageType> DamageType)
{
    local CoopLink L;

    if (injured != None)
        L = LinkOf(injured.Controller);
    if (L != None)
    {
        if (IsDown(L) || L.bCine || Video != "" || RestartAt > 0 || Level.NextURL != "")
            return 0;
        if (instigatedBy != None && instigatedBy != injured && LinkOf(instigatedBy.Controller) != None)
            Damage = Max(Min(Damage, 1), Damage * FRIEND_HURT);
        L.LastHurt = Level.TimeSeconds;
        if (Damage > 0 && instigatedBy != None && (IAController(instigatedBy.Controller) != None || instigatedBy == Boss) && BothUp())
            Damage = Damage * ENEMY_HURT;
        if (Damage > 0 && L == GuestLink() && DamageType != None)
            ToGuest(injured.hHitSound, 0, injured, DamageType.Default.SoundType, Damage);
    }
    // HitLocation here is the body part: zero = head, or a stunning blow.
    else if (Damage > 1 && HitLocation != vect(0,0,0) && injured != None && (IAController(injured.Controller) != None || injured == Boss)
        && instigatedBy != None && LinkOf(instigatedBy.Controller) != None && BothUp())
        Damage = Max(1, Damage * ENEMY_TOUGH);
    if (L == None && Damage > 0 && injured != None && injured.Health > Damage && Level.TimeSeconds - LastCry > 0.4)
    {
        LastCry = Level.TimeSeconds;
        Cry(injured, 0);
    }
    return Super.ReduceDamage(Damage, injured, instigatedBy, HitLocation, Momentum, DamageType);
}

//------------------------------------------------------------------ teleport (H key)

function Teleport(CoopLink Me)
{
    local CoopLink Other;
    local string Why;

    Other = OtherLink(Me);
    if (Other == None || PCOf(Me).Pawn == None || PCOf(Other).Pawn == None || Me.bCine || Other.bCine || RestartAt > 0)
        return;
    if (IsDown(Me) || IsDown(Other))
        Why = "One of you is down";
    else if (Level.TimeSeconds - FMax(Me.LastHurt, Other.LastHurt) < CALM_TIME && FMax(Me.LastHurt, Other.LastHurt) > 0)
        Why = "You are under fire";
    else if (Me.Buddy != None && NearBuddy(Me))
        Why = "You are already close";
    else if ((PCOf(Other).Pawn.Physics != PHYS_Walking && PCOf(Other).Pawn.Physics != PHYS_Swimming) || !PutBeside(PCOf(Me).Pawn, PCOf(Other).Pawn))
        Why = "No room there, try again";
    if (Why == "")
        Log("COOP: teleport" @ PCOf(Me).Pawn);
    else if (Level.TimeSeconds > Me.NextWhy)    // while H is held the line would repeat endlessly
    {
        Me.NextWhy = Level.TimeSeconds + 3;
        PCOf(Me).ClientMessage(Why);
    }
}

defaultproperties
{
    MaxPlayers=2
    HUDType="Coop.CoopHud"
    PlayerControllerClassName="Coop.CoopController"
    Keep(0)="Charge"
    Keep(1)="AmmoAmount"
    Keep(2)="MaxAmmo"
    Keep(3)="ReloadCount"
    Keep(4)="AltReloadCount"
    Keep(5)="NumCopies"
    Keep(6)="ItemName"
    Keep(7)="sItemName"
    Keep(8)="KeyCodeName"
    Keep(9)="Event"
    Keep(10)="Tag"
}

// For dialogue, objectives, cutscenes and bosses the game calls XIII the first player in the list, that is the last to join:
// the guest. I put the host back in front before the level starts.
event PostLogin(PlayerController NewPlayer)
{
    local PlayerController H;

    Super.PostLogin(NewPlayer);
    if (!bStarted && NetConnection(NewPlayer.Player) != None)
        Start();                    // before the pause reaches the guest: if the end of it is then lost, their world stays frozen
    H = Host();
    if (H == None || H == NewPlayer)
        return;
    H.RemoveController();
    H.AddController();
}
