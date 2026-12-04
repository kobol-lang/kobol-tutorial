[CmdletBinding()]
param(
    [ValidateSet('21', '8', '17', 'all')]
    [string] $Target = 'all',
    [string] $Filter,
    [string] $Java
)

$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot

function Invoke-Java21 {
    $script = Join-Path $root 'java-21\run-all.ps1'
    if ($Filter -and $Java) {
        & $script -Filter $Filter -Java $Java
    } elseif ($Filter) {
        & $script -Filter $Filter
    } elseif ($Java) {
        & $script -Java $Java
    } else {
        & $script
    }
    if ($LASTEXITCODE -ne 0) { throw "Java 21 tutorial failed." }
}

function Invoke-Compact([string] $Version) {
    $script = Join-Path $root 'java-8-17\run-all.ps1'
    $selectedJava = $Java
    if (-not $selectedJava) {
        $pattern = if ($Version -eq '8') { 'jdk-8' } else { 'jdk-17' }
        $selectedJava = Get-ChildItem 'C:\Program Files\Eclipse Adoptium' -Directory -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -match $pattern } |
            Sort-Object Name -Descending |
            ForEach-Object { Join-Path $_.FullName 'bin\java.exe' } |
            Where-Object { Test-Path -LiteralPath $_ } |
            Select-Object -First 1
    }
    if (-not $selectedJava) { throw "Java $Version executable not found." }
    if ($Filter) {
        & $script -Target $Version -Java $selectedJava -Filter $Filter
    } else {
        & $script -Target $Version -Java $selectedJava
    }
    if ($LASTEXITCODE -ne 0) { throw "Java $Version tutorial failed." }
}

if ($Target -in @('21', 'all')) { Invoke-Java21 }
if ($Target -in @('8', 'all')) { Invoke-Compact '8' }
if ($Target -in @('17', 'all')) { Invoke-Compact '17' }
