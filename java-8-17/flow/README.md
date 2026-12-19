# Flow tutorial

This tutorial shows `DEFINE FLOW`, `START FLOW`, `SEND EVENT`, and `WAIT FOR EVENT`.

The flow definition is immutable. The runtime is explicit. The compiler creates no singleton,
thread, worker, or storage backend.

## Prepare

Build and publish `kobol-flow-core` and `kobol-flow-sm` locally:

```powershell
cd ..\..\..\kobol-flow
.\gradlew.bat publishToMavenLocal
cd ..\kobol-tutorial\java-8-17\flow
New-Item -ItemType Directory -Force lib
Copy-Item $HOME\.m2\repository\org\kobol-lang\flow\kobol-flow-core\0.1.6-SNAPSHOT\kobol-flow-core-0.1.6-SNAPSHOT.jar lib\
Copy-Item $HOME\.m2\repository\org\kobol-lang\flow\kobol-flow-sm\0.1.6-SNAPSHOT\kobol-flow-sm-0.1.6-SNAPSHOT.jar lib\
```

Use the latest compatible `kobol-flow` release for production. This workspace example uses
`0.1.6-SNAPSHOT`.

## Run

From this directory:

```powershell
kobol-8 build
kobol-8 run
```

Expected output:

```text
true
true
Done
```

An unmatched event returns `FALSE`. It does not reset or implicitly restart the flow.

`WAIT FOR EVENT` appears inside `DEFINE DURABLE WORKFLOW`. It returns a typed
`WorkflowDecision.waitFor(String)` suspension point. It is rejected in ordinary procedures.

## Jobs

Job statements bind an existing procedure to an explicit `JobRuntime`:

```kobol
PROCEDURE NightlyReport:
  DISPLAY "nightly report"
END-PROCEDURE

PROCEDURE Main:
  START JOB "NightlyReport" USING job-runtime
  SCHEDULE JOB "NightlyReport"
    USING job-runtime
    EVERY "0 2 * * *"
END-PROCEDURE
```

The procedure must be synchronous, take no parameters, and return no value. Configure and
instantiate the `JobRuntime` yourself. For JobRunr, workers and storage must register the same
handler in every process.

The compiler creates a stable `JobDefinition`. It captures no caller stack or local variable.
