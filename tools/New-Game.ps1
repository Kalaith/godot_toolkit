[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$Name,
    [string]$Slug = '',
    [string]$ParentDir = '',
    [string]$GodotExe = '',
    [switch]$NoGit,
    [switch]$DryRun
)
# Starts a new game from the toolkit's skeleton (templates/game): a playable
# project with the title (Continue, New game, Settings, Credits, Quit), the
# settings page with key and pad rebinding, a versioned save with backups,
# screen swapping, the Hatchery Signals client (on once data/analytics.json
# exists), headless checks, a parse check and a capture tour. Then it brings
# in the shared boilerplate (Sync-Project.ps1: publish and run scripts,
# Capture.ps1, ignore rules, the addons/hatchery junction), lets Godot import
# the project once, and makes the first commit.
#
#   .\tools\New-Game.ps1 -Name "Lantern Keeper"            # ..\..\lantern_keeper
#   .\tools\New-Game.ps1 -Name "Lantern Keeper" -Slug lantern -DryRun
$ErrorActionPreference = 'Stop'
$toolkit = Join-Path $PSScriptRoot '..' | Resolve-Path | Select-Object -ExpandProperty Path
$skeleton = Join-Path $toolkit 'templates\game'
if (-not $ParentDir) { $ParentDir = Split-Path -Parent $toolkit }
if (-not $Slug) { $Slug = (($Name.ToLowerInvariant() -replace "[^a-z0-9]+", '_').Trim('_')) }
if ($Slug -notmatch '^[a-z][a-z0-9_]*$') { throw "The slug must be snake_case letters and digits, not '$Slug'." }
$project = Join-Path (Resolve-Path -LiteralPath $ParentDir).Path $Slug
if (Test-Path -LiteralPath $project) { throw "$project already exists." }

$tokens = [ordered]@{
    '__GAME_NAME__' = $Name
    '__GAME_SLUG__' = $Slug
    '__EXE_NAME__' = ($Name -replace '[^A-Za-z0-9]', '')
    '__ITCH_NAME__' = ($Slug -replace '_', '-')
    '__YEAR__' = (Get-Date).Year.ToString()
}
Write-Host "New game '$Name' at $project"
if ($DryRun) {
    $tokens.GetEnumerator() | ForEach-Object { Write-Host "[dry-run] $($_.Key) = $($_.Value)" }
    Get-ChildItem -LiteralPath $skeleton -Recurse -File | ForEach-Object { Write-Host "[dry-run] copy $($_.FullName.Substring($skeleton.Length + 1))" }
    return
}

Copy-Item -LiteralPath $skeleton -Destination $project -Recurse
$utf8 = New-Object Text.UTF8Encoding($false)
foreach ($file in Get-ChildItem -LiteralPath $project -Recurse -File) {
    $text = [IO.File]::ReadAllText($file.FullName) -replace "`r`n", "`n"
    foreach ($token in $tokens.Keys) { $text = $text.Replace($token, $tokens[$token]) }
    [IO.File]::WriteAllText($file.FullName, $text, $utf8)
}

# The shared standards stay word for word the toolkit's, so every game's
# AGENTS.md ends the same.
$agents = [IO.File]::ReadAllText((Join-Path $toolkit 'AGENTS.md')) -replace "`r`n", "`n"
$marker = '## Shared WebHatchery Godot standards'
$at = $agents.IndexOf($marker)
if ($at -lt 0) { throw "The toolkit's AGENTS.md has no '$marker' section." }
$gameAgents = Join-Path $project 'AGENTS.md'
$text = ([IO.File]::ReadAllText($gameAgents)).TrimEnd("`n") + "`n`n" + $agents.Substring($at)
[IO.File]::WriteAllText($gameAgents, $text, $utf8)

& (Join-Path $PSScriptRoot 'Sync-Project.ps1') -ProjectDir $project

if (-not $GodotExe) {
    $installed = Get-ChildItem -Path 'C:\Program Files\Godot' -Filter 'Godot_v4.7.*-stable_win64_console.exe' -ErrorAction SilentlyContinue |
        Sort-Object { [version]($_.Name -replace '^Godot_v(\d+\.\d+(\.\d+)?)-.*', '$1') } -Descending | Select-Object -First 1
    if ($installed) { $GodotExe = $installed.FullName }
}
if ($GodotExe -and (Test-Path -LiteralPath $GodotExe -PathType Leaf)) {
    # One import writes the .uid files Godot keeps beside each script.
    & $GodotExe --headless --path $project --import 2>&1 | Out-Null
} else {
    Write-Warning 'Godot not found: open the project once in the editor before the first commit.'
}

if (-not $NoGit) {
    Push-Location -LiteralPath $project
    try {
        git init -q
        git add -A
        git commit -q -m "$Name begins: the toolkit's game skeleton (setup)"
        Write-Host 'First commit made.'
    } finally {
        Pop-Location
    }
}
Write-Host "Ready. Next: set the tagline and design in data/text_ui.json and docs/GAME_DESIGN.md, register the game on the Hatchery Signals portal and save data/analytics.json, then replace scripts/rules/run.gd and the play screen with the game."
