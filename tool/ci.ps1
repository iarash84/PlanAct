$ErrorActionPreference = 'Stop'

function Invoke-CheckedCommand {
    param(
        [Parameter(Mandatory = $true)]
        [string] $Name,

        [Parameter(Mandatory = $true)]
        [string[]] $Arguments
    )

    Write-Host "> $Name $($Arguments -join ' ')"
    & $Name @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "'$Name' failed with exit code $LASTEXITCODE."
    }
}

$repoRoot = Split-Path -Parent $PSScriptRoot
Set-Location $repoRoot

Invoke-CheckedCommand -Name 'flutter' -Arguments @('pub', 'get', '--enforce-lockfile')
# Regenerate and compare the current Drift output while restoring the
# historical previous-writer fixture even if build_runner cleans it up.
Invoke-CheckedCommand -Name 'dart' -Arguments @('run', 'tool/check_drift_generated.dart')
Invoke-CheckedCommand -Name 'dart' -Arguments @('run', 'tool/generate_persian_copy.dart', '--check')
Invoke-CheckedCommand -Name 'dart' -Arguments @('run', 'tool/generate_iranian_holidays.dart', '--check')
Invoke-CheckedCommand -Name 'dart' -Arguments @('format', '--output=none', '--set-exit-if-changed', 'lib', 'test')
Invoke-CheckedCommand -Name 'flutter' -Arguments @('analyze')
$testArguments = @('test')
if (-not [string]::IsNullOrEmpty($env:RELEASE_BUILD_NUMBER)) {
    $testArguments += "--dart-define=PLANACT_RELEASE_NOTES_BUILD_NUMBER=$env:RELEASE_BUILD_NUMBER"
}
Invoke-CheckedCommand -Name 'flutter' -Arguments $testArguments

if ($env:PLANACT_SKIP_ANDROID_BUILD -ine 'true') {
    $buildName = if ([string]::IsNullOrEmpty($env:PLANACT_BUILD_NAME)) { 'ci' } else { $env:PLANACT_BUILD_NAME }
    $buildNumber = if ([string]::IsNullOrEmpty($env:PLANACT_BUILD_NUMBER)) { '1' } else { $env:PLANACT_BUILD_NUMBER }

    Invoke-CheckedCommand -Name 'flutter' -Arguments @(
        'build',
        'appbundle',
        '--release',
        "--build-name=$buildName",
        "--build-number=$buildNumber"
    )
}
