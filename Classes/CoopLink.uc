//=============================================================================
// CoopLink: one per player. Brings to their computer what concerns the buddy
// (name, position, down) and, to the guest, the camera and texts of cutscenes.
//=============================================================================
class CoopLink extends Info;

var HudDialog Line;             // the line received from the host, now on screen
var Pawn Mouth;                 // who is saying it
var float MouthUntil;
var Pawn Buddy;
var string BuddyName;
var vector BuddyLoc;
var byte SelfDown, BuddyDown;       // seconds left; 0 = standing
var byte Help;                      // with a player down: rescue percentage; 255 = nobody close enough
var bool bHelp;                     // server only: is holding Use
var bool bCine;
var byte UseKind;                   // what is in front of them that does not exist on their PC, found by the server: see CoopHud.UseText
var CoopHeld Held;                  // the hostage or body they carry
var bool bBuddyHangs;               // grappling hook, zip line or climbing
var vector BuddyRope;               // where the buddy's hook is attached; zero = nowhere
var vector CamLoc;
var int CamPitch, CamYaw, CamRoll;  // integers: a replicated rotator loses precision and the camera stutters
var float CamFOV;

var Pawn Looker[4];                 // characters near the guest and whom they look at: the game turns their heads
var Actor LookAt[4];                // only on the host's PC; on the guest's this actor turns them

var Pawn Boss;                      // the boss with the health bar
var int BossHealth, BossMax, GoalsWait;
var string BossName;
var color Tint, WasTint;            // the screen tint: red for alarms, white for memories
var float TintSpeed;

var byte Mood[3];                   // how many enemies are waiting, alarmed, attacking: they decide the music

var byte WasMood[3];
var array<AudioTrigger> Zones;      // zones with their own music or sound
var array<byte> InZone;
var float NextZone;
var bool bZones;
var bool bWasCine;
var Pawn WasLooker[4];
var float HeadYaw[4];
var Pawn HidPawn[2];
var byte bHid[2];
var float DownUntil, Rescue, LastHurt, NextWhy;     // server only
var byte Stuck;
var CoopRope Rope;
var name HangPose;
var rotator FallRot;
var array<HookPoint> Hooks;         // guest: the hook points, which are not replicated on their own
var float NextOwn;
var bool bWatching;                 // server only: the guest is watching a video between missions
var bool bVideo, bOver;             // guest only: running, finished
var array<Actor> Fume;              // guest only: the effects the host made me switch on
var array<Pawn> Known;              // guest only: the characters I have already asked the host about
var DecoWeapon Deco;                // guest only: the chair in their hands, and the previous weapon
var Weapon WasGun;
var bool bDeco;
var array<Mover> Slide;             // guest only: what is sliding and where it has to end up
var array<vector> SlideTo;

// Server only: how much they had of each thing at the last check. An increase = they have just found it.
var array<string> LootId;
var array<int> LootAmount;
var bool bLootReady;                // the first round only records the starting kit

replication
{
    reliable if (Role == ROLE_Authority)
        Buddy, BuddyName, SelfDown, BuddyDown, Help, bCine, Held, UseKind, BuddyRope, bBuddyHangs, Looker, LookAt, Mood,
        Boss, BossHealth, BossMax, BossName, Tint, TintSpeed;
    unreliable if (Role == ROLE_Authority)
        BuddyLoc, CamLoc, CamPitch, CamYaw, CamRoll, CamFOV;
    reliable if (Role == ROLE_Authority)
        ClientHudMessage, ClientGo, ClientSound, ClientCry, ClientMover, ClientVoice, ClientHush, ClientHookPoint, ClientVideo,
        ClientWindow, ClientEraseWindows, ClientSkel, ClientAct, ClientStance, ClientDoor, ClientSwing, ClientSkin, ClientLook, ClientPut, ClientAmbient,
        ClientFume, ClientFumeSet, ClientFumeSound;
    unreliable if (Role == ROLE_Authority)
        ClientFumeMove, ClientSlide, ClientRun;
    reliable if (Role < ROLE_Authority)
        ServerTeleport, ServerHeal, ServerUse, ServerHelp, ServerWatched, ServerKnow;
}

function ServerTeleport()
{
    CoopGameInfo(Level.Game).Teleport(Self);
}

function ServerHelp(bool bOn)
{
    bHelp = bOn;
}

function ServerKnow(Pawn P)
{
    CoopGameInfo(Level.Game).Know(Self, P);
}

simulated function ClientSkel(Pawn P, MeshAnimation A)
{
    if (Level.NetMode == NM_Client && P != None && A != None)
        P.LinkSkelAnim(A);
}

simulated function ClientSkin(Pawn P, int i, Material M)
{
    if (Level.NetMode != NM_Client || P == None || M == None)
        return;
    if (i >= P.Skins.Length)
        P.Skins.Length = i + 1;
    P.Skins[i] = M;
    P.RefreshDisplaying();
}

simulated function ClientAmbient(Actor A, Sound S)
{
    if (Level.NetMode == NM_Client && A != None)
        A.AmbientSound = S;
}

// See CoopGameInfo.SyncLooks.
simulated function ClientPut(Actor A, vector P, rotator R)
{
    if (Level.NetMode == NM_Client && A != None)
    {
        A.bMovable = True;          // set only in the map: here the object was recreated as fixed, and the engine refuses to move it
        A.SetLocation(P);
        A.SetRotation(R);
    }
}

