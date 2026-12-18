param(
    [string]$Lua = 'lua',
    [string]$Python = 'python',
    [string]$Node = 'node'
)

$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..\..')).Path

function Invoke-Checked {
    param([string]$Executable, [string[]]$Arguments)
    & $Executable @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "Validation failed: $Executable $($Arguments -join ' ')"
    }
}

$suites = Get-ChildItem -LiteralPath (Join-Path $repo 'gamemode') -Recurse -File -Filter '*.spec.lua' |
    Sort-Object FullName
foreach ($suite in $suites) {
    Write-Host "`n--- $($suite.FullName) ---"
    Invoke-Checked $Lua @($suite.FullName, $repo)
}

Invoke-Checked $Python @((Join-Path $repo 'gamemode\framework\libraries\structure.spec.py'), $repo, '--lua', $Lua)
Invoke-Checked $Node @('--test', (Join-Path $repo 'docs\site.spec.cjs'))
Write-Host "`nAll offline checks passed. GMod integration still requires the game engine."