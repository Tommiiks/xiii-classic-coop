//=============================================================================
// CoopCheck: takes the place of one of the game's checkpoints, which would write to the single-player saves.
//=============================================================================
class CoopCheck extends Triggers;

var XIIISaveGameTrigger Src;

function Reached(Pawn P)
{
    if (P != None && P.Health > 0 && PlayerController(P.Controller) != None)
        CoopGameInfo(Level.Game).Checkpoint(Self, P);
}

event Touch(Actor Other)
{
    Reached(Pawn(Other));
}

event Trigger(Actor Other, Pawn EventInstigator)
{
    Reached(EventInstigator);
}

defaultproperties
{
}
