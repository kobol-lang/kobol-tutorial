# Kobol Tutorial

One runnable home for every Kobol tutorial, example, demo, flow sample, probe, and
verification artifact.

## Tracks

| Track | Contents |
|---|---|
| [Java 21](java-21/) | Thirty lessons, challenge evidence, basic examples, full demo, flow tutorial, probes, and saved outputs |
| [Compact Java 8/17](java-8-17/) | Shared thirty-lesson source, Java 8 and Java 17 verification, basic examples, flow samples, and separate outputs |

Enterprise examples stay in `kobol-capability-examples` for a distinct reason: they
validate independently published artifacts with Java 21, PostgreSQL, RabbitMQ, and
Testcontainers. The tutorial repositories validate Kobol syntax and compiler output.
Do not duplicate the enterprise Gradle application into a second tutorial copy.

Java 8 and Java 17 use shared language lessons because the source is intentionally
identical. Their compiled classes, logs, and flow projects remain separate.

## Run

```powershell
.\run-all.ps1 -Target 21
.\run-all.ps1 -Target 8
.\run-all.ps1 -Target 17
.\run-all.ps1 -Target all
```

The root runner uses the local compiler builds. It never reads a sibling tutorial
directory or downloads a second tutorial copy.

The ignored banking projects keep Testcontainers and adapter construction in
Java, but project behavior is also proved by Kobol-native `TEST` blocks. The
shared source at `tests/banking-platform/BankingDomainTests.kbl` calls exported
production procedures. It verifies balances, overdrafts, and validation on
Java 21, Java 8, and Java 17.

## Maintenance

1. Put Java 21-only lessons and examples under `java-21/`.
2. Put shared compact lessons under `java-8-17/lessons/`.
3. Keep separate generated evidence under `out/8/` and `out/17/`.
4. Keep probes and their output under `java-21/probes/`.
5. Treat generated classes, logs, jars, and dependencies as verification evidence.
6. Never replace target-specific evidence with another JVM's output.
7. Put banking project assertions in tracked Kobol tests under `tests/`.

## Prerequisites

- Build [kobol](../kobol/) for Java 21.
- Build [kobol-compact](../kobol-compact/) for Java 8 and Java 17.
- Build and publish [kobol-flow](../kobol-flow/) before running flow samples.

## Standalone Java 8 Note

The retired standalone `kobol-8` tree is intentionally not a target.
Java 8 support now lives in [kobol-compact](../kobol-compact/).
