#!/usr/bin/env bash
# Run in Git Bash in the PC source folder. Validate both trees before mirroring.
set -euo pipefail
cd "$(dirname "$0")/../.."
export MSYS_NO_PATHCONV=1
powershell.exe -NoProfile -NonInteractive -Command '
$ErrorActionPreference = "Stop"
$name = "KeepAlive"
$src = (Resolve-Path -LiteralPath ".").ProviderPath
$client = "D:\World of Warcraft\_forever_"
$root = (Resolve-Path -LiteralPath "$client\Interface\AddOns").ProviderPath
$dest = [IO.Path]::GetFullPath((Join-Path $root $name))
if ($name -notmatch "^[A-Za-z0-9_]+$" -or $src -ne "D:\development\wow_addons\KeepAlive" -or
    $root -ne "$client\Interface\AddOns" -or $dest -ne "$root\KeepAlive" -or
    ($dest + "\").StartsWith($src + "\", "OrdinalIgnoreCase") -or
    ($src + "\").StartsWith($dest + "\", "OrdinalIgnoreCase")) { throw "Unexpected source or destination" }
foreach ($path in @($src, $root, $dest)) {
    if (-not (Test-Path -LiteralPath $path)) { continue }
    $item = Get-Item -Force -LiteralPath $path
    if (-not $item.PSIsContainer) { throw "Expected a directory at $path" }
    while ($item) {
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Unexpected link at $item" }
        $item = $item.Parent
    }
    if ($path -ne $root -and (Get-ChildItem -LiteralPath $path -Force -Recurse -Attributes ReparsePoint)) {
        throw "Unexpected link under $path"
    }
}
if ((Get-Content "$client\.flavor.info") -notcontains "wowf") { throw "Expected WoW Forever" }
$toc = Get-Content -LiteralPath "$src\KeepAlive.toc"
if ($toc -notcontains "## Interface: 16001") { throw "Wrong client" }
$version = ($toc -match "^## Version: ") -replace "^## Version: ",""
if (-not $version) { throw "No addon version" }
$files = @("KeepAlive.toc") + @($toc -match "^[A-Za-z0-9_]+\.lua$")
if ($files.Count -lt 2) { throw "Empty addon" }
$expected = @{}
foreach ($file in $files) {
    $expected[$file] = (Get-FileHash -LiteralPath "$src\$file" -Algorithm SHA256).Hash
}
robocopy.exe $src $dest /MIR /IS /IT /XD .git .github .claude .agents .codex /XF .pkgmeta README.md CLAUDE.md AGENTS.md .gitignore .gitattributes *.bak *.orig *.zip .DS_Store Thumbs.db /NFL /NDL /NJH /NJS
$code = $LASTEXITCODE
if ($code -ge 8) { throw "Robocopy failed with $code" }
foreach ($file in $files) {
    if ((Get-FileHash -LiteralPath "$dest\$file" -Algorithm SHA256).Hash -ne $expected[$file]) { throw "Mismatch in $file" }
}
Write-Output "Installed KeepAlive $version at $dest ($($files.Count) files verified, robocopy $code)"
exit 0
'
