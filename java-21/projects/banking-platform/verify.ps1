$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$tutorial = Split-Path -Parent (Split-Path -Parent (Split-Path -Parent $root))
$common = Join-Path $tutorial 'projects-common\banking-platform'
Copy-Item (Join-Path $common '*.kbl') (Join-Path $root 'src\main') -Force
$testSource = Join-Path $tutorial 'tests\banking-platform\BankingDomainTests.kbl'
New-Item -ItemType Directory -Force (Join-Path $root 'src\test') | Out-Null
Copy-Item $testSource (Join-Path $root 'src\test') -Force
$cliJar = $env:KOBOL_COMPILER_JAR
if (-not $cliJar) {
    $toolchain = Join-Path $root 'toolchain'
    $cliJar = Join-Path $toolchain 'kobolc.jar'
    New-Item -ItemType Directory -Force -Path $toolchain | Out-Null
    Invoke-WebRequest `
        -Uri 'https://github.com/kobol-lang/kobol/releases/download/v0.1.6/kobolc-0.1.6.jar' `
        -OutFile $cliJar
}
$java = if ($env:JAVA_HOME) {
    Join-Path $env:JAVA_HOME 'bin\java.exe'
} else {
    (Get-Command java).Source
}
Push-Location $root
& $java -jar $cliJar test
$code = $LASTEXITCODE
Pop-Location
exit $code
