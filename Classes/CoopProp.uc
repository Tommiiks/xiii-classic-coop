//=============================================================================
// CoopProp: copia, per l'amico, di un oggetto mobile che il suo gioco non sa ricreare (razzi, pezzi della
// teleferica, faro del mirador): segnati "cancellabili" nella mappa, lo farebbero andare in crash.
// Chi ospita continua a vedere e usare l'originale.
//=============================================================================
class CoopProp extends Actor;

var Mover Src;

event Tick(float DeltaTime)
{
    if (Role < ROLE_Authority)
        return;
    if (Src == None || Src.bDeleteMe)
    {
        Destroy();
        return;
    }
    if (Location != Src.Location)
        SetLocation(Src.Location);
    if (Rotation != Src.Rotation)
        SetRotation(Src.Rotation);
    bHidden = Src.bHidden;
}

// Solida solo dall'amico: da chi ospita c'e' gia' l'originale.
simulated event PostNetBeginPlay()
{
    if (Level.NetMode != NM_Client)
        return;
    SetCollision(True, True, True);
    RefreshDisplaying();
}

// bUpdateSimulatedPosition: senza, il motore manda la posizione solo quando nasce, e il faro del mirador restava fermo.
defaultproperties
{
    RemoteRole=ROLE_SimulatedProxy
    bAlwaysRelevant=True
    bUpdateSimulatedPosition=True
    bOwnerNoSee=True
    NetUpdateFrequency=30
}
