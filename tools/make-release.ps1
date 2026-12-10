param([string]$Addon = "TimbermawTracker")
# Builds dist\<Addon>-<version>.zip, ready to upload to CurseForge: the addon folder at the root
# of the archive, without Dev.lua and without its line in the .toc, so the release has no
# development commands, and without the assistant notes (CLAUDE.md). The addon folder is copied
# with its subfolders: the Lua files the .toc lists there (Core\, UI\, Events\...) and the Secret
# folder (TimbermawTracker's Diablo sounds and art: the user wants it in every release). The
# repository's README.md and LICENSE go in the addon folder too: the README is the addon's only
# documentation.

$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$root = Resolve-Path "$PSScriptRoot\.."
$source = Join-Path $root $Addon
$toc = Join-Path $source "$Addon.toc"
$version = (Select-String -Path $toc -Pattern '^## Version:\s*(\S+)').Matches[0].Groups[1].Value

$stage = Join-Path ([System.IO.Path]::GetTempPath()) "$Addon-release"
if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }
$target = Join-Path $stage $Addon
New-Item -ItemType Directory -Path $target | Out-Null
$devOnly = @("Dev.lua", "CLAUDE.md")
Get-ChildItem $source -File | Where-Object { $devOnly -notcontains $_.Name } | Copy-Item -Destination $target
"README.md", "LICENSE" | ForEach-Object { Copy-Item -LiteralPath (Join-Path $root $_) -Destination $target }
Get-ChildItem $source -Directory | ForEach-Object {
    Copy-Item -LiteralPath $_.FullName -Destination $target -Recurse
}
Get-ChildItem $target -File -Recurse | Where-Object { $devOnly -contains $_.Name } | Remove-Item -Force

$tocLines = [System.IO.File]::ReadAllLines((Join-Path $target "$Addon.toc"))
$kept = $tocLines | Where-Object { $_ -ne "Dev.lua" -and $_ -notmatch '^# Dev\.lua' }
[System.IO.File]::WriteAllLines((Join-Path $target "$Addon.toc"), [string[]]$kept)

$dist = Join-Path $root "dist"
New-Item -ItemType Directory -Path $dist -Force | Out-Null
$zip = Join-Path $dist "$Addon-$version.zip"
if (Test-Path $zip) { Remove-Item $zip -Force }
# Entries are added one by one so their paths use "/": Windows PowerShell's CreateFromDirectory
# writes "\", which CurseForge and non-Windows unzip tools read as part of the file name.
# Relative paths are taken from Get-Item's own FullName: the temp path may be a short 8.3 name.
$base = (Get-Item -LiteralPath $target).FullName
$archive = [System.IO.Compression.ZipFile]::Open($zip, [System.IO.Compression.ZipArchiveMode]::Create)
Get-ChildItem $target -File -Recurse | ForEach-Object {
    $relative = $_.FullName.Substring($base.Length + 1).Replace([char]92, [char]47)
    [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($archive, $_.FullName, "$Addon/$relative",
        [System.IO.Compression.CompressionLevel]::Optimal) | Out-Null
}
$archive.Dispose()
Remove-Item $stage -Recurse -Force

$archive = [System.IO.Compression.ZipFile]::OpenRead($zip)
$archive.Entries | ForEach-Object { $_.FullName }
$archive.Dispose()
"Built $zip"
