//=============================================================================
// CoopWait: the guest's waiting room between one level and the next (an empty map, on their own PC).
// If they went straight to the new level, the engine would notice the old connection closing
// and 5 seconds later would drop them from the new one too. From here they reconnect cleanly, and
// keep trying until the host has finished loading.
//=============================================================================
class CoopWait extends GameInfo;

var string Host, Who;
var float Next;
var int Tries;
var bool bFresh;

event InitGame(string Options, out string Error)
{
    Super.InitGame(Options, Error);
    bFresh = class'CoopBirths'.static.SkipNames();
    if (bFresh)
        Next = 0.5;
    Level.bLonePlayer = False;                  // so Esc opens CoopPause
    Host = ParseOption(Options, "Host");
    Who = ParseOption(Options, "Name");
}

event Tick(float DeltaTime)
{
    local Controller C;

    Next -= DeltaTime;
    if (Next > 0)
        return;
    Next = 8;
    // The engine cleans up the skipped names at the next load, and would take the map's identical ones with them: pass through here again.
    if (bFresh)
        Host = "Empty.unr?listen?Game=Coop.CoopWait?Host=" $ Host;
    Tries++;
    for (C = Level.ControllerList; C != None; C = C.nextController)
        if (PlayerController(C) != None && Tries < 24)
            PlayerController(C).ClientTravel(Host $ "?Name=" $ Who, TRAVEL_Absolute, False);
        else if (PlayerController(C) != None)
            PlayerController(C).ClientTravel("MapMenu.unr", TRAVEL_Absolute, False);
}

defaultproperties
{
    Next=3
    HUDType="Coop.CoopWaitHud"
}
