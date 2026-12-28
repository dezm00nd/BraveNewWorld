param(
    [string] $Destination = (Join-Path $PSScriptRoot 'build/releases')
)

$ErrorActionPreference = 'Stop'
$game = Join-Path $PSScriptRoot 'build/Windows'
$version = Select-String -LiteralPath (Join-Path $PSScriptRoot 'src/project.godot') -Pattern '^config/version="([0-9]+\.[0-9]+\.[0-9]+)"$'
if (-not $version) { throw 'Missing game version.' }
$name = 'BraveNewWorld-' + $version.Matches[0].Groups[1].Value + '-Windows-x64.zip'
New-Item -ItemType Directory -Force -Path $Destination | Out-Null
$zip = Join-Path (Resolve-Path $Destination).Path $name

# Package the same databases the local editor and game use, including custom balance.
$files = @('BraveNewWorld.exe', 'BraveNewWorld.pck', 'BraveNewWorldEditor.exe',
    'data/BraveNewWorldData.exe', 'audio/CREDITS.md')
foreach ($db in 'balance','items','audio','world') {
    $file = "data/$db.sqlite"
    foreach ($suffix in '-wal','-journal') {
        if (Test-Path -LiteralPath (Join-Path $game "$file$suffix")) {
            throw "Close the parameter editor before packaging $file."
        }
    }
    $files += $file
}
foreach ($sound in Get-ChildItem -LiteralPath (Join-Path $PSScriptRoot 'src/audio') -File) {
    if ($sound.Extension -in '.wav','.mp3','.ogg') { $files += 'audio/' + $sound.Name }
}
Add-Type -AssemblyName System.IO.Compression.FileSystem
$temp = "$zip.$([guid]::NewGuid()).tmp"
$archive = [System.IO.Compression.ZipFile]::Open($temp, 'Create')
try {
    foreach ($file in $files) {
        [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($archive, (Join-Path $game $file), $file) | Out-Null
    }
} finally {
    $archive.Dispose()
}
$hash = (Get-FileHash -LiteralPath $temp -Algorithm SHA256).Hash.ToLowerInvariant()
Move-Item -LiteralPath $temp -Destination $zip -Force
Set-Content -LiteralPath "$zip.sha256" -Value "$hash  $name" -Encoding ascii
Write-Output $zip
