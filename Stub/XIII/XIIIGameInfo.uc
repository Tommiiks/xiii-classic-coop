// STUB of XIII.XIIIGameInfo. These functions really exist there: Super has to pass through them.
class XIIIGameInfo extends GameInfo;

var MapInfo MapInfo;
var int CheckpointNumber;

event InitGame(string Options, out string Error);
event PostBeginPlay();
function RestartPlayer(Controller aPlayer);
event AcceptInventory(Pawn PlayerPawn);
function int ReduceDamage(int Damage, Pawn injured, Pawn instigatedBy, vector HitLocation, vector Momentum, class<DamageType> DamageType);
function ProcessServerTravel(string URL, bool bItems);
function EndGame(PlayerReplicationInfo Winner, string Reason);
