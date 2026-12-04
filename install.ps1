#Requires -Version 5.0
<#
.SYNOPSIS
    Install team Claude Code standards into ~/.claude for this developer.

.DESCRIPTION
    Mirrors install.sh step for step (the settings logic is the SAME jq program,
    scripts/install-settings.jq):
      - adds ONE managed block with an @-import of this clone's CLAUDE.md to
        ~/.claude/CLAUDE.md (your own content is kept)
      - links each team command and agent as its own file (copies them when
        symlinks are not allowed); your own files are never replaced
      - copies the team rules to ~/.claude/rules/team-*.md
      - links each team skill folder into ~/.claude/skills/<name> (a symlink, a
        junction when symlinks are not allowed, or a copy); your own skills are
        never replaced
      - merges settings.json; hooks and rules this installer added are recorded,
        so a later run removes what the team stopped shipping (rules you had
        before are never removed)
    Needs a working jq (winget install jqlang.jq). Idempotent. Windows PowerShell 5 and 7.

.PARAMETER Uninstall
    Remove everything this installer added.

.PARAMETER NoAutopull
    Do not add (or, on a re-run, remove) the SessionStart release-tag update hook.

.PARAMETER AfterPull
    Quiet refresh used by hooks/auto-pull.ps1 after it moves the clone to a new release.

.PARAMETER Quiet
    Suppress informational messages.
