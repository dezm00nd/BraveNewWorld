param(
    [Parameter(Mandatory = $true)]
    [string] $Godot
)

$ErrorActionPreference = 'Stop'
$project = Join-Path $PSScriptRoot 'src'
$output = Join-Path $PSScriptRoot 'build/macOS'
$archive = Join-Path $output 'BraveNewWorld-macOS.zip'

New-Item -Path $output -ItemType Directory -Force | Out-Null

& $Godot --headless --path $project --editor --import | Out-Host
if ($LASTEXITCODE -ne 0) { throw "Godot import failed with exit code $LASTEXITCODE." }

# A ZIP export preserves the executable permissions of the app on Windows.
$staging = Join-Path $output ".export-$PID"
New-Item -Path $staging -ItemType Directory | Out-Null
$temporary = Join-Path $staging 'BraveNewWorld-macOS.zip'
try {
    & $Godot --headless --path $project --export-release 'macOS' $temporary | Out-Host
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $temporary -PathType Leaf)) {
        throw 'macOS export failed. Check that the matching Godot macOS export template is installed.'
    }
    Move-Item -LiteralPath $temporary -Destination $archive -Force
}
finally {
    if (Test-Path -LiteralPath $temporary) { Remove-Item -LiteralPath $temporary -Force }
    Remove-Item -LiteralPath $staging
}

Write-Output $archive
