// STUB of XIDCine.DialogueManager: only what is needed to know which line is starting.
class DialogueManager extends Info;

struct SSpeaker
{
    var Actor Pawn;
    var string PawnName;
    var array<string> Sentences;
};

struct SLine
{
    var int SpeakerIndex, SentenceIndex;
};

var array<SSpeaker> Speakers;
var array<SLine> Lines;
var int LineIndex;
