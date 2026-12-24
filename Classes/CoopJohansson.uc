//=============================================================================
// CoopJohansson: same as the original, but if the target cannot be seen or reached from any point of the room he waits.
// The original tries again in the same instant, endlessly, and the game closes: with two players it is enough for one to stay outside the door.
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
