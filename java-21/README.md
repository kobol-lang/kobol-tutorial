# Kobol Tutorial — Worked Examples from the Language Spec

Runnable, feature-by-feature examples built straight from
[LANGUAGE_SPEC.md](https://github.com/kobol-lang/kobol/blob/main/docs/LANGUAGE_SPEC.md). The goal: one compilable **and**
runnable program per language feature, written in the **spec-canonical syntax** an outsider
would type from the docs.

These lessons were re-derived from the spec a second time, after the 22 issues in
[challenge-analysis.md](challenge-analysis.md) were fixed. The v1 workarounds are gone; the
documented forms are restored. Where a spec form still does not work, the lesson uses the
nearest working form and notes the deviation inline, with the full analysis in
[challenge-analysis-v2.md](challenge-analysis-v2.md).

## Lessons

| # | File | Feature | Spec § | Runs |
|---|------|---------|--------|------|
| 01 | [01-data-types.kbl](lessons/01-data-types.kbl) | Records, scalar types (incl. SMALLINT), nested records, defaults | §4, §6 | ✅ |
| 02 | [02-constants.kbl](lessons/02-constants.kbl) | `DEFINE` value constants + `DEFINE TYPE` aliases | §5 | ✅ |
| 03 | [03-arithmetic.kbl](lessons/03-arithmetic.kbl) | MOVE/COMPUTE/ADD/SUBTRACT, `MULTIPLY/DIVIDE … GIVING`, `**` | §8.1–8.3, §1.7 | ✅ |
| 04 | [04-control-flow.kbl](lessons/04-control-flow.kbl) | IF/ELSE, WHILE, FOR EACH, REPEAT | §8.6–8.9 | ✅ |
| 05 | [05-conditions.kbl](lessons/05-conditions.kbl) | Named (88-level) conditions, incl. OR/AND + negative thresholds | §4.3 | ✅ |
| 06 | [06-procedures.kbl](lessons/06-procedures.kbl) | USING/RETURNING, expression-call capture, DO | §7, §8.5, §17.6 | ✅ |
| 07 | [07-strings.kbl](lessons/07-strings.kbl) | Prose string functions, SPLIT, interpolation | §11, §17.1 | ✅ |
| 08 | [08-numeric.kbl](lessons/08-numeric.kbl) | ROUND/ABS/MAX/MIN/MOD/SQRT, `**` | §12 | ✅ |
| 09 | [09-collections.kbl](lessons/09-collections.kbl) | LIST, FILTER/TRANSFORM/SUM + SORT/TAKE, MAP PUT/GET | §13 | ✅ |
| 10 | [10-interop.kbl](lessons/10-interop.kbl) | Java interop: static + instance + chained CALL, auto-import | §8.11 | ✅ |
| 11 | [11-exceptions.kbl](lessons/11-exceptions.kbl) | TRY/ON/ENSURE, RAISE | §10 | ✅ |
| 12 | [12-ergonomics.kbl](lessons/12-ergonomics.kbl) | LET, inference, multi-line struct literals | §17 | ✅ |
| 13 | [13-script-mode.kbl](lessons/13-script-mode.kbl) | Header-less script mode | §17.5 | ✅ |
| 14 | [14-logging.kbl](lessons/14-logging.kbl) | Structured LOG | §23 | ✅ |
| 15 | [15-validate.kbl](lessons/15-validate.kbl) | VALIDATE / MUST, `\{n,m\}` regex | §19 | ✅ |
| 16 | [16-config.kbl](lessons/16-config.kbl) | CONFIG from env | §20 | ✅ |
| 17 | [17-concurrency.kbl](lessons/17-concurrency.kbl) | CONCURRENT, PARALLEL FOR EACH | §18 | ✅ |
| 18 | [18-json.kbl](lessons/18-json.kbl) | DISPLAY JSON (+ PRETTY), PARSE JSON | §26 | ✅ |
| 19 | [19-variant-match.kbl](lessons/19-variant-match.kbl) | VARIANT (named construction) + MATCH | §21, §22 | ✅ |
| 20 | [20-uuid.kbl](lessons/20-uuid.kbl) | UUID type, generate/nil/from-text/to-text | §17.15 | ✅ |
| 21 | [21-match-patterns.kbl](lessons/21-match-patterns.kbl) | MATCH literal / range / VARIANT deconstruction | §22.1–22.4 | ✅ |
| 22 | [22-progress.kbl](lessons/22-progress.kbl) | `DISPLAY PROGRESS x OF y MESSAGE` (TTY-gated bar) — gap **G1** | §27.2 | ✅ |
| 23 | [23-accept.kbl](lessons/23-accept.kbl) | `ACCEPT FROM TERMINAL` / `FROM ARGUMENT DEFAULT` — gap **G2** | §27.1 | ✅ |
| 24 | [24-write-xml-root.kbl](lessons/24-write-xml-root.kbl) | `WRITE XML ... ROOT "Name"` root override — gap **G3** | §30.1 | ✅ |
| 25 | [25-divide-using.kbl](lessons/25-divide-using.kbl) | `DIVIDE-USING <mode> BY` per-expression rounding — gap **G4** | §12.2 | ✅ |
| 26 | [26-encrypted-field.kbl](lessons/26-encrypted-field.kbl) | `TEXT SENSITIVE ENCRYPTED USING alg KEY k` field clause — gap **G5** | §19.3 | ✅ |
| 27 | [27-confirm.kbl](lessons/27-confirm.kbl) | `CONFIRM "..."` boolean prompt (EOF-safe `false`) — gap **G6** | §27.1 | ✅ |
| 28 | [28-parse-xml-namespaces.kbl](lessons/28-parse-xml-namespaces.kbl) | `PARSE XML ... NAMESPACES "p" : uri` (root ns validated) — gap **G7** | §30.3 | ✅ |
| 29 | [29-must-match-regex.kbl](lessons/29-must-match-regex.kbl) | `MUST MATCH` regex quantifier — escaped `\{n,m\}` + raw `'...'` — gap **G8** | §19.1 | ✅ |
| 30 | [30-assert-raises.kbl](lessons/30-assert-raises.kbl) | `ASSERT RAISES ExceptionType: stmt` — verify a statement throws — gap **G9** | §24.5 | ✅ |

**30 / 30 compile and run** (was 19 / 20 in v1). Lesson 20 — a deliberate failing probe in
v1 — now passes: UUID is implemented. Lessons 22–30 exercise the compiler spec-gaps
**G1–G9** (forms the spec documented but `--check` previously rejected); G1–G7 + G9 are now
implemented and G8 was already correct (escaped/raw forms). See
[LANGUAGE_SPEC.md](https://github.com/kobol-lang/kobol/blob/main/docs/LANGUAGE_SPEC.md) and the compiler's tracked
regression tests.

> Writing lesson 27 surfaced a further type-check-pass→`VerifyError` miscompile: `IF NOT
> CONFIRM "...{n}..."` left the `NOT` operand un-type-checked, so an interpolated INTEGER
> fell back to `Object.toString(long)`. Fixed in the TypeChecker (the `NOT` operand is now
> checked); regression-tested in `SpecGapFixesTest`.

> Writing lesson 30 surfaced a separate codegen bug (**G10**, now fixed): `PERFORM proc
> USING <INTEGER-literal>` into a `DECIMAL` parameter type-checked but crashed the ASM
> backend with `ASM frame error in procedure 'MAIN'` — call arguments were emitted untyped,
> so an INTEGER (`long`) arg landed where the method descriptor said `BigDecimal`. Fixed with
> a shared `emitProcArgs` per-arg coercion in both backends (the same widening the VARIANT
> path already used); the lesson now uses the spec-canonical int form (`USING -5`). See
> the compiler's tracked regression tests.

## Running

```powershell
# Compiles every examples/*.kbl and runs the resulting class; PASS = compiles AND runs.
.\run-all.ps1            # all lessons
.\run-all.ps1 03         # only files matching "03"
```
Full per-file compile+run output is written to `out/*.log`. The harness uses the
installed `kobol` CLI and the runtime jars under
`../../kobol/compiler/build/install/compiler/lib`. Rebuild + reinstall the CLI with
`.\gradlew.bat :compiler:installLocal` from `kobol/` before running, to validate against the
latest compiler.

The banking project also runs `src/test/*.kbl` with `kobol test`. Java remains
the Testcontainers adapter harness. Kobol owns behavior assertions in the
tracked `tests/banking-platform/BankingDomainTests.kbl`.

## Other Runnable Assets

### Basic examples

```powershell
.\run-files.ps1 -SourceDir examples -OutputDir out\examples
```

This runs the three top-level single-file examples. It does not descend into the
multi-module demo.

### Full demo

```powershell
cd examples\kobol-demo
.\run.bat --test
.\run.bat --build
```

`run.bat` starts the API only when neither `--test` nor `--build` is supplied.

### Regression probes

```powershell
.\run-files.ps1 -SourceDir probes\src -OutputDir probes\out\current
```

Saved probe evidence remains under `probes/out/`.

### Flow

Build and publish `kobol-flow` first, then follow [flow/README.md](flow/README.md).

## What this exercise found

**v1** (pre-fix): typing the spec literally failed ~21 of 22 times — a compiler crash, six
type-check-passing miscompiles, and four paper-only features. Full ledger in
[challenges.md](challenges.md) / [challenge-analysis.md](challenge-analysis.md).

**v2** (this pass, post-fix): all 22 are genuinely fixed and the spec-canonical syntax now
runs 21/21. Re-deriving from the spec surfaced **10 new, narrower findings**
(`#v1`–`#v10`) — dominated by builtin-call-boundary miscompiles (`TODAY` init, `POWER`,
`SIGN`, decimal `MATCH` ranges) and an incompletely-applied prose surface (numeric prose,
`SPLIT` prose, list indexing, UUID→text). Each has a minimal repro, exact error, and the
working alternative in [challenge-analysis-v2.md](challenge-analysis-v2.md).

Seven of the ten are now **fixed and verified end-to-end** (2026-06-07), all with load+run
regression tests (`JvmIntegrationTest`). **P0** — the four type-check-pass→`VerifyError`
miscompiles (`#v1`, `#v3`, `#v5`, `#v8`) — closed as a single shared-lowering pass, so lessons
01, 08, 21 use the spec-canonical forms (`DATE = TODAY`, MONEY `MATCH` ranges) directly. **P1** —
the prose / surface gaps — closed too: numeric builtins and `SPLIT` now accept the English-prose
form (`ROUND amount TO 2`, `SPLIT csv BY "-"`, `#v2`), `LIST` elements read by 1-based `[i]` index
(`#v7`), and the spec's UUID→text row is corrected to `UUID-TO-TEXT` (`#v6`) — so lessons 07 and
08 use the prose + indexing forms. The three remaining findings (`#v4`, `#v9`, `#v10`) are open
under P2.