#>
[CmdletBinding()]
param(
    [switch]$Uninstall,
    [switch]$NoAutopull,
    [switch]$AfterPull,
    [switch]$Quiet
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

if ($AfterPull) { $Quiet = $true }

function Write-InstallMessage([string]$Message) {
    if (-not $Quiet) { Write-Host $Message }
}

function Write-InstallWarning([string]$Message) {
    [Console]::Error.WriteLine("install.ps1: $Message")
}

$RepoRoot = $PSScriptRoot
if (-not $RepoRoot) { $RepoRoot = Split-Path -Parent $MyInvocation.MyCommand.Path }
if (-not (Test-Path -LiteralPath (Join-Path $RepoRoot 'CLAUDE.md')) -or
    -not (Test-Path -LiteralPath (Join-Path $RepoRoot 'commands')) -or
    -not (Test-Path -LiteralPath (Join-Path $RepoRoot 'hooks'))) {
    throw "install.ps1: $RepoRoot does not look like a claude-standards checkout."
}
$RepoFwd = $RepoRoot.Replace('\', '/')

$ClaudeDir = Join-Path $HOME '.claude'
$MarkerFile = Join-Path $ClaudeDir '.claude-standards-install.json'
$SettingsFile = Join-Path $ClaudeDir 'settings.json'
$ClaudeMd = Join-Path $ClaudeDir 'CLAUDE.md'
$ScriptsDir = Join-Path $RepoRoot 'scripts'
$script:BackupDir = $null
$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)

$BeginMark = '<!-- claude-standards:begin (managed by install.ps1; remove it with install.ps1 -Uninstall) -->'
$EndMark = '<!-- claude-standards:end -->'

# --- native process helper (jq) ---------------------------------------------
# Windows PowerShell 5 mangles embedded double quotes in native arguments, so
# every value that could contain one travels in a temp FILE (--rawfile /
# --slurpfile), and the arguments that remain are quoted here.

function ConvertTo-NativeArg([string]$Value) {
    if ($Value -eq '') { return '""' }
    if ($Value -notmatch '[\s"]') { return $Value }
    $s = $Value -replace '(\\*)"', '$1$1\"'
    $s = $s -replace '(\\+)$', '$1$1'
    return '"' + $s + '"'
}

function Invoke-Native([string]$Exe, [string[]]$ArgList) {
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $Exe
    $psi.Arguments = (($ArgList | ForEach-Object { ConvertTo-NativeArg $_ }) -join ' ')
    $psi.UseShellExecute = $false
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.CreateNoWindow = $true
    $psi.StandardOutputEncoding = [System.Text.Encoding]::UTF8
    $psi.StandardErrorEncoding = [System.Text.Encoding]::UTF8
    $proc = New-Object System.Diagnostics.Process
    $proc.StartInfo = $psi
    [void]$proc.Start()
    $errTask = $proc.StandardError.ReadToEndAsync()
    $out = $proc.StandardOutput.ReadToEnd()
    $proc.WaitForExit()
    return [pscustomobject]@{ Code = $proc.ExitCode; Out = $out; Err = $errTask.Result }
}

$JqHint = @'
install.ps1: a working jq is required (the installer and the secret-guard hook use it),
but `jq --version` did not run. Nothing was changed. Install jq, then re-run:

  winget install jqlang.jq     (then open a NEW terminal so PATH picks it up)
'@

$jqCmd = Get-Command jq -ErrorAction SilentlyContinue
$JqExe = $null
if ($jqCmd) {
    try {
        $probe = Invoke-Native $jqCmd.Source @('--version')
        if ($probe.Code -eq 0) { $JqExe = $jqCmd.Source }
    }
    catch { $JqExe = $null }
}
if (-not $JqExe) {
    [Console]::Error.WriteLine($JqHint)
    exit 1
}

function Invoke-Jq([string[]]$ArgList) {
    $r = Invoke-Native $JqExe $ArgList
    if ($r.Code -ne 0) { throw "jq failed (exit $($r.Code)): $($r.Err)" }
    return $r.Out
}

function New-TempFile([string]$Content) {
    $path = [System.IO.Path]::GetTempFileName()
    [System.IO.File]::WriteAllText($path, $Content, $Utf8NoBom)
    return $path
}

# --- small helpers -------------------------------------------------------------

function Ensure-ClaudeDir {
    if (-not (Test-Path -LiteralPath $ClaudeDir)) {
        New-Item -ItemType Directory -Path $ClaudeDir -Force | Out-Null
    }
}

function Ensure-BackupDir {
    if (-not $script:BackupDir) {
        $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
        $script:BackupDir = Join-Path $ClaudeDir "backup-$stamp"
        New-Item -ItemType Directory -Path $script:BackupDir -Force | Out-Null
    }
    return $script:BackupDir
}

function Backup-Copy([string]$Path) {
    $dest = Join-Path (Ensure-BackupDir) (Split-Path -Leaf $Path)
    Copy-Item -LiteralPath $Path -Destination $dest -Force
    Write-InstallMessage "Backed up $Path -> $dest"
}

function Get-ItemOrNull([string]$Path) {
    return (Get-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue)
}

function Test-IsLink([string]$Path) {
    $item = Get-ItemOrNull $Path
    return [bool]($item -and $item.LinkType)
}

function Test-LinkTo([string]$Dest, [string]$Target) {
    $item = Get-ItemOrNull $Dest
    if (-not ($item -and $item.LinkType)) { return $false }
    $current = $item.Target
    if ($current -is [array]) { $current = $current[0] }
    if (-not $current) { return $false }
    try {
        return ([System.IO.Path]::GetFullPath([string]$current) -eq [System.IO.Path]::GetFullPath($Target))
    }
    catch {
        return ([string]$current -eq $Target)
    }
}

function Try-CreateSymlink([string]$Dest, [string]$Target) {
    try {
        New-Item -ItemType SymbolicLink -Path $Dest -Target $Target -ErrorAction Stop | Out-Null
        return $true
    }
    catch { return $false }
}

function Get-RelPaths([string]$Dir, [string]$Pattern) {
    $list = New-Object 'System.Collections.Generic.List[string]'
    $full = Join-Path $RepoRoot $Dir
    if (Test-Path -LiteralPath $full) {
        foreach ($f in (Get-ChildItem -LiteralPath $full -Filter $Pattern -File | Sort-Object Name)) {
            if ($f.Name -eq 'README.md') { continue }   # folder guide, never installed
            $list.Add($f.Name)
        }
    }
    return ,$list
}

# --- marker (what an earlier run installed) ----------------------------------------

function Get-MarkerList($Marker, [string]$Name) {
    $list = New-Object 'System.Collections.Generic.List[string]'
    if ($Marker -and $Marker.PSObject.Properties[$Name]) {
        foreach ($v in @($Marker.$Name)) {
            if ($v) { $list.Add([string]$v) }
        }
    }
    return ,$list
}

$MarkerText = '{}'
$Marker = $null
if (Test-Path -LiteralPath $MarkerFile) {
    try {
        $raw = [System.IO.File]::ReadAllText($MarkerFile)
        $Marker = $raw | ConvertFrom-Json
        $MarkerText = $raw
    }
    catch { $Marker = $null; $MarkerText = '{}' }
}
$PrevLinks = Get-MarkerList $Marker 'links'
$PrevCopies = Get-MarkerList $Marker 'copies'

$Links = New-Object 'System.Collections.Generic.List[string]'
$Copies = New-Object 'System.Collections.Generic.List[string]'

# --- migration from v1.1 / v1.2 (whole-directory symlinks) --------------------------

function Find-BackupItem([string]$Name) {
    $dirs = @(Get-ChildItem -LiteralPath $ClaudeDir -Directory -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -like 'backup-*' } |
        Sort-Object Name -Descending)
    foreach ($dir in $dirs) {
        $candidate = Join-Path $dir.FullName $Name
        if (Test-Path -LiteralPath $candidate) { return $candidate }
    }
    return $null
}

