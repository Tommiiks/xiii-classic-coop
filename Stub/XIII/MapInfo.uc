// STUB di XIII.MapInfo: solo cio' che Coop chiama.
class MapInfo extends Info;

struct XIIIGoals
{
    var string GoalText;
    var bool bCompleted, bPrimary, bAntiGoal;
};
var array<XIIIGoals> Objectif;
var bool EndCartoonEffect;


var array< class<Inventory> > InitialInv;
var bool NextMapKeepInventory;
var string EndMapVideo, NextMapLevelWithUnr;

function SetUpInitialInventory(XIIIPawn P);
