//=============================================================================
// CoopPage: tasti e controlli comuni alle pagine della co-op. Misure in unita' 640x480, come nel gioco.
//=============================================================================
class CoopPage extends XIIIWindow;

function ShowWindow()
{
    Super.ShowWindow();
    bShowBCK = True;
    bShowSEL = True;
}

function bool Press(GUIComponent C);
function Back();

function XIIIButton AddButton(float X, float Y, float W, string Text)
{
    local XIIIButton B;

    B = XIIIButton(CreateControl(class'XIIIButton', X, Y * fScaleTo, W, 28));
    B.Text = Text;
    Controls[Controls.Length] = B;
    return B;
}

function bool InternalOnKeyEvent(out byte Key, out byte State, float Delta)
{
    local XIIIComboControl B;

    if (State == 1 || State == 2)
    {
        if (Key == 13 || Key == 1)
            return State == 2 || Press(FocusedControl);
        if (Key == 8 || Key == 27)
        {
            if (State == 1)
                Back();
            return True;
        }
        if (Key == 38)
            return PrevControl(FocusedControl) || True;
        if (Key == 40)
            return NextControl(FocusedControl) || True;
        B = XIIIComboControl(FocusedControl);
        if (B != None && (Key == 37 || Key == 39))
        {
            B.SetSelectedIndex(Clamp(B.Index + int(Key) - 38, 0, B.Items.Length - 1));
            return True;
        }
    }
    return Super.InternalOnKeyEvent(Key, State, Delta);
}

// Chiude il menu e cambia livello. Sosia e Seguito in co-op stanno fermi (il loro caricatore conta alla rovescia CheckIn).
function Go(string URL)
{
    local PlayerController PC;
    local XIIIRootWindow R;

    PC = GetPlayerOwner();
    R = myRoot;
    if (!(URL ~= "MapMenu"))
        PC.Player.Console.SetPropertyText("CheckIn", "999999999");
    Log("COOP: vado a" @ URL);
    PC.ResetInputs();
    R.CloseAll(True);
    R.GotoState('');
    PC.ConsoleCommand("SetViewPortNumberForNextMap 1");
    PC.ClientTravel(URL, TRAVEL_Absolute, False);
}

function Print(Canvas C, string S, float X, float Y)
{
    C.SpaceX = 0;
    C.SetPos(X * fRatioX, Y * fScaleTo * fRatioY);
    C.DrawText(S, False);
}

defaultproperties
{
    bForceHelp=True
    bDoStoreInSaveMenuStack=False
}
