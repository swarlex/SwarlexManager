# SPDX-License-Identifier: GPL-3.0-or-later
<#
.SYNOPSIS
  One command from local change to GitHub: every installed copy then installs the update the next time it
  is opened.

  1. raises SWX_VERSION in Swarlex-Manager.bat (patch by default, or -Version X.Y.Z)
  2. runs the Build checks (.github\scripts\check.ps1) and writes dist\Swarlex-Manager.bat, its .sha256
     and its signature .sig (tools\sign.ps1 - needs the release key on this PC)
  3. commits every change on a branch vX.Y.Z, opens a pull request and merges it into main
     (main's history then shows one "Merge pull request #N" per release)
  4. creates the GitHub release vX.Y.Z with the script, its checksum and its signature (GitHub CLI "gh",
     signed in)

  The release text is this version's section of docs\CHANGELOG.md (a short summary, then ### Added /
  ### Changed / ### Fixed); -Notes is the commit message and the text when there is no such section.

.EXAMPLE
  .\tools\release.ps1 -Notes "Faster start"                      # 1.1.8 -> 1.1.9
  .\tools\release.ps1 -Version 1.2.0 -Notes "Vesktop support"
#>
param(
    [string]$Version,
    [Parameter(Mandatory)] [string]$Notes,
    [string]$Since,            # first release from a PC only: the commit of your last release

    [string]$Repo = 'swarlex/SwarlexManager',
    [switch]$ByClaude          # adds the Co-Authored-By trailer to the commit
)
$ErrorActionPreference = 'Stop'
# Windows PowerShell 5.1 passes an embedded " to git and gh unescaped, which splits the argument
if ($Notes.Contains('"') -or $Notes.EndsWith('\')) { throw 'Leave " out of -Notes and do not end it with \ - nothing was changed.' }
$root = Split-Path $PSScriptRoot -Parent
Set-Location $root
$bat = Join-Path $root 'Swarlex-Manager.bat'

$gh = (Get-Command gh -ErrorAction SilentlyContinue).Source
if (-not $gh -and (Test-Path "$env:ProgramFiles\GitHub CLI\gh.exe")) { $gh = "$env:ProgramFiles\GitHub CLI\gh.exe" }
if (-not $gh) { throw 'GitHub CLI (gh) not found. Install it with: winget install GitHub.cli, then: gh auth login' }
& $gh auth status *> $null
if ($LASTEXITCODE -ne 0) { throw 'GitHub CLI is not signed in: gh auth login --web' }
# Pushes go through gh's sign-in, whatever git's own credential settings are. git runs the helper through
# a shell, where a path with spaces would be cut apart - so gh's folder goes on PATH and the helper is "gh".
if (-not (Get-Command gh -ErrorAction SilentlyContinue)) { $env:PATH = (Split-Path $gh) + ';' + $env:PATH }
$git = @('-c', 'credential.helper=', '-c', 'credential.helper=!gh auth git-credential')

if ((git rev-parse --abbrev-ref HEAD) -ne 'main') { throw 'Run this from the main branch.' }
# --no-tags: a tag pushed by someone else must not move the starting point of the review below
git fetch -q --no-tags origin
if ((git rev-list --count HEAD..origin/main) -ne '0') { throw 'main is behind GitHub. Read what is new first (git diff HEAD origin/main), then git pull.' }
# A tag that already exists would get the release attached to it (checked again right before the release)
if ($Version) {
    $ErrorActionPreference = 'Continue'
    $early = "$(git ls-remote --tags origin "refs/tags/v$Version")".Trim(); $lsRc = $LASTEXITCODE
    $ErrorActionPreference = 'Stop'
    if ($lsRc -ne 0) { throw 'Could not list the tags on GitHub - nothing was changed.' }
    if ($early) { throw "Tag v$Version already exists on GitHub - nothing was changed." }
}
# GitHub's merge of the release pull request must have exactly this and the release commit as parents
$originBefore = "$(git rev-parse origin/main)".Trim()
# Everything since the last release gets signed, including what was pulled from GitHub - look at it first.
# The starting point is the commit this PC last released (last-released-commit.txt beside the key, not on
# GitHub - back it up with the key). On a PC without it, pass -Since <commit of your last release>.
# Note: this script, check.ps1 and sign.ps1 come from the repository too. Never pull commits you have not
# read and then run this - read `git diff <last release>..origin/main` first. That is the real safeguard.
$stateDir = Join-Path $env:USERPROFILE '.swarlex'
$lastFile = Join-Path $stateDir 'last-released-commit.txt'
$base = if ($Since) { $Since } elseif (Test-Path -LiteralPath $lastFile) { ([IO.File]::ReadAllText($lastFile)).Trim() } else { '' }
if (-not $base) { throw "No record of your last release ($lastFile). Pass -Since <full commit id of your last release> - one you wrote down yourself." }
# Tags come from GitHub and can be moved there, so only a full commit id counts
if ($base -notmatch '^[0-9a-f]{40}$') { throw "-Since and $lastFile need a full 40-character commit id, not a tag or short id." }
$ErrorActionPreference = 'Continue'
$baseOk = "$(git rev-parse --verify --quiet "$base^{commit}" 2>$null)"
$ErrorActionPreference = 'Stop'
if (-not $baseOk) { throw "The last release $base is not in this clone." }
$paths = @('Swarlex-Manager.bat', 'tools', '.github', '.gitattributes')
# Control characters, bidi marks, zero-width or lookalike letters in the code could hide or disguise lines
# in the diff below. So only an allowlist passes: printable ASCII, tab, CR, LF, and the box, dot and spinner
# characters the menus draw (U+203A, U+2500, U+2502, U+256D-2570, U+25CB, U+25CF, and ten braille spinner frames).
# (only the spinner frames themselves: blank braille U+2800 would look like a space)
$allowed = -join @((0x203A, 0x2500, 0x2502, 0x256D, 0x256E, 0x256F, 0x2570, 0x25CB, 0x25CF,
    0x2807, 0x280B, 0x280F, 0x2819, 0x2826, 0x2827, 0x2834, 0x2838, 0x2839, 0x283C) | ForEach-Object { [string][char]$_ })
$hidden = '[^\t\r\n\x20-\x7E' + $allowed + ']'
# git prints UTF-8: read it as such, or the box characters in the script turn into garbage in the diff
[Console]::OutputEncoding = New-Object Text.UTF8Encoding $false
$files = @(git -c core.quotepath=false ls-files -- $paths) + @(git -c core.quotepath=false ls-files --others --exclude-standard -- $paths)
$deleted = @(git -c core.quotepath=false ls-files --deleted -- $paths)
foreach ($f in $files | Sort-Object -Unique) {
    if ($f -match '\.(png|jpg|ico)$') { continue }
    $full = Join-Path $root $f
    if (-not (Test-Path -LiteralPath $full -PathType Leaf)) {
        # Only a file deleted in the working tree may be skipped (the diff shows that); anything else that
        # cannot be read as a file - a gitlink, a link, a name git and Windows disagree on - stops here
        if ($deleted -contains $f) { continue }
        throw "$f cannot be checked for hidden characters - nothing was changed."
    }
    # Strict UTF-8 without a byte-order mark: a UTF-16 file would be checked on decoded text while the
    # diff shows its raw bytes
    $raw = [IO.File]::ReadAllBytes($full)
    if ($raw.Length -ge 2 -and (($raw[0] -eq 0xFF -and $raw[1] -eq 0xFE) -or ($raw[0] -eq 0xFE -and $raw[1] -eq 0xFF))) { throw "$f is not UTF-8 - nothing was changed." }
    try { $content = (New-Object Text.UTF8Encoding $false, $true).GetString($raw) } catch { throw "$f is not valid UTF-8 - nothing was changed." }
    if ([regex]::IsMatch($content, $hidden + '|\r(?!\n)')) { throw "$f contains control or bidi characters that can hide code in a diff - nothing was changed." }
}
function Show-Clean { process { Write-Host ([regex]::Replace("$_", $hidden, '?')) } }
Write-Host "Changes since ${base} - all of these will be signed:" -ForegroundColor Cyan
git --no-pager log --stat --format='%h %an %ad %s' --date=short "$base..HEAD" | Show-Clean
# All code in full - the script and the tools that build and sign it. --text and no textconv: a changed
# .gitattributes must not turn this into "Binary files differ".
git --no-pager diff --text --no-textconv --no-ext-diff $base -- $paths | Show-Clean
git --no-pager diff HEAD --stat | Show-Clean
# What was shown is what gets signed: the script's text is kept here and compared again before signing
$reviewedText = [IO.File]::ReadAllText($bat)
if ("$(Read-Host 'Sign and publish all of this? [y/N]')".Trim() -notmatch '^(y|yes)$') { throw 'Stopped - nothing was changed.' }

# 1. version - kept in Swarlex-Manager.bat itself, which the update check compares against
$text = [IO.File]::ReadAllText($bat)
$m = [regex]::Match($text, '(?m)^set "SWX_VERSION=(\d+\.\d+\.\d+)"\r?$')
if (-not $m.Success) { throw 'set "SWX_VERSION=x.y.z" not found in Swarlex-Manager.bat' }
$cur = [version]$m.Groups[1].Value
if (-not $Version) { $Version = "$($cur.Major).$($cur.Minor).$($cur.Build + 1)" }
if ($Version -notmatch '^\d+\.\d+\.\d+$') { throw "Version must be X.Y.Z: $Version" }
if ([version]$Version -le $cur) { throw "The new version ($Version) must be greater than the current one ($cur)" }
$withVersion = { param($t, $v) [regex]::Replace($t, '(?m)^set "SWX_VERSION=\d+\.\d+\.\d+"(?=\r?$)', "set `"SWX_VERSION=$v`"") }
$setVersion = {
    param($v)
    [IO.File]::WriteAllText($bat, (& $withVersion ([IO.File]::ReadAllText($bat)) $v), (New-Object Text.UTF8Encoding $false))
}
& $setVersion $Version
# The exact bytes that may be signed: the reviewed text plus the version change, nothing else
$utf8 = New-Object Text.UTF8Encoding $false
$expected = $utf8.GetBytes((& $withVersion $reviewedText $Version))
$hasher = [Security.Cryptography.SHA256]::Create()
$expectedHash = [BitConverter]::ToString($hasher.ComputeHash($expected)).Replace('-', '')
$hasher.Dispose()

# the changes collected under "## Unreleased" become this version's section
$log = Join-Path $root 'docs\CHANGELOG.md'
$logText = [IO.File]::ReadAllText($log)
if ($logText -notmatch "(?m)^## $([regex]::Escape($Version))\s*$" -and $logText -match '(?m)^## Unreleased\s*$') {
    [IO.File]::WriteAllText($log, ([regex]::new('(?m)^## Unreleased(?=\s*$)')).Replace($logText, "## $Version", 1), (New-Object Text.UTF8Encoding $false))
}

# 2. checks (a failed check stops here: nothing is pushed or published)
& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $root '.github\scripts\check.ps1') -Path $bat -Changelog $log
if ($LASTEXITCODE -ne 0) { & $setVersion "$cur"; throw 'Checks failed, nothing was published.' }
# dist gets the expected bytes from memory, not whatever the file holds now; it is checked again after
# signing. (This catches a careless change, not a hostile check.ps1 - that could read the key itself.)
$dist = Join-Path $root 'dist'
New-Item -ItemType Directory -Path $dist -Force | Out-Null
$file = Join-Path $dist 'Swarlex-Manager.bat'
[IO.File]::WriteAllBytes($file, $expected)
$sha = "$file.sha256"
$hash = $expectedHash.ToLower()
[IO.File]::WriteAllText($sha, "$hash  Swarlex-Manager.bat`n")
# Installed copies refuse an update without a valid signature (tools\sign.ps1)
& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'sign.ps1') -File $file
if ($LASTEXITCODE -ne 0) { & $setVersion "$cur"; throw 'Signing failed, nothing was published.' }
$sig = "$file.sig"
foreach ($p in $bat, $file) {
    if ((Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash -ne $expectedHash) { & $setVersion "$cur"; throw "$p is not the reviewed file - nothing was published." }
}

# 3. commit on a release branch, pull request, merge into main
$msg = "v$Version`: $Notes"
if ($ByClaude) { $msg += "`n`nCo-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>" }
# git writes harmless notes (e.g. line-ending warnings) to stderr; only exit codes count from here on
$ErrorActionPreference = 'Continue'
$branch = "v$Version"
git checkout -q -B $branch
git add -A
git commit -q -m $msg
if ($LASTEXITCODE -ne 0) { git checkout -q main; throw 'git commit failed' }
# The commit whose file was signed: the next release is reviewed from here
$released = "$(git rev-parse HEAD)".Trim()
git @git push -q -u origin $branch
if ($LASTEXITCODE -ne 0) { throw "git push failed - the change is committed on branch $branch (git checkout main, then git reset --soft main to undo)" }
& $gh pr create --repo $Repo --base main --head $branch --title "Release v$Version" --body $Notes
if ($LASTEXITCODE -ne 0) { git checkout -q main; throw 'gh pr create failed' }
# Back on main before merging. (With --repo, gh leaves local branches alone and pulls nothing; the check
# below decides what comes down.)
git checkout -q main
if ($LASTEXITCODE -ne 0) { throw "Could not switch back to main - the pull request for $branch is open; merge it on GitHub." }
# --match-head-commit: merge only if the pull request still ends at the commit that was signed
& $gh pr merge $branch --repo $Repo --merge --delete-branch --match-head-commit $released
if ($LASTEXITCODE -ne 0) { throw 'gh pr merge failed (the pull request is open; merge it on GitHub)' }
# Only the merge of this release comes down - anything else pushed to main meanwhile is left for you to read
git @git fetch -q --no-tags origin main
$p1 = "$(git rev-parse origin/main^1)".Trim()
$p2 = "$(git rev-parse origin/main^2)".Trim()
$ErrorActionPreference = 'Continue'
$p3 = "$(git rev-parse --verify --quiet origin/main^3 2>$null)"
$sameTree = "$(git rev-parse 'origin/main^{tree}')".Trim() -eq "$(git rev-parse "$released^{tree}")".Trim()
if ($p1 -ne $originBefore -or $p2 -ne $released -or $p3 -or -not $sameTree) { throw "main on GitHub has commits besides this release - not pulling them. Read git log $originBefore..origin/main, then pull. (The release was not created.)" }
git merge -q --ff-only origin/main
if ($LASTEXITCODE -ne 0) { throw 'Could not fast-forward main to the release merge (the release was not created).' }
git branch -q -D $branch 2>$null

# 4. GitHub release (the tag is created on the merged commit)
$body = $Notes
if (Test-Path -LiteralPath $log) {
    $s = [regex]::Match([IO.File]::ReadAllText($log), "(?ms)^## $([regex]::Escape($Version))\s*\r?\n(.*?)(?=^## |\z)")
    if ($s.Success -and $s.Groups[1].Value.Trim()) { $body = $s.Groups[1].Value.Trim() }
}
$notesFile = Join-Path ([IO.Path]::GetTempPath()) "swarlexmanager-notes-$Version.md"
$footer = "`n`n---`nDownload **Swarlex-Manager.bat** and double-click it. Installed copies update themselves (*Settings > [9] Auto-Update*)."
[IO.File]::WriteAllText($notesFile, $body + $footer, (New-Object Text.UTF8Encoding $false))
# The tag goes on the merge commit checked above, not on whatever main is by the time GitHub creates it.
# GitHub ignores the target when the tag already exists, so an existing one stops the release.
$tagTarget = "$(git rev-parse HEAD)".Trim()
$existing = "$(git ls-remote --tags origin "refs/tags/v$Version")".Trim()
if ($LASTEXITCODE -ne 0) { throw 'Could not list the tags on GitHub - the release was not created. (The code is merged.)' }
if ($existing) { throw "Tag v$Version already exists on GitHub - not creating the release on it. (The code is merged; check that tag.)" }
& $gh release create "v$Version" $file $sha $sig --repo $Repo --target $tagTarget --title "Swarlex Manager $Version" --notes-file $notesFile
Remove-Item -LiteralPath $notesFile -ErrorAction SilentlyContinue
if ($LASTEXITCODE -ne 0) { throw 'gh release create failed (the code was pushed, the release was not created)' }
New-Item -ItemType Directory -Path $stateDir -Force | Out-Null
[IO.File]::WriteAllText($lastFile, $released + "`n")
Write-Host "Published: v$Version  https://github.com/$Repo/releases/tag/v$Version"
Write-Host 'Installed copies install it the next time they are opened (Settings > [9] Auto-Update).'
