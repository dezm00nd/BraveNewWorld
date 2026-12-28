param(
    [Parameter(Mandatory = $true)]
    [string] $Godot,
    [string] $Template = (Join-Path $env:APPDATA 'Godot/export_templates/4.5.1.stable/macos.zip'),
    [string] $Python = 'python',
    [string] $Data = (Join-Path $PSScriptRoot 'build/Windows/data')
)

$ErrorActionPreference = 'Stop'
$source = Join-Path $PSScriptRoot 'src'
$output = Join-Path $PSScriptRoot 'build/macOS'
$archive = Join-Path $output 'BraveNewWorld-macOS.zip'

New-Item -Path $output -ItemType Directory -Force | Out-Null

# A ZIP export preserves the executable permissions of the app on Windows.
$staging = Join-Path $output ".export-$PID"
New-Item -Path $staging -ItemType Directory | Out-Null
$temporary = Join-Path $staging 'BraveNewWorld-macOS.zip'
try {
    $project = Join-Path $staging 'src'
    $thin = Join-Path $staging 'arm64.zip'
    & $Python (Join-Path $source 'tools/macos_arm64.py') $Template $thin
    if ($LASTEXITCODE -ne 0) { throw 'Failed to prepare the Apple Silicon template.' }
    New-Item -ItemType Directory -Path $project | Out-Null
    Get-ChildItem -LiteralPath $source -Exclude '.godot' | Copy-Item -Destination $project -Recurse
    foreach ($name in 'balance','items','world','audio') {
        $db = Join-Path $Data "$name.sqlite"
        if ((Test-Path "$db-wal") -or (Test-Path "$db-journal")) { throw "Close the editor before copying $db." }
        Copy-Item -LiteralPath $db -Destination (Join-Path $project 'data') -Force
    }
    $preset = Join-Path $project 'export_presets.cfg'
    $option = 'custom_template/release="' + $thin.Replace('\','/') + '"'
    $text = (Get-Content -LiteralPath $preset -Raw).Replace('[preset.2.options]', "[preset.2.options]`n$option")
    [IO.File]::WriteAllText($preset, $text)
    & $Godot --headless --path $project --editor --import | Out-Host
    if ($LASTEXITCODE -ne 0) { throw "Godot import failed with exit code $LASTEXITCODE." }
    & $Godot --headless --path $project --export-release 'macOS' $temporary | Out-Host
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $temporary -PathType Leaf)) {
        throw 'macOS export failed. Check that the matching Godot macOS export template is installed.'
    }
    Move-Item -LiteralPath $temporary -Destination $archive -Force
}
finally {
    if ((Resolve-Path -LiteralPath $staging).Path -eq [IO.Path]::GetFullPath((Join-Path $output ".export-$PID"))) {
        Remove-Item -LiteralPath $staging -Recurse -Force
    }
}

Write-Output $archive
