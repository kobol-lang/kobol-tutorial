param(
    [Parameter(Position = 0)] [string] $Filter,
    [Parameter(Position = 1)] [ValidateSet('8', '17', 'all')] [string] $Target = 'all',
    [Parameter(Position = 2)] [string] $Java,
    [switch] $Installed
)

# Compiles and runs every shared lesson for the selected targets.
# PASS = compile exit 0 + run exit 0. Logs go to out/<target>/<lesson>.log.

$ErrorActionPreference = 'Continue'

$workspace  = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$compact    = Join-Path $workspace 'kobol-compact'
$lessonsDir = Join-Path $PSScriptRoot 'lessons'
$targets    = if ($Target -eq 'all') { @('8', '17') } else { @($Target) }
$javaBin    = if ($Java) { $Java } else { (Get-Command java).Source }

if (-not (Test-Path -LiteralPath $lessonsDir)) {
    throw "Lesson directory not found: $lessonsDir"
}
if (-not (Test-Path -LiteralPath $javaBin)) {
    throw "Java executable not found: $javaBin"
}

$files = Get-ChildItem -LiteralPath $lessonsDir -Filter '*.kbl' | Sort-Object Name
if ($Filter) { $files = $files | Where-Object { $_.Name -like "*$Filter*" } }
if (-not $files) { throw "No lessons matched filter: $Filter" }

$allResults = @()
$failed = 0

foreach ($target in $targets) {
    $jar      = if ($env:KOBOL_COMPACT_JAR) {
        $env:KOBOL_COMPACT_JAR
    } else {
        Join-Path $compact "targets/j$target/facade/build/libs/kobolc-$target.jar"
    }
    $install  = Join-Path $env:USERPROFILE ".kobol$target/bin/kobol-$target"
    if (Test-Path -LiteralPath "$install.bat") { $install = "$install.bat" }
    $installedJar = Join-Path $env:USERPROFILE ".kobol$target/lib/kobolc-$target.jar"
    $runtime  = if (Test-Path -LiteralPath $install) { $installedJar } else { $jar }

    if ($Installed) {
        if (-not (Test-Path -LiteralPath $install)) {
            throw "Installed kobol-$target CLI not found: $install"
        }
    } elseif (-not (Test-Path -LiteralPath $jar)) {
        throw "No kobol-$target CLI found. Build first: .\gradlew.bat :targets:j$target`:facade:jar"
    }

    $outDir = Join-Path $PSScriptRoot "out/$target"
    New-Item -ItemType Directory -Force -Path $outDir | Out-Null

    Write-Host "`n=== kobol-$target | $($files.Count) lesson(s) | java: $javaBin ==="

    foreach ($file in $files) {
        $log = Join-Path $outDir ($file.BaseName + '.log')

        if ($Installed) {
            $comp = & $install $file.FullName -o $outDir 2>&1 | Out-String
        } else {
            $comp = & $javaBin -jar $jar $file.FullName -o $outDir 2>&1 | Out-String
        }
        "===== COMPILE =====`n$comp" | Set-Content -LiteralPath $log

        if ($comp -notmatch 'compiled to') {
            $first = ($comp.Trim() -split "`n")[0]
            $allResults += [pscustomobject]@{
                Target = $target; Lesson = $file.Name; Stage = 'COMPILE'; Status = 'FAIL'; Detail = $first
            }
            $failed++
            continue
        }

        # Program class comes from PROGRAM <Name>; records emit Name$Record, so skip '$'.
        $class = ([regex]::Matches($comp, 'compiled to .*?([A-Za-z0-9_]+)\.class') |
            ForEach-Object { $_.Groups[1].Value } |
            Where-Object { $_ -notmatch '\$' } |
            Select-Object -Last 1)

        if (-not $class) {
            $allResults += [pscustomobject]@{
                Target = $target; Lesson = $file.Name; Stage = 'COMPILE'; Status = 'FAIL'; Detail = 'No program class found'
            }
            $failed++
            continue
        }

        # EOF on stdin keeps ACCEPT/CONFIRM lessons from blocking the harness.
        $separator = [IO.Path]::PathSeparator
        $run = $null | & $javaBin -cp "$outDir$separator$runtime" $class 2>&1 | Out-String
        "`n===== RUN ($class) =====`n$run" | Add-Content -LiteralPath $log

        if ($LASTEXITCODE -eq 0) {
            $allResults += [pscustomobject]@{
                Target = $target; Lesson = $file.Name; Stage = 'RUN'; Status = 'PASS'; Detail = $class
            }
        } else {
            $first = ($run.Trim() -split "`n" | Where-Object { $_ -match '\S' })[0]
            $allResults += [pscustomobject]@{
                Target = $target; Lesson = $file.Name; Stage = 'RUN'; Status = 'FAIL'; Detail = $first
            }
            $failed++
        }
    }
}

$allResults | Format-Table -AutoSize -Wrap
$pass = ($allResults | Where-Object { $_.Status -eq 'PASS' }).Count
Write-Host "`n$pass / $($allResults.Count) PASS   (logs: tutorials\out\*.log)"

if ($failed -gt 0) { exit 1 }