simulated function ClientLook(Actor A, StaticMesh SM, byte F, float Sc)
{
    if (Level.NetMode != NM_Client || A == None)
        return;
    if (Sc > 0)
    {
        A.SetDrawScale(Sc);
        A.bAlwaysRelevant = True;               // not needed for anything else here: marks that the size is the real one
    }
    if (A.StaticMesh != SM)
        A.StaticMesh = SM;
    if (A.IsA('BreakableMover') && (F & 1) == 0)
        A.SetPropertyText("BreakedStaticMesh", string(SM));     // their PC does the breaking itself, but without this piece it hides it
    A.SetCollision((F & 2) != 0, (F & 4) != 0, (F & 8) != 0);
    A.bHidden = (F & 1) != 0;
    A.RefreshDisplaying();
}

//------------------------------------------------------------------ effects: see CoopGameInfo.SyncFumes
// Two effects with the same particle: on destruction the engine deletes it twice and the game crashes.
// Owner is not enough, it is still empty in an effect that has just been created.
simulated function bool InUse(ParticleEmitter T)
{
    local Emitter E;
    local int i;

    if (T.Owner != None)
        return True;
    foreach AllActors(class'Emitter', E)
        for (i = 0; i < E.Emitters.Length; i++)
            if (E.Emitters[i] == T)
                return True;
    return False;
}

// Path: placed by hand in the map. Its particles are not replicated, so I load them from the map file. Only them:
// loading the whole effect would overwrite a live object with the same name, and the game crashes.
simulated function ClientFume(int Id, class<Actor> C, vector Loc, rotator Rot, Actor B, name Bone, string Path, int Off, float Sc)
{
    local Actor A;
    local ParticleEmitter T;
    local int i;

    if (Level.NetMode != NM_Client || C == None)
        return;
    if (Path == "" && Off != -2)
        foreach RadiusActors(class'Actor', A, 120, Loc)
            if (A.Class == C && !A.bDeleteMe && A.Tag != 'CoopFume')
                return;                         // my PC has already done it
    A = Spawn(C,,, Loc, Rot);
    if (A == None)
        return;
    while (Path != "")
    {
        i = InStr(Path, ",");
        T = ParticleEmitter(FindObject(Left(Path, i), class'ParticleEmitter'));     // loaded together with another one that uses them
        if (T == None)
            T = ParticleEmitter(DynamicLoadObject(Left(Path, i), class'ParticleEmitter', True));
        if (T != None && !InUse(T))
            Emitter(A).Emitters[Emitter(A).Emitters.Length] = T;
        else
            Log("COOP: particles missing or already in use" @ Left(Path, i) @ T);
        Path = Mid(Path, i + 1);
    }
    if (Fume.Length < Id)
        Fume.Length = Id;
    Fume[Id - 1] = A;
    A.Tag = 'CoopFume';
    A.SetDrawScale(Sc);
    Switches(Emitter(A), Max(Off, 0), False);
    if (B != None && Bone != '')
        B.AttachToBone(A, Bone);
    else if (B != None)
        A.SetBase(B);
}

simulated function Switches(Emitter E, int Off, bool bBurst)
{
    local int i;

    if (E != None)
        for (i = 0; i < E.Emitters.Length; i++)
            if (E.Emitters[i] != None)
            {
                E.Emitters[i].Disabled = (Off & (1 << i)) != 0;
                if (bBurst)
                    E.Emitters[i].SpawnParticle(E.Emitters[i].MaxParticles);
            }
}

// Off -1: the host removed it.
simulated function ClientFumeSet(int Id, int Off, bool bBurst)
{
    if (Level.NetMode != NM_Client || Id > Fume.Length || Fume[Id - 1] == None)
        return;
    if (Off >= 0)
        Switches(Emitter(Fume[Id - 1]), Off, bBurst);
    else if (Emitter(Fume[Id - 1]) == None || !Emitter(Fume[Id - 1]).AutoDestroy)
        Fume[Id - 1].Destroy();                 // the others switch off on their own
}

simulated function ClientFumeSound(int Id, Sound S)
{
    if (Level.NetMode != NM_Client || Id > Fume.Length || Fume[Id - 1] == None)
        return;
    Fume[Id - 1].AmbientSound = S;
}

// Move and not SetLocation: whoever stands on it is carried along.
simulated function ClientSlide(Mover M, vector P, int Pitch, int Yaw, int Roll)
{
    local int i;
    local rotator R;

    if (Level.NetMode != NM_Client || M == None)
        return;
    R.Pitch = Pitch;
    R.Yaw = Yaw;
    R.Roll = Roll;
    for (i = 0; i < Slide.Length; i++)
        if (Slide[i] == M)
            break;
    Slide[i] = M;
    SlideTo[i] = P;
    M.bMovable = True;              // see ClientPut
    M.SetRotation(R);
    if (!M.bNoDelete)
    {
        M.bInterpolating = False;   // recreated here without its paths: the engine would keep it where it was created
        M.SetPhysics(PHYS_None);
    }
    M.RealPosition = P;             // every 4 seconds the engine puts the guest's moving objects back here: glasses on the rotating bar
    M.RealRotation = R;
}

simulated function DoSlide(float DeltaTime)
{
    local int i;
    local vector D;

    for (i = Slide.Length - 1; i >= 0; i--)
    {
        D = SlideTo[i] - Slide[i].Location;
        if (VSize(D) > 600)
            Slide[i].SetLocation(SlideTo[i]);
        else
            Slide[i].Move(D * FMin(1, DeltaTime * 12));
        if (VSize(D) < 0.7)
        {
            Slide.Remove(i, 1);
            SlideTo.Remove(i, 1);
        }
    }
}

