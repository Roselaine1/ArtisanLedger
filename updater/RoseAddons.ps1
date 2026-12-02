# Rose Laine's WoW: Forever addons - installer and automatic updater (Windows)
#
# Players don't run this file directly. They double-click Install-Addons.bat (attached to
# every release), which downloads the newest copy of this script from GitHub and runs it.
#
#   First run:   finds your _forever_ folder, asks which addons you want, installs them,
#                and adds a hidden Windows task that checks for updates at logon and hourly.
#   Run again:   installs anything new and lets you change your choices.
#   -Auto:       what the scheduled task runs; updates quietly, asks nothing.
#   -Uninstall:  removes the scheduled task (your addons stay installed).
#
# Updates are copied over the installed folder: files the new version no longer ships are
# removed, and anything else in the folder (settings, files an addon generated on your PC,
# such as Tides Aloft's converted Warcraft II art) is left alone.
# A folder that is a Git checkout or a link (a developer's copy) is never touched.

param([switch]$Auto, [switch]$Uninstall)

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$Owner = "Roselaine1"
$ScriptUrl = "https://raw.githubusercontent.com/$Owner/ArtisanLedger/main/updater/RoseAddons.ps1"
$TaskName = "Rose's WoW addons update"
$Catalog = @(
    [pscustomobject]@{ Repo = "StealthCombatUI"; About = "All-in-one immersive UI: hides the interface until you need it, HUD, class tools, gear sets, auction prices." },
    [pscustomobject]@{ Repo = "ArtisanLedger";   About = "Tracks unlearned recipes and the profit or loss of every craft, with its own auction scans." },
    [pscustomobject]@{ Repo = "TidesAloft";      About = "Play your own Warcraft II on flight paths (needs your own copy of Warcraft II and a one-time converter)." }
)

$Home_ = Join-Path $env:LOCALAPPDATA "RoseAddons"
$ConfigFile = Join-Path $Home_ "config.json"
$StateFile = Join-Path $Home_ "state.json"
$LogFile = Join-Path $Home_ "update.log"
New-Item -ItemType Directory -Force -Path $Home_ | Out-Null

function Say([string]$text, [string]$color = "Gray") {
    if (-not $Auto) { Write-Host $text -ForegroundColor $color }
    Add-Content -Path $LogFile -Value ("{0:yyyy-MM-dd HH:mm}  {1}" -f (Get-Date), $text)
}

function Read-Json([string]$path) {
    if (Test-Path $path) { return Get-Content $path -Raw | ConvertFrom-Json }
    return $null
}

function Save-Json($obj, [string]$path) {
    $obj | ConvertTo-Json -Depth 6 | Set-Content -Path $path -Encoding UTF8
}

