//=============================================================================
// CoopWaitHud: che cosa vede l'amico mentre aspetta il livello nuovo.
//=============================================================================
class CoopWaitHud extends HUD;

simulated event PostRender(Canvas C)
{
    local float W, H;
    local string S;

    S = "Mi collego a chi ospita...   (Esc per uscire)";
    C.Font = C.MedFont;
    C.TextSize(S, W, H);
    C.SetDrawColor(255, 255, 255, 255);
    C.SetPos((C.ClipX - W) * 0.5, C.ClipY * 0.5);
    C.DrawText(S, False);
}

defaultproperties
{
}
