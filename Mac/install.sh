#!/bin/bash
# XIII Classic co-op, macOS installer. Everything goes in ~/XIII-Coop (plus an icon on the Desktop):
# to uninstall, just delete that folder.
# The game is NOT included: SteamCMD downloads it with the Steam account of whoever bought it.
set -euo pipefail

BASE="${XIII_BASE:-$HOME/XIII-Coop}"
KIT="$(cd "$(dirname "$0")" && pwd)"
WINE_URL="https://github.com/Gcenx/macOS_Wine_builds/releases/download/11.0_1/wine-stable-11.0_1-osx64.tar.xz"
WINE_SHA="b50dc50ec7f41d58b115a6b685d4d1315ba3c797bd3aa0f49213f2703cb82388"
STEAM_URL="https://steamcdn-a.akamaihd.net/client/installer/steamcmd_osx.tar.gz"
APP=1170760; DEPOT=1170766; MANIFEST=214717485014716877   # exactly the same version as the Windows PC

WINE="$BASE/Wine Stable.app/Contents/Resources/wine/bin/wine"
GAME="$BASE/game"
export WINEPREFIX="$BASE/prefix" WINEDEBUG=-all

die() { echo; echo "ERROR: $*" >&2; exit 1; }
step() { echo; echo "== $*"; }

[ "$(uname -s)" = Darwin ] || die "this script has to run on a Mac."
mkdir -p "$BASE"
free_gb=$(df -k "$BASE" | awk 'NR==2 {print int($4/1048576)}')
[ "$free_gb" -ge 8 ] || die "at least 8 GB of free space are needed (now: $free_gb GB)."

if [ "$(uname -m)" = arm64 ] && ! arch -x86_64 /usr/bin/true 2>/dev/null; then
    step "Installing Rosetta (Apple component, asks you to accept its license)"
    softwareupdate --install-rosetta || die "Rosetta was not installed."
fi

if [ ! -x "$WINE" ]; then
    step "1/4 Downloading Wine (free, about 200 MB)"
    curl -fL --retry 3 -o "$BASE/wine.tar.xz" "$WINE_URL" || die "Wine download failed."
    echo "$WINE_SHA  $BASE/wine.tar.xz" | shasum -a 256 -c - || die "the Wine download is damaged: run the script again."
    tar -xJf "$BASE/wine.tar.xz" -C "$BASE"
    rm -f "$BASE/wine.tar.xz"
    [ -x "$WINE" ] || die "Wine not found after extraction."
fi

if [ ! -f "$GAME/system/XIII.exe" ]; then
    step "2/4 Downloading XIII - Classic from your Steam account (about 1.9 GB)"
    mkdir -p "$BASE/steamcmd"
    [ -f "$BASE/steamcmd/steamcmd.sh" ] || curl -fL --retry 3 "$STEAM_URL" | tar -xzf - -C "$BASE/steamcmd"
    printf "Steam user name (the one you log in with, not the nickname): "
    read -r user
    [ -n "$user" ] || die "empty user name."
    echo "Valve's SteamCMD asks for the password and Steam Guard code below: this script does not read them."
    # SteamCMD can exit with an error even when it has finished: only the files count.
    (cd "$BASE/steamcmd" && bash ./steamcmd.sh +login "$user" +download_depot $APP $DEPOT $MANIFEST +quit) || true
    found=""
    for r in "$BASE/steamcmd" "$HOME/Library/Application Support/Steam" "$HOME/Steam"; do
        [ -d "$r" ] || continue
        c="$(find "$r" -type d -name "depot_$DEPOT" 2>/dev/null | head -n 1)"
        if [ -n "$c" ] && [ -f "$c/system/XIII.exe" ]; then found="$c"; break; fi
    done
    [ -n "$found" ] || die "game not downloaded. Check the login and that XIII - Classic is in your library, then run the script again."
    rm -rf "$GAME"
    mv "$found" "$GAME"
fi

