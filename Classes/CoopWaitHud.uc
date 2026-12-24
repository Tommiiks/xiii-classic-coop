//=============================================================================
// CoopWaitHud: what the guest sees while waiting for the new level.
//=============================================================================
class CoopWaitHud extends HUD;

simulated event PostRender(Canvas C)
{
    local float W, H;
    local string S;

    S = "Connecting to the host...   (Esc to leave)";
    C.Font = C.MedFont;
    C.TextSize(S, W, H);
    C.SetDrawColor(255, 255, 255, 255);
    C.SetPos((C.ClipX - W) * 0.5, C.ClipY * 0.5);
    C.DrawText(S, False);
}

defaultproperties
{
}
