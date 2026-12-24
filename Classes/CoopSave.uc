//=============================================================================
// CoopSave: progressi della co-op, sul PC di chi ospita (system\CoopSave.ini). I salvataggi in singolo sono altrove.
// Chiave di un punto: "Mappa|N". N=0 arrivo nella missione, altrimenti il numero del checkpoint nel livello.
//=============================================================================
class CoopSave extends Object config(CoopSave);

var config string Who;              // il tuo nome
var config string Address;          // l'ultimo indirizzo a cui ti sei unito
var config int Difficulty;
var config byte InGame;             // 1 stai ospitando, 2 sei unito: se il gioco cade, il menu si riapre qui
var config string Last;             // l'ultimo punto raggiunto
var config string Next;             // da dove deve partire il livello che si sta per aprire
var bool bIntro;                    // filmato iniziale gia' visto da quando il gioco e' aperto
var config array<string> Points;    // Mappa|N|interruttore|salute|velocita'|obiettivi|arma in mano
var config array<string> Kit;       // Mappa|N|classe|proprieta' (vedi CoopGameInfo.Keep)

static function string Field(string S, int i)
{
    local int p;

    while (i > 0)
    {
        p = InStr(S, "|");
        if (p < 0)
            return "";
        S = Mid(S, p + 1);
        i--;
    }
    p = InStr(S, "|");
    if (p >= 0)
        return Left(S, p);
    return S;
}

static function bool Under(string Line, string Key)
{
    return Key != "" && Left(Line, Len(Key) + 1) ~= (Key $ "|");
}

static function string Point(string Key)
{
    local int i;

    for (i = 0; i < Default.Points.Length; i++)
        if (Under(Default.Points[i], Key))
            return Default.Points[i];
    return "";
}

static function Put(string Key, string Data, array<string> Items)
{
    local array<string> P, K;
    local int i;

    for (i = 0; i < Default.Points.Length; i++)
        if (!Under(Default.Points[i], Key))
            P[P.Length] = Default.Points[i];
    P[P.Length] = Key $ "|" $ Data;
    for (i = 0; i < Default.Kit.Length; i++)
        if (!Under(Default.Kit[i], Key))
            K[K.Length] = Default.Kit[i];
    for (i = 0; i < Items.Length; i++)
        K[K.Length] = Key $ "|" $ Items[i];
    Default.Points = P;
    Default.Kit = K;
    Default.Last = Key;
    StaticSaveConfig();
}

defaultproperties
{
    Difficulty=1
}
