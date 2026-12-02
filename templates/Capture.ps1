<#
.SYNOPSIS
  Saves verification screenshots without touching the user's mouse, keyboard or focus.
.DESCRIPTION
  Runs a capture tour (default res://tools/capture.gd) in a real renderer with the
  window placed far off-screen and no audio. Input reaches the game as engine events,
  never OS input. --headless cannot be used: it has no renderer, so no image to save.
  Never launch Godot directly with a capture script: that opens a window on the desktop.

  The game's one capture size and any fixed arguments live in its project.godot:
    [hatchery]
    capture/size="1600x900"
    capture/args="--seed=12"
    capture/screens_tour="res://tools/capture_quick.gd"
  Without them the capture uses the project's viewport size (its design size).
  -Screens a,b runs the game's screens tour (capture/screens_tour) with
  --screens=a,b: a quick capture of just the screens a change touches.
  The game always receives --no-save and --size=<WxH> after --.

  A copy of the toolkit's templates/Capture.ps1, kept in the game's tools/ by
  Sync-Project.ps1 (which overwrites it): change the toolkit's copy, not this one.
.EXAMPLE
  .\tools\Capture.ps1
  .\tools\Capture.ps1 -Tour res://tools/capture_settings.gd
  .\tools\Capture.ps1 -Screens lab,shop -GameArgs '--text-size=1'
  .\tools\Capture.ps1 -Resolution 1280x720
#>
param(
    [string]$Tour = 'res://tools/capture.gd',
    [string[]]$Screens = @(),
    [string]$Resolution = '',
    [string[]]$GameArgs = @(),
    [string]$GodotExe = ''
)
$ErrorActionPreference = 'Stop'
$project = Split-Path -Parent $PSScriptRoot
$config = Get-Content -LiteralPath (Join-Path $project 'project.godot')

function Get-ProjectValue([string]$Key) {
    $line = $config | Where-Object { $_ -match ('^' + [regex]::Escape($Key) + '=') } | Select-Object -First 1
    if ($line) { return ($line -replace ('^' + [regex]::Escape($Key) + '='), '').Trim('"') }
    return ''
}

if (-not $Resolution) { $Resolution = Get-ProjectValue 'capture/size' }
if (-not $Resolution) {
    $width = Get-ProjectValue 'window/size/viewport_width'
    $height = Get-ProjectValue 'window/size/viewport_height'
    $Resolution = if ($width -and $height) { "${width}x${height}" } else { '1920x1080' }
}
if ($Resolution -notmatch '^\d+x\d+$') { throw "Capture size must be WIDTHxHEIGHT, not '$Resolution'." }
$fixed = Get-ProjectValue 'capture/args'
$extra = @()
if ($fixed) { $extra += $fixed -split '\s+' | Where-Object { $_ } }
if ($Screens.Count -gt 0) {
    $Tour = Get-ProjectValue 'capture/screens_tour'
    if (-not $Tour) { throw 'This game has no screens tour: set [hatchery] capture/screens_tour in project.godot, or pass -Tour.' }
    $extra += '--screens=' + ($Screens -join ',')
}
$extra += $GameArgs

if (-not $GodotExe) {
    $installed = Get-ChildItem -Path 'C:\Program Files\Godot' -Filter 'Godot_v4.7.*-stable_win64_console.exe' -ErrorAction SilentlyContinue |
        Sort-Object { [version]($_.Name -replace '^Godot_v(\d+\.\d+(\.\d+)?)-.*', '$1') } -Descending | Select-Object -First 1
    if ($installed) { $GodotExe = $installed.FullName }
}
if (-not $GodotExe -or -not (Test-Path -LiteralPath $GodotExe -PathType Leaf)) {
    throw 'Godot executable not found. Pass -GodotExe with the path to your installed Godot 4.7 executable.'
}
& $GodotExe --path $project --position 10000,10000 --resolution $Resolution --audio-driver Dummy --script $Tour -- --no-save "--size=$Resolution" @extra
exit $LASTEXITCODE
