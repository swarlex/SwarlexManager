# SPDX-License-Identifier: GPL-3.0-or-later
<#
.SYNOPSIS
  Signs a release of Swarlex-Manager.bat. Installed copies only install an update whose signature matches
  one of the public keys they carry ($trustedKeys in the SELFUPDATE block), so a release published by
  anyone who does not hold the private key is refused - even from the real GitHub repository.

  The private key stays on the maintainer's PC (default: %USERPROFILE%\.swarlex\release-key.xml). It is
  never committed or uploaded. Keep a copy somewhere safe: without it no installed copy accepts another
  update, and with it anyone can publish one.

  $trustedKeys is part of the file being signed, so a commit pulled from GitHub could add a key to it and
  the maintainer would sign that in. As a tripwire for that, the list is compared with a copy kept next to
  the private key (trusted-keys.txt, one public key per line) and nothing is signed when they differ. Pass
  -RotateKeys after adding or retiring a key on purpose: the difference is shown and the copy updated.
  It only catches the obvious case - a changed Test-ReleaseSignature would pass it. The real safeguard is
  reading the full diff that tools\release.ps1 shows before anything is signed.

.EXAMPLE
  .\tools\sign.ps1 -NewKey                             # once: creates the key, prints the public half
  .\tools\sign.ps1 -File dist\Swarlex-Manager.bat      # writes dist\Swarlex-Manager.bat.sig (release.ps1 does this)
#>
param(
    [string]$File,
    [switch]$NewKey,
    [switch]$RotateKeys,
    [string]$KeyPath = (Join-Path $env:USERPROFILE '.swarlex\release-key.xml')
)
$ErrorActionPreference = 'Stop'
$pinFile = Join-Path (Split-Path $KeyPath -Parent) 'trusted-keys.txt'

if ($NewKey) {
    if (Test-Path -LiteralPath $KeyPath) { throw "A key already exists: $KeyPath (delete it yourself if you really want a new one)" }
    New-Item -ItemType Directory -Path (Split-Path $KeyPath -Parent) -Force | Out-Null
    $rsa = New-Object Security.Cryptography.RSACryptoServiceProvider 3072
    try {
        [IO.File]::WriteAllText($KeyPath, $rsa.ToXmlString($true))
        [IO.File]::AppendAllText($pinFile, $rsa.ToXmlString($false) + "`n")
        Write-Host "Private key written to $KeyPath - back it up, never share it."
        Write-Host 'Public key for $trustedKeys in Swarlex-Manager.bat:'
        Write-Output $rsa.ToXmlString($false)
    } finally { $rsa.Dispose() }
    exit 0
}

if (-not $File) { throw 'Pass -File <path to Swarlex-Manager.bat> or -NewKey.' }
# .NET resolves relative paths against its own current folder, not PowerShell's
$File = (Resolve-Path -LiteralPath $File).ProviderPath
if (-not (Test-Path -LiteralPath $KeyPath)) { throw "No release key at $KeyPath. Create it once with: .\tools\sign.ps1 -NewKey" }
$bytes = [IO.File]::ReadAllBytes($File)

# The keys this file will trust, in the $trustedKeys = @( ... ) list, against the copy next to the key
$text = [Text.Encoding]::UTF8.GetString($bytes)
$list = [regex]::Match($text, '(?s)\$trustedKeys = @\((.*?)\r?\n\)')
if (-not $list.Success) { throw "No `$trustedKeys list found in $File" }
# A key added anywhere else (a second assignment, "+=", a key in another block) is refused outright
if ([regex]::Matches($text, '\$trustedKeys\s*[+]?=', 'IgnoreCase').Count -ne 1) { throw "`$trustedKeys is assigned more than once in $File - do not sign." }
if ([regex]::Matches($text, '<RSAKeyValue>').Count -ne [regex]::Matches($list.Groups[1].Value, '<RSAKeyValue>').Count) { throw "$File holds a public key outside the `$trustedKeys list - do not sign." }
$inFile = @([regex]::Matches($list.Groups[1].Value, '<RSAKeyValue>.*?</RSAKeyValue>') | ForEach-Object { $_.Value } | Sort-Object -Unique)
$pinned = @()
if (Test-Path -LiteralPath $pinFile) { $pinned = @([IO.File]::ReadAllLines($pinFile) | ForEach-Object { $_.Trim() } | Where-Object { $_ } | Sort-Object -Unique) }
$added = @($inFile | Where-Object { $pinned -notcontains $_ })
$removed = @($pinned | Where-Object { $inFile -notcontains $_ })
if ($added.Count -or $removed.Count -or -not $pinned.Count) {
    foreach ($k in $added) { Write-Host ('  + ' + $k.Substring(0, [Math]::Min(80, $k.Length)) + '...') -ForegroundColor Yellow }
    foreach ($k in $removed) { Write-Host ('  - ' + $k.Substring(0, [Math]::Min(80, $k.Length)) + '...') -ForegroundColor Yellow }
    if (-not $RotateKeys) { throw "The `$trustedKeys in $File differ from $pinFile (shown above). If you changed them on purpose, run again with -RotateKeys; otherwise someone else did - do not sign." }
    [IO.File]::WriteAllLines($pinFile, [string[]]$inFile)
    Write-Host "Updated $pinFile"
}
$rsa = New-Object Security.Cryptography.RSACryptoServiceProvider
try {
    $rsa.FromXmlString([IO.File]::ReadAllText($KeyPath))
    $sig = $rsa.SignData($bytes, 'SHA256')
} finally { $rsa.Dispose() }

# The file being signed must itself trust this key, or the copies that install it could never update again
$trusted = $false
foreach ($m in [regex]::Matches([Text.Encoding]::UTF8.GetString($bytes), '<RSAKeyValue>.*?</RSAKeyValue>')) {
    $pub = New-Object Security.Cryptography.RSACryptoServiceProvider
    try { $pub.FromXmlString($m.Value); if ($pub.VerifyData($bytes, 'SHA256', $sig)) { $trusted = $true } } finally { $pub.Dispose() }
}
if (-not $trusted) { throw "The key in $KeyPath is not one of the `$trustedKeys in $File - nothing was signed." }

[IO.File]::WriteAllText("$File.sig", [Convert]::ToBase64String($sig) + "`n")
Write-Host "Signed: $File.sig"
