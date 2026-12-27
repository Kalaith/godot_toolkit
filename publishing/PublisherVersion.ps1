# Version numbers for the shared publisher; loaded by Publisher.ps1.
#
# application/config/version in project.godot is the one place a game's version
# lives. A release build (-BuildOnly, -Production or -FTP) raises it before
# exporting, so the site and itch ship the same number; previews leave it alone.

function Get-PublishVersion([string]$Root) {
    $text = [IO.File]::ReadAllText((Join-Path $Root 'project.godot'))
    $found = [regex]::Matches($text, '(?m)^config/version="([^"]*)"')
    if ($found.Count -ne 1 -or $found[0].Groups[1].Value -notmatch '^\d+\.\d+\.\d+$') {
        throw 'project.godot needs one config/version of the form 1.2.3.'
    }
    return $found[0].Groups[1].Value
}

function Get-PublishNextVersion([string]$Version, [string]$Bump) {
    $major, $minor, $patch = $Version.Split('.') | ForEach-Object { [int]$_ }
    switch ($Bump) {
        'major' { return "$($major + 1).0.0" }
        'minor' { return "$major.$($minor + 1).0" }
        'patch' { return "$major.$minor.$($patch + 1)" }
        'none' { return $Version }
    }
    throw "Unknown version bump: $Bump"
}

function Test-PublishFilesCommitted([string]$Root) {
    if (-not (Get-Command git -ErrorAction SilentlyContinue)) { return $false }
    $changes = & git -C $Root status --porcelain -- project.godot export_presets.cfg 2>$null
    return ($LASTEXITCODE -eq 0 -and -not $changes)
}

# Raises the version and returns what Undo- and Save-PublishVersion need.
function Step-PublishVersion([string]$Root, [string]$Bump) {
    $old = Get-PublishVersion $Root
    $new = Get-PublishNextVersion $old $Bump
    $step = [pscustomobject]@{ Root = $Root; Old = $old; New = $new; Committed = (Test-PublishFilesCommitted $Root); Before = @{} }
    if ($new -eq $old) { return $step }
    $edits = @{
        'project.godot' = @('(?m)^config/version="[^"]*"', "config/version=`"$new`"")
        # Left empty, the Windows file version follows config/version.
        'export_presets.cfg' = @('(?m)^(application/(?:file|product)_version)="[^"]+"', '$1=""')
    }
    foreach ($name in $edits.Keys) {
        $path = Join-Path $Root $name
        $step.Before[$path] = [IO.File]::ReadAllBytes($path)
        $text = [IO.File]::ReadAllText($path)
        $changed = [regex]::Replace($text, $edits[$name][0], $edits[$name][1])
        if ($changed -cne $text) { [IO.File]::WriteAllText($path, $changed, [Text.UTF8Encoding]::new($false)) }
    }
    Write-Host "Version: $old -> $new"
    return $step
}

# A failed build gives its number back.
function Undo-PublishVersion($Step) {
    foreach ($path in $Step.Before.Keys) { [IO.File]::WriteAllBytes($path, $Step.Before[$path]) }
    if ($Step.Before.Count) { Write-Host "Build failed; version is back to $($Step.Old)." }
}

# Commits only the version files, and only if they held no other changes.
function Save-PublishVersion($Step) {
    if ($Step.New -eq $Step.Old) { return }
    if (-not $Step.Committed) {
        Write-Warning "Version $($Step.New) is not committed: project.godot or export_presets.cfg had other changes, or this is not a git repository."
        return
    }
    & git -C $Step.Root commit --quiet --only -m "Version $($Step.New) (release)" -- project.godot export_presets.cfg
    if ($LASTEXITCODE -ne 0) { Write-Warning "Could not commit version $($Step.New); commit project.godot yourself." }
}

# Players only ever get builds that were given a release number.
function Assert-PublishRelease($Build) {
    if (-not (Get-PublishProperty $Build.Manifest 'release' $false)) {
        throw 'The latest build is a preview without its own version number. Run .\publish.ps1 -BuildOnly first (add -Windows for Windows).'
    }
}
