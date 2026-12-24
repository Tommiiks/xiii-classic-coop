// Ogni oggetto del livello passa di qui quando nasce. Fumi, scritte, sangue e macchie nascono solo da chi ospita:
// li segno, e CoopGameInfo.SyncFumes li rifa' sul PC dell'amico.
class CoopBirths extends Mutator;

// Il motore da' agli effetti nati in gioco il primo nome libero, anche quello di una particella della mappa tolta o non ancora
// arrivata. Da li' l'amico perdeva l'effetto della mappa, e al ricaricamento del livello la particella nuova finiva cancellata
// insieme all'effetto vecchio: crash. Il contatore non torna indietro: lo porto oltre i nomi delle 34 mappe (1798, 79, 33).
// True = l'ho fatto adesso.
static function bool SkipNames()
{
    local int i;
    local Object O;

    O = new class'SpriteEmitter';
    if (int(Mid(string(O.Name), 13)) >= 1800)
        return False;
    for (i = 0; i < 1900; i++)
    {
        O = new class'SpriteEmitter';
        if (i < 100)
            O = new class'BeamEmitter';
        if (i < 100)
            O = new class'MeshEmitter';
    }
    Log("COOP: nomi degli effetti da" @ new class'SpriteEmitter');
    return True;
}

function bool CheckReplacement(Actor Other, out byte bSuperRelevant)
{
    if (Emitter(Other) != None || Projector(Other) != None || Other.IsA('exclamation') || Other.IsA('interro'))
        CoopGameInfo(Level.Game).Born(Other);
    // Macchine, valigette, sedie: il motore le mostra all'amico solo se ne vede il centro, e comparivano di colpo.
    else if (Level.bStartup && !Other.bStatic && !Other.bNoDelete && (!Other.bHidden || Other.LightType != LT_None) && Other.RemoteRole != ROLE_None
        && (Other.DrawType == DT_StaticMesh || Other.DrawType == DT_Mesh || Other.LightType != LT_None) && Pawn(Other) == None && Inventory(Other) == None)
        Other.bAlwaysRelevant = True;
    if (Level.bStartup && !Other.bStatic && Emitter(Other) == None && Other.DrawType != DT_None
        && (Other.bNoDelete || Mover(Other) != None || Other.bAlwaysRelevant && Info(Other) == None))
        CoopGameInfo(Level.Game).Watch(Other);
    return True;
}

defaultproperties
{
}
