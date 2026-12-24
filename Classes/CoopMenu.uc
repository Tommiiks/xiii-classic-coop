//=============================================================================
// CoopMenu: Multigiocatore > Campagna in due. Chi ospita sceglie missione e checkpoint, l'altro si unisce.
//=============================================================================
class CoopMenu extends CoopPage;

const LEFT_X = 270;
const ROW_W = 320;

var XIIIEditCtrl Who, Address;
var XIIIComboControl Mission, Point, Hard;
var XIIIButton HostButton, JoinButton;
var Texture tBg[5], tHigh;
var string sBg[5];
var string Maps[34], Titles[34], Hards[4];      // in ordine di storia
var array<int> Ns;                  // i checkpoint raggiunti nella missione scelta, vedi CoopSave
var int Shown;                      // la missione per cui e' riempito l'elenco dei checkpoint
var string Status;

function float RowY(int i)
{
    if (i > 4)
        return 85 + 45 * i;
    return 70 + 45 * i;
}

function XIIIEditCtrl AddEdit(string Title, string Text, int MaxLen)
{
    local XIIIEditCtrl E;

    E = XIIIEditCtrl(CreateControl(class'XIIIEditCtrl', LEFT_X, RowY(Controls.Length) * fScaleTo, ROW_W, 28));
    E.TitleText = Title;
    E.bCalculateSize = False;
    E.FirstBoxWidth = 120;
    E.MaxWidth = MaxLen;
    E.SetText(Text);
    Controls[Controls.Length] = E;
    return E;
}

function XIIIComboControl AddCombo(string Title)
{
    local XIIIComboControl B;

    B = XIIIComboControl(CreateControl(class'XIIIComboControl', LEFT_X, RowY(Controls.Length) * fScaleTo, ROW_W, 28));
    B.Text = Title;
    B.bArrows = True;
    B.bCalculateSize = False;
    B.FirstBoxWidth = 140;
    Controls[Controls.Length] = B;
    return B;
}

function Created()
{
    local int i;

    Super.Created();
    for (i = 0; i < ArrayCount(tBg); i++)
        tBg[i] = Texture(DynamicLoadObject(sBg[i], class'Texture'));
    tHigh = Texture(DynamicLoadObject("XIIIMenuStart.barreselectmenuoptadv", class'Texture'));

    Who = AddEdit("Nome", class'CoopSave'.Default.Who, 12);
    Mission = AddCombo("Missione");
    for (i = 0; i < ArrayCount(Titles); i++)
        Mission.AddItem(string(i + 1) $ "." @ Titles[i]);
    for (i = ArrayCount(Maps) - 1; i > 0; i--)
        if (class'CoopSave'.static.Under(class'CoopSave'.Default.Last, Maps[i]))
            break;
    Mission.SetSelectedIndex(i);
    Point = AddCombo("Riprendi da");
    Refresh();
    Hard = AddCombo("Difficolt" $ Chr(224));
    for (i = 0; i < ArrayCount(Hards); i++)
        Hard.AddItem(Hards[i]);
    Hard.SetSelectedIndex(Clamp(class'CoopSave'.Default.Difficulty, 0, 3));
    HostButton = AddButton(LEFT_X + 60, RowY(4), 200, "OSPITA");
    Address = AddEdit("Indirizzo", class'CoopSave'.Default.Address, 40);
    Address.AllowedCharSet = Address.AllowedCharSet $ ":";
    JoinButton = AddButton(LEFT_X + 60, RowY(6), 200, "UNISCITI");
}

function ShowWindow()
{
    Super.ShowWindow();
    if (class'CoopSave'.Default.InGame == 1)
        HostButton.SetFocus(None);
    else if (class'CoopSave'.Default.InGame == 2)
        JoinButton.SetFocus(None);
}

function Refresh()
{
    local int i;

    Shown = Mission.Index;
    Point.Clear();
    Ns.Length = 0;
    for (i = 0; i < 20; i++)
        if (i == 0 || class'CoopSave'.static.Point(Maps[Shown] $ "|" $ i) != "")
        {
            if (i == 0)
                Point.AddItem("Inizio missione");
            else
                Point.AddItem("Checkpoint" @ Ns.Length);
            Ns[Ns.Length] = i;
        }
    Point.SetSelectedIndex(0);
    for (i = 0; i < Ns.Length; i++)
        if ((Maps[Shown] $ "|" $ Ns[i]) ~= class'CoopSave'.Default.Last)
            Point.SetSelectedIndex(i);
}

function Store(byte Role)
{
    if (Who.Text == "")
        Who.Text = "Giocatore";
    class'CoopSave'.Default.Who = Who.Text;
    class'CoopSave'.Default.Address = Address.Text;
    class'CoopSave'.Default.Difficulty = Hard.Index;
    class'CoopSave'.Default.InGame = Role;
    class'CoopSave'.Default.Next = "";
    class'CoopSave'.Default.bIntro = False;
    class'CoopSave'.static.StaticSaveConfig();
}

function bool Press(GUIComponent C)
{
    if (C == HostButton)
    {
        Store(1);
        class'CoopSave'.Default.Next = Maps[Shown] $ "|" $ Ns[Point.Index];
        Go(Maps[Shown] $ ".unr?listen?Game=Coop.CoopGameInfo?Name=" $ Who.Text $ "?Difficulty=" $ Hard.Index);
    }
    else if (C == JoinButton && Address.Text == "")
        Status = "Scrivi l'indirizzo di chi ospita";
    else if (C == JoinButton)
    {
        Store(2);
        Go("Empty.unr?listen?Game=Coop.CoopWait?Host=" $ Address.Text $ "?Name=" $ Who.Text);
    }
    return True;
}

