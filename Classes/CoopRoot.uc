//=============================================================================
// CoopRoot: the game's menu with co-op inside. Enabled with GUIController=Coop.CoopRoot in [Engine.Engine]
// of XIII.ini. The box of the Ubisoft online service, closed years ago, becomes "Campaign for two".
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
    if (NewMenuName ~= "XIDInterf.XIIIMenuMultiGSAccountSignIn" || NewMenuName ~= "Coop.CoopMenu")   // the second one: when leaving the game
        return OpenMenuWithClass(class'CoopMenu', bReplace);
    bOk = Super.OpenMenu(NewMenuName, bReplace, Param1, Param2);
    if (NewMenuName ~= "XIDInterf.XIIIMenuMultiplayer" && XIIIMenuMultiplayer(ActivePage) != None)
        XIIIMenuMultiplayer(ActivePage).GSLabel.sLabel = "Campaign for two";
    else if (NewMenuName ~= "XIDInterf.XIIIMenu")
    {
        ViewportOwner.Console.SetPropertyText("CheckIn", "0");      // outside co-op the author's other mod becomes active again
        if (class'CoopSave'.Default.InGame != 0)                    // connection or game lost: just press the button that is already selected
            OpenMenuWithClass(class'CoopMenu');
    }
    return bOk;
}

defaultproperties
{
}