function Invoke-LegacyMigration {
    foreach ($name in @('CLAUDE.md', 'commands', 'agents', 'rules')) {
        $dest = Join-Path $ClaudeDir $name
        if (-not (Test-LinkTo $dest (Join-Path $RepoRoot $name))) { continue }
        Remove-Item -LiteralPath $dest -Force -Recurse:$false
        Write-InstallMessage "Removed the old whole-$name symlink to this clone."
        $saved = Find-BackupItem $name
        if ($name -eq 'CLAUDE.md') {
            if ($saved -and -not (Test-Path -LiteralPath $dest)) {
                Move-Item -LiteralPath $saved -Destination $dest
                Write-InstallMessage "Restored your $dest from $saved"
            }
        }
        else {
            New-Item -ItemType Directory -Path $dest -Force | Out-Null
            if ($saved -and (Test-Path -LiteralPath $saved -PathType Container)) {
                foreach ($f in (Get-ChildItem -LiteralPath $saved -Force)) {
                    $target = Join-Path $dest $f.Name
                    if (-not (Test-Path -LiteralPath $target)) {
                        Move-Item -LiteralPath $f.FullName -Destination $target
                    }
                }
                Remove-Item -LiteralPath $saved -Force -ErrorAction SilentlyContinue
                Write-InstallMessage "Restored your own files from $saved into $dest"
            }
        }
    }
}

# --- CLAUDE.md import block ---------------------------------------------------------

