# XIII - Classic: two-player campaign co-op

> [!WARNING]
> **Experimental, work in progress.** Expect bugs, mostly on the guest's side. The current build compiles and has been tested only in part: see [Status](#status) before you install it.

A mod for **XIII - Classic** (2003, Unreal Engine 2, [Steam app 1170760](https://store.steampowered.com/app/1170760/)) that lets two people play the **original single-player campaign together**: same 34 maps, same story, same enemies. No new levels and no replaced assets. It adds a *Campaign for two* page to the game's own Multiplayer menu: one player hosts, the other joins.

It does **not** work with the 2020 *XIII* remake, which is a different game.

## What it does

**Playing together**
- Both players see each other with weapons, animations, crouching, jumping, reloading and the grappling hook.
- Your friend's name floats above them. When they are off screen, an arrow shows where they are and how far.
- Press **H** to teleport to your friend, for example when a door closes between you. It is refused if either of you was hit in the last 5 seconds or is down.
- Doors, switches, zip lines, hostages and carried bodies work for both players.

**Rules**
- Friendly fire is on, at half damage.
- At zero health you go down for 30 seconds. Your friend sees a timer, a direction and a distance, and revives you by holding Use next to you for 4 seconds.
- If both of you are down, you restart together from the last checkpoint.
- Weapons and ammo found by one player go to both. Medkits are split.
- Enemies are tuned for two: they take 60% of normal damage (head shots and hits from behind stay at full damage) and deal 125%.

**Story**
- Cutscenes, dialogue, radio messages, comic panels, objectives, boss health bars and the videos between missions are shown to both players.
- Characters who talk to you look at one player, then the other. Bosses switch targets too.

**Saves**
- Progress is saved at every mission and checkpoint in `system\CoopSave.ini` on the host's PC. Your single-player saves are not touched.
- The host can start from any mission, or resume from any checkpoint already reached.

## Status

Last update: **24 December 2026**.

| Area | State |
|---|---|
| All 34 maps load for host and guest, and survive a restart | Checked on the previous test build. Two host crashes found, both fixed since. **The full tour has not been repeated on the current build** |
| Host crash when restarting *Toits01* | Fixed, 5 clean runs out of 5 |
| Host crash in the Johansson boss fight | Fixed, only 1 test run so far |
| Guest's world freezing after loading | Fixed, not seen again in the 34-map tour |
| Dialogue on the guest | Checked on 3 maps with the previous build: no lost lines, none stuck on screen |
| Host and join from the menu, resume from a checkpoint, restart, leave | Checked on the current build, on one map |
| Map change, chairs, slow connection | **Not retested on the current build** |
| Real play over the internet | Done by two people with an older build. It was very buggy for the guest, and most of the recent work comes from that session |
| Whole campaign from start to finish | Never done |
| macOS (through Wine) | Installer written, **never tried on a real Mac** |

Most tests run two copies of the game on the same PC and compare, object by object, what the host and the guest see.

### Known problems
- In the bank level the guest is missing two visual effects.
- In *Amos01*, glasses and bottles on the rotating bar stayed behind for the guest. A fix is in this build but not confirmed yet. The same goes for the glass of the rotating searchlight in *SPADS01*.
- Very slow doors and platforms can look slightly behind on the guest's screen.
- Some small cutscene gestures, and the effect of Johansson's syringe, appear only on the host's screen.
- Doors do not wait for the second player: go through together or use **H**.
- F5/F9 quick save and load are disabled in co-op on purpose.
- The mod's own menus and messages exist only in English, whatever language the game is set to. Their layout has not been checked on screen yet: some lines may not fit.

## Install on Windows

You both need XIII - Classic from Steam and **exactly the same `Coop.u`**. Two builds never connect to each other, even if they come from the same source.

1. Start the game once, reach the menu, then close it.
2. Download this repository (*Code > Download ZIP*) and extract it anywhere.
3. Run `Windows\Install.bat`. It finds the game through Steam, copies `Coop.u` into `system\` and changes a few lines in `XIII.ini`: menu, network speeds and timeout. The original is kept as `XIII.ini.before-coop`.
4. Start the game from Steam as usual.

To remove it, run `Windows\Uninstall.bat`. The network settings stay changed: to undo those too, put `XIII.ini.before-coop` back in place of `XIII.ini`.

## Play

Menu > **Multiplayer** > **Campaign for two**.

- **Host:** enter a name, pick mission, checkpoint and difficulty, then press **HOST**. The level starts when your friend arrives. Press Enter to start alone; they can still join later.
- **Guest:** enter a name and the address, then press **JOIN**. You wait on a black screen and enter automatically. After about 3 minutes without an answer you return to the menu.

The host's address is shown in the pause menu (Esc).

| Connection | What to do |
|---|---|
| Same home network | Replace the pre-filled address with the one shown on the host's pause menu |
| Internet, with your own server | Use the [bridge](docs/BRIDGE.md): nobody types an address and no router setup is needed |
| Internet, with port forwarding | Forward UDP port 7777 to the host. This should work but has never been tested |

If Windows Firewall asks about XIII, the host has to allow it.

## macOS (untested)

`Mac/install.sh` downloads Wine and, with SteamCMD and **your own Steam account**, the Windows version of the game. SteamCMD asks for the password itself; the script never reads it. The script needs a `Mac/mod` folder with `Coop.u` and a `bridge.txt` (see [the bridge](docs/BRIDGE.md)):

```bash
mkdir -p Mac/mod && cp Coop.u bridge.txt Mac/mod/
bash Mac/install.sh
```

## Build from source

Put this repository in a folder named `Coop` inside the game folder (`...\XIII - Classic\Coop`) and run `build.bat`. It uses the `UCC.exe` in the game's `system` folder, works in a temporary folder and writes only `Coop\Coop.u`.

Every compile produces a new package ID, so send the resulting `Coop.u` to your friend: a build of your own will not connect to theirs.

| Path | Contents |
|---|---|
| `Classes/` | The mod's UnrealScript source |
| `Stub/` | Declarations of the game classes the mod extends, needed only to compile |
| `Coop.u` | The compiled current build |
| `Windows/`, `Mac/` | Installers and the player side of the bridge |
| `bridge.py`, `Start bridge and play.bat` | The server side of the bridge, and the script that starts it |
| `docs/` | [How it works](docs/HOW-IT-WORKS.md) and [the bridge](docs/BRIDGE.md) |

## Reporting a bug

Open an issue with the mission, whether it happened to the host or the guest, what each of you saw, and `system\XIII.log` from both PCs. Read the log before posting it: it can contain names and IP addresses.

## Legal

This is an unofficial fan project, not affiliated with or endorsed by Ubisoft, Microids or any other rights holder. It contains no game files: you need your own copy of XIII - Classic. *XIII* and all related names belong to their owners.

No license has been chosen for the mod's own code yet.
