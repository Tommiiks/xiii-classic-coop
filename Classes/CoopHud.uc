//=============================================================================
// CoopHud: HUD originale + nome del compagno, freccia quando e' fuori vista, stato "a terra".
//=============================================================================
class CoopHud extends XIIIBaseHud;

const UU_PER_METRO = 83;            // un personaggio e' alto 150 unita', circa 1,80 m

var CoopLink Link;
var float PageTime, PageMoved;                // quando chi ospita si e' mosso, con la pagina iniziale aperta
var string UseText[6];              // indice: CoopLink.UseKind
var bool bSetup;
var bool bUse, bSentUse;            // tasto Usa premuto; quello che sa chi ospita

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

// Un video tra le missioni in corso, o finito e in attesa del livello dopo.
simulated function bool Watching()
{
    if (CoopGameInfo(Level.Game) != None)
        return CoopGameInfo(Level.Game).Video != "";
    return HasLink() && (Link.bVideo || Link.bOver);
}

// Le tre azioni seguenti nel gioco originale valgono solo sul PC di chi preme il tasto:
// per l'amico vanno chieste a chi ospita. Le prime due le chiama CoopController.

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

// Tasto Usa premuto o lasciato, vedi CoopKeys
function CoopHelp(bool bOn)
{
    bUse = bOn;
}

function bool Rescuing()
{
    return HasLink() && (Link.SelfDown > 0 || (Link.BuddyDown > 0 && Link.Help < 255));
}

// Tasto H, vedi CoopKeys
exec function CoopTeleport()
{
    if (HasLink())
        Link.ServerTeleport();
}

// Dialoghi, obiettivi e fine missione esistono solo per chi ospita: li giro all'amico.
simulated function LocalizedMessage(class<LocalMessage> Message, optional int Switch,
    optional PlayerReplicationInfo RelatedPRI_1, optional PlayerReplicationInfo RelatedPRI_2,
    optional Object OptionalObject, optional string CriticalString)
{
    Super.LocalizedMessage(Message, Switch, RelatedPRI_1, RelatedPRI_2, OptionalObject, CriticalString);
    if (CoopGameInfo(Level.Game) != None)
        CoopGameInfo(Level.Game).Relay(PlayerOwner, Message, Switch, Pawn(OptionalObject), CriticalString);
}

// Lo stesso per la barra della vita dei boss e per le vignette in alto: chi parla via radio, scene lontane.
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

// Sul PC dell'amico la vita del boss non arriva da sola: gliela scrivo, poi la barra la disegna il gioco.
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

// La vita di un boss che non e' un XIIIPawn (l'elicottero) sul PC dell'amico il gioco non la calcola: la barra resta
// vuota. La riempio io, con le stesse misure.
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

// Il gioco mostra porte e interruttori solo in singolo: per l'amico fingo il singolo mentre li cerca,
// ma non mentre disegna l'HUD, che altrimenti resterebbe nascosto dall'effetto fumetto d'inizio livello.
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
        if (XIIIConsole(PC.Player.Console) != None)     // F5 e F9 scriverebbero nei salvataggi in singolo: posto occupato
        {
            Q = Spawn(class'XIIIQuickSLManager');
            Q.SetDrawType(DT_None);                     // di suo si vede come un'icona dell'editor, enorme
            XIIIConsole(PC.Player.Console).qsManager = Q;
        }
    }
    if (CoopGameInfo(Level.Game) != None && CoopGameInfo(Level.Game).Hold())
    {
        Black(Canvas);
        Canvas.Font = Canvas.MedFont;
        Print(Canvas, "Aspetto il tuo amico...", Canvas.ClipX * 0.5, Canvas.ClipY * 0.42, 255, 255, 255);
        Print(Canvas, "Il tuo indirizzo in rete:" @ CoopGameInfo(Level.Game).Address(), Canvas.ClipX * 0.5, Canvas.ClipY * 0.5, 255, 255, 255);
        Print(Canvas, "Invio: comincia senza di lui", Canvas.ClipX * 0.5, Canvas.ClipY * 0.58, 170, 170, 170);
        return;
    }
    if (Watching())
    {
        if (class'VideoPlayer'.static.GetStatus() == 1)
            return;
        Black(Canvas);                                      // finito: non si vede il livello rimasto dietro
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
    PC.bAutoPickup = False;             // raccoglie il server: qui creerebbe oggetti fantasma
    Level.bLonePlayer = True;
    Super.PostRender(Canvas);
    Level.bLonePlayer = False;
    PC.bAutoPickup = bAuto;
    if (Level.Pauser != None)
    {
        UseMediumFont(Canvas);
        Print(Canvas, "PAUSA", Canvas.ClipX * 0.5, Canvas.ClipY * 0.4, 255, 255, 255);
    }
}

