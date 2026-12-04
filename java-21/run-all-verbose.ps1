# Verbose runner: compiles + runs every Java 21 lesson and prints each
# program's actual OUTPUT inline (not just PASS/FAIL). Full per-file output is
# still written to out/<name>.log. PASS = compiles AND runs (exit 0).
#
# Usage:
#   .\run-all-verbose.ps1                # all examples
#   .\run-all-verbose.ps1 09-collections # only files matching substring
#   .\run-all-verbose.ps1 -FailOnly      # show output only for failing files
param(
    [Parameter(Position = 0)] [string]$Only,
    [string]$Java,
    [switch]$FailOnly
)
$ErrorActionPreference = "Continue"
$root   = Split-Path -Parent $MyInvocation.MyCommand.Path
$repo   = Join-Path $root "..\.."
$jar    = Join-Path $repo "kobol\compiler\build\libs\kobolc.jar"
$lib    = Join-Path $repo "kobol\compiler\build\install\compiler\lib"
$exDir  = Join-Path $root "lessons"
$outDir = Join-Path $root "out"
New-Item -ItemType Directory -Force $outDir | Out-Null

if (-not $Java) {
    $Java = Get-ChildItem 'C:\Program Files\Eclipse Adoptium' -Directory -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -match 'jdk-21' } |
        Sort-Object Name -Descending |
        ForEach-Object { Join-Path $_.FullName 'bin\java.exe' } |
        Where-Object { Test-Path -LiteralPath $_ } |
        Select-Object -First 1
}
if (-not $Java) { throw "Java 21 executable not found. Pass -Java." }
if (-not (Test-Path -LiteralPath $jar)) { throw "Compiler jar not found. Build kobol first." }

$files = Get-ChildItem $exDir -Filter *.kbl | Sort-Object Name
if ($Only) { $files = $files | Where-Object { $_.Name -like "*$Only*" } }

$results = @()
foreach ($f in $files) {
    $log = Join-Path $outDir ($f.BaseName + ".log")

    # -- compile --
    $comp = & $Java -jar $jar $f.FullName -o $outDir 2>&1 | Out-String
    "===== COMPILE =====`n$comp" | Set-Content $log

    if ($comp -notmatch "compiled to") {
        $first = ($comp.Trim() -split "`n")[0]
        $results += [pscustomobject]@{ File=$f.Name; Stage="COMPILE"; Status="FAIL"; Detail=$first }
        Write-Host ""
        Write-Host ("=" * 70) -ForegroundColor DarkGray
        Write-Host "$($f.Name)  " -NoNewline
        Write-Host "[COMPILE FAIL]" -ForegroundColor Red
        Write-Host ("-" * 70) -ForegroundColor DarkGray
        Write-Host $comp.Trim() -ForegroundColor Red
        continue
    }

    # Program class = emitted class with no '$' (records are Outer$Record nested).
    $cls = ([regex]::Matches($comp, "compiled to .*?([A-Za-z0-9_]+)\.class") |
        ForEach-Object { $_.Groups[1].Value } |
        Where-Object { $_ -notmatch '\$' } |
        Select-Object -Last 1)

    # Pipe $null so stdin hits EOF immediately (interactive reads return defaults).
    $run = $null | & $Java -cp "$outDir;$lib\*" $cls 2>&1 | Out-String
    "`n===== RUN ($cls) =====`n$run" | Add-Content $log

    $pass = ($LASTEXITCODE -eq 0)
    if ($pass) {
        $results += [pscustomobject]@{ File=$f.Name; Stage="RUN"; Status="PASS"; Detail=$cls }
    } else {
        $first = ($run.Trim() -split "`n" | Where-Object {$_ -match "\S"})[0]
        $results += [pscustomobject]@{ File=$f.Name; Stage="RUN"; Status="FAIL"; Detail=$first }
    }

    if ($FailOnly -and $pass) { continue }   # skip output dump for passing files

    Write-Host ""
    Write-Host ("=" * 70) -ForegroundColor DarkGray
    Write-Host "$($f.Name) -> $cls  " -NoNewline
    if ($pass) { Write-Host "[PASS]" -ForegroundColor Green }
    else       { Write-Host "[RUN FAIL exit=$LASTEXITCODE]" -ForegroundColor Red }
    Write-Host ("-" * 70) -ForegroundColor DarkGray
    if ($run.Trim()) {
        Write-Host $run.TrimEnd() -ForegroundColor ($(if ($pass) { "Gray" } else { "Red" }))
    } else {
        Write-Host "(no output)" -ForegroundColor DarkGray
    }
}

Write-Host ""
Write-Host ("=" * 70) -ForegroundColor DarkGray
Write-Host "SUMMARY" -ForegroundColor Cyan
$results | Format-Table -AutoSize -Wrap
$passCount = @($results | Where-Object {$_.Status -eq "PASS"}).Count
Write-Host "$passCount / $($results.Count) PASS   (full logs in out/*.log)"
if ($passCount -ne $results.Count) { exit 1 }
