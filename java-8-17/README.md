# Kobol tutorials

Thirty shared lessons. Both distributions compile and run the same `.kbl` files;
only the emitted bytecode and runtime adapters differ.

Lessons 01–11 came from the Java 8 tutorial. Lessons 12–30 cover remaining spec
features. No harness step reads a sibling repository.

## Run

```powershell
cd kobol-compact
.\gradlew.bat build
cd ..\kobol-tutorial\java-8-17
.\run-all.ps1
```

Default target is `all`; logs go to `tutorials/out/<target>/`.

```powershell
.\run-all.ps1 -Target 8
.\run-all.ps1 -Target 17 -Java 'C:\Program Files\Eclipse Adoptium\jdk-21.0.11.10-hotspot\bin\java.exe'
.\run-all.ps1 json -Target 8
```

`-Java` selects the JVM that runs compiled lessons. `-Installed` prefers the
installed CLI over the built fat jar.

## Lessons

| # | File | Feature |
|---|------|---------|
| 01 | [01-getting-started.kbl](lessons/01-getting-started.kbl) | Program shape, `DATA`, `DISPLAY` |
| 02 | [02-money-math.kbl](lessons/02-money-math.kbl) | `DEFINE`, `COMPUTE`, `MONEY`, exact arithmetic |
| 03 | [03-decisions.kbl](lessons/03-decisions.kbl) | `IF`, `WHILE`, `FOR EACH`, `REPEAT` |
| 04 | [04-records.kbl](lessons/04-records.kbl) | Records, nested `CONDITION` |
| 05 | [05-procedures.kbl](lessons/05-procedures.kbl) | `RETURNING`, `PERFORM`, `DO` |
| 06 | [06-text.kbl](lessons/06-text.kbl) | Prose string functions, `SPLIT`, interpolation |
| 07 | [07-collections.kbl](lessons/07-collections.kbl) | `LIST`, `MAP`, filter/transform/sum |
| 08 | [08-errors.kbl](lessons/08-errors.kbl) | `TRY` / `ON` / `ENSURE`, `RAISE` |
| 09 | [09-concurrency.kbl](lessons/09-concurrency.kbl) | `CONCURRENT`, `WAIT ALL`, parallel for-each |
| 10 | [10-json.kbl](lessons/10-json.kbl) | `DISPLAY JSON`, `PARSE JSON` |
| 11 | [11-validation.kbl](lessons/11-validation.kbl) | `VALIDATE ... MUST` |
| 12 | [12-arithmetic.kbl](lessons/12-arithmetic.kbl) | `MOVE`, `COMPUTE`, `ADD`, `SUBTRACT`, `**` |
| 13 | [13-numeric-functions.kbl](lessons/13-numeric-functions.kbl) | `ROUND`, `ABS`, `MAX`, `MIN`, `MOD`, `SQRT`, `POWER`, `SIGN` |
| 14 | [14-java-interop.kbl](lessons/14-java-interop.kbl) | Static, instance, and chained `CALL` |
| 15 | [15-ergonomics.kbl](lessons/15-ergonomics.kbl) | `LET`, inference, struct literals |
| 16 | [16-script-mode.kbl](lessons/16-script-mode.kbl) | Header-less script mode |
| 17 | [17-logging.kbl](lessons/17-logging.kbl) | Structured `LOG` levels and fields |
| 18 | [18-config.kbl](lessons/18-config.kbl) | `CONFIG` from environment with defaults |
| 19 | [19-variant-match.kbl](lessons/19-variant-match.kbl) | `VARIANT` types and `MATCH` |
| 20 | [20-uuid.kbl](lessons/20-uuid.kbl) | UUID generate, parse, compare, render |
| 21 | [21-match-patterns.kbl](lessons/21-match-patterns.kbl) | Literal, range, `VARIANT`, and guard patterns |
| 22 | [22-progress.kbl](lessons/22-progress.kbl) | `DISPLAY PROGRESS`, TTY-gated bar |
| 23 | [23-accept.kbl](lessons/23-accept.kbl) | `ACCEPT` from terminal or argument |
| 24 | [24-write-xml.kbl](lessons/24-write-xml.kbl) | `WRITE XML ... ROOT` |
| 25 | [25-divide-using.kbl](lessons/25-divide-using.kbl) | `DIVIDE-USING` rounding modes |
| 26 | [26-encrypted-field.kbl](lessons/26-encrypted-field.kbl) | `SENSITIVE ENCRYPTED` metadata |
| 27 | [27-confirm.kbl](lessons/27-confirm.kbl) | `CONFIRM` yes/no prompt |
| 28 | [28-parse-xml-namespaces.kbl](lessons/28-parse-xml-namespaces.kbl) | `PARSE XML ... NAMESPACES` |
| 29 | [29-must-match-regex.kbl](lessons/29-must-match-regex.kbl) | `MUST MATCH` regex braces |
| 30 | [30-assert-raises.kbl](lessons/30-assert-raises.kbl) | `ASSERT RAISES` |

The dedicated Java 8 [flow tutorial](flow/README.md) and Java 17
[flow tutorial](flow-17/README.md) use `DEFINE FLOW`, `START FLOW`, `SEND EVENT`,
and `WAIT FOR EVENT` with `kobol-flow-core` plus the local state-machine adapter.

The three basic single-file examples live under `examples/`. They remain mirrored in
the compact repository because that repository's standalone release jobs compile one
as a smoke test.

Run the centralized examples with the exact target JVM:

```powershell
.\run-examples.ps1 -Target 8
.\run-examples.ps1 -Target 17
```

Lesson 09 exercises the platform-thread shim on both targets. Syntax matches the
Java 21 line; only runtime scheduling changes. Lessons 23 and 27 stay EOF-safe so
the harness never blocks.

The banking project runs the tracked Kobol tests on Java 8 and Java 17. Java
remains responsible for Testcontainers and adapter construction. Kobol tests
own behavior assertions for the production domain module.