simulated function ClientFumeMove(int Id, vector Loc, rotator Rot)
{
    if (Level.NetMode != NM_Client || Id > Fume.Length || Fume[Id - 1] == None)
        return;
    Fume[Id - 1].SetLocation(Loc);
    Fume[Id - 1].SetRotation(Rot);
}

// The game creates the shadows under characters only where the character is really spawned.
simulated function Shade(Pawn P)
{
    if (P.bHidden && P.Shadow != None)
    {
        P.Shadow.Destroy();
        P.Shadow = None;
    }
    else if (!P.bHidden && P.bActorShadows && P.Shadow == None)
        P.Shadow = Spawn(class'ShadowProjector', P,, P.Location);
}

// See CoopGameInfo.SyncMimes. Rate: how much of the animation passes in one second, 0 = straight to the final pose, -1 = normal.
// Mode: 1 loops, 2 is dead. Empty Seq = end of the gesture.
simulated function ClientAct(Pawn P, byte Ch, name Seq, float Rate, byte Mode)
{
    local name N;
    local float F, R;

    if (Level.NetMode != NM_Client || P == None)
        return;
    if (Seq == '' || Seq == 'None')
    {
        P.bPhysicsAnimUpdate = True;
        P.AnimBlendToAlpha(15, 0, 0.4);
        P.ChangeAnimation();
        return;
    }
    if (Mode >= 2 && !P.IsInState('Dying'))
    {
        P.bIsDead = True;
        P.GotoState('Dying');                       // here nobody gets back up at the end of the animation
        P.bPhysicsAnimUpdate = False;
        P.AnimBlendParams(12, 0, 0, 0);
        P.AnimBlendParams(14, 0, 0, 0);
        P.AnimBlendParams(15, 0, 0, 0);
    }
    if (Ch == 0)
        P.bPhysicsAnimUpdate = False;
    else if (Left(string(Seq), 3) == "Paf")         // hit: like XIIIPawn.PlayTakeHit, which then fades out by itself
    {
        P.AnimBlendParams(Ch, 0.2 + 0.6 * FRand(), 0, 0);
        P.bPaf = True;
        P.SetTimer(0.2, False);
    }
    else
        P.AnimBlendParams(Ch, 1, 0.1, 0.2);
    if (Rate == 0)
    {
        P.PlayAnim(Seq, 50, 0, Ch);
        return;
    }
    P.PlayAnim(Seq, 1, 0, Ch);
    P.GetAnimParams(Ch, N, F, R);
    if (R <= 0 || Rate < 0)
        Rate = R;
    if (R <= 0)
        return;
    if ((Mode & 1) != 0)
        P.LoopAnim(Seq, Rate / R, 0.2, Ch);
    else
        P.PlayAnim(Seq, Rate / R, 0.12, Ch);
}

// When alerted they run and wait with the weapon raised.
simulated function ClientStance(Pawn P, name S)
{
    if (Level.NetMode != NM_Client || P == None)
        return;
    P.AnimStatus = S;
    if (P.bPhysicsAnimUpdate && !P.bIsDead)
        P.ChangeAnimation();
}

// Two-way doors open away from whoever pushes them, and only the host decides it.
simulated function ClientSwing(Mover M, vector P, rotator R)
{
    if (Level.NetMode != NM_Client || M == None)
        return;
    M.KeyPos[1] = P;
    M.KeyRot[1] = R;
    if (M.KeyNum == 1 && !M.bInterpolating)
        M.SetRotation(M.BaseRot + R);           // it had already opened the wrong way
}

simulated function ClientDoor(Mover M, name S)
{
    if (Level.NetMode != NM_Client || M == None)
        return;
    Log("COOP: door" @ M @ S);
    if (S == M.Class.Name)
        S = '';                     // this is how the engine says "no state"
    if (!M.IsInState(S))
        M.GotoState(S);
}

// Characters that have just appeared here: I ask the host what they are doing.
simulated function MeetPawns(PlayerController PC)
{
    local Pawn P;
    local Pickup K;
    local int i;

    for (i = Known.Length - 1; i >= 0; i--)
        if (Known[i] == None || Known[i].bDeleteMe)
            Known.Remove(i, 1);
        else if (BaseSoldier(Known[i]) != None && !Known[i].bIsDead && !Known[i].IsAnimating(14))
            Known[i].AnimBlendToAlpha(14, 0, 0.2);  // finished shooting: BaseSoldier.AnimEnd does this only on the host
    foreach DynamicActors(class'Pickup', K)     // outside single player Pickup makes them half as big again, chairs included
        if (K.Role < ROLE_Authority && !K.bAlwaysRelevant && Abs(K.DrawScale - K.Default.DrawScale * 1.5) < 0.01)
            K.SetDrawScale(K.Default.DrawScale);
    foreach DynamicActors(class'Pawn', P)
    {
        if (!P.bDeleteMe)
            Shade(P);
        if (P.Role == ROLE_Authority || P.bDeleteMe || P == PC.Pawn || XIIIPlayerPawn(P) != None)
            continue;
        for (i = 0; i < Known.Length; i++)
            if (Known[i] == P)
                break;
        if (i < Known.Length)
            continue;
        Known[i] = P;
        ServerKnow(P);
    }
}

