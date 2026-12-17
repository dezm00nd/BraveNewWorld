param(
    [Parameter(Mandatory = $true)]
    [string] $Godot
)

$ErrorActionPreference = 'Stop'
$project = Join-Path $PSScriptRoot 'src'
$output = Join-Path $PSScriptRoot 'build/Windows'
$audioOutput = Join-Path $output 'audio'
$dataOutput = Join-Path $output 'data'
$executable = Join-Path $output 'BraveNewWorld.exe'
$pack = Join-Path $output 'BraveNewWorld.pck'
$log = Join-Path ([System.IO.Path]::GetTempPath()) "brave-new-world-build-$PID.log"

New-Item -Path $audioOutput,$dataOutput -ItemType Directory -Force | Out-Null

$compiler = Join-Path $env:WINDIR 'Microsoft.NET/Framework64/v4.0.30319/csc.exe'
if (-not (Test-Path -LiteralPath $compiler)) {
    throw 'The Windows .NET Framework C# compiler is required to build the parameter editor.'
}
$toolSource = Join-Path $project 'tools/BalanceEditor.cs'
$references = @('/reference:System.Windows.Forms.dll', '/reference:System.Drawing.dll', '/reference:System.Web.Extensions.dll')
$reader = Join-Path $dataOutput 'BraveNewWorldData.exe'
$editor = Join-Path $output 'BraveNewWorldEditor.exe'
& $compiler /nologo /codepage:65001 /target:exe /platform:x64 /main:BraveNewWorldTools.Reader "/out:$reader" @references $toolSource
if ($LASTEXITCODE -ne 0) { throw 'Failed to compile the SQLite data reader.' }
& $compiler /nologo /codepage:65001 /target:winexe /platform:x64 /main:BraveNewWorldTools.Editor "/out:$editor" @references $toolSource
if ($LASTEXITCODE -ne 0) { throw 'Failed to compile the parameter editor.' }

foreach ($name in 'balance','items','world','audio') {
    $sourceData = Join-Path $project "data/$name.sqlite"
    $targetData = Join-Path $dataOutput "$name.sqlite"
    if (-not (Test-Path -LiteralPath $targetData)) {
        Copy-Item -LiteralPath $sourceData -Destination $targetData
    }
}

& $reader --migrate-items $dataOutput
if ($LASTEXITCODE -ne 0) { throw 'Failed to migrate the items database.' }
& $reader --migrate-skill-settings $dataOutput (Join-Path $project 'data')
if ($LASTEXITCODE -ne 0) { throw 'Failed to migrate skill settings.' }
& $reader --migrate-clothing $dataOutput (Join-Path $project 'data')
if ($LASTEXITCODE -ne 0) { throw 'Failed to migrate clothing items.' }
& $reader --migrate-houses $dataOutput (Join-Path $project 'data')
if ($LASTEXITCODE -ne 0) { throw 'Failed to migrate house layouts and windows.' }
& $reader --migrate-zombies $dataOutput (Join-Path $project 'data')
if ($LASTEXITCODE -ne 0) { throw 'Failed to migrate the zombie population and sounds.' }
& $reader --migrate-display $dataOutput (Join-Path $project 'data')
if ($LASTEXITCODE -ne 0) { throw 'Failed to migrate the display settings.' }
& $reader --migrate-combat $dataOutput (Join-Path $project 'data')
if ($LASTEXITCODE -ne 0) { throw 'Failed to migrate combat balance.' }
& $reader --migrate-calendar $dataOutput (Join-Path $project 'data')
if ($LASTEXITCODE -ne 0) { throw 'Failed to migrate the calendar and temperature profile.' }
& $reader --migrate-balance-defaults $dataOutput (Join-Path $project 'data')
if ($LASTEXITCODE -ne 0) { throw 'Failed to migrate balance defaults.' }

& $Godot --headless --log-file $log --path $project --editor --import | Out-Host
if ($LASTEXITCODE -ne 0) {
    throw "Godot import failed with exit code $LASTEXITCODE."
}

& $Godot --headless --log-file $log --path $project --export-release 'Windows Folder' $executable | Out-Host
if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $executable) -or -not (Test-Path -LiteralPath $pack)) {
    throw 'Godot did not export both BraveNewWorld.exe and BraveNewWorld.pck.'
}

foreach ($asset in Get-ChildItem -LiteralPath (Join-Path $project 'audio') -File) {
    if ($asset.Extension -in '.ogg', '.mp3', '.wav') {
        Copy-Item -LiteralPath $asset.FullName -Destination $audioOutput -Force
    }
}
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'AUDIO_CREDITS.md') -Destination (Join-Path $audioOutput 'CREDITS.md') -Force

Write-Output $output
