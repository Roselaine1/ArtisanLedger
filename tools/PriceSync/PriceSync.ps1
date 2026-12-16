# Artisan Ledger PriceSync
#
# Keeps Artisan Ledger's web prices up to date while it runs: every hour, but never while WoW is
# running (Rose, 2026-12-16). It updates within a minute or so of WoW closing. Each time it downloads Umbral Market's price list for your auction
# house (a JSON file of item IDs and prices - data, never code), turns it into WebData.lua in the
# addon's folder, and the game reads it at login or /reload.
#
# Rose's rules for this repo (CLAUDE.md): this is the one approved exception to "nothing that runs
# on its own" (2026-12-11). It must stay like this: plain readable script, visible (minimized) window,
# no hidden PowerShell, no -ExecutionPolicy Bypass, no Invoke-Expression, nothing downloaded is run.
#
# Data by Umbral Market: https://umbralmarket.com/forever (free; they ask for a visible credit and
# that the data isn't republished, so WebData.lua is kept out of the GitHub repo).

param(
    [switch]$Once,                 # fetch once and exit (for testing)
    [string]$Region = 'us',        # us or eu
    [string]$RealmType = 'pvp',    # pve (Normal), pvp, rp, rppvp
    [string]$Faction = 'alliance'  # alliance, horde or blackwater
)

$ErrorActionPreference = 'Stop'
$AddonDir = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)   # tools\PriceSync -> the addon
$OutFile = Join-Path $AddonDir 'WebData.lua'
$LogFile = Join-Path $PSScriptRoot 'PriceSync.log'
$Url = "https://umbralmarket.com/forever/data/fallback/$Region-$RealmType.json"
try { $Host.UI.RawUI.WindowTitle = 'Artisan Ledger PriceSync' } catch {}

function Write-Log([string]$Message) {
    $line = '{0:yyyy-MM-dd HH:mm} {1}' -f (Get-Date), $Message
    Write-Host $line
    try {
        if ((Test-Path $LogFile) -and (Get-Item $LogFile).Length -gt 200KB) { Remove-Item $LogFile }
        Add-Content -Path $LogFile -Value $line
    } catch {}
}

function ConvertTo-Unix($value) {
    if ($null -eq $value) { return [DateTimeOffset]::UtcNow.ToUnixTimeSeconds() }
    $n = 0.0
    if ([double]::TryParse([string]$value, [Globalization.NumberStyles]::Float, [Globalization.CultureInfo]::InvariantCulture, [ref]$n)) {
        if ($n -gt 100000000000) { $n = $n / 1000 }   # milliseconds
        return [int64]$n
    }
    try { return ([DateTimeOffset]::Parse([string]$value)).ToUnixTimeSeconds() } catch {}
    return [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
}

# One price from whatever shape the entry has: a number, or an object with mkt / minp / price
function Get-Price($v) {
    if ($null -eq $v) { return $null }
    if ($v -is [System.Management.Automation.PSCustomObject]) {
        foreach ($k in 'mkt', 'market', 'minp', 'price', 'p') { if ($null -ne $v.$k) { return Get-Price $v.$k } }
        return $null
    }
    if ($v -is [array]) { if ($v.Count -gt 0) { return Get-Price $v[0] } else { return $null } }
    $n = 0.0
    if ([double]::TryParse([string]$v, [Globalization.NumberStyles]::Float, [Globalization.CultureInfo]::InvariantCulture, [ref]$n) -and $n -gt 0) { return [int64][math]::Round($n) }
    return $null
}

$script:LastTs = $null

function Sync-Prices {
    $data = Invoke-RestMethod -Uri $Url -TimeoutSec 60 -UseBasicParsing -Headers @{ 'User-Agent' = 'ArtisanLedger-PriceSync (WoW addon, personal use)' }
    $side = $data.$Faction
    if ($null -eq $side) { throw "the price list has no '$Faction' prices (got: $(($data.PSObject.Properties.Name) -join ', '))" }
    $ts = ConvertTo-Unix $data.ts
    if ($script:LastTs -eq $ts -and (Test-Path $OutFile)) { return 'unchanged' }

    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendLine('-- Written by Artisan Ledger PriceSync. Data by Umbral Market (umbralmarket.com/forever). Do not edit.')
    [void]$sb.AppendLine(('ArtisanLedgerWeb = {{ source = "Umbral Market", house = "{0} {1} {2}", ts = {3}, fetched = {4}, mkt = {{' -f `
        $Region.ToUpper(), $RealmType, $Faction, $ts, [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()))
    $count = 0
    foreach ($p in $side.PSObject.Properties) {
        $id = 0
        if (-not [int]::TryParse($p.Name, [ref]$id) -or $id -le 0) { continue }
        $price = Get-Price $p.Value
        if ($null -eq $price) { continue }
        [void]$sb.Append('[').Append($id).Append(']=').Append($price).AppendLine(',')
        $count++
    }
    [void]$sb.AppendLine('} }')
    if ($count -eq 0) { throw 'the price list was empty' }

    # write next to it, then swap in, so the game never reads half a file
    $tmp = "$OutFile.tmp"
    [System.IO.File]::WriteAllText($tmp, $sb.ToString(), (New-Object System.Text.UTF8Encoding $false))
    Move-Item -Path $tmp -Destination $OutFile -Force
    $script:LastTs = $ts
    return "$count prices, scanned $([DateTimeOffset]::FromUnixTimeSeconds($ts).LocalDateTime.ToString('ddd HH:mm'))"
}

Write-Log "Started: $Region $RealmType $Faction -> $OutFile"
while ($true) {
    # No downloads or price work while WoW is open: just look once a minute whether it has closed.
    $paused = $false
    while (-not $Once -and (Get-Process -Name 'Wow*' -ErrorAction SilentlyContinue)) {
        if (-not $paused) { Write-Log 'Paused while WoW is running'; $paused = $true }
        Start-Sleep -Seconds 60
    }
    try { Write-Log ('Updated: ' + (Sync-Prices)) }
    catch { Write-Log ('Could not update: ' + $_.Exception.Message) }
    if ($Once) { break }
    Start-Sleep -Seconds 3600
}
