//=============================================================================
// CoopSave: co-op progress, on the host's PC (system\CoopSave.ini). Single-player saves are elsewhere.
// Key of a point: "Map|N". N=0 arrival in the mission, otherwise the number of the checkpoint in the level.
//=============================================================================
class CoopSave extends Object config(CoopSave);

var config string Who;              // your name
var config string Address;          // the last address you joined
var config int Difficulty;
var config byte InGame;             // 1 you are hosting, 2 you have joined: if the game crashes, the menu reopens here
var config string Last;             // the last point reached
var config string Next;             // where the level about to open has to start from
var bool bIntro;                    // opening video already seen since the game was started
var config array<string> Points;    // Map|N|switch|health|speed|objectives|weapon in hand
var config array<string> Kit;       // Map|N|class|properties (see CoopGameInfo.Keep)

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
