# How it works

XIII's campaign was written for one player on one PC. The engine has networking for the multiplayer modes, but the campaign's scripts, cutscenes, HUD and interactions assume that the player is local. The mod runs the campaign on the host and passes everything the engine does not send on to the guest.

## Main classes

| Class | Role |
|---|---|
| `CoopGameInfo` | The campaign rules for two: joining, damage, going down, checkpoints, loot, and what the guest has to be told |
| `CoopLink` | One per player. Carries messages to that player's PC and applies them there |
| `CoopController` | Player controller with the grappling hook, zip lines and other actions that only existed in single player |
| `CoopHud` | Original HUD plus name, arrow, revive timer and boss bar |
| `CoopWait` | The empty map where the guest waits while the host loads a level |
| `CoopBirths` | Sees every object as it is created, so effects can be repeated on the guest's PC |
| `CoopProp` | Stand-in for moving objects that the guest's game cannot recreate |
| `CoopCine` | Runs character scenes and forwards their sounds and music |
| `CoopSave`, `CoopCheck` | Co-op progress and checkpoints, kept apart from single-player saves |
| `CoopRoot`, `CoopMenu`, `CoopPause` | The menus |

## Engine behaviour worth knowing

Found by decompiling scripts and comparing logs from both sides. This may help anyone modding XIII or another game from the same engine generation.

- **The guest deletes most of the map.** On load, a client destroys every map actor that is neither `bStatic` nor `bNoDelete`. The host then sends new copies, without the values that were set in the map editor.
- **Recreated objects refuse to move.** `bMovable` is often set per object in the map. The guest's copy has the default, `False`, and the engine silently rejects `SetLocation` and `SetRotation`. Set `bMovable = True` first.
- **Movers snap back.** On a client, `Mover.Timer` returns the object to `RealPosition` and `RealRotation` every 4 seconds. Update both when you move one yourself.
- **Script states are not replicated.** A door unlocked on the host is still locked for the guest until told otherwise.
- **A paused host can freeze the guest.** `Level.Pauser` is replicated. If the guest joins during a pause and the update that clears it is missed, their whole world stays still.
- **Destroying an emitter destroys its particles.** `AEmitter::Destroy` deletes the `ParticleEmitter` objects it holds, so two emitters must never share one.
- **Freed names are reused.** An effect created in play can take the name of a map particle that no longer exists. When the level reloads, the map's new particle and the old effect collide, and the host crashes. `CoopBirths.SkipNames` moves the engine's name counter past every name used by the 34 maps.
- **That cleanup has a side effect.** Names skipped this way are purged on the next load and can take the map's own names with them. The guest therefore passes through the empty map twice the first time.
- **Slow movers drift.** Movement speed is sent rounded to a whole number, so a door that takes 40 seconds to open runs about 19% slower on the guest until it stops.

## Testing

Two copies of the game run on one PC, as host and guest, on separate ports. A test game type moves the players around each map and logs position, rotation, visibility, model, state and effects of every object on both sides. Scripts then list the differences that last for more than one snapshot. Each map is also restarted once, because several bugs appear only on the second load.

The test tools are not in this repository: they are tied to one PC's folders.
