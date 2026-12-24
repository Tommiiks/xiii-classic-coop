//=============================================================================
// CoopWait: la sala d'attesa dell'amico tra un livello e l'altro (mappa vuota, sul suo PC).
// Se passasse direttamente al livello nuovo, il motore noterebbe la chiusura della vecchia connessione
// e 5 secondi dopo lo butterebbe fuori anche da quella nuova. Da qui invece si ricollega pulito, e
// riprova finche' chi ospita non ha finito di caricare.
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
    Level.bLonePlayer = False;                  // cosi' Esc apre CoopPause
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
    // I nomi saltati il motore li ripulisce al prossimo caricamento, e porterebbe via anche quelli uguali della mappa: ripasso da qui.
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
