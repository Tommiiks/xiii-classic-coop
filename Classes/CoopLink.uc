//=============================================================================
// CoopLink: uno per giocatore. Porta sul suo computer cio' che riguarda il compagno
// (nome, posizione, a terra) e, all'amico, la telecamera e i testi dei filmati.
//=============================================================================
class CoopLink extends Info;

var HudDialog Line;             // la battuta arrivata da chi ospita, ora sullo schermo
var Pawn Mouth;                 // chi la sta dicendo
var float MouthUntil;
var Pawn Buddy;
var string BuddyName;
var vector BuddyLoc;
var byte SelfDown, BuddyDown;       // secondi rimasti; 0 = in piedi
var byte Help;                      // con uno a terra: percentuale del soccorso; 255 = nessuno abbastanza vicino
var bool bHelp;                     // solo server: tiene premuto Usa
var bool bCine;
var byte UseKind;                   // cosa ha davanti che sul suo PC non esiste, lo cerca il server: vedi CoopHud.UseText
var CoopHeld Held;                  // l'ostaggio o il corpo che porta
var bool bBuddyHangs;               // rampino, teleferica o arrampicata
var vector BuddyRope;               // dove e' agganciato il rampino del compagno; zero = da nessuna parte
var vector CamLoc;
var int CamPitch, CamYaw, CamRoll;  // interi: un rotator replicato perde precisione e la camera scatta
var float CamFOV;

var Pawn Looker[4];                 // personaggi vicini all'amico e chi guardano: il gioco gira le teste
var Actor LookAt[4];                // solo sul PC di chi ospita, sul suo le gira questo attore

var Pawn Boss;                      // il boss con la barra della vita
var int BossHealth, BossMax, GoalsWait;
var string BossName;
var color Tint, WasTint;            // la tinta dello schermo: il rosso degli allarmi, il bianco dei ricordi
var float TintSpeed;

var byte Mood[3];                   // quanti nemici in attesa, in allarme, all'attacco: decidono la musica

var byte WasMood[3];
var array<AudioTrigger> Zones;      // zone con una musica o un suono proprio
var array<byte> InZone;
var float NextZone;
var bool bZones;
var bool bWasCine;
var Pawn WasLooker[4];
var float HeadYaw[4];
var Pawn HidPawn[2];
var byte bHid[2];
var float DownUntil, Rescue, LastHurt, NextWhy;     // solo server
var byte Stuck;
var CoopRope Rope;
var name HangPose;
var rotator FallRot;
var array<HookPoint> Hooks;         // amico: i punti da rampino, che di loro non passano in rete
var float NextOwn;
var bool bWatching;                 // solo server: l'amico sta guardando un video tra le missioni
var bool bVideo, bOver;             // solo amico: in corso, finito
var array<Actor> Fume;              // solo amico: gli effetti che chi ospita mi ha fatto accendere
var array<Pawn> Known;              // solo amico: i personaggi di cui ho gia' chiesto a chi ospita
var DecoWeapon Deco;                // solo amico: la sedia che ha in mano, e l'arma di prima
var Weapon WasGun;
var bool bDeco;
var array<Mover> Slide;             // solo amico: cio' che scorre e dove deve arrivare
var array<vector> SlideTo;

// Solo server: quanto aveva di ogni cosa all'ultimo controllo. Un aumento = l'ha appena trovato.
var array<string> LootId;
var array<int> LootAmount;
var bool bLootReady;                // il primo giro registra solo la dotazione di partenza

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

// Vedi CoopGameInfo.SyncLooks.
simulated function ClientPut(Actor A, vector P, rotator R)
{
    if (Level.NetMode == NM_Client && A != None)
    {
        A.bMovable = True;          // acceso solo nella mappa: qui l'oggetto e' rinato fisso, e il motore rifiuta di spostarlo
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
        A.bAlwaysRelevant = True;               // qui non serve ad altro: segna che la grandezza e' quella vera
    }
    if (A.StaticMesh != SM)
        A.StaticMesh = SM;
    if (A.IsA('BreakableMover') && (F & 1) == 0)
        A.SetPropertyText("BreakedStaticMesh", string(SM));     // la rottura la rifa' il suo PC, ma senza questo pezzo lo nasconde
    A.SetCollision((F & 2) != 0, (F & 4) != 0, (F & 8) != 0);
    A.bHidden = (F & 1) != 0;
    A.RefreshDisplaying();
}