function Find-Forever {
    $candidates = New-Object System.Collections.Generic.List[string]
    foreach ($key in "HKLM:\SOFTWARE\WOW6432Node\Blizzard Entertainment\World of Warcraft",
                     "HKLM:\SOFTWARE\Blizzard Entertainment\World of Warcraft") {
        $p = (Get-ItemProperty $key -ErrorAction SilentlyContinue).InstallPath
        if ($p) { $candidates.Add((Join-Path (Split-Path $p.TrimEnd('\')) "_forever_")) }
    }
    foreach ($base in ${env:ProgramFiles(x86)}, $env:ProgramFiles) {
        if ($base) { $candidates.Add((Join-Path $base "World of Warcraft\_forever_")) }
    }
    foreach ($drive in (Get-PSDrive -PSProvider FileSystem -ErrorAction SilentlyContinue)) {
        foreach ($sub in "World of Warcraft", "Games\World of Warcraft", "Program Files (x86)\World of Warcraft", "Blizzard\World of Warcraft") {
            $candidates.Add((Join-Path $drive.Root "$sub\_forever_"))
        }
    }
    foreach ($c in $candidates) { if (Test-Path $c) { return (Resolve-Path $c).Path } }
    return $null
}

function Ask-YesNo([string]$question, [bool]$default) {
    $hint = if ($default) { "[Y/n]" } else { "[y/N]" }
    $a = Read-Host "$question $hint"
    if ([string]::IsNullOrWhiteSpace($a)) { return $default }
    return $a.Trim().ToLower().StartsWith("y")
}

function Get-LatestRelease([string]$repo) {
    $headers = @{ "User-Agent" = "RoseAddons-updater"; "Accept" = "application/vnd.github+json" }
    return Invoke-RestMethod -Uri "https://api.github.com/repos/$Owner/$repo/releases/latest" -Headers $headers
}

function Test-DevCopy([string]$folder) {
    $item = Get-Item $folder -Force -ErrorAction SilentlyContinue
    if (-not $item) { return $false }
    if ($item.LinkType) { return $true }
    return (Test-Path (Join-Path $folder ".git"))
}

function Install-Addon([string]$repo, $state, [string]$addOns) {
    $release = Get-LatestRelease $repo
    $asset = $release.assets | Where-Object { $_.name -like "$repo-*.zip" } | Select-Object -First 1
    if (-not $asset) { Say "  ${repo}: the newest release has no zip yet." "Yellow"; return }

    $old = $state.$repo
    $folderMissing = $true
    if ($old -and $old.folders) {
        $folderMissing = @($old.folders | Where-Object { -not (Test-Path (Join-Path $addOns $_)) }).Count -gt 0
    }
    if ($old -and $old.version -eq $release.tag_name -and -not $folderMissing) {
        Say "  ${repo}: up to date ($($release.tag_name))."
        return
    }

    $tmp = Join-Path ([IO.Path]::GetTempPath()) ("RoseAddons-" + [guid]::NewGuid().ToString("N"))
    New-Item -ItemType Directory -Path $tmp | Out-Null
    try {
        $zip = Join-Path $tmp $asset.name
        Invoke-WebRequest -Uri $asset.browser_download_url -OutFile $zip -UseBasicParsing -Headers @{ "User-Agent" = "RoseAddons-updater" }
        $unpacked = Join-Path $tmp "x"
        Expand-Archive -Path $zip -DestinationPath $unpacked

        $folders = @(Get-ChildItem $unpacked -Directory | ForEach-Object { $_.Name })
        foreach ($f in $folders) {
            if (Test-DevCopy (Join-Path $addOns $f)) {
                Say "  ${repo}: AddOns\$f is a developer copy (Git or a link), leaving it alone." "Yellow"
                return
            }
        }

        $root = (Resolve-Path $unpacked).Path.TrimEnd('\', '/')
        $newFiles = @()
        foreach ($file in Get-ChildItem $unpacked -Recurse -File) {
            $rel = $file.FullName.Substring($root.Length + 1)
            $target = Join-Path $addOns $rel
            New-Item -ItemType Directory -Force -Path (Split-Path $target) | Out-Null
            Copy-Item -LiteralPath $file.FullName -Destination $target -Force
            $newFiles += $rel
        }

        # Remove files the previous version shipped that this one doesn't.
        if ($old -and $old.files) {
            $keep = @{}
            foreach ($n in $newFiles) { $keep[$n.ToLower()] = $true }
            foreach ($rel in $old.files) {
                if (-not $keep.ContainsKey($rel.ToLower())) {
                    $path = Join-Path $addOns $rel
                    if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path -Force }
                }
            }
        }

        $entry = [pscustomobject]@{ version = $release.tag_name; folders = $folders; files = $newFiles }
        $state | Add-Member -NotePropertyName $repo -NotePropertyValue $entry -Force
        Save-Json $state $StateFile
        $verb = if ($old) { "updated to" } else { "installed" }
        Say "  ${repo}: $verb $($release.tag_name)." "Green"
    } finally {
        Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
    }
}

function Register-UpdateTask {
    $command = "[Net.ServicePointManager]::SecurityProtocol = 'Tls12'; & ([scriptblock]::Create((Invoke-RestMethod '$ScriptUrl'))) -Auto"
    # conhost --headless runs it with no window at all, so nothing pops up over the game.
    $action = New-ScheduledTaskAction -Execute "conhost.exe" `
        -Argument "--headless powershell.exe -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -Command `"$command`""
    $atLogon = New-ScheduledTaskTrigger -AtLogOn -User $env:USERNAME
    $hourly = New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(5) -RepetitionInterval (New-TimeSpan -Hours 1)
    $settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -Hidden
    Register-ScheduledTask -TaskName $TaskName -Action $action -Trigger $atLogon, $hourly -Settings $settings `
        -Description "Keeps Rose Laine's WoW: Forever addons up to date from GitHub" -Force | Out-Null
}

# ---------------------------------------------------------------------------------------

if ($Uninstall) {
    Unregister-ScheduledTask -TaskName $TaskName -Confirm:$false -ErrorAction SilentlyContinue
    Say "Automatic updates turned off. Your addons are still installed." "Green"
    return
}

$config = Read-Json $ConfigFile
$state = Read-Json $StateFile
if (-not $state) { $state = [pscustomobject]@{} }

if (-not $Auto) {
    Write-Host ""
    Write-Host "Rose Laine's WoW: Forever addons" -ForegroundColor Cyan
    Write-Host ""

    $change = $true
    if ($config) {
        Write-Host "Installed to: $($config.wowPath)"
        Write-Host "Addons: $($config.addons -join ', ')"
        $change = Ask-YesNo "Change the folder or which addons you get?" $false
    }
    if ($change) {
        $wow = Find-Forever
        if ($wow) {
            Write-Host "Found WoW: Forever at $wow"
            if (-not (Ask-YesNo "Use this folder?" $true)) { $wow = $null }
        }
        while (-not $wow) {
            $typed = (Read-Host "Paste your _forever_ folder (for example C:\Program Files (x86)\World of Warcraft\_forever_)").Trim('"', ' ')
            if ($typed -and (Test-Path $typed)) { $wow = (Resolve-Path $typed).Path }
            else { Write-Host "That folder doesn't exist, try again." -ForegroundColor Yellow }
        }
        Write-Host ""
        $chosen = @()
        foreach ($a in $Catalog) {
            Write-Host "$($a.Repo): $($a.About)"
            $already = $config -and ($config.addons -contains $a.Repo)
            if (Ask-YesNo "  Install and keep it updated?" ($already -or -not $config)) { $chosen += $a.Repo }
        }
        $config = [pscustomobject]@{ wowPath = $wow; addons = $chosen }
        Save-Json $config $ConfigFile
    }
}

if (-not $config) { Say "Not set up yet: double-click Install-Addons.bat first." "Yellow"; return }

$addOns = Join-Path $config.wowPath "Interface\AddOns"
New-Item -ItemType Directory -Force -Path $addOns | Out-Null

Say "Checking for updates..."
foreach ($repo in $config.addons) {
    try { Install-Addon $repo $state $addOns }
    catch { Say "  ${repo}: couldn't update ($($_.Exception.Message))." "Yellow" }
}

# Keep the log short.
$lines = @(Get-Content $LogFile -ErrorAction SilentlyContinue)
if ($lines.Count -gt 500) { $lines[-300..-1] | Set-Content $LogFile }

if (-not $Auto) {
    if (@($config.addons).Count -gt 0) {
        Register-UpdateTask
        Write-Host ""
        Write-Host "Done. Updates now install by themselves when you log in to Windows and every hour." -ForegroundColor Green
        Write-Host "If the game is open, type /reload to load an update."
        if ($config.addons -contains "TidesAloft") {
            Write-Host "Tides Aloft needs a one-time setup with your own Warcraft II: see https://github.com/$Owner/TidesAloft#setup-one-time" -ForegroundColor Cyan
        }
    } else {
        Unregister-ScheduledTask -TaskName $TaskName -Confirm:$false -ErrorAction SilentlyContinue
        Write-Host "No addons chosen, so automatic updates are off." -ForegroundColor Yellow
    }
}
