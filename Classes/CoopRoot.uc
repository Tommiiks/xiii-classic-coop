//=============================================================================
// CoopRoot: il menu del gioco con dentro la co-op. Si attiva con GUIController=Coop.CoopRoot in [Engine.Engine]
// di XIII.ini. Il riquadro del servizio online Ubisoft, chiuso da anni, diventa "Campagna in due".
//=============================================================================
class CoopRoot extends XIIIRootWindow;

function bool InCoop()
{
    return CoopController(ViewportOwner.Actor) != None || CoopWait(ViewportOwner.Actor.Level.Game) != None;
}

event bool OpenMenu(string NewMenuName, optional bool bReplace, optional string Param1, optional string Param2)
{
    local bool bOk;

    if ((NewMenuName ~= "XIDInterf.XIIIMenuInGame" || NewMenuName ~= "XIDInterf.XIIIMenuInGameMulti") && InCoop())
        return OpenMenuWithClass(class'CoopPause', bReplace);
    if (NewMenuName ~= "XIDInterf.XIIIMenuMultiGSAccountSignIn" || NewMenuName ~= "Coop.CoopMenu")   // il secondo: uscendo dalla partita
        return OpenMenuWithClass(class'CoopMenu', bReplace);
    bOk = Super.OpenMenu(NewMenuName, bReplace, Param1, Param2);
    if (NewMenuName ~= "XIDInterf.XIIIMenuMultiplayer" && XIIIMenuMultiplayer(ActivePage) != None)
        XIIIMenuMultiplayer(ActivePage).GSLabel.sLabel = "Campagna in due";
    else if (NewMenuName ~= "XIDInterf.XIIIMenu")
    {
        ViewportOwner.Console.SetPropertyText("CheckIn", "0");      // fuori dalla co-op Sosia torna attiva
        if (class'CoopSave'.Default.InGame != 0)                    // linea o gioco caduti: basta premere il tasto gia' scelto
            OpenMenuWithClass(class'CoopMenu');
    }
    return bOk;
}

defaultproperties
{
}
