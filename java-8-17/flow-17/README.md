# Flow tutorial: Java 17

This is the Java 17 target for the shared native flow tutorial.
It uses `kobol-flow-core` and `kobol-flow-sm`.

## Prepare

```powershell
cd ..\..\..\kobol-flow
.\gradlew.bat publishToMavenLocal
cd ..\kobol-tutorial\java-8-17\flow-17
```

## Run

```powershell
kobol-17 build
kobol-17 run
```

Expected output:

```text
true
true
Done
```