// Chairs, bottles and the like are put in hand (and taken away, after a single use) by the server: here I only redo the weapon switch.
simulated function SyncDeco(XIIIPlayerController PC)
{
    local Inventory I;
    local Pawn P;

    P = PC.Pawn;
    if (Deco != None && !Deco.bDeleteMe)
    {
        if (Deco.IsInState('ClientFiring') || Deco.IsInState('ClientAltFiring'))
            Deco.Disable('AnimEnd');            // this is the last blow: it stays like this until the server removes it
        return;
    }
    if (bDeco)
    {
        bDeco = False;
        Deco = None;
        if (P.Weapon != None && !P.Weapon.bDeleteMe)
            return;                             // has already switched weapon themselves
        P.PendingWeapon = None;
        if (WasGun != None && !WasGun.bDeleteMe)
        {
            P.Weapon = WasGun;
            WasGun.Instigator = P;
            WasGun.BringUp();
        }
        else
            PC.SwitchToBestWeapon();
        return;
    }
    for (I = P.Inventory; I != None; I = I.Inventory)
        if (DecoWeapon(I) != None && DecoWeapon(I).AmmoType != None && !I.bDeleteMe)
            break;
    if (I == None)
        return;
    bDeco = True;
    Deco = DecoWeapon(I);
    WasGun = P.Weapon;
    if (WasGun != None)
        Deco.memWeaponGroup = WasGun.InventoryGroup;
    Deco.membWeaponMode = True;
    PC.bWeaponMode = True;
    PC.bWaitForWeaponMode = True;
    P.PendingWeapon = None;
    P.Weapon = Deco;
    Deco.Instigator = P;
    Deco.BringUp();
    Log("COOP: in hand" @ Deco @ "instead of" @ WasGun);
}

function ServerWatched()
{
    bWatching = False;
}

function ServerHeal()
{
    XIIIPlayerController(Owner).QuickHeal();
}

simulated function VideoEnded()
{
    bVideo = False;
    bOver = True;
    ServerWatched();
}

// Video between missions, together with the host. Empty = skipped.
simulated function ClientVideo(string File)
{
    if (Level.NetMode != NM_Client || PlayerController(Owner) == None)
        return;
    if (File == "")
    {
        class'VideoPlayer'.static.Stop();
        return;
    }
    StopVoice();
    KillAllSounds();
    StopMusic();
    bVideo = True;
    Level.bPlayersOnly = True;
    if (class'VideoPlayer'.static.Open(File))
        class'VideoPlayer'.static.Play();
    Log("COOP: video" @ File @ class'VideoPlayer'.static.GetStatus());
}

// When leaving a level the engine frees the objects before the collision index: if the index still holds a destroyed
// one it reads freed memory, and now and then the guest's game crashes. CollidingActors reads that index.
simulated function Unhash()
{
    local Actor A;
    local int n, Dead;

    foreach CollidingActors(class'Actor', A, 1000000, Location)
    {
        n++;
        if (!A.bDeleteMe && A.bCollideActors)
            continue;
        Dead++;
        Log("COOP: left hanging" @ A @ A.bDeleteMe @ A.bCollideActors);
        A.SetCollision(True, False, False);
        A.SetCollision(False, False, False);
    }
    Log("COOP: index" @ n @ "left hanging" @ Dead);
}

// The game runs ClientTravel on the wrong PC (the host's) and crashes: I ask for it from here.
// The guest waits for the new level in an empty map on their own PC, see CoopWait. With ?listen because without networking
// the engine stops when the window is not in the foreground.
simulated function ClientGo()
{
    local PlayerController PC;

    PC = PlayerController(Owner);
    if (Level.NetMode != NM_Client || PC == None)
        return;
    if (bVideo)
        class'VideoPlayer'.static.Stop();
    Unhash();
    PC.ClientTravel("Empty.unr?listen?Game=Coop.CoopWait?Host=" $ Level.GetAddressURL() $ "?Name=" $ PC.PlayerReplicationInfo.PlayerName, TRAVEL_Absolute, False);
}

// A: what the guest has in front of them on their PC. None = the switch only the server sees.
// ponytail: no distance check, this is played between friends; add one if games ever become public.
function ServerUse(Actor A, bool bBreak)
{
    local XIIIPlayerController PC;
    local Powerups Key;

    PC = XIIIPlayerController(Owner);
    if (PC == None || PC.Pawn == None || DownUntil > 0 || bCine)
        return;
    if (A == None)
        A = CoopGameInfo(Level.Game).UseTarget(PC);
    Log("COOP: uses" @ A);
    if (A == None)
        CoopGameInfo(Level.Game).Drop(Self);
    else if (XIIIPawn(A) != None)
        CoopGameInfo(Level.Game).Take(Self, XIIIPawn(A));
    else if (bBreak)
        A.TakeDamage(50, PC.Pawn, A.Location, vect(0,0,0), class'DamageType');
    else if (Pickup(A) != None)                 // chairs, bottles and the like
    {
        if (DecoWeapon(PC.Pawn.Weapon) != None)
            return;                             // one at a time
        // The game gives them only to whoever is aiming at them, and asks the interface, which the guest does not have here.
        PC.MyInteraction = new(None) class'XIIIPlayerInteraction';
        PC.MyInteraction.TargetActor = A;
        PC.bWeaponMode = True;
        PC.bWaitForWeaponMode = True;
        PC.bPickingUp = True;
        A.Touch(PC.Pawn);
        PC.bPickingUp = False;
        PC.MyInteraction = None;
    }
    else if (XIIIMover(A) != None)
    {
        if (!A.IsInState('PlayerTriggerToggle'))
        {
            Key = PC.TryInteractWithDoor(A);
            if (Key == None && XIIIMover(A).LockedMessage != "")
                ClientHudMessage(class<LocalMessage>(DynamicLoadObject("XIII.XIIIDialogMessage", class'Class')), 1, None, XIIIMover(A).LockedMessage);
        }
        if (Key != None)
            A.Trigger(Key, PC.Pawn);
        else
            XIIIMover(A).PlayerTrigger(PC, PC.Pawn);
    }
    else if (XIIITriggers(A) != None)
    {
        Key = PC.TryInteractWithTrigger(A);
        if (Key != None)
            A.Trigger(Key, PC.Pawn);
        else
            XIIITriggers(A).PlayerTrigger(PC, PC.Pawn);
    }
}

