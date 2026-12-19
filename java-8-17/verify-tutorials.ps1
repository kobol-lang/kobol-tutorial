<#
.SYNOPSIS
    Verifies the local Kobol Compact tutorial on Java 8 and Java 17.

.DESCRIPTION
    Finds the highest installed Java 8 and Java 17 JDK under -JavaRoot, builds
    the matching CLI jars, then runs the shared lesson harness once per target.
    Tutorial material is local-only and is not part of the published repository.

.PARAMETER Filter
    Optional lesson file-name substring, passed through to run-all.ps1.

.PARAMETER Target
    Verify 8, 17, or both. Default: all.

.PARAMETER JavaRoot
    Root directory containing Adoptium JDK folders.

.PARAMETER SkipBuild
    Reuse existing facade jars instead of running Gradle.

.EXAMPLE
    .\verify-tutorials.ps1

.EXAMPLE
    .\verify-tutorials.ps1 -Target 17

.EXAMPLE
    .\verify-tutorials.ps1 json -Target 8
#>
[CmdletBinding()]
param(
    [Parameter(Position = 0)] [string] $Filter,
    [ValidateSet('8', '17', 'all')] [string] $Target = 'all',
    [string] $JavaRoot = 'C:\Program Files\Eclipse Adoptium',
    [switch] $SkipBuild
)

$ErrorActionPreference = 'Stop'

$tutorialDir = $PSScriptRoot
$workspace = Split-Path -Parent (Split-Path -Parent $tutorialDir)
$repo = Join-Path $workspace 'kobol-compact'
$harness = Join-Path $tutorialDir 'run-all.ps1'

if (-not (Test-Path -LiteralPath $harness)) {
    throw "Tutorial harness not found: $harness"
}
if (-not (Test-Path -LiteralPath $JavaRoot)) {
    throw "Java root not found: $JavaRoot"
}

function Get-Jdk([int] $Major) {
    $found = @()

    Get-ChildItem -LiteralPath $JavaRoot -Directory -ErrorAction Stop | ForEach-Object {
        $release = Join-Path $_.FullName 'release'
        if (-not (Test-Path -LiteralPath $release)) { return }

        $line = Get-Content -LiteralPath $release |
            Where-Object { $_ -match '^JAVA_VERSION=' } |
            Select-Object -First 1
        if (-not $line -or $line -notmatch 'JAVA_VERSION="([^"]+)"') { return }

        $raw = $Matches[1]
        $detected = if ($raw -match '^1\.(\d+)') {
            [int] $Matches[1]
        } elseif ($raw -match '^(\d+)') {
            [int] $Matches[1]
        } else {
            0
        }
        if ($detected -ne $Major) { return }

        $java = Join-Path $_.FullName 'bin\java.exe'
        if (-not (Test-Path -LiteralPath $java)) { return }

        $version = try { [version] ($raw -replace '_', '.') } catch { [version] '0.0' }
        $found += [pscustomobject] @{
            Major   = $detected
            Version = $version
            Raw     = $raw
            Home    = $_.FullName
            Java    = $java
        }
    }

    if ($found.Count -eq 0) {
        throw "No Java $Major JDK found under $JavaRoot"
    }

    return $found | Sort-Object -Property Version -Descending | Select-Object -First 1
}

function Invoke-Build([string] $Selection) {
    $tasks = @()
    if ($Selection -in @('8', 'all')) { $tasks += ':targets:j8:facade-8:jar' }
    if ($Selection -in @('17', 'all')) { $tasks += ':targets:j17:facade-17:jar' }

    Write-Host "Building CLI jars: $($tasks -join ', ')"
    $gradlew = Join-Path $repo 'gradlew.bat'
    & $gradlew @('-p', $repo) @($tasks + '--console=plain')
    if ($LASTEXITCODE -ne 0) {
        throw "Gradle build failed with exit code $LASTEXITCODE"
    }
}

function Assert-Jar([string] $TargetVersion) {
    $jar = Join-Path $repo "targets\j$TargetVersion\facade\build\libs\kobolc-$TargetVersion.jar"
    if (-not (Test-Path -LiteralPath $jar)) {
        throw "Missing $jar. Run without -SkipBuild."
    }
    return $jar
}

$selection = $Target
$targets = if ($selection -eq 'all') { @('8', '17') } else { @($selection) }
$jdks = @{}
foreach ($targetVersion in $targets) {
    $jdks[$targetVersion] = Get-Jdk ([int] $targetVersion)
    Write-Host "Java $targetVersion`: $($jdks[$targetVersion].Home) [$($jdks[$targetVersion].Raw)]"
}

if (-not $SkipBuild) {
    Invoke-Build $selection
}

$hostExe = (Get-Process -Id $PID).Path
$results = @()

foreach ($targetVersion in $targets) {
    $null = Assert-Jar $targetVersion
    Write-Host "`n=== Tutorial: kobol-$targetVersion ==="

    $harnessArgs = @(
        '-NoProfile',
        '-ExecutionPolicy', 'Bypass',
        '-File', $harness,
        '-Target', $targetVersion,
        '-Java', $jdks[$targetVersion].Java
    )
    if ($Filter) {
        $harnessArgs += @('-Filter', $Filter)
    }

    & $hostExe @harnessArgs
    $results += [pscustomobject] @{
        Target      = $targetVersion
        JavaVersion = $jdks[$targetVersion].Raw
        JavaHome    = $jdks[$targetVersion].Home
        ExitCode    = $LASTEXITCODE
    }
}

Write-Host "`n=== Verification summary ==="
$results | Format-Table -AutoSize
Write-Host "Logs: $tutorialDir\out\<target>\"

$failed = @($results | Where-Object { $_.ExitCode -ne 0 })
if ($failed.Count -gt 0) {
    Write-Host "FAIL: $($failed.Count) target(s) failed."
    exit 1
}

Write-Host "PASS: $($results.Count) target(s) verified."
