# Co-op campaign for XIII - Classic: adds it to the game's Multiplayer menu. With -Remove it takes it out.
# Copies Coop.u to system\ and changes a few lines of XIII.ini (safety copy: XIII.ini.before-coop).
param([switch]$Remove, [string]$Game)
$ErrorActionPreference = 'Stop'
$enc = [Text.Encoding]::GetEncoding(28591)

function Fail($text) { Write-Host "`nERROR: $text" -ForegroundColor Red; exit 1 }

function Find-Game {
    $places = @((Join-Path $PSScriptRoot '..\..'))
    foreach ($k in 'HKCU:\Software\Valve\Steam', 'HKLM:\SOFTWARE\WOW6432Node\Valve\Steam') {
        $r = Get-ItemProperty $k -ErrorAction SilentlyContinue
        foreach ($steam in $r.SteamPath, $r.InstallPath) {
            if (!$steam) { continue }
            $places += Join-Path $steam 'steamapps\common\XIII - Classic'
            $vdf = Join-Path $steam 'steamapps\libraryfolders.vdf'
            if (Test-Path -LiteralPath $vdf) {
                foreach ($m in [regex]::Matches([IO.File]::ReadAllText($vdf), '"path"\s+"([^"]+)"')) {
                    $places += $m.Groups[1].Value.Replace('\\', '\') + '\steamapps\common\XIII - Classic'
                }
            }
        }
    }
    $places | Where-Object { Test-Path -LiteralPath "$_\system\XIII.exe" } | Select-Object -First 1
}

if (!$Game) { $Game = Find-Game }
if (!$Game) { $Game = (Read-Host 'Game not found. Paste the path of the "XIII - Classic" folder').Trim('" ') }
if (!$Game -or !(Test-Path -LiteralPath "$Game\system\XIII.exe")) { Fail 'game folder not found. You need XIII - Classic (not the remake), installed from Steam.' }
$sys = (Resolve-Path -LiteralPath "$Game\system").ProviderPath
$ini = "$sys\XIII.ini"
$running = Get-Process -Name XIII -ErrorAction SilentlyContinue | Where-Object { !$_.Path -or $_.Path -eq "$sys\XIII.exe" }
if ($running) { Fail 'the game is open: close it and try again.' }
if (!(Test-Path -LiteralPath $ini)) { Fail 'start the game once from Steam, reach the menu, close it and try again.' }

$lines = [IO.File]::ReadAllLines($ini, $enc) | Where-Object { $_ -ne 'ServerPackages=Coop' }
if ($Remove) {
    $lines = $lines -replace '^GUIController=Coop\.CoopRoot', 'GUIController=XIDInterf.XIIIRootWindow'
} else {
    $mod = @("$PSScriptRoot\mod\Coop.u", "$PSScriptRoot\..\Coop.u") | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
    if (!$mod) { Fail 'Coop.u is missing: extract the whole zip to a folder and try again from there.' }
    if (!($lines -match '^GUIController=')) { Fail 'XIII.ini is not as expected: nothing was changed.' }
    $lines = $lines | ForEach-Object {
        switch -regex ($_) {
            '^GUIController='        { 'GUIController=Coop.CoopRoot'; break }
            '^ServerPackages=XIIIMP' { $_; 'ServerPackages=Coop'; break }
            # the original is tuned for 2003 modems (1500 bytes per second): these values suit a modern connection
            '^(ConfiguredInternetSpeed|ConfiguredLanSpeed|CONFClient(Internet|Lan)MaxNetSpeed|CONFListenServer(Internet|Lan)MinNetSpeed)=' { ($_ -split '=')[0] + '=30000'; break }
            '^CONFClient(Internet|Lan)MinNetSpeed='       { ($_ -split '=')[0] + '=15000'; break }
            '^CONFListenServer(Internet|Lan)MaxNetSpeed=' { ($_ -split '=')[0] + '=60000'; break }
            '^ConnectionTimeout='                         { 'ConnectionTimeout=60'; break }     # slow loading
            '^MaxClientRate='                             { 'MaxClientRate=100000'; break }
            '^Net(Server|Client)MaxTickRate='             { ($_ -split '=')[0] + '=60'; break }
            default                                       { $_ }
        }
    }
}
try {
    if (!(Test-Path -LiteralPath "$ini.before-coop")) { Copy-Item -LiteralPath $ini "$ini.before-coop" }
    if (!$Remove) { Copy-Item -LiteralPath $mod "$sys\Coop.u" -Force }
    [IO.File]::WriteAllLines($ini, [string[]]$lines, $enc)
    if (!$Remove) {      # the address of the bridge (Bridge.ps1) is already filled in in the menu
        $save = "$sys\CoopSave.ini"
        $s = @(if (Test-Path -LiteralPath $save) { [IO.File]::ReadAllLines($save, $enc) } else { '[Coop.CoopSave]' })
        $s = $s -notmatch '^Address=' | ForEach-Object { $_; if ($_ -eq '[Coop.CoopSave]') { 'Address=127.0.0.1:7790' } }
        [IO.File]::WriteAllLines($save, [string[]]$s, $enc)
    }
    if ($Remove -and (Test-Path -LiteralPath "$sys\Coop.u")) { Remove-Item -LiteralPath "$sys\Coop.u" }
} catch { Fail "cannot write to $sys ($($_.Exception.Message))" }
if ($Remove) { Write-Host "`nRemoved. The co-op menu is gone. Co-op progress stays in system\CoopSave.ini."; exit }
Write-Host "`nDONE: $Game" -ForegroundColor Green
Write-Host 'Start the game from Steam as usual: menu, Multiplayer, Campaign for two.'
