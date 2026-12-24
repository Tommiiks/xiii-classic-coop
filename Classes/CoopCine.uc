//=============================================================================
// CoopCine: the characters' director, same as the original, which passes cutscene sounds and music on to the guest.
//=============================================================================
class CoopCine extends CineController2;

function Send(Sound S, byte Kind, string ActorName)
{
    local Actor At;

    At = MyPawn;
    if (ActorName != "")
        At = FindAnActor(ActorName);
    CoopGameInfo(Level.Game).ToGuest(S, Kind, At, MyPawn.CodeMesh, MyPawn.NumeroTimbre);
}

function CinePlaySound(int SoundIndex, string ActorName)
{
    Super.CinePlaySound(SoundIndex, ActorName);
    if (SoundIndex < MyPawn.Sounds.Length)
        Send(MyPawn.Sounds[SoundIndex], 0, ActorName);
}

function CinePlayMusic(int MusicIndex)
{
    Super.CinePlayMusic(MusicIndex);
    if (MusicIndex < MyPawn.Musics.Length)
        Send(MyPawn.Musics[MusicIndex], 1, "");
}

function CinePlayVoice(int OnoIndex, string ActorName)
{
    Super.CinePlayVoice(OnoIndex, ActorName);
    if (OnoIndex < MyPawn.Onomatops.Length)
        Send(MyPawn.Onomatops[OnoIndex], 2, ActorName);
}

defaultproperties
{
}
