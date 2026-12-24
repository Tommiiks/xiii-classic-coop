//=============================================================================
// CoopKeys: H = teletrasporto dal compagno, senza toccare i comandi salvati nel profilo. Se H e' gia' assegnato, resta com'e'.
// Dice anche per quanto si tiene premuto il tasto Usa, qualunque sia: serve a rialzare il compagno.
//=============================================================================
class CoopKeys extends Interaction;

function bool KeyEvent(out EInputKey Key, out EInputAction Action, float Delta)
{
    local PlayerController PC;
    local CoopGameInfo G;

    PC = ViewportOwner.Actor;
    if (CoopHud(PC.myHUD) == None)
        return False;
    G = CoopGameInfo(PC.Level.Game);
    if (G != None && !PC.bIsInMenu && Key != IK_Escape && Action == IST_Press && G.Hold())
    {
        if (Key == IK_Enter)
            G.Start();
        return True;
    }
    if (CoopHud(PC.myHUD).Watching())           // durante un video niente comandi: Invio o Esc di chi ospita lo salta a tutti e due
    {
        if (Action == IST_Press && (Key == IK_Enter || Key == IK_Escape) && G != None)
            G.SkipVideo();
        return Action == IST_Press;
    }
    if ((Action == IST_Press || Action == IST_Release)
        && InStr(Caps(PC.ConsoleCommand("KEYBINDING" @ PC.ConsoleCommand("KEYNAME" @ Key))), "GRAB") >= 0)
        CoopHud(PC.myHUD).CoopHelp(Action == IST_Press);
    if (Key != IK_H || Action != IST_Press || PC.bIsInMenu || PC.Level.Pauser != None
        || PC.ConsoleCommand("KEYBINDING H") != "")
        return False;
    CoopHud(PC.myHUD).CoopTeleport();
    return True;
}

event NotifyLevelChange()
{
    Master.RemoveInteraction(Self);
}

defaultproperties
{
}