// Hostage or body picked up: arm, animations and limits are the game's own, redone on the guest's PC.
simulated function SyncHand(XIIIPawn Me)
{
    local bool bHold;

    if (Me.LHand == None)
        return;
    bHold = Held != None && !Held.bDrop;
    if (bHold && Me.LHand.bActive)
        SetHidden(Me.LHand, False);             // the server sends it back hidden
    if (Me.LHand.bActive == bHold || Me.LHand.IsInState('UnGrabbing') || (bHold && Held.Body() == None))
        return;
    if (!bHold)
        Me.LHand.UnGrabPawn();
    else
    {
        Held.Source.bIsDead = Held.bCorpse;
        if (Me.Weapon != None && Me.Weapon.bHaveSlave && Me.Weapon.MySlave != None)
            Me.Weapon.MySlave.PutDown();
        Me.LHand.GrabPawn(Held.Source);
        Me.CheckMaluses();
    }
    Log("COOP: carrying" @ Held @ Me.LHand.pOnShoulder @ Me.LHand.GetStateName());
}

simulated function ClientHookPoint(int i, vector Loc, float Length, HookNavPoint Top, bool bOn)
{
    if (Level.NetMode != NM_Client)
        return;
    if (i >= Hooks.Length || Hooks[i] == None)
        Hooks[i] = Spawn(class'HookPoint',,, Loc);
    if (Hooks[i] == None)
        return;
    Hooks[i].SetLocation(Loc);
    Hooks[i].RopeLength = Length;
    Hooks[i].ClimbableHookNavPoint = Top;
    Hooks[i].bInteractive = bOn;
}

// The guest's objects and left hand: on their PC the engine keeps them off (they are copies of the server's).
simulated function OwnThings(XIIIPawn Me)
{
    local Inventory I;

    foreach DynamicActors(class'Inventory', I)
        if (I.Owner == Me && (XIIIItems(I) != None || XIIILeftHand(I) != None))
        {
            I.Role = ROLE_Authority;
            I.Instigator = Me;
            if (XIIILeftHand(I) != None)
                Me.LHand = XIIILeftHand(I);
        }
}

simulated function DrawRope()
{
    if (Rope == None && BuddyRope != vect(0,0,0))
        Rope = Spawn(class'CoopRope');
    if (Rope == None)
        return;
    SetHidden(Rope, BuddyRope == vect(0,0,0) || Buddy == None);
    if (!Rope.bHidden)
        Rope.Stretch(Buddy.GetBoneCoords('X R Hand').Origin, BuddyRope);
}

// Poses of the buddy that the game would not show: on the ground like a dead body, bent over me while reviving me,
// hanging from the grappling hook, the zip line or a door.
simulated function PoseBuddy()
{
    local name N;

    if (Buddy == None)
        return;
    if (BuddyDown > 0)
    {
        N = 'DeathDos';
        if (HangPose != N)
            FallRot = Buddy.Rotation;
        Buddy.SetRotation(FallRot);             // a downed player can look around: the body cannot
    }
    else if (SelfDown > 0 && Help > 0 && Help < 255)
        N = 'SearchGround';
    else if (bBuddyHangs && Buddy.Velocity.Z > 20)
        N = 'ClimbUp';
    else if (bBuddyHangs)
        N = 'DescenteRappel';
    if (N == HangPose)
        return;
    HangPose = N;
    if (N == '')
    {
        Buddy.AnimBlendParams(15, 0, 0.2, 0.4);
        return;
    }
    Buddy.AnimBlendParams(15, 1, 0.2, 0.2);
    if (N == 'DeathDos')
        Buddy.PlayAnim(N,, 0.15, 15);
    else
        Buddy.LoopAnim(N,, 0.2, 15);
}

function int LootIndex(string Id)
{
    local int i;

    for (i = 0; i < LootId.Length; i++)
        if (LootId[i] == Id)
            return i;
    LootId[i] = Id;
    LootAmount[i] = 0;
    return i;
}

simulated function ClientHudMessage(class<LocalMessage> M, int Kind, Pawn Speaker, string Text)
{
    if (Kind == 0 && Speaker == None && M != None && M.Name == 'XIIIDialogMessage')
        Kind = 1;                 // the speaker is out of view: text without a balloon, like off-screen voices
    if (PlayerController(Owner) != None && PlayerController(Owner).myHUD != None)
        PlayerController(Owner).myHUD.LocalizedMessage(M, Kind, PlayerController(Owner).PlayerReplicationInfo,, Speaker, Text);
    if (M != None && M.Name == 'XIIIDialogMessage' && PlayerController(Owner) != None && XIIIBaseHud(PlayerController(Owner).myHUD) != None)
        Line = XIIIBaseHud(PlayerController(Owner).myHUD).HudDlg;
}

