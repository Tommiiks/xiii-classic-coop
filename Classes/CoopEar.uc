//=============================================================================
// CoopEar: on the host's PC it sits next to a TriggerSound (same Tag, fires together with it) and passes
// that sound on to the guest. On the guest's PC it is the point the sound comes from.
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