step "3/4 Setting up Wine and the co-op mod"
S="$GAME/system"
if ls "$KIT"/mod/*.u >/dev/null 2>&1; then cp "$KIT"/mod/*.u "$S/"; else echo "(co-op mod not found in this kit: installing only the game)"; fi
# 1280x720 window, no first-run wizard, network values for a modern connection (the original: 2003 modems).
LC_ALL=C sed -e 's/^FirstRun=0/FirstRun=829/' \
    -e 's/^StartupFullscreen=.*/StartupFullscreen=False/' -e 's/^UseFullscreen=.*/UseFullscreen=False/' \
    -e 's/^WindowedViewportX=.*/WindowedViewportX=1280/' -e 's/^WindowedViewportY=.*/WindowedViewportY=720/' \
    -E -e 's/^(ConfiguredInternetSpeed|ConfiguredLanSpeed|CONFClient(Internet|Lan)MaxNetSpeed|CONFListenServer(Internet|Lan)MinNetSpeed)=.*/\1=30000/' \
    -e 's/^(CONFClient(Internet|Lan)MinNetSpeed)=.*/\1=15000/' -e 's/^MaxClientRate=.*/MaxClientRate=100000/' -e 's/^ConnectionTimeout=.*/ConnectionTimeout=60/' \
    -e 's/^(Net(Server|Client)MaxTickRate)=.*/\1=60/' -e 's/^GUIController=.*/GUIController=Coop.CoopRoot/' \
    "$S/Default.ini" | LC_ALL=C awk '{print} /^ServerPackages=XIIIMP/{sub(/XIIIMP/,"Coop"); print}' > "$S/CoopMac.ini"
grep -q '^GUIController=Coop.CoopRoot' "$S/CoopMac.ini" || die "game settings not recognised."
# The first version of the mod changed the keys: whoever has it goes back to the game's own.
# The bridge to the other PC (bridge.pl): its address is already filled in in the menu.
cp "$KIT/bridge.pl" "$KIT/mod/bridge.txt" "$BASE/"
[ -f "$S/CoopSave.ini" ] || echo '[Coop.CoopSave]' > "$S/CoopSave.ini"
LC_ALL=C awk '/^Address=/{next} {print} /^\[Coop\.CoopSave\]/{print "Address=127.0.0.1:7790"}' "$S/CoopSave.ini" > "$S/CoopSave.tmp"
mv "$S/CoopSave.tmp" "$S/CoopSave.ini"
if [ ! -f "$S/CoopMacUser.ini" ] || grep -q CoopUse "$S/CoopMacUser.ini"; then cp "$S/DefUser.ini" "$S/CoopMacUser.ini"; fi
"$WINE" wineboot -u
# Without this key the mouse gets stuck at the edge of the window.
"$WINE" reg add 'HKCU\Software\Wine\DirectInput' /v MouseWarpOverride /d force /f >/dev/null

step "4/4 Creating the Desktop icon"
L="$HOME/Desktop/Play XIII Co-op.command"
mkdir -p "$HOME/Desktop"
{
    echo '#!/bin/bash'
    printf 'BASE=%q\n' "$BASE"
    cat <<'END'
export WINEPREFIX="$BASE/prefix" WINEDEBUG=-all
cd "$BASE/game/system" || exit 1
/usr/bin/perl "$BASE/bridge.pl" "$BASE/bridge.txt" &
bridge=$!
trap 'kill $bridge 2>/dev/null' EXIT
trap 'exit 1' HUP INT TERM
# The original game sometimes closes by itself while loading a level: reopen it, and the menu starts on the co-op page.
for attempt in 1 2 3 4 5 6; do
    rm -f CoopMac.log
    "$BASE/Wine Stable.app/Contents/Resources/wine/bin/wine" XIII.exe INI=CoopMac.ini USERINI=CoopMacUser.ini LOG=CoopMac.log
    grep -aq '^Critical:' CoopMac.log 2>/dev/null || break
    echo "The game closed because of an error: reopening it. In the menu press Enter on JOIN to get back in."
done
END
} > "$L"
chmod +x "$L"

echo
echo "DONE. Open \"Play XIII Co-op\" on the Desktop."
