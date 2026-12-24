#!/bin/bash
# XIII Classic co-op, installazione per macOS. Tutto finisce in ~/XIII-Coop (piu' un'icona sulla Scrivania):
# per disinstallare basta cancellare quella cartella.
# Il gioco NON e' incluso: lo scarica SteamCMD dall'account Steam di chi lo ha comprato.
set -euo pipefail

BASE="${XIII_BASE:-$HOME/XIII-Coop}"
KIT="$(cd "$(dirname "$0")" && pwd)"
WINE_URL="https://github.com/Gcenx/macOS_Wine_builds/releases/download/11.0_1/wine-stable-11.0_1-osx64.tar.xz"
WINE_SHA="b50dc50ec7f41d58b115a6b685d4d1315ba3c797bd3aa0f49213f2703cb82388"
STEAM_URL="https://steamcdn-a.akamaihd.net/client/installer/steamcmd_osx.tar.gz"
APP=1170760; DEPOT=1170766; MANIFEST=214717485014716877   # stessa identica versione del PC che ospita

WINE="$BASE/Wine Stable.app/Contents/Resources/wine/bin/wine"
GIOCO="$BASE/gioco"
export WINEPREFIX="$BASE/prefix" WINEDEBUG=-all

die() { echo; echo "ERRORE: $*" >&2; exit 1; }
passo() { echo; echo "== $*"; }

[ "$(uname -s)" = Darwin ] || die "questo script va avviato su un Mac."
mkdir -p "$BASE"
liberi=$(df -k "$BASE" | awk 'NR==2 {print int($4/1048576)}')
[ "$liberi" -ge 8 ] || die "servono almeno 8 GB liberi (ora: $liberi GB)."

if [ "$(uname -m)" = arm64 ] && ! arch -x86_64 /usr/bin/true 2>/dev/null; then
    passo "Installo Rosetta (componente Apple, chiede di accettare la licenza)"
    softwareupdate --install-rosetta || die "Rosetta non installata."
fi

if [ ! -x "$WINE" ]; then
    passo "1/4 Scarico Wine (gratuito, circa 200 MB)"
    curl -fL --retry 3 -o "$BASE/wine.tar.xz" "$WINE_URL" || die "download di Wine fallito."
    echo "$WINE_SHA  $BASE/wine.tar.xz" | shasum -a 256 -c - || die "Wine scaricato male: riavvia lo script."
    tar -xJf "$BASE/wine.tar.xz" -C "$BASE"
    rm -f "$BASE/wine.tar.xz"
    [ -x "$WINE" ] || die "Wine non trovato dopo l'estrazione."
fi

if [ ! -f "$GIOCO/system/XIII.exe" ]; then
    passo "2/4 Scarico XIII - Classic dal tuo account Steam (circa 1,9 GB)"
    mkdir -p "$BASE/steamcmd"
    [ -f "$BASE/steamcmd/steamcmd.sh" ] || curl -fL --retry 3 "$STEAM_URL" | tar -xzf - -C "$BASE/steamcmd"
    printf "Nome utente Steam (quello del login, non il nickname): "
    read -r utente
    [ -n "$utente" ] || die "nome utente vuoto."
    echo "Password e codice Steam Guard li chiede SteamCMD di Valve qui sotto: questo script non li legge."
    # SteamCMD puo' uscire con errore anche se ha finito: conta solo se i file ci sono.
    (cd "$BASE/steamcmd" && bash ./steamcmd.sh +login "$utente" +download_depot $APP $DEPOT $MANIFEST +quit) || true
    trovato=""
    for r in "$BASE/steamcmd" "$HOME/Library/Application Support/Steam" "$HOME/Steam"; do
        [ -d "$r" ] || continue
        c="$(find "$r" -type d -name "depot_$DEPOT" 2>/dev/null | head -n 1)"
        if [ -n "$c" ] && [ -f "$c/system/XIII.exe" ]; then trovato="$c"; break; fi
    done
    [ -n "$trovato" ] || die "gioco non scaricato. Controlla login e che XIII - Classic sia nella tua libreria, poi riavvia lo script."
    rm -rf "$GIOCO"
    mv "$trovato" "$GIOCO"
fi

