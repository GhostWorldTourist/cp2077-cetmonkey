# New-ModPackage.ps1 -- build the zip a Nexus user downloads and a mod manager
# installs.
#
# The zip's internal layout IS the install instruction: every mod manager for
# this game unpacks relative to the game root, so bin\ has to sit at the top of
# the zip with nothing wrapping it. A folder in the way is the single most
# common reason a correctly-built mod does nothing after install.
#
# Only what CET loads goes in. The source tree also carries tools\ and docs,
# which belong in the repo and would be noise in somebody's game folder.

[CmdletBinding()]
param(
    # Not defaulted from $PSScriptRoot: that is empty in a param block on
    # PowerShell 5.1 under -File. Resolved in the body.
    [string] $Root,
    [string] $OutDir,
    [string] $Version
)

$ErrorActionPreference = 'Stop'
if (-not $Root) { $Root = Split-Path -Parent $PSScriptRoot }

if (-not $Version) {
    Push-Location $Root
    try { $Version = (git describe --tags --abbrev=0 2>$null) } catch { }
    Pop-Location
}
if (-not $Version) { $Version = '3.0.0' }
$Version = $Version -replace '^v', ''
if (-not $OutDir) { $OutDir = Join-Path $Root 'build' }

$src     = Join-Path $Root 'src'
$modDir  = Join-Path $src 'bin\x64\plugins\cyber_engine_tweaks\mods\cetmonkey'

foreach ($need in 'init.lua', 'locations.lua', 'scripts\manifest.lua') {
    if (-not (Test-Path -LiteralPath (Join-Path $modDir $need))) {
        throw "missing $need under $modDir - refusing to build a package that would install nothing"
    }
}

# The fallback manifest is only consulted on CET builds without dir(), so a name
# that has drifted from the files beside it fails on somebody else's machine and
# never on the author's. Check it here, where it is cheap.
$onDisk = @(Get-ChildItem -LiteralPath (Join-Path $modDir 'scripts') -Filter *.lua -File |
            Where-Object Name -ne 'manifest.lua' | ForEach-Object Name | Sort-Object)
$listed = @(Select-String -Path (Join-Path $modDir 'scripts\manifest.lua') -Pattern '"([^"]+\.lua)"' -AllMatches |
            ForEach-Object { $_.Matches } | ForEach-Object { $_.Groups[1].Value } | Sort-Object)
$missing = @($onDisk | Where-Object { $_ -notin $listed })
$ghost   = @($listed | Where-Object { $_ -notin $onDisk })
if ($missing -or $ghost) {
    $msg = "scripts\manifest.lua is out of step with the files beside it."
    if ($missing) { $msg += "`n  on disk but not listed: $($missing -join ', ')" }
    if ($ghost)   { $msg += "`n  listed but not on disk: $($ghost -join ', ')" }
    throw $msg
}

# Runtime output must never ship. These are written into the mod's own folder
# while the game runs, so a package built from a live install picks them up -
# and config.lua in particular would hand a stranger this machine's settings.
$forbidden = 'config.lua', 'output.txt', 'log.txt', 'cetmonkey.log', 'db.sqlite3', 'capture_count.lua'
foreach ($f in $forbidden) {
    if (Test-Path -LiteralPath (Join-Path $modDir $f)) {
        throw "$f is runtime state and must not ship. Remove it from src\ (it belongs in .gitignore)."
    }
}

# locations.lua is personal: it records where somebody has been and what they
# called it. Ship the empty starter, never a populated one.
# Comment lines are skipped: the starter documents the row format in a comment,
# and the first version of this check refused to build because of its own example.
$locRows = @(Get-Content -LiteralPath (Join-Path $modDir 'locations.lua') |
             Where-Object { $_ -notmatch '^\s*--' -and $_ -match '\bname\s*=' }).Count
if ($locRows -gt 0) {
    throw "locations.lua has $locRows row(s). That file is personal data - ship the empty starter."
}

New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$zip = Join-Path $OutDir "CETMonkey-$Version.zip"
if (Test-Path -LiteralPath $zip) { Remove-Item -LiteralPath $zip -Force }

# Compress from INSIDE src so bin\ lands at the root of the zip.
Compress-Archive -Path (Join-Path $src '*') -DestinationPath $zip

Add-Type -AssemblyName System.IO.Compression.FileSystem
$z = [System.IO.Compression.ZipFile]::OpenRead($zip)
try {
    $tops = $z.Entries | ForEach-Object { ($_.FullName -split '/')[0] } | Sort-Object -Unique
    $bad  = @($tops | Where-Object { $_ -ne 'bin' })
    if ($bad) { throw "zip root has $($bad -join ', ') - a manager would install this to the wrong place" }
    Write-Host ""
    Write-Host "built  $zip"
    Write-Host ("       {0} file(s), {1:N0} KB, root: {2}" -f $z.Entries.Count, ((Get-Item $zip).Length/1KB), ($tops -join ', '))
    Write-Host ("       {0} script(s) in the library" -f $onDisk.Count)
} finally { $z.Dispose() }

Write-Host ""
Write-Host "Install with Vortex or MO2, or unzip into the game folder."