// One of the host's comic panels, filmed here: same framing, same place. Size.Z: image noise, Pos.Z: zoom.
simulated function ClientWindow(vector CamAt, Actor Tar, vector TarAt, vector Pos, vector Size, float Secs, float Moving,
    color Border, color Filter, Material FilterTex, int Look, string Text, Texture Ono, vector OnoPos, vector OnoSize)
{
    local CWndOnTrigger W;
    local PlayerController PC;
    local int i;

    PC = PlayerController(Owner);
    if (Level.NetMode != NM_Client || PC == None || PC.Pawn == None || XIIIBaseHud(PC.myHUD) == None)
        return;
    W = Spawn(class'CWndOnTrigger', PC.Pawn);
    if (W == None)
        return;
    W.MyHudForFX = XIIIBaseHud(PC.myHUD);
    W.Cam = Spot(CamAt, Secs);
    if (Tar == None)
        Tar = Spot(TarAt, Secs);
    W.Tar = Tar;
    W.vTarOffset = TarAt - Tar.Location;
    W.vScrPosX = Pos.X;
    W.vScrPosY = Pos.Y;
    W.CWndFOV = Pos.Z / 10;
    W.CWndSizeX = Size.X;
    W.CWndSizeY = Size.Y;
    W.HighLight = Size.Z / 100;
    W.CWndDuration = Secs;
    W.bAnimatedInRealtime = Moving > 0;
    W.animationDuration = Moving;
    W.CWndBorderColor = Border;
    W.FilterColor = Filter;
    W.FilterTexture = FilterTex;
    W.CWndAppearFX = Look & 255;
    W.CWndSoundType = (Look >> 8) & 255;
    W.bSeeXIII = Look >= 65536;
    for (i = InStr(Text, "|"); i >= 0; i = InStr(Text, "|"))
    {
        W.OverlayMsg[W.OverlayMsg.Length] = Left(Text, i);
        Text = Mid(Text, i + 1);
    }
    W.OnoTexture = Ono;
    W.OnoPosX = OnoPos.X;
    W.OnoPosY = OnoPos.Y;
    W.OnoSize = OnoSize.X;
    W.OnoSizeY = OnoSize.Y;
    Log("COOP: comic panel" @ Tar @ Pos @ Size @ Secs);
    W.Timer();
}

simulated function Actor Spot(vector Loc, float Secs)
{
    local Actor A;

    A = Spawn(class'CoopSpot',,, Loc);
    A.LifeSpan = Secs + 2;
    return A;
}

simulated function ClientEraseWindows()
{
    local CWndBase W;

    if (Level.NetMode == NM_Client)
        foreach DynamicActors(class'CWndBase', W)
            W.Destroy();            // or it keeps filming over the panels that follow
    if (Level.NetMode == NM_Client && PlayerController(Owner) != None && XIIIBaseHud(PlayerController(Owner).myHUD) != None)
        XIIIBaseHud(PlayerController(Owner).myHUD).EraseCartoonWindows();
}

// This engine's sounds are not replicated: those that exist only on the host I repeat here.
// Kind: 0 sound, 1 music, 2 voice. A, B and C depend on the kind.
simulated function ClientSound(Sound S, byte Kind, Actor At, vector Loc, int A, int B, int C)
{
    local CoopEar E;

    if (Level.NetMode != NM_Client || S == None)
        return;
    if (At == None)
    {
        // always the same point for the same place, or a continuous sound would never stop
        foreach DynamicActors(class'CoopEar', E)
            if (VSize(E.Location - Loc) < 2)
                At = E;
        if (At == None)
            At = Spawn(class'CoopEar',,, Loc);
        if (At == None)
            At = Self;
    }
    Log("COOP: sound" @ Kind @ S @ At);
    switch (Kind)
    {
        case 0: At.PlaySound(S, A, B, C); break;
        case 1: At.PlayMusic(S); break;
        case 2: At.PlayVoice(S, A, B); break;
    }
}

// Enemy shouts. What: 0 hit, 1 "there he is", 2 death, 3 silent death.
simulated function ClientCry(Pawn P, byte What, int CodeMesh, int Timbre)
{
    if (Level.NetMode != NM_Client || P == None)
        return;
    Log("COOP: shout" @ What @ P);
    switch (What)
    {
        case 0: P.PlaySndPNJOno(SndOno(DynamicLoadObject("XIIIsound.Onomatopees.hPNJHurt", class'SndOno')), CodeMesh, Timbre); break;
        case 1: P.PlaySndPNJOno(SndOno(DynamicLoadObject("XIIIsound.Onomatopees.hPNJDetect", class'SndOno')), CodeMesh, Timbre); break;
        case 2: P.PlaySndDeathOno(DeathOno(DynamicLoadObject("XIIIsound.Onomatopees.hPNJDeath1", class'DeathOno')), CodeMesh, Timbre); break;
        case 3: P.PlaySndDeathOno(DeathOno(DynamicLoadObject("XIIIsound.Onomatopees.hPNJDeath2", class'DeathOno')), CodeMesh, Timbre); break;
    }
}

