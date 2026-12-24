//=============================================================================
// CoopRope: the rope of the buddy's grappling hook. The game's own is seen only by whoever uses it.
//=============================================================================
class CoopRope extends Effects;

simulated function Stretch(vector A, vector B)
{
    local vector S;

    S = class'HookLink'.Default.DrawScale3D;
    S.X *= VSize(B - A) / 100;          // one piece of the game's rope is 100 long
    SetLocation((A + B) * 0.5);
    SetRotation(rotator(B - A));
    SetDrawScale3D(S);
}

simulated event PostBeginPlay()
{
    StaticMesh = class'HookLink'.Default.StaticMesh;
}

defaultproperties
{
    DrawType=DT_StaticMesh
    RemoteRole=ROLE_None
}
