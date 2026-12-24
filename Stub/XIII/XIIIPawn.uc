// STUB of XIII.XIIIPawn.
class XIIIPawn extends Pawn;

var XIIILeftHand LHand;
var bool bSearchable;
var int MaxHealth;

function bool CanGrabCorpse(XIIIPawn P);
function bool CanTakePrisonner(XIIIPawn P);
function int GetDamageSide(vector HitLocation);
function CheckMaluses();
function bool BeingGrabbed();
function bool UnGrabbed(vector Loc, vector Dir);
