# Campagna co-op di XIII - Classic: la aggiunge al menu Multigiocatore del gioco. Con -Togli la rimuove.
# Copia Coop.u in system\ e cambia poche righe di XIII.ini (copia di sicurezza: XIII.ini.prima-di-coop).
param([switch]$Togli, [string]$Gioco)
$ErrorActionPreference = 'Stop'
$enc = [Text.Encoding]::GetEncoding(28591)

function Fermo($testo) { Write-Host "`nERRORE: $testo" -ForegroundColor Red; exit 1 }

function Trova-Gioco {
    $posti = @((Join-Path $PSScriptRoot '..\..'))
    foreach ($k in 'HKCU:\Software\Valve\Steam', 'HKLM:\SOFTWARE\WOW6432Node\Valve\Steam') {
        $r = Get-ItemProperty $k -ErrorAction SilentlyContinue
        foreach ($steam in $r.SteamPath, $r.InstallPath) {
            if (!$steam) { continue }
            $posti += Join-Path $steam 'steamapps\common\XIII - Classic'
            $vdf = Join-Path $steam 'steamapps\libraryfolders.vdf'
            if (Test-Path -LiteralPath $vdf) {
                foreach ($m in [regex]::Matches([IO.File]::ReadAllText($vdf), '"path"\s+"([^"]+)"')) {
                    $posti += $m.Groups[1].Value.Replace('\\', '\') + '\steamapps\common\XIII - Classic'
                }
            }
        }
    }
    $posti | Where-Object { Test-Path -LiteralPath "$_\system\XIII.exe" } | Select-Object -First 1
}

if (!$Gioco) { $Gioco = Trova-Gioco }
if (!$Gioco) { $Gioco = (Read-Host 'Non trovo il gioco. Incolla la cartella di "XIII - Classic"').Trim('" ') }
if (!$Gioco -or !(Test-Path -LiteralPath "$Gioco\system\XIII.exe")) { Fermo 'cartella del gioco non trovata. Serve XIII - Classic (non il Remake), installato da Steam.' }
$sys = (Resolve-Path -LiteralPath "$Gioco\system").ProviderPath
$ini = "$sys\XIII.ini"
$aperto = Get-Process -Name XIII -ErrorAction SilentlyContinue | Where-Object { !$_.Path -or $_.Path -eq "$sys\XIII.exe" }
if ($aperto) { Fermo 'il gioco e'' aperto: chiudilo e riprova.' }
if (!(Test-Path -LiteralPath $ini)) { Fermo 'avvia il gioco una volta da Steam, arriva al menu, chiudilo e riprova.' }

$righe = [IO.File]::ReadAllLines($ini, $enc) | Where-Object { $_ -ne 'ServerPackages=Coop' }
if ($Togli) {
    $righe = $righe -replace '^GUIController=Coop\.CoopRoot', 'GUIController=XIDInterf.XIIIRootWindow'
} else {
    $mod = @("$PSScriptRoot\mod\Coop.u", "$PSScriptRoot\..\Coop.u") | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
    if (!$mod) { Fermo 'manca mod\Coop.u: estrai tutto lo zip in una cartella e riprova da li''.' }
    if (!($righe -match '^GUIController=')) { Fermo 'XIII.ini non e'' come me lo aspetto: non ho cambiato niente.' }
    $righe = $righe | ForEach-Object {
        switch -regex ($_) {
            '^GUIController='        { 'GUIController=Coop.CoopRoot'; break }
            '^ServerPackages=XIIIMP' { $_; 'ServerPackages=Coop'; break }
            # l'originale e' tarato sui modem del 2003 (1500 byte al secondo): qui valori da linea moderna
            '^(ConfiguredInternetSpeed|ConfiguredLanSpeed|CONFClient(Internet|Lan)MaxNetSpeed|CONFListenServer(Internet|Lan)MinNetSpeed)=' { ($_ -split '=')[0] + '=30000'; break }
            '^CONFClient(Internet|Lan)MinNetSpeed='       { ($_ -split '=')[0] + '=15000'; break }
            '^CONFListenServer(Internet|Lan)MaxNetSpeed=' { ($_ -split '=')[0] + '=60000'; break }
            '^ConnectionTimeout='                         { 'ConnectionTimeout=60'; break }     # caricamenti lenti
            '^MaxClientRate='                             { 'MaxClientRate=100000'; break }
            '^Net(Server|Client)MaxTickRate='             { ($_ -split '=')[0] + '=60'; break }
            default                                       { $_ }
        }
    }
}
try {
    if (!(Test-Path -LiteralPath "$ini.prima-di-coop")) { Copy-Item -LiteralPath $ini "$ini.prima-di-coop" }
    if (!$Togli) { Copy-Item -LiteralPath $mod "$sys\Coop.u" -Force }
    [IO.File]::WriteAllLines($ini, [string[]]$righe, $enc)
    if (!$Togli) {      # l'indirizzo del ponte (Ponte.ps1) si trova gia' scritto nel menu
        $save = "$sys\CoopSave.ini"
        $s = @(if (Test-Path -LiteralPath $save) { [IO.File]::ReadAllLines($save, $enc) } else { '[Coop.CoopSave]' })
        $s = $s -notmatch '^Address=' | ForEach-Object { $_; if ($_ -eq '[Coop.CoopSave]') { 'Address=127.0.0.1:7790' } }
        [IO.File]::WriteAllLines($save, [string[]]$s, $enc)
    }
    if ($Togli -and (Test-Path -LiteralPath "$sys\Coop.u")) { Remove-Item -LiteralPath "$sys\Coop.u" }
} catch { Fermo "non riesco a scrivere in $sys ($($_.Exception.Message))" }
if ($Togli) { Write-Host "`nTolta. Il gioco e' tornato com'era. I progressi della co-op restano in system\CoopSave.ini."; exit }
Write-Host "`nFATTO: $Gioco" -ForegroundColor Green
Write-Host 'Avvia il gioco da Steam come sempre: menu, Multigiocatore, Campagna in due.'
