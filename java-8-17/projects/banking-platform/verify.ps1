param(
    [ValidateSet('8','17','all')] [string] $Target = 'all'
)

$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$tutorial = Split-Path -Parent (Split-Path -Parent (Split-Path -Parent $root))
$targets = if ($Target -eq 'all') { @('8', '17') } else { @($Target) }
$common = Join-Path $tutorial 'projects-common\banking-platform'
Copy-Item (Join-Path $common '*.kbl') (Join-Path $root 'src\main') -Force
$testSource = Join-Path $tutorial 'tests\banking-platform\BankingDomainTests.kbl'
New-Item -ItemType Directory -Force (Join-Path $root 'src\test') | Out-Null
Copy-Item $testSource (Join-Path $root 'src\test') -Force

foreach ($target in $targets) {
    $facade = if ($env:KOBOL_COMPACT_JAR) {
        $env:KOBOL_COMPACT_JAR
    } else {
        $toolchain = Join-Path $root "toolchain-$target"
        $zip = Join-Path $toolchain "kobol-$target-0.1.6.zip"
        New-Item -ItemType Directory -Force -Path $toolchain | Out-Null
        Invoke-WebRequest `
            -Uri "https://github.com/kobol-lang/kobol-compact/releases/download/v0.1.6/kobol-$target-0.1.6.zip" `
            -OutFile $zip
        Expand-Archive -LiteralPath $zip -DestinationPath $toolchain -Force
        Join-Path $toolchain "lib\kobolc-$target.jar"
    }
    $java = if ($env:JAVA_HOME) {
        Join-Path $env:JAVA_HOME 'bin\java.exe'
    } else {
        Get-ChildItem 'C:\Program Files\Eclipse Adoptium' -Directory |
            Where-Object { $_.Name -like "jdk-$target.*-hotspot" } |
            ForEach-Object { Join-Path $_.FullName 'bin\java.exe' } |
            Where-Object { Test-Path -LiteralPath $_ } |
            Select-Object -First 1
    }
    if (-not $java) { throw "Java $target executable not found" }
    Push-Location $root
    & $java -jar $facade test
    $code = $LASTEXITCODE
    Pop-Location
    if ($code -ne 0) { exit $code }
}