passo "3/4 Preparo Wine e il co-op"
S="$GIOCO/system"
if ls "$KIT"/mod/*.u >/dev/null 2>&1; then cp "$KIT"/mod/*.u "$S/"; else echo "(mod co-op non presente in questo kit: installo solo il gioco)"; fi
# Finestra 1280x720, niente procedura guidata al primo avvio, rete da linea moderna (l'originale: modem del 2003).
LC_ALL=C sed -e 's/^FirstRun=0/FirstRun=829/' \
    -e 's/^StartupFullscreen=.*/StartupFullscreen=False/' -e 's/^UseFullscreen=.*/UseFullscreen=False/' \
    -e 's/^WindowedViewportX=.*/WindowedViewportX=1280/' -e 's/^WindowedViewportY=.*/WindowedViewportY=720/' \
    -E -e 's/^(ConfiguredInternetSpeed|ConfiguredLanSpeed|CONFClient(Internet|Lan)MaxNetSpeed|CONFListenServer(Internet|Lan)MinNetSpeed)=.*/\1=30000/' \
    -e 's/^(CONFClient(Internet|Lan)MinNetSpeed)=.*/\1=15000/' -e 's/^MaxClientRate=.*/MaxClientRate=100000/' -e 's/^ConnectionTimeout=.*/ConnectionTimeout=60/' \
    -e 's/^(Net(Server|Client)MaxTickRate)=.*/\1=60/' -e 's/^GUIController=.*/GUIController=Coop.CoopRoot/' \
    "$S/Default.ini" | LC_ALL=C awk '{print} /^ServerPackages=XIIIMP/{sub(/XIIIMP/,"Coop"); print}' > "$S/CoopMac.ini"
grep -q '^GUIController=Coop.CoopRoot' "$S/CoopMac.ini" || die "impostazioni del gioco non riconosciute."
# La prima versione della mod cambiava i tasti: chi ce l'ha riparte da quelli del gioco.
# Il ponte verso l'altro PC (ponte.pl): il suo indirizzo si trova gia' scritto nel menu.
cp "$KIT/ponte.pl" "$KIT/mod/ponte.txt" "$BASE/"
[ -f "$S/CoopSave.ini" ] || echo '[Coop.CoopSave]' > "$S/CoopSave.ini"
LC_ALL=C awk '/^Address=/{next} {print} /^\[Coop\.CoopSave\]/{print "Address=127.0.0.1:7790"}' "$S/CoopSave.ini" > "$S/CoopSave.tmp"
mv "$S/CoopSave.tmp" "$S/CoopSave.ini"
if [ ! -f "$S/CoopMacUser.ini" ] || grep -q CoopUse "$S/CoopMacUser.ini"; then cp "$S/DefUser.ini" "$S/CoopMacUser.ini"; fi
"$WINE" wineboot -u
# Senza questa chiave il mouse si blocca al bordo della finestra.
"$WINE" reg add 'HKCU\Software\Wine\DirectInput' /v MouseWarpOverride /d force /f >/dev/null

passo "4/4 Creo l'icona sulla Scrivania"
L="$HOME/Desktop/Gioca XIII Coop.command"
mkdir -p "$HOME/Desktop"
{
    echo '#!/bin/bash'
    printf 'BASE=%q\n' "$BASE"
    cat <<'FINE'
export WINEPREFIX="$BASE/prefix" WINEDEBUG=-all
cd "$BASE/gioco/system" || exit 1
/usr/bin/perl "$BASE/ponte.pl" "$BASE/ponte.txt" &
ponte=$!
trap 'kill $ponte 2>/dev/null' EXIT
trap 'exit 1' HUP INT TERM
# Il gioco originale a volte si chiude da solo mentre carica un livello: lo riapro, e il menu si apre gia' sulla co-op.
for volta in 1 2 3 4 5 6; do
    rm -f CoopMac.log
    "$BASE/Wine Stable.app/Contents/Resources/wine/bin/wine" XIII.exe INI=CoopMac.ini USERINI=CoopMacUser.ini LOG=CoopMac.log
    grep -aq '^Critical:' CoopMac.log 2>/dev/null || break
    echo "Il gioco si e' chiuso per un errore: lo riapro. Dal menu premi Invio su UNISCITI per rientrare."
done
FINE
} > "$L"
chmod +x "$L"

echo
echo "FATTO. Apri \"Gioca XIII Coop\" sulla Scrivania."
