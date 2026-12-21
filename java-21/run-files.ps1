[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string] $SourceDir,
    [Parameter(Mandatory)] [string] $OutputDir,
    [string] $Filter,
    [string] $Java
)

$ErrorActionPreference = 'Continue'
$root = $PSScriptRoot
$workspace = Split-Path -Parent (Split-Path -Parent $root)
$source = if ([IO.Path]::IsPathRooted($SourceDir)) { $SourceDir } else { Join-Path $root $SourceDir }
$output = if ([IO.Path]::IsPathRooted($OutputDir)) { $OutputDir } else { Join-Path $root $OutputDir }
$jar = if ($env:KOBOL_COMPILER_JAR) {
    $env:KOBOL_COMPILER_JAR
} else {
    Join-Path $workspace 'kobol\compiler\build\libs\kobolc.jar'
}
$runtime = if ($env:KOBOL_RUNTIME_CLASSPATH) {
    $env:KOBOL_RUNTIME_CLASSPATH
} else {
    Join-Path $workspace 'kobol\compiler\build\install\compiler\lib\*'
}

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
if (-not (Test-Path -LiteralPath $source)) { throw "Source directory not found: $source" }
New-Item -ItemType Directory -Force -Path $output | Out-Null

$files = Get-ChildItem -LiteralPath $source -File -Filter '*.kbl' | Sort-Object Name
if ($Filter) { $files = $files | Where-Object { $_.Name -like "*$Filter*" } }
if (-not $files) { throw "No Kobol files matched filter: $Filter" }

$results = @()
foreach ($file in $files) {
    $compile = & $Java -jar $jar $file.FullName -o $output 2>&1 | Out-String
    if ($compile -notmatch 'compiled to') {
        $results += [pscustomobject]@{ File = $file.Name; Stage = 'COMPILE'; Status = 'FAIL' }
        continue
    }

    $class = ([regex]::Matches($compile, 'compiled to .*?([A-Za-z0-9_]+)\.class') |
        ForEach-Object { $_.Groups[1].Value } |
        Where-Object { $_ -notmatch '\$' } |
        Select-Object -Last 1)
    $separator = [IO.Path]::PathSeparator
    Push-Location $source
    try {
        $run = $null | & $Java -cp "$output$separator$runtime" $class 2>&1 | Out-String
        $status = if ($LASTEXITCODE -eq 0) { 'PASS' } else { 'FAIL' }
    } finally {
        Pop-Location
    }
    $results += [pscustomobject]@{ File = $file.Name; Stage = 'RUN'; Status = $status }
}

$results | Format-Table -AutoSize
$pass = @($results | Where-Object { $_.Status -eq 'PASS' }).Count
Write-Host "$pass / $($results.Count) PASS"
if ($pass -ne $results.Count) { exit 1 }
