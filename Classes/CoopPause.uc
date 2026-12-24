//=============================================================================
// CoopPause: il menu di Esc durante la co-op. Chi ospita ferma il gioco per tutti e due.
//=============================================================================
class CoopPause extends CoopPage;

var XIIIButton GoOn, Keys, Again, Quit;

function CoopGameInfo Game()
{
    return CoopGameInfo(GetPlayerOwner().Level.Game);
}

function Created()
{
    Super.Created();
    GoOn = AddButton(200, 165, 240, "Continua");
    Keys = AddButton(200, 200, 240, "Comandi");
    if (Game() != None)
        Again = AddButton(200, 235, 240, "Riparti dal checkpoint");
    Quit = AddButton(200, 270, 240, "Esci dalla partita");
}

function Close()
{
    local XIIIRootWindow R;

    R = myRoot;
    GetPlayerOwner().ResetInputs();
    R.CloseAll(True);
    R.GotoState('');
}

function Back()
{
    Close();
}

function bool Press(GUIComponent C)
{
    local CoopGameInfo G;

    if (C == Keys)
        myRoot.OpenMenu("XIDInterf.XIIIMenuInputPC");
    else if (C == Quit)
    {
        class'CoopSave'.Default.InGame = 0;
        class'CoopSave'.static.StaticSaveConfig();
        Go("MapMenu");
    }
    else if (C != None)
    {
        G = Game();
        Close();
        if (C == Again)
            G.RestartFromLast();
    }
    return True;
}

function Paint(Canvas C, float X, float Y)
{
    local int i;

    Super.Paint(C, X, Y);
    C.DrawMsgboxBackground(False, 180 * fRatioX, 120 * fRatioY * fScaleTo, 10, 10, 280 * fRatioX, 230 * fRatioY * fScaleTo);
    for (i = 0; i < Controls.Length; i++)
        XIIIButton(Controls[i]).bUseBorder = Controls[i] == FocusedControl;
    C.SetDrawColor(0, 0, 0, 255);
    Print(C, "Campagna in due", 200, 135);
    if (Game() != None)
    {
        Print(C, "Progressi salvati a ogni checkpoint", 200, 305);
        Print(C, "Il tuo indirizzo in rete:" @ Game().Address(), 200, 322);
    }
    C.SetDrawColor(255, 255, 255, 255);
}

defaultproperties
{
    bAllowedAsLast=True
}
