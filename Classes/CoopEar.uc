//=============================================================================
// CoopEar: sul PC di chi ospita sta accanto a un TriggerSound (stesso Tag, scatta insieme a lui) e gira
// quel suono all'amico. Sul PC dell'amico e' il punto da cui il suono esce.
//=============================================================================
class CoopEar extends Info;

var TriggerSound Src;

event Trigger(Actor Other, Pawn EventInstigator)
{
    local Actor At;

    if (Src == None)
        return;
    At = Src;
    if (Src.SoundActor != None)
        At = Src.SoundActor;
    CoopGameInfo(Level.Game).ToGuest(Src.hTriggeredSound, 0, At);
    CoopGameInfo(Level.Game).ToGuest(Src.hTriggeredMusic, 1, At);
    if (Src.bTriggerOnlyOnce)
        Src = None;
}

defaultproperties
{
    RemoteRole=ROLE_None
}
