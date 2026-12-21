# Compiles + runs every Java 21 lesson and reports PASS/FAIL.
# Full per-file output is written to out/<name>.log. PASS = compiles AND runs (exit 0).
param(
    [Parameter(Position = 0)] [string] $Filter,
    [string] $Java
)

$ErrorActionPreference = "Continue"
$root   = Split-Path -Parent $MyInvocation.MyCommand.Path
$repo   = Join-Path $root "..\.."
$jar    = if ($env:KOBOL_COMPILER_JAR) {
    $env:KOBOL_COMPILER_JAR
} else {
    Join-Path $repo "kobol\compiler\build\libs\kobolc.jar"
}
$lib    = if ($env:KOBOL_RUNTIME_CLASSPATH) {
    $env:KOBOL_RUNTIME_CLASSPATH
} else {
    Join-Path $repo "kobol\compiler\build\install\compiler\lib\*"
}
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
if ($Filter) { $files = $files | Where-Object { $_.Name -like "*$Filter*" } }

$results = @()
foreach ($f in $files) {
    $log = Join-Path $outDir ($f.BaseName + ".log")
    $comp = & $Java -jar $jar $f.FullName -o $outDir 2>&1 | Out-String
    "===== COMPILE =====`n$comp" | Set-Content $log
    if ($comp -notmatch "compiled to") {
        $first = ($comp.Trim() -split "`n")[0]
        $results += [pscustomobject]@{ File=$f.Name; Stage="COMPILE"; Status="FAIL"; Detail=$first }
        continue
    }
    # Program class is the emitted class with no '$' (records are Outer$Record nested classes).
    $cls = ([regex]::Matches($comp, "compiled to .*?([A-Za-z0-9_]+)\.class") | ForEach-Object { $_.Groups[1].Value } | Where-Object { $_ -notmatch '\$' } | Select-Object -Last 1)
    # Pipe $null so stdin hits EOF immediately — interactive reads (ACCEPT FROM TERMINAL,
    # CONFIRM) return their safe defaults instead of blocking forever on a console read.
    $separator = [IO.Path]::PathSeparator
    $run = $null | & $Java -cp "$outDir$separator$lib" $cls 2>&1 | Out-String
    "`n===== RUN ($cls) =====`n$run" | Add-Content $log
    if ($LASTEXITCODE -eq 0) {
        $results += [pscustomobject]@{ File=$f.Name; Stage="RUN"; Status="PASS"; Detail=$cls }
    } else {
        $first = ($run.Trim() -split "`n" | Where-Object {$_ -match "\S"})[0]
        $results += [pscustomobject]@{ File=$f.Name; Stage="RUN"; Status="FAIL"; Detail=$first }
    }
}
$results | Format-Table -AutoSize -Wrap
$pass = ($results | Where-Object {$_.Status -eq "PASS"}).Count
Write-Host "`n$pass / $($results.Count) PASS   (full logs in out/*.log)"
if ($pass -ne $results.Count) { exit 1 }
