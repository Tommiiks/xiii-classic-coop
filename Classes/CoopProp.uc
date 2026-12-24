//=============================================================================
// CoopProp: a copy, for the guest, of a moving object that their game cannot recreate (rockets, parts of the
// cable car, the watchtower searchlight): marked "deletable" in the map, they would crash it.
// The host keeps seeing and using the original.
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

// Solid only on the guest: the host already has the original.
simulated event PostNetBeginPlay()
{
    if (Level.NetMode != NM_Client)
        return;
    SetCollision(True, True, True);
    RefreshDisplaying();
}

// bUpdateSimulatedPosition: without it the engine sends the position only on creation, and the watchtower searchlight did not move.
defaultproperties
{
    RemoteRole=ROLE_SimulatedProxy
    bAlwaysRelevant=True
    bUpdateSimulatedPosition=True
    bOwnerNoSee=True
    NetUpdateFrequency=30
}
