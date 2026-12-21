[CmdletBinding()]
param(
    [ValidateSet('8', '17')] [string] $Target = '8',
    [string] $Java,
    [string] $Filter
)

$ErrorActionPreference = 'Continue'
$root = $PSScriptRoot
$workspace = Split-Path -Parent (Split-Path -Parent $root)
$compact = Join-Path $workspace 'kobol-compact'
$jar = if ($env:KOBOL_COMPACT_JAR) {
    $env:KOBOL_COMPACT_JAR
} else {
    Join-Path $compact "targets\j$Target\facade\build\libs\kobolc-$Target.jar"
}
$source = Join-Path $root 'examples'
$output = Join-Path $root "out\examples-$Target"
$data = Join-Path $workspace 'kobol-tutorial\java-21\examples\data'

if (-not $Java) {
    $pattern = if ($Target -eq '8') { 'jdk-8' } else { 'jdk-17' }
    $Java = Get-ChildItem 'C:\Program Files\Eclipse Adoptium' -Directory -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -match $pattern } |
        Sort-Object Name -Descending |
        ForEach-Object { Join-Path $_.FullName 'bin\java.exe' } |
        Where-Object { Test-Path -LiteralPath $_ } |
        Select-Object -First 1
}
if (-not $Java) { throw "Java $Target executable not found. Pass -Java." }
if (-not (Test-Path -LiteralPath $jar)) { throw "Compiler jar not found: $jar" }
New-Item -ItemType Directory -Force -Path $output | Out-Null

$files = Get-ChildItem -LiteralPath $source -File -Filter '*.kbl' | Sort-Object Name
if ($Filter) { $files = $files | Where-Object { $_.Name -like "*$Filter*" } }
if (-not $files) { throw "No example files matched filter: $Filter" }

$results = @()
foreach ($file in $files) {
    $compile = & $Java -jar $jar $file.FullName -o $output 2>&1 | Out-String
    if ($compile -notmatch 'compiled to') {
        $results += [pscustomobject]@{ Target = $Target; File = $file.Name; Status = 'FAIL' }
        continue
    }

    $class = ([regex]::Matches($compile, 'compiled to .*?([A-Za-z0-9_]+)\.class') |
        ForEach-Object { $_.Groups[1].Value } |
        Where-Object { $_ -notmatch '\$' } |
        Select-Object -Last 1)
    $separator = [IO.Path]::PathSeparator
    $run = $null | & $Java "-Dkobol.data.dir=$data" -cp "$output$separator$jar" $class 2>&1 | Out-String
    $status = if ($LASTEXITCODE -eq 0) { 'PASS' } else { 'FAIL' }
    $results += [pscustomobject]@{ Target = $Target; File = $file.Name; Status = $status }
}

$results | Format-Table -AutoSize
$pass = @($results | Where-Object { $_.Status -eq 'PASS' }).Count
Write-Host "$pass / $($results.Count) PASS"
if ($pass -ne $results.Count) { exit 1 }
