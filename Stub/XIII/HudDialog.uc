// STUB of XIII.HudDialog: the box with the spoken text.
// The struct is ITS OWN: Engine.HUD has one with the same name but different, and using that corrupts memory.
class HudDialog extends HUD;

struct HUDLocalizedMessage
{
    var float EndOfLife, Lifetime;
};

var HudDialog.HUDLocalizedMessage MyMessage;