function Back()
{
    Store(0);
    myRoot.CloseMenu(True);
}

function Paint(Canvas C, float X, float Y)
{
    local int i;
    local float H, W, TH;

    if (Mission.Index != Shown)
        Refresh();
    Super.Paint(C, X, Y);
    C.Style = 5;
    C.SetDrawColor(255, 255, 255, 255);
    DrawStretchedTexture(C, 253 * fRatioX, 54 * fRatioY * fScaleTo, 353 * fRatioX, 377 * fScaleTo * fRatioY, myRoot.tFondNoir);
    H = 373 * fScaleTo / 3;
    for (i = 0; i < 3; i++)
        DrawStretchedTexture(C, 255 * fRatioX, (56 * fScaleTo + H * i) * fRatioY, 349 * fRatioX, H * fRatioY, tBg[i]);
    i = FindComponentIndex(FocusedControl);
    if (i >= 0)
    {
        C.SetDrawColor(255, 255, 255, 180);
        DrawStretchedTexture(C, 255 * fRatioX, (RowY(i) - 6) * fScaleTo * fRatioY, 349 * fRatioX, 40 * fRatioY, tHigh);
        C.SetDrawColor(255, 255, 255, 255);
    }
    for (i = 0; i < 2; i++)
        DrawStretchedTexture(C, 41 * fRatioX, (68 + 180 * i) * fScaleTo * fRatioY, 242 * fRatioX, 180 * fScaleTo * fRatioY, tBg[3 + i]);
    C.Style = 1;
    C.bUseBorder = True;
    DrawStretchedTexture(C, 140 * fRatioX, 20 * fRatioY, 220 * fRatioX, 40 * fRatioY, myRoot.FondMenu);
    C.bUseBorder = False;
    C.SetDrawColor(0, 0, 0, 255);
    C.TextSize("Campagna in due", W, TH);
    C.SpaceX = 0;
    C.SetPos(250 * fRatioX - W * 0.5, 40 * fRatioY - TH * 0.5);
    C.DrawText("Campagna in due", False);
    if (Status != "")
        Print(C, Status, 275, 395);
    C.SetDrawColor(255, 255, 255, 255);
}

defaultproperties
{
    sBg(0)="XIIIMenuStart.multi_Bg01"
    sBg(1)="XIIIMenuStart.multi_Bg02"
    sBg(2)="XIIIMenuStart.multi_Bg03"
    sBg(3)="XIIIMenuStart.Characters01"
    sBg(4)="XIIIMenuStart.Characters02"
    Hards(0)="Arcade"
    Hards(1)="Normale"
    Hards(2)="Realistico"
    Hards(3)="XIII"
    Maps(0)="Plage00"
    Maps(1)="Plage01"
    Maps(2)="Banque01"
    Maps(3)="Amos01"
    Maps(4)="Toits01"
    Maps(5)="Hual01a"
    Maps(6)="Hual01b"
    Maps(7)="Hual02"
    Maps(8)="Hual04a"
    Maps(9)="Hual04c"
    Maps(10)="Kello01a"
    Maps(11)="Kello01b"
    Maps(12)="PRock01a"
    Maps(13)="PRock03"
    Maps(14)="PRock04a"
    Maps(15)="PRock04b"
    Maps(16)="SPADS01"
    Maps(17)="SPADS02a"
    Maps(18)="SPADS02b"
    Maps(19)="Base01"
    Maps(20)="SMarin01"
    Maps(21)="SMarin02"
    Maps(22)="USA01"
    Maps(23)="USA02"
    Maps(24)="Palace01"
    Maps(25)="Sanc01"
    Maps(26)="Sanc02a"
    Maps(27)="Sanc02b"
    Maps(28)="Sanc03"
    Maps(29)="SSH101a"
    Maps(30)="SSH101b"
    Maps(31)="SSH101c"
    Maps(32)="SSH102b"
    Maps(33)="Bateau01"
    Titles(0)="Prologo"
    Titles(1)="La spiaggia"
    Titles(2)="La banca"
    Titles(3)="Sede FBI"
    Titles(4)="I tetti"
    Titles(5)="Hualpar: recinto"
    Titles(6)="Hualpar: base"
    Titles(7)="Hualpar: Carrington"
    Titles(8)="Hualpar: cabinovia"
    Titles(9)="Hualpar: fuga"
    Titles(10)="Kellownee: foresta"
    Titles(11)="Kellownee: baita"
    Titles(12)="Plain Rock: celle"
    Titles(13)="Plain Rock: manicomio"
    Titles(14)="Plain Rock: canyon"
    Titles(15)="Plain Rock: miniera"
    Titles(16)="SPADS: giungla"
    Titles(17)="SPADS: campo"
    Titles(18)="SPADS: fuga"
    Titles(19)="Base sottomarina"
    Titles(20)="Sottomarino"
    Titles(21)="Sottomarino: fuga"
    Titles(22)="Bacino navale"
    Titles(23)="Molo 33"
    Titles(24)="Hotel Plaza"
    Titles(25)="Santuario: giardini"
    Titles(26)="Santuario: cripte"
    Titles(27)="Santuario: riunione"
    Titles(28)="Santuario: dirupo"
    Titles(29)="SSH1: ingresso"
    Titles(30)="SSH1: Presidente"
    Titles(31)="SSH1: Rosso Globale"
    Titles(32)="SSH1: conto finale"
    Titles(33)="Lo yacht"
}