// La pagina a vignette d'inizio livello si apre quando chi ospita si muove, con un'animazione che va avanti con dt:
// in co-op il gioco non lo aggiorna e la pagina resterebbe li' per sempre. Se poi non bastasse, la chiudo io.
function OpenPage()
{
    dt = FClamp(Level.TimeSeconds - PageTime, 0, 0.1);
    PageTime = Level.TimeSeconds;
    if (PageMoved == 0 && PawnOwner != None && PawnOwner.Velocity != vect(0,0,0))
        PageMoved = Level.TimeSeconds;
    if (PageMoved == 0 || Level.TimeSeconds - PageMoved < 5)
        return;
    Log("COOP: chiudo la pagina iniziale");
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

// Uno dei due e' a terra: chi, quanto tempo resta, cosa fare, a che punto e' il soccorso.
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
        T = Link.BuddyName @ "deve raggiungerti e rialzarti";
        if (Link.Help > 0 && Link.Help < 255)
            T = Link.BuddyName @ "ti sta rialzando";
        Alarm(C, "SEI A TERRA:" @ Link.SelfDown @ "secondi", T);
    }
    else if (Link.BuddyDown > 0)
    {
        T = "Segui la scritta AIUTA e vai a rialzare" @ Link.BuddyName;
        if (Link.Help < 255)
            T = "Tieni premuto E per rialzare" @ Link.BuddyName;
        Alarm(C, Caps(Link.BuddyName) @ "E' A TERRA:" @ Link.BuddyDown @ "secondi", T);
    }
    if (Link.BuddyName == "" || Link.BuddyLoc == vect(0,0,0) || (Link.BuddyDown > 0 && Link.Help < 255))
        return;

    // Se il compagno e' anche qui, la sua posizione locale e' piu' fluida di quella mandata dal server.
    if (Link.Buddy != None)
        Loc = Link.Buddy.Location;
    else
        Loc = Link.BuddyLoc;
    if (Link.BuddyDown == 0)
        Loc.Z += 95;
    Eye = PlayerOwner.Pawn.Location + PlayerOwner.Pawn.EyePosition();
    Dir = Loc - Eye;
    T = Link.BuddyName @ int(VSize(Dir) / UU_PER_METRO) $ "m";
    G = 255;
    if (Link.BuddyDown > 0)
    {
        T = "AIUTA" @ T @ "(" $ Link.BuddyDown $ ")";
        G = 40 + 160 * Abs(Sin(Level.TimeSeconds * 5));     // lampeggia
    }

    GetAxes(PlayerOwner.Rotation, X, Y, Z);
    if (Dir dot X > 0)
        S = PlayerOwner.Player.Console.WorldToScreen(Loc);
    // Piu' in alto o in basso dello schermo: Print lo ferma sul bordo, dalla sua parte.
    if (Dir dot X > 0 && S.X > 0 && S.X < C.ClipX)
        Print(C, T, S.X, S.Y, 255, G, 60);
    else if (Dir dot Y > 0)
        Print(C, T @ ">>", C.ClipX, C.ClipY * 0.5, 255, G, 60);
    else
        Print(C, "<<" @ T, 0, C.ClipY * 0.5, 255, G, 60);
}

defaultproperties
{
    UseText(1)="usa"
    UseText(2)="prendi l'ostaggio"
    UseText(3)="solleva il corpo"
    UseText(4)="teleferica"
    UseText(5)="lascia"
}
