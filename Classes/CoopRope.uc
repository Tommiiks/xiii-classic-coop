//=============================================================================
// CoopRope: la corda del rampino del compagno. Quella del gioco la vede solo chi la usa.
//=============================================================================
class CoopRope extends Effects;

simulated function Stretch(vector A, vector B)
{
    local vector S;

    S = class'HookLink'.Default.DrawScale3D;
    S.X *= VSize(B - A) / 100;          // un pezzo di corda del gioco e' lungo 100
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
