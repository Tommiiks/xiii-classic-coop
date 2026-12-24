//=============================================================================
// CoopJohansson: come l'originale, ma se il bersaglio non si vede e non si raggiunge da nessun punto della stanza aspetta.
// L'originale riprova nello stesso istante, senza fine, e il gioco si chiude: in due basta che uno resti fuori dalla porta.
//=============================================================================
class CoopJohansson extends JohanssonController;

function PathNode FindBestLineOfFire()
{
    local PathNode N;

    N = Super.FindBestLineOfFire();
    if (N == None || !ActorReachable(N) && !FindBestPathToward(N, True))
        GotoState('Waiting');
    return N;
}

state Waiting
{
Begin:
    Sleep(0.5);
    GotoState('AttaqueADistance');
}

defaultproperties
{
}
