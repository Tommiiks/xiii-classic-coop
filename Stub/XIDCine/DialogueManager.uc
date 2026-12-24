// STUB di XIDCine.DialogueManager: solo cio' che serve a sapere quale battuta sta partendo.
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
