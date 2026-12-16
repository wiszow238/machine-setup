<#
.SYNOPSIS
    Development only. Checks the PowerShell files: syntax, ASCII, format, lint, tests, dry runs.
.PARAMETER Fix
    Fix formatting first.
#>
param([switch]$Fix)

$root = Split-Path $PSScriptRoot
$settings = Join-Path $PSScriptRoot 'PSScriptAnalyzerSettings.psd1'
$files = 'setup-windows.ps1', 'tests/windows-checks.ps1', 'dev/check.ps1' | ForEach-Object { Join-Path $root $_ }
$shell = (Get-Process -Id $PID).Path
$script:Failed = 0

function Show-Result {
    param($Name, $Problems)
    $Problems = @($Problems | Where-Object { $_ })
    if (-not $Problems.Count) { Write-Host "ok    $Name"; return }
    Write-Host "FAIL  $Name" -ForegroundColor Red
    $Problems | ForEach-Object { Write-Host "      $_" }
    $script:Failed++
}

function Test-Run {
    param($Name, [string[]]$Arguments)
    # GitHub sets this to Stop, and Windows PowerShell then quits at the first
    # line a program prints to stderr. The exit code decides instead.
    $ErrorActionPreference = 'Continue'
    $output = & $shell -NoProfile -File @Arguments 2>&1 | ForEach-Object { "$_" }
    if ($LASTEXITCODE) { Show-Result $Name (@("exit code $LASTEXITCODE") + $output) } else { Show-Result $Name }
}

$analyzer = [bool](Get-Module -ListAvailable PSScriptAnalyzer)
foreach ($file in $files) {
    $name = Split-Path -Leaf $file
    $tokens = $null; $problems = $null
    $null = [Management.Automation.Language.Parser]::ParseFile($file, [ref]$tokens, [ref]$problems)
    Show-Result "$name syntax" ($problems | ForEach-Object { "line $($_.Extent.StartLineNumber): $($_.Message)" })

    $number = 0
    Show-Result "$name is ASCII only" ([IO.File]::ReadAllLines($file) | ForEach-Object { $number++; if ($_ -match '[^\x00-\x7F]') { "line $number" } })

    if (-not $analyzer) { continue }
    $text = [IO.File]::ReadAllText($file)
    $formatted = Invoke-Formatter -ScriptDefinition $text -Settings $settings
    if ($Fix -and $formatted -cne $text) { [IO.File]::WriteAllText($file, $formatted); $text = $formatted; Write-Host "fixed $name" }
    Show-Result "$name format" $(if ($formatted -cne $text) { 'needs formatting; run again with -Fix' })
    Show-Result "$name lint" (Invoke-ScriptAnalyzer -Path $file -Settings $settings | ForEach-Object { "line $($_.Line): $($_.RuleName): $($_.Message)" })
}
if (-not $analyzer) { Show-Result 'format and lint' 'PSScriptAnalyzer is missing: Install-Module PSScriptAnalyzer -Scope CurrentUser' }

$setup = Join-Path $root 'setup-windows.ps1'
Test-Run 'tests' @((Join-Path $root 'tests/windows-checks.ps1'))
Test-Run 'dry run with admin' @($setup, '-Yes', '-DryRun', '-Admin')
Test-Run 'dry run without admin' @($setup, '-Yes', '-DryRun', '-NoAdmin')

if ($script:Failed) { Write-Host "$($script:Failed) check(s) failed"; exit 1 }
Write-Host 'PowerShell files are good'
exit 0