//------------------------------------------------------------------ effetti: vedi CoopGameInfo.SyncFumes
// Due effetti con la stessa particella: alla distruzione il motore la cancella due volte e il gioco cade.
// Owner non basta, in un effetto appena nato e' ancora vuoto.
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

// Path: messo a mano nella mappa. Le sue particelle non passano in rete, le carico dal file della mappa. Solo loro:
// caricare l'effetto intero scriverebbe sopra a un oggetto vivo con lo stesso nome, e il gioco cade.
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
                return;                         // l'ha gia' fatto il mio PC
    A = Spawn(C,,, Loc, Rot);
    if (A == None)
        return;
    while (Path != "")
    {
        i = InStr(Path, ",");
        T = ParticleEmitter(FindObject(Left(Path, i), class'ParticleEmitter'));     // caricate insieme a un'altra che le usa
        if (T == None)
            T = ParticleEmitter(DynamicLoadObject(Left(Path, i), class'ParticleEmitter', True));
        if (T != None && !InUse(T))
            Emitter(A).Emitters[Emitter(A).Emitters.Length] = T;
        else
            Log("COOP: particelle mancanti o gia' in uso" @ Left(Path, i) @ T);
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

// Off -1: chi ospita l'ha tolto.
simulated function ClientFumeSet(int Id, int Off, bool bBurst)
{
    if (Level.NetMode != NM_Client || Id > Fume.Length || Fume[Id - 1] == None)
        return;
    if (Off >= 0)
        Switches(Emitter(Fume[Id - 1]), Off, bBurst);
    else if (Emitter(Fume[Id - 1]) == None || !Emitter(Fume[Id - 1]).AutoDestroy)
        Fume[Id - 1].Destroy();                 // gli altri si spengono da soli
}

simulated function ClientFumeSound(int Id, Sound S)
{
    if (Level.NetMode != NM_Client || Id > Fume.Length || Fume[Id - 1] == None)
        return;
    Fume[Id - 1].AmbientSound = S;
}

// Move e non SetLocation: chi ci sta sopra viene portato.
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
    M.bMovable = True;              // vedi ClientPut
    M.SetRotation(R);
    if (!M.bNoDelete)
    {
        M.bInterpolating = False;   // rinato qui senza i suoi percorsi: il motore lo terrebbe fermo dov'e' nato
        M.SetPhysics(PHYS_None);
    }
    M.RealPosition = P;             // ogni 4 secondi il motore ci rimette qui gli oggetti mobili dell'amico: bicchieri sul bancone che gira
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

// Le ombre sotto i personaggi il gioco le crea solo dove il personaggio nasce davvero.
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

// Vedi CoopGameInfo.SyncMimes. Rate: quanta parte dell'animazione passa in un secondo, 0 = subito la posa finale, -1 = normale.
// Mode: 1 si ripete, 2 e' morto. Seq vuoto = fine del gesto.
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
        P.GotoState('Dying');                       // qui non rialza piu' nessuno a fine animazione
        P.bPhysicsAnimUpdate = False;
        P.AnimBlendParams(12, 0, 0, 0);
        P.AnimBlendParams(14, 0, 0, 0);
        P.AnimBlendParams(15, 0, 0, 0);
    }
    if (Ch == 0)
        P.bPhysicsAnimUpdate = False;
    else if (Left(string(Seq), 3) == "Paf")         // colpito: come XIIIPawn.PlayTakeHit, che poi si spegne da se'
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

// In allerta corrono e aspettano con l'arma puntata.
simulated function ClientStance(Pawn P, name S)
{
    if (Level.NetMode != NM_Client || P == None)
        return;
    P.AnimStatus = S;
    if (P.bPhysicsAnimUpdate && !P.bIsDead)
        P.ChangeAnimation();
}