// Same calls as Mover: What 0 opening, 1 open, 2 closing, 3 closed.
simulated function ClientMover(Mover M, byte What)
{
    local Sound S;

    if (Level.NetMode != NM_Client || M == None)
        return;
    Log("COOP: door" @ What @ M);
    switch (What)
    {
        case 0: M.PlaySound(M.OpeningSound); S = M.OpeningMusic; break;
        case 1: M.PlaySound(M.OpenedSound); S = M.OpenedMusic; break;
        case 2: M.PlaySound(M.ClosingSound); S = M.ClosingMusic; break;
        case 3: M.PlaySound(M.ClosedSound); S = M.ClosedMusic; break;
    }
    if (What == 0 || What == 2)
        M.PlaySound(M.MoveAmbientSound);
    if (S != None)
        M.PlayMusic(S);
    if (!M.bMusicOnlyOnce)
        return;
    switch (What)
    {
        case 0: M.OpeningMusic = None; break;
        case 1: M.OpenedMusic = None; break;
        case 2: M.ClosingMusic = None; break;
        case 3: M.ClosedMusic = None; break;
    }
}

// The voice of a line, right after its text, which stays on screen as long as the voice lasts.
// Repeated while the host's game is running: the end of the pause can get lost here.
simulated function ClientRun()
{
    if (Level.NetMode == NM_Client)
        Level.Pauser = None;
}

// The host's line ended early: remove text and voice here too.
simulated function ClientHush()
{
    local XIIIBaseHud H;

    if (Level.NetMode != NM_Client || PlayerController(Owner) == None)
        return;
    StopVoice();
    MouthUntil = 0;
    H = XIIIBaseHud(PlayerController(Owner).myHUD);
    if (H != None && H.HudDlg != None && H.HudDlg == Line)
    {
        H.HudDlg.Destroy();
        H.HudDlg = None;
    }
}

// The speaker moves their mouth, as DialogueManager does for the host.
simulated function MoveMouth()
{
    local rotator R;

    if (Mouth == None)
        return;
    if (Level.TimeSeconds < MouthUntil && Mouth.Health > 0)
    {
        R.Roll = -1000;
        Mouth.SetBoneRotation('X Jaw', R,, Abs(Sin(Level.TimeSeconds * 7)));
        return;
    }
    Mouth.SetBoneRotation('X Jaw', R,, 0);
    Mouth = None;
}

simulated function ClientVoice(string Snd, Actor Who)
{
    local float D;
    local XIIIBaseHud H;

    if (Level.NetMode != NM_Client || PlayerController(Owner) == None)
        return;
    D = GetWaveDuration(Snd);
    StopVoice();                // a radio voice starting over another leaves the first one orphaned: crash at level change (LoadSounds)
    Log("COOP: voice" @ Snd @ D @ Who @ PlayStrVoice(Snd, Who));
    MouthUntil = 0;
    MoveMouth();
    Mouth = Pawn(Who);
    MouthUntil = Level.TimeSeconds + D;
    H = XIIIBaseHud(PlayerController(Owner).myHUD);
    if (H != None && H.HudDlg != None && D > 0)
    {
        H.HudDlg.MyMessage.EndOfLife = D + 1 + Level.TimeSeconds;
        H.HudDlg.MyMessage.Lifetime = D + 1;
    }
}

// Music: the game picks it from how many enemies are waiting, alarmed, attacking.
simulated function SyncMood()
{
    if (Level.MusicVars.Length < 3)
        return;
    while (WasMood[0] < Mood[0]) { WasMood[0]++; Level.IncAttente(); }
    while (WasMood[1] < Mood[1]) { WasMood[1]++; Level.IncAlerte(); }
    while (WasMood[2] < Mood[2]) { WasMood[2]++; Level.IncAttaque(); }
    while (WasMood[2] > Mood[2]) { WasMood[2]--; Level.DecAttaque(); }
    while (WasMood[1] > Mood[1]) { WasMood[1]--; Level.DecAlerte(); }
    while (WasMood[0] > Mood[0]) { WasMood[0]--; Level.DecAttente(); }
}

// Like AudioTrigger, which fires only on the host.
simulated function SyncZones(Pawn P)
{
    local AudioTrigger T;
    local Actor At;
    local int i;
    local bool bIn;

    if (!bZones)
    {
        bZones = True;
        foreach AllActors(class'AudioTrigger', T)
        {
            Zones[Zones.Length] = T;
            InZone[InZone.Length] = 0;
        }
    }
    for (i = 0; i < Zones.Length; i++)
    {
        T = Zones[i];
        bIn = T.Encompasses(P);
        if (bIn == (InZone[i] == 1))
            continue;
        InZone[i] = byte(bIn);
        At = T;
        if (T.SoundActor != None)
            At = T.SoundActor;
        if (!bIn)
        {
            T.PlayMusic(T.UntouchMusic);
            At.PlaySound(T.UntouchSound);
        }
        else if (!T.bOnlyOnce || T.TouchCounter == 0)
        {
            T.TouchCounter++;
            T.PlayMusic(T.TouchMusic);
            At.PlaySound(T.TouchSound);
        }
    }
}

// After changing bHidden this engine needs RefreshDisplaying, otherwise the object is still visible.
simulated function SetHidden(Actor A, bool bHide)
{
    if (A.bHidden == bHide)
        return;
    A.bHidden = bHide;
    A.RefreshDisplaying();
}

