//=============================================================================
// CoopCheck: prende il posto di un checkpoint del gioco, che scriverebbe nei salvataggi in singolo.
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