// Le porte a doppio senso si aprono dal lato opposto a chi spinge, e lo decide solo chi ospita.
simulated function ClientSwing(Mover M, vector P, rotator R)
{
    if (Level.NetMode != NM_Client || M == None)
        return;
    M.KeyPos[1] = P;
    M.KeyRot[1] = R;
    if (M.KeyNum == 1 && !M.bInterpolating)
        M.SetRotation(M.BaseRot + R);           // si era gia' aperta dal lato sbagliato
}

simulated function ClientDoor(Mover M, name S)
{
    if (Level.NetMode != NM_Client || M == None)
        return;
    Log("COOP: porta" @ M @ S);
    if (S == M.Class.Name)
        S = '';                     // cosi' il motore dice "nessuno stato"
    if (!M.IsInState(S))
        M.GotoState(S);
}

// I personaggi appena comparsi qui: chiedo a chi ospita cosa stanno facendo.
simulated function MeetPawns(PlayerController PC)
{
    local Pawn P;
    local Pickup K;
    local int i;

    for (i = Known.Length - 1; i >= 0; i--)
        if (Known[i] == None || Known[i].bDeleteMe)
            Known.Remove(i, 1);
        else if (BaseSoldier(Known[i]) != None && !Known[i].bIsDead && !Known[i].IsAnimating(14))
            Known[i].AnimBlendToAlpha(14, 0, 0.2);  // finito di sparare: BaseSoldier.AnimEnd lo fa solo da chi ospita
    foreach DynamicActors(class'Pickup', K)     // fuori dal gioco in singolo Pickup li ingrandisce di meta', sedie comprese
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

// Sedie, bottiglie e simili le mette in mano (e le toglie, dopo un solo uso) il server: qui rifaccio solo il cambio d'arma.
simulated function SyncDeco(XIIIPlayerController PC)
{
    local Inventory I;
    local Pawn P;

    P = PC.Pawn;
    if (Deco != None && !Deco.bDeleteMe)
    {
        if (Deco.IsInState('ClientFiring') || Deco.IsInState('ClientAltFiring'))
            Deco.Disable('AnimEnd');            // il colpo e' l'ultimo: resta cosi' finche' il server non la toglie
        return;
    }
    if (bDeco)
    {
        bDeco = False;
        Deco = None;
        if (P.Weapon != None && !P.Weapon.bDeleteMe)
            return;                             // ha gia' cambiato arma da se'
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
    Log("COOP: in mano" @ Deco @ "invece di" @ WasGun);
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

// Video tra le missioni, insieme a chi ospita. Vuoto = saltato.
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

// Uscendo da un livello il motore libera gli oggetti prima dell'indice delle collisioni: se l'indice ne tiene uno gia'
// distrutto legge memoria liberata, e ogni tanto il gioco dell'amico va in crash. CollidingActors legge quell'indice.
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
        Log("COOP: appeso" @ A @ A.bDeleteMe @ A.bCollideActors);
        A.SetCollision(True, False, False);
        A.SetCollision(False, False, False);
    }
    Log("COOP: indice" @ n @ "appesi" @ Dead);
}

// Il gioco esegue ClientTravel sul PC sbagliato (quello di chi ospita) e va in crash: glielo chiedo da qui.
// L'amico aspetta il nuovo livello in una mappa vuota sul suo PC, vedi CoopWait. Con ?listen perche' senza rete
// il motore si ferma se la finestra non e' in primo piano.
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

// A: cio' che l'amico ha davanti sul suo PC. None = l'interruttore che vede solo il server.
// ponytail: nessun controllo di distanza, si gioca fra amici; aggiungerlo se la partita diventa pubblica.
function ServerUse(Actor A, bool bBreak)
{
    local XIIIPlayerController PC;
    local Powerups Key;

    PC = XIIIPlayerController(Owner);
    if (PC == None || PC.Pawn == None || DownUntil > 0 || bCine)
        return;
    if (A == None)
        A = CoopGameInfo(Level.Game).UseTarget(PC);
    Log("COOP: usa" @ A);
    if (A == None)
        CoopGameInfo(Level.Game).Drop(Self);
    else if (XIIIPawn(A) != None)
        CoopGameInfo(Level.Game).Take(Self, XIIIPawn(A));
    else if (bBreak)
        A.TakeDamage(50, PC.Pawn, A.Location, vect(0,0,0), class'DamageType');
    else if (Pickup(A) != None)                 // sedie, bottiglie e simili
    {
        if (DecoWeapon(PC.Pawn.Weapon) != None)
            return;                             // una alla volta
        // Il gioco le da' solo a chi le sta mirando, e lo chiede all'interfaccia, che qui l'amico non ha.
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

// Ostaggio o corpo preso: braccio, animazioni e limiti sono quelli del gioco, rifatti sul PC dell'amico.
simulated function SyncHand(XIIIPawn Me)
{
    local bool bHold;

    if (Me.LHand == None)
        return;
    bHold = Held != None && !Held.bDrop;
    if (bHold && Me.LHand.bActive)
        SetHidden(Me.LHand, False);             // il server lo rimanda nascosto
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
    Log("COOP: in braccio" @ Held @ Me.LHand.pOnShoulder @ Me.LHand.GetStateName());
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

// Oggetti e mano sinistra dell'amico: sul suo PC il motore li tiene spenti (sono copie di quelli del server).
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

// Pose del compagno che il gioco non mostrerebbe: a terra come un morto, chino su di me mentre mi rialza,
// aggrappato al rampino, alla teleferica o a una porta.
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
        Buddy.SetRotation(FallRot);             // chi e' a terra puo' guardarsi attorno: il corpo no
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
        Kind = 1;                 // chi parla non e' in vista: testo senza nuvoletta, come le voci fuori campo
    if (PlayerController(Owner) != None && PlayerController(Owner).myHUD != None)
        PlayerController(Owner).myHUD.LocalizedMessage(M, Kind, PlayerController(Owner).PlayerReplicationInfo,, Speaker, Text);
    if (M != None && M.Name == 'XIIIDialogMessage' && PlayerController(Owner) != None && XIIIBaseHud(PlayerController(Owner).myHUD) != None)
        Line = XIIIBaseHud(PlayerController(Owner).myHUD).HudDlg;
}

// Una vignetta di chi ospita, ripresa qui: stessa inquadratura, stesso posto. Size.Z: disturbo dell'immagine, Pos.Z: zoom.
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
    Log("COOP: vignetta" @ Tar @ Pos @ Size @ Secs);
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
            W.Destroy();            // o continua a riprendere sopra le vignette dopo
    if (Level.NetMode == NM_Client && PlayerController(Owner) != None && XIIIBaseHud(PlayerController(Owner).myHUD) != None)
        XIIIBaseHud(PlayerController(Owner).myHUD).EraseCartoonWindows();
}

// I suoni di questo motore non passano in rete: quelli che nascono solo da chi ospita li ripeto qui.
// Kind: 0 suono, 1 musica, 2 voce. A, B e C dipendono dal tipo.
simulated function ClientSound(Sound S, byte Kind, Actor At, vector Loc, int A, int B, int C)
{
    local CoopEar E;

    if (Level.NetMode != NM_Client || S == None)
        return;
    if (At == None)
    {
        // sempre lo stesso punto per lo stesso posto, o un suono continuo non si fermerebbe piu'
        foreach DynamicActors(class'CoopEar', E)
            if (VSize(E.Location - Loc) < 2)
                At = E;
        if (At == None)
            At = Spawn(class'CoopEar',,, Loc);
        if (At == None)
            At = Self;
    }
    Log("COOP: suono" @ Kind @ S @ At);
    switch (Kind)
    {
        case 0: At.PlaySound(S, A, B, C); break;
        case 1: At.PlayMusic(S); break;
        case 2: At.PlayVoice(S, A, B); break;
    }
}

// Grida dei nemici. What: 0 colpito, 1 "eccolo", 2 morte, 3 morte silenziosa.
simulated function ClientCry(Pawn P, byte What, int CodeMesh, int Timbre)
{
    if (Level.NetMode != NM_Client || P == None)
        return;
    Log("COOP: grido" @ What @ P);
    switch (What)
    {
        case 0: P.PlaySndPNJOno(SndOno(DynamicLoadObject("XIIIsound.Onomatopees.hPNJHurt", class'SndOno')), CodeMesh, Timbre); break;
        case 1: P.PlaySndPNJOno(SndOno(DynamicLoadObject("XIIIsound.Onomatopees.hPNJDetect", class'SndOno')), CodeMesh, Timbre); break;
        case 2: P.PlaySndDeathOno(DeathOno(DynamicLoadObject("XIIIsound.Onomatopees.hPNJDeath1", class'DeathOno')), CodeMesh, Timbre); break;
        case 3: P.PlaySndDeathOno(DeathOno(DynamicLoadObject("XIIIsound.Onomatopees.hPNJDeath2", class'DeathOno')), CodeMesh, Timbre); break;
    }
}

// Stesse chiamate di Mover: What 0 si apre, 1 aperta, 2 si chiude, 3 chiusa.
simulated function ClientMover(Mover M, byte What)
{
    local Sound S;

    if (Level.NetMode != NM_Client || M == None)
        return;
    Log("COOP: porta" @ What @ M);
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

// La voce di una battuta, subito dopo il suo testo, che resta a schermo quanto dura la voce.
// Ripetuto finche' il gioco di chi ospita va avanti: qui la fine della pausa puo' perdersi.
simulated function ClientRun()
{
    if (Level.NetMode == NM_Client)
        Level.Pauser = None;
}

// La battuta di chi ospita e' finita prima del tempo: via scritta e voce anche qui.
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

// Chi parla muove la bocca, come fa DialogueManager per chi ospita.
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
    StopVoice();                // una voce via radio che parte sopra un'altra lascia la prima orfana: crash al cambio di livello (LoadSounds)
    Log("COOP: voce" @ Snd @ D @ Who @ PlayStrVoice(Snd, Who));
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

// Musica: il gioco la sceglie da quanti nemici sono in attesa, in allarme, all'attacco.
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

// Come AudioTrigger, che scatta solo da chi ospita.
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

// Dopo aver cambiato bHidden questo motore vuole RefreshDisplaying, altrimenti si vede ancora.
simulated function SetHidden(Actor A, bool bHide)
{
    if (A.bHidden == bHide)
        return;
    A.bHidden = bHide;
    A.RefreshDisplaying();
}

// Corpo e arma in mano, che e' un attore a parte. Slot 0 = il proprio, 1 = il compagno.
// Va richiamata di continuo: l'arma in mano puo' cambiare, e il server puo' rimandare bHidden.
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

// Lo sguardo di Eyes sta dentro il corpo di Body: disegnarlo mostrerebbe l'interno del modello.
// Due giocatori che si toccano restano visibili (distano almeno due raggi).
simulated function bool Inside(Pawn Eyes, Pawn Body)
{
    local vector D;

    if (Eyes == None || Body == None)
        return False;
    D = Eyes.Location + Eyes.EyePosition() - Body.Location;
    return Abs(D.Z) < Body.CollisionHeight + 20 && VSize(D * vect(1,1,0)) < Body.CollisionRadius + 15;
}

// Come fa Cine2 per chi ospita: testa verso chi guarda, se non e' alle spalle.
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

// Sul computer dell'amico questo attore fa da telecamera durante i filmati.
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
        A = DeltaTime * 2.5;                    // chi cade finisce con lo sguardo a terra, come da morto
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
        if (!bWasCine || VSize(CamLoc - Location) > 300)    // stacco di camera
            A = 1;
        SetLocation(Location + (CamLoc - Location) * A);
        SetRotation(Rotation + Normalize(R - Rotation) * A);
        PC.bBehindView = False;
        PC.FOVAngle = CamFOV;
        Level.bCineFrame = True;
        HideBody(0, PC.Pawn, True);
        // filmato in soggettiva: la camera sta nella testa di XIII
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