// Body and held weapon, which is a separate actor. Slot 0 = your own, 1 = the buddy's.
// Has to be called all the time: the held weapon can change, and the server can send bHidden again.
simulated function HideBody(int Slot, Pawn P, bool bHide)
{
    local InventoryAttachment A;

    if (HidPawn[Slot] != P)
    {
        HidPawn[Slot] = P;
        bHid[Slot] = 0;
    }
    if (P == None || (!bHide && bHid[Slot] == 0))
        return;
    bHid[Slot] = byte(bHide);
    SetHidden(P, bHide);
    foreach P.BasedActors(class'InventoryAttachment', A)
        SetHidden(A, bHide || A.Default.bHidden);
}

// The view of Eyes is inside the body of Body: drawing it would show the inside of the model.
// Two players touching each other stay visible (they are at least two radii apart).
simulated function bool Inside(Pawn Eyes, Pawn Body)
{
    local vector D;

    if (Eyes == None || Body == None)
        return False;
    D = Eyes.Location + Eyes.EyePosition() - Body.Location;
    return Abs(D.Z) < Body.CollisionHeight + 20 && VSize(D * vect(1,1,0)) < Body.CollisionRadius + 15;
}

// As Cine2 does for the host: head towards whoever they look at, unless that is behind them.
simulated function TurnHeads(float DeltaTime)
{
    local int i;
    local float N;
    local rotator R;

    for (i = 0; i < 4; i++)
    {
        if (WasLooker[i] != Looker[i])
        {
            HeadYaw[i] = 0;
            WasLooker[i] = Looker[i];
        }
        if (Looker[i] == None || Looker[i].Health <= 0)
            continue;
        N = 0;
        if (LookAt[i] != None)
        {
            R = rotator(LookAt[i].Location - Looker[i].Location);
            N = ((R.Yaw - Looker[i].Rotation.Yaw + 32768) & 65535) - 32768;
            if (Abs(N) > 15000)
                N = 0;
        }
        HeadYaw[i] += (N - HeadYaw[i]) * FMin(1, DeltaTime * 3);
        R = rot(0,0,0);
        R.Roll = HeadYaw[i];
        Looker[i].SetBoneRotation('X Head', R,, 0.75);
    }
}

// On the guest's computer this actor acts as the camera during cutscenes.
simulated event Tick(float DeltaTime)
{
    local PlayerController PC;
    local rotator R;
    local float A;

    PC = PlayerController(Owner);
    if (PC != None && Viewport(PC.Player) != None)
    {
        PoseBuddy();
        DrawRope();
        A = DeltaTime * 2.5;                    // whoever falls ends up looking at the ground, like when dead
        if (SelfDown == 0)
            A = -A;
        CoopController(PC).DownView = FClamp(CoopController(PC).DownView + A, 0, 1);
    }
    if (Level.NetMode != NM_Client || PC == None || PC.Player == None)
        return;
    if (bVideo || bOver)
        return;
    DoSlide(DeltaTime);
    NextOwn -= DeltaTime;
    if (NextOwn <= 0 && XIIIPawn(PC.Pawn) != None)
    {
        NextOwn = 0.25;
        OwnThings(XIIIPawn(PC.Pawn));
        MeetPawns(PC);
        SyncHand(XIIIPawn(PC.Pawn));
    }
    if ((bCine || SelfDown > 0) && XIIIPlayerController(PC).bHooked && XIIIPlayerController(PC).HookUsed != None)
        XIIIPlayerController(PC).HookUsed.Release();
    if (PC.Pawn != None)
        SyncDeco(XIIIPlayerController(PC));
    TurnHeads(DeltaTime);
    MoveMouth();
    SyncMood();
    if (Tint != WasTint)
    {
        WasTint = Tint;
        PC.FilterColorWanted = Tint;
        PC.FilterColorSpeed = TintSpeed;
    }
    NextZone -= DeltaTime;
    if (NextZone <= 0 && PC.Pawn != None)
    {
        NextZone = 0.25;
        SyncZones(PC.Pawn);
    }
    if (bCine)
    {
        R.Pitch = CamPitch;
        R.Yaw = CamYaw;
        R.Roll = CamRoll;
        A = FMin(1, DeltaTime * 12);
        if (!bWasCine || VSize(CamLoc - Location) > 300)    // camera cut
            A = 1;
        SetLocation(Location + (CamLoc - Location) * A);
        SetRotation(Rotation + Normalize(R - Rotation) * A);
        PC.bBehindView = False;
        PC.FOVAngle = CamFOV;
        Level.bCineFrame = True;
        HideBody(0, PC.Pawn, True);
        // first-person cutscene: the camera is inside XIII's head
        HideBody(1, Buddy, Buddy != None && VSize(CamLoc - Buddy.Location) < 130);
        if (PC.ViewTarget != Self)
            PC.SetViewTarget(Self);
    }
    else
        HideBody(1, Buddy, Inside(PC.Pawn, Buddy));
    if (bWasCine && !bCine)
    {
        Level.bCineFrame = False;
        HideBody(0, PC.Pawn, False);
        PC.FOVAngle = PC.DefaultFOV;
        if (PC.Pawn != None)
            PC.SetViewTarget(PC.Pawn);
    }
    bWasCine = bCine;
}

defaultproperties
{
    RemoteRole=ROLE_SimulatedProxy
    bAlwaysRelevant=True
    bSkipActorPropertyReplication=False
    NetUpdateFrequency=30
    NetPriority=3
}
