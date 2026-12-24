//=============================================================================
// CoopHeld: l'ostaggio o il corpo che un giocatore porta, visto dall'altro. Il gioco lo disegna solo in soggettiva.
//=============================================================================
class CoopHeld extends Actor;

var Material Skin;
var bool bCorpse;
var XIIIPawn Source;
var vector From;            // dov'era quando e' stato preso
var bool bDrop;             // lo sta lasciando
var bool bTaken, bArm;
var byte Doing;             // 1 presa, 2 attesa, 3 cammina, 4 rilascio
var vector Hold;            // dove lo tiene il braccio in soggettiva, misurato nel gioco

replication
{
    reliable if (Role == ROLE_Authority)
        Skin, bCorpse, bDrop, Source, From;
}

// Chi muore esce dalla rete: ogni PC ha il suo cadavere, e quello dell'amico si riconosce dal posto.
simulated function XIIIPawn Body()
{
    local XIIIPawn P;
    local float Best;

    if (Source != None || !bCorpse || Level.NetMode != NM_Client)
        return Source;
    Best = 300;
    foreach DynamicActors(class'XIIIPawn', P)
        if (P.bTearOff && P.DrawType != DT_None && P.Mesh == Mesh && VSize(P.Location - From) < Best)
        {
            Best = VSize(P.Location - From);
            Source = P;
        }
    return Source;
}

simulated function bool Mine()
{
    return Pawn(Owner) != None && Pawn(Owner).Controller != None;
}

simulated event Tick(float DeltaTime)
{
    local rotator R;

    if (Owner == None)
        return;
    if (Level.NetMode == NM_Client && bCorpse && !bTaken && !Mine() && Body() != None)
    {
        bTaken = True;
        Source.BeingGrabbed();
    }
    if (Skins.Length == 0 && Skin != None)
        Skins[0] = Skin;
    R.Yaw = Owner.Rotation.Yaw;
    SetLocation(Owner.Location + (Hold >> R));
    SetRotation(R);
    Act();
    // Il braccio di chi porta: solo quello. Gambe, spari e ricariche (canali fino a 14) restano quelli di sempre.
    if (!Mine() && Owner.Mesh != None)
    {
        Arm(Pawn(Owner), 1 - byte(bDrop));
        if (!bArm)
            Owner.LoopAnim('WaitNeutreBrasCroises',, 0.2, 16);
        bArm = True;
    }
}

simulated function Arm(Pawn P, float Alpha)
{
    P.AnimBlendParams(16, Alpha, 0.2, 0.2, 'X L Clavicle');
}

// Le stesse animazioni della soggettiva: presa, attesa, strattoni mentre si cammina, rilascio.
simulated function Act()
{
    local byte Want;

    if (bDrop)
        Want = 4;
    else if (Doing == 0 || (Doing == 1 && IsAnimating()))
        Want = 1;
    else if (!bCorpse && VSize(Owner.Velocity * vect(1,1,0)) > 40)
        Want = 3;
    else
        Want = 2;
    if (Want == Doing && (Want == 1 || Want == 4 || IsAnimating()))
        return;
    Doing = Want;
    if (Want == 1)
        PlayAnim(Pick('OtageSelect', 'CadavreSelect'));
    else if (Want == 2)
        LoopAnim(Pick('OtageWait', 'CadavreWait'),, 0.2);
    else if (Want == 3)
        LoopAnim('OtageMov',, 0.2);
    else
        PlayAnim(Pick('OtageDownKill', 'CadavreDown'),, 0.1);
}

simulated function name Pick(name Alive, name Dead)
{
    if (bCorpse)
        return Dead;
    return Alive;
}

simulated event Destroyed()
{
    if (bArm && Pawn(Owner) != None)
        Arm(Pawn(Owner), 0);
    if (bTaken && Source != None && Owner != None)
        Source.UnGrabbed(Owner.Location - vect(0,0,50), vector(Owner.Rotation));
}

defaultproperties
{
    DrawType=DT_Mesh
    RemoteRole=ROLE_SimulatedProxy
    bReplicateMovement=False
    bAlwaysRelevant=True
    bOwnerNoSee=True
    Hold=(X=17.5,Y=16.8,Z=113.5)
}
