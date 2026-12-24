// Every object in the level passes through here when it is created. Smoke, writing, blood and stains exist only on the host:
// I mark them, and CoopGameInfo.SyncFumes recreates them on the guest's PC.
class CoopBirths extends Mutator;

// The engine gives effects created in play the first free name, even that of a map particle that was removed or has not
// arrived yet. The guest then lost the map's effect, and when the level reloaded the new particle was deleted together
// with the old effect: crash. The counter never goes back, so I push it past the names used by the 34 maps (1798, 79, 33).
// True = it was done just now.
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
    Log("COOP: effect names start at" @ new class'SpriteEmitter');
    return True;
}

function bool CheckReplacement(Actor Other, out byte bSuperRelevant)
{
    if (Emitter(Other) != None || Projector(Other) != None || Other.IsA('exclamation') || Other.IsA('interro'))
        CoopGameInfo(Level.Game).Born(Other);
    // Cars, briefcases, chairs: the engine shows them to the guest only when their centre is in view, so they popped in.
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