function Get-ImportLine {
    $homeFwd = ([string]$HOME).Replace('\', '/').TrimEnd('/')
    if ($RepoFwd.StartsWith($homeFwd + '/', [System.StringComparison]::OrdinalIgnoreCase)) {
        return '@~/' + $RepoFwd.Substring($homeFwd.Length + 1) + '/CLAUDE.md'
    }
    return '@' + $RepoFwd + '/CLAUDE.md'
}

function Remove-ManagedBlock([string]$Text) {
    # Same line-based logic as install.sh (awk): drop begin..end lines inclusive.
    $out = New-Object 'System.Collections.Generic.List[string]'
    $skip = $false
    foreach ($line in ($Text -split "\r?\n")) {
        if ($line.StartsWith('<!-- claude-standards:begin')) { $skip = $true }
        if (-not $skip) { $out.Add($line) }
        if ($skip -and $line.StartsWith('<!-- claude-standards:end -->')) { $skip = $false }
    }
    return (($out -join "`n").TrimEnd("`r", "`n"))
}

function Read-Text([string]$Path) {
    return [System.IO.File]::ReadAllText($Path)   # strips a BOM
}

function Set-ImportBlock {
    $content = ''
    # Never write through a leftover symlink into this clone.
    if (Test-LinkTo $ClaudeMd (Join-Path $RepoRoot 'CLAUDE.md')) {
        Remove-Item -LiteralPath $ClaudeMd -Force
    }
    $exists = Test-Path -LiteralPath $ClaudeMd -PathType Leaf
    $old = ''
    if ($exists) {
        $old = Read-Text $ClaudeMd
        $content = Remove-ManagedBlock $old
    }
    $block = $BeginMark + "`n" + (Get-ImportLine) + "`n" + $EndMark
    if ($content) { $new = $content + "`n`n" + $block } else { $new = $block }
    $new = $new + "`n"
    if ($exists -and (($old -replace "`r`n", "`n") -eq $new)) { return }
    if ($exists -and -not $AfterPull -and -not $old.Contains('claude-standards:begin')) {
        Backup-Copy $ClaudeMd
    }
    [System.IO.File]::WriteAllText($ClaudeMd, $new, $Utf8NoBom)
    Write-InstallMessage "Added the claude-standards import to $ClaudeMd (your own content is kept)"
}

function Remove-ImportBlock {
    if (-not (Test-Path -LiteralPath $ClaudeMd -PathType Leaf)) { return }
    $old = Read-Text $ClaudeMd
    if (-not $old.Contains('claude-standards:begin')) { return }
    $content = Remove-ManagedBlock $old
    if ($content) {
        [System.IO.File]::WriteAllText($ClaudeMd, $content + "`n", $Utf8NoBom)
    }
    else {
        Remove-Item -LiteralPath $ClaudeMd -Force
    }
    Write-InstallMessage "Removed the claude-standards import from $ClaudeMd"
}

# --- commands, agents, rules --------------------------------------------------------

function Install-FileLinks([string]$Dir) {
    $destDir = Join-Path $ClaudeDir $Dir
    New-Item -ItemType Directory -Path $destDir -Force | Out-Null
    foreach ($base in (Get-RelPaths $Dir '*.md')) {
        $src = Join-Path (Join-Path $RepoRoot $Dir) $base
        $dest = Join-Path $destDir $base
        $rel = "$Dir/$base"
        $item = Get-ItemOrNull $dest
        if ($item -and $item.LinkType) {
            if (Test-LinkTo $dest $src) { $Links.Add($rel); continue }
            elseif ($PrevLinks.Contains($rel)) { Remove-Item -LiteralPath $dest -Force }
            else {
                Write-InstallWarning "kept your $dest; the team $base was not installed."
                continue
            }
        }
        elseif ($item) {
            if ($PrevCopies.Contains($rel)) { Remove-Item -LiteralPath $dest -Force }
            else {
                Write-InstallWarning "kept your $dest; the team $base was not installed."
                continue
            }
        }
        if (Try-CreateSymlink $dest $src) {
            $Links.Add($rel)
        }
        else {
            Copy-Item -LiteralPath $src -Destination $dest -Force
            $Copies.Add($rel)
        }
    }
}

function Install-RuleCopies {
    $destDir = Join-Path $ClaudeDir 'rules'
    New-Item -ItemType Directory -Path $destDir -Force | Out-Null
    foreach ($base in (Get-RelPaths 'rules' '*.md')) {
        $src = Join-Path (Join-Path $RepoRoot 'rules') $base
        $name = "team-$base"
        $dest = Join-Path $destDir $name
        $rel = "rules/$name"
        if ((Get-ItemOrNull $dest) -and -not $PrevCopies.Contains($rel)) {
            Write-InstallWarning "kept your $dest; the team rule was not installed."
            continue
        }
        if (Get-ItemOrNull $dest) { Remove-Item -LiteralPath $dest -Force }
        Copy-Item -LiteralPath $src -Destination $dest -Force
        $Copies.Add($rel)
    }
}

function Test-SkillRel([string]$Rel) {
    return ($Rel -cmatch '^skills/[a-z0-9][a-z0-9-]{0,63}$')
}

# Remove a directory link (symlink or junction) without touching its target.
function Remove-DirectoryLink([string]$Path) {
    [System.IO.Directory]::Delete($Path, $false)
}

function Install-SkillLinks {
    $srcRoot = Join-Path $RepoRoot 'skills'
    if (-not (Test-Path -LiteralPath $srcRoot -PathType Container)) { return }
    $destDir = Join-Path $ClaudeDir 'skills'
    New-Item -ItemType Directory -Path $destDir -Force | Out-Null
    foreach ($d in (Get-ChildItem -LiteralPath $srcRoot -Directory | Sort-Object Name)) {
        $name = $d.Name
        $rel = "skills/$name"
        if (-not (Test-SkillRel $rel)) { continue }
        $src = $d.FullName
        if (-not (Test-Path -LiteralPath (Join-Path $src 'SKILL.md') -PathType Leaf)) { continue }
        $dest = Join-Path $destDir $name
        $item = Get-ItemOrNull $dest
        if ($item -and $item.LinkType) {
            if (Test-LinkTo $dest $src) { $Links.Add($rel); continue }
            elseif ($PrevLinks.Contains($rel)) { Remove-DirectoryLink $dest }
            else {
                Write-InstallWarning "kept your $dest; the team skill $name was not installed."
                continue
            }
        }
        elseif ($item) {
            if ($PrevCopies.Contains($rel) -and $item.PSIsContainer) {
                Remove-Item -LiteralPath $dest -Recurse -Force
            }
            else {
                Write-InstallWarning "kept your $dest; the team skill $name was not installed."
                continue
            }
        }
        if (Try-CreateSymlink $dest $src) {
            $Links.Add($rel)
            continue
        }
        $junction = $false
        try {
            New-Item -ItemType Junction -Path $dest -Target $src -ErrorAction Stop | Out-Null
            $junction = $true
        }
        catch { $junction = $false }
        if ($junction) {
            $Links.Add($rel)
        }
        else {
            Copy-Item -LiteralPath $src -Destination $dest -Recurse -Force
            $Copies.Add($rel)
        }
    }
}

function Remove-OwnedFile([string]$Rel, [string]$Verb) {
    if ($Rel.StartsWith('/') -or $Rel.Contains('..')) { return }
    $path = Join-Path $ClaudeDir ($Rel.Replace('/', [System.IO.Path]::DirectorySeparatorChar))
    $item = Get-ItemOrNull $path
    if (-not $item) { return }
    if ($item.PSIsContainer) {
        # Only skill folders are ever recorded as directories.
        if (-not (Test-SkillRel $Rel)) { return }
        try {
            if ($item.LinkType) { Remove-DirectoryLink $path }
            else { Remove-Item -LiteralPath $path -Recurse -Force }
        }
        catch {
            Write-InstallWarning "could not remove $path`: $($_.Exception.Message)"
            return
        }
    }
    else {
        Remove-Item -LiteralPath $path -Force
    }
    Write-InstallMessage "$Verb $path"
}

function Remove-Pruned {
    foreach ($rel in (@($PrevLinks) + @($PrevCopies))) {
        if (-not $rel) { continue }
        if ($Links.Contains($rel) -or $Copies.Contains($rel)) { continue }
        Remove-OwnedFile $rel 'Removed (no longer shipped)'
    }
}

# --- settings.json -----------------------------------------------------------------

$script:AddedJson = '{"allow":[],"deny":[],"ask":[],"keys":{}}'

function Update-Settings([string]$Mode) {
    $userText = '{}'
    if (Test-Path -LiteralPath $SettingsFile) {
        $candidate = Read-Text $SettingsFile
        $probeFile = New-TempFile $candidate
        $r = Invoke-Native $JqExe @('-e', '.', $probeFile)
        Remove-Item -LiteralPath $probeFile -Force
        if ($r.Code -eq 0) { $userText = $candidate }
        else {
            Write-InstallWarning "$SettingsFile is not valid JSON; backing it up and starting a new file."
            Backup-Copy $SettingsFile
            Remove-Item -LiteralPath $SettingsFile -Force
        }
    }
    $enable = 'false'   # removes the auto-update hook an earlier version added

    $pullPath = Join-Path $RepoRoot 'hooks\auto-pull.ps1'
    $pullCmd = "& '" + $pullPath.Replace("'", "''") + "'"

    $userFile = New-TempFile $userText
    $markerFileTmp = New-TempFile $MarkerText
    $repoFile = New-TempFile $RepoFwd
    $cmdFile = New-TempFile $pullCmd
    try {
        $out = Invoke-Jq @(
            '-n', '-L', $ScriptsDir,
            '--slurpfile', 'user', $userFile,
            '--slurpfile', 'team', (Join-Path $RepoRoot 'settings.json'),
            '--slurpfile', 'marker', $markerFileTmp,
            '--rawfile', 'repo', $repoFile,
            '--rawfile', 'cmd', $cmdFile,
            '--arg', 'mode', $Mode,
            '--arg', 'enable', $enable,
            '--arg', 'shell', 'powershell',
            '-f', (Join-Path $ScriptsDir 'install-settings.jq'))
        # $repo arrives from a file, so make sure it has no trailing newline (we wrote none).
        $resultFile = New-TempFile $out
        $newSettings = (Invoke-Jq @('.settings', $resultFile)).TrimEnd("`r", "`n") + "`n"
        $script:AddedJson = (Invoke-Jq @('-c', '.added', $resultFile)).Trim()
        Remove-Item -LiteralPath $resultFile -Force
    }
    finally {
        Remove-Item -LiteralPath $userFile, $markerFileTmp, $repoFile, $cmdFile -Force -ErrorAction SilentlyContinue
    }

    if (Test-Path -LiteralPath $SettingsFile) {
        $existing = ((Read-Text $SettingsFile) -replace "`r`n", "`n").TrimEnd("`n") + "`n"
        if ($existing -eq $newSettings) { return }
        if (-not $AfterPull) { Backup-Copy $SettingsFile }
    }
    [System.IO.File]::WriteAllText($SettingsFile, $newSettings, $Utf8NoBom)
    Write-InstallMessage "Updated $SettingsFile"
}

function Write-Marker([bool]$Autopull) {
    $mode = 'symlink'
    foreach ($c in $Copies) {
        if ($c.StartsWith('commands/') -or $c.StartsWith('agents/') -or $c.StartsWith('skills/')) { $mode = 'copy' }
    }
    $addedFile = New-TempFile $script:AddedJson
    $repoFile = New-TempFile $RepoFwd
    $linksFile = New-TempFile (($Links -join "`n") + "`n")
    $copiesFile = New-TempFile (($Copies -join "`n") + "`n")
    try {
        $apStr = 'false'
        if ($Autopull) { $apStr = 'true' }
        $out = Invoke-Jq @(
            '-n',
            '--rawfile', 'repo', $repoFile,
            '--arg', 'mode', $mode,
            '--arg', 'autopull', $apStr,
            '--slurpfile', 'added', $addedFile,
            '--rawfile', 'links', $linksFile,
            '--rawfile', 'copies', $copiesFile,
            '-f', (Join-Path $ScriptsDir 'install-marker.jq'))
        [System.IO.File]::WriteAllText($MarkerFile, $out, $Utf8NoBom)
    }
    finally {
        Remove-Item -LiteralPath $addedFile, $repoFile, $linksFile, $copiesFile -Force -ErrorAction SilentlyContinue
    }
}


# --- uninstall / install -------------------------------------------------------------

function Invoke-Uninstall {
    Ensure-ClaudeDir
    Update-Settings 'uninstall'

    foreach ($rel in (@($PrevLinks) + @($PrevCopies))) {
        if ($rel) { Remove-OwnedFile $rel 'Removed' }
    }
    # Links created without a marker (or by an older version).
    foreach ($dir in @('commands', 'agents')) {
        foreach ($base in (Get-RelPaths $dir '*.md')) {
            $dest = Join-Path (Join-Path $ClaudeDir $dir) $base
            if (Test-LinkTo $dest (Join-Path (Join-Path $RepoRoot $dir) $base)) {
                Remove-Item -LiteralPath $dest -Force
                Write-InstallMessage "Removed $dest"
            }
        }
    }
    $skillRoot = Join-Path $RepoRoot 'skills'
    if (Test-Path -LiteralPath $skillRoot -PathType Container) {
        foreach ($d in (Get-ChildItem -LiteralPath $skillRoot -Directory)) {
            $dest = Join-Path (Join-Path $ClaudeDir 'skills') $d.Name
            if (Test-LinkTo $dest $d.FullName) {
                Remove-DirectoryLink $dest
                Write-InstallMessage "Removed $dest"
            }
        }
    }
    Invoke-LegacyMigration
    Remove-ImportBlock
    foreach ($name in @('commands', 'agents', 'rules', 'skills')) {
        $d = Join-Path $ClaudeDir $name
        if ((Test-Path -LiteralPath $d -PathType Container) -and -not @(Get-ChildItem -LiteralPath $d -Force)) {
            Remove-Item -LiteralPath $d -Force
        }
    }
    if (Test-Path -LiteralPath $MarkerFile) {
        Remove-Item -LiteralPath $MarkerFile -Force
        Write-InstallMessage "Removed $MarkerFile"
    }
    Write-InstallMessage 'Uninstall complete. Your own files and settings were left in place.'
}

function Invoke-Install {
    Ensure-ClaudeDir
    Invoke-LegacyMigration
    Set-ImportBlock
    Install-FileLinks 'commands'
    Install-FileLinks 'agents'
    Install-RuleCopies
    Install-SkillLinks
    Remove-Pruned
    Update-Settings 'install'
    Write-Marker $false

    if ($AfterPull) { return }

    Write-InstallMessage ''
    Write-InstallMessage "Installed claude-standards from $RepoRoot"
    Write-InstallMessage "  $ClaudeMd`: one managed block imports $RepoFwd/CLAUDE.md"
    Write-InstallMessage '  ~/.claude/commands and agents: one link per team file (your own files are untouched)'
    Write-InstallMessage '  ~/.claude/rules/team-*.md: copies of the team rules (refreshed on each install run)'
    Write-InstallMessage '  ~/.claude/skills/<name>: one link (or copy) per team skill folder (your own skills are untouched)'
    Write-InstallMessage "  Hooks run from $RepoFwd/hooks/ (absolute paths in settings.json; they need Git Bash, which Claude Code on Windows already uses)."
    Write-InstallMessage '  To update: get the latest files into this clone, then run install.ps1 again.'
    Write-InstallMessage ''
    Write-InstallMessage 'Open a new Claude Code session and type / to see team commands such as /plan and /review-mr.'
    $skillList = @()
    $skillRoot = Join-Path $RepoRoot 'skills'
    if (Test-Path -LiteralPath $skillRoot -PathType Container) {
        foreach ($d in (Get-ChildItem -LiteralPath $skillRoot -Directory | Sort-Object Name)) {
            if (Test-Path -LiteralPath (Join-Path $d.FullName 'SKILL.md') -PathType Leaf) { $skillList += "/$($d.Name)" }
        }
    }
    if ($skillList.Count -gt 0) {
        Write-InstallMessage ("Team skills: " + ($skillList -join ', ') + ' (Claude also loads them by itself when relevant; /skills lists them).')
    }
    Write-InstallMessage "To undo: powershell -ExecutionPolicy Bypass -File $RepoRoot\install.ps1 -Uninstall"
}

if ($Uninstall) { Invoke-Uninstall } else { Invoke-Install }
