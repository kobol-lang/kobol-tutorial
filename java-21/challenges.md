# Kobol Tutorial — Spec Accuracy Challenges

I set out to build a compilable **and** runnable example of every feature in
[LANGUAGE_SPEC.md](https://github.com/kobol-lang/kobol/blob/main/docs/LANGUAGE_SPEC.md), following the spec as the source
of truth. This file records every place where the spec and the actual compiler
disagree — i.e. where I had to deviate from the documented syntax/behaviour to get a
working program, or where the documented feature does not work at all.

**Method.** Each `.kbl` in [examples/](examples/) is compiled with the installed
`kobol` CLI and the resulting class is executed on the JVM. A lesson "passes" only if
it both compiles and runs (exit 0). The harness is [run-all.ps1](run-all.ps1); full
per-file output lands in `out/*.log`. Findings below were isolated with minimal
single-feature repros.

**Toolchain.** `kobol <file>.kbl -o <dir>` (compile only) then
`java -cp "<dir>;kobol\compiler\build\install\compiler\lib\*" <Class>`.
Compiler: `kobolc.jar`, Kobol 0.1.0-dev.

**Result.** 19 / 20 lessons compile and run. `20-uuid` is a deliberate
known-gap probe (UUID is roadmap). Reaching 19/20 required the 22 deviations below.

Severity legend: 🟥 compiler crash · 🟧 miscompile (bytecode VerifyError at run) ·
🟨 parser rejects documented syntax · 🟦 behaviour differs from spec.

---

## 🟥 Compiler crashes (uncaught exceptions, no diagnostic)

### #6 — A `CONDITION` whose `WHEN` uses `OR`/`AND` crashes the compiler
SPEC §4.3 example: `CONDITION Inactive WHEN status-code = "I" OR status-code = "D"`.
```kobol
RECORD St:
  s : TEXT(1)
    CONDITION Inactive WHEN s = "I" OR s = "D"
```
Observed: `java.lang.ArrayIndexOutOfBoundsException: Index 0 out of bounds for length 0`
at `AsmEmitter.Records.kt:35` (`emitRecordConditionMethods` → ASM `Frame.merge`). A
single-comparison condition (`WHEN s = "I"`) compiles fine; adding any `OR`/`AND`
detonates it.
**Workaround:** only single-comparison conditions. (lesson 05)

---

## 🟧 Miscompiles — compile OK, `VerifyError` at class load / run

### #7 — Negative `DECIMAL`/`MONEY` literals emit `ineg` on a `BigDecimal`
```kobol
DATA: m : MONEY(12.2) = 0
PROCEDURE Main:
  MOVE -5.00 TO m
```
Observed: `VerifyError: Bad type on operand stack ... @9: ineg ... Type 'java/math/BigDecimal'
is not assignable to integer`. Unary minus always emits the integer negate opcode.
Negative **integer** literals (`MOVE -5 TO k`) are fine.
**Workaround:** avoid negative decimal literals (compute via subtraction). (lessons 05, 03)

### #8 — `SMALLINT` stores a `long` into an `int` field
```kobol
DATA: s : SMALLINT = 7
```
Observed: `VerifyError ... <clinit> ... long_2nd is not assignable to integer`. The field
is emitted as a 32-bit int but the literal is pushed as a 64-bit long.
**Workaround:** use `INTEGER`. (lesson 01)

### #9 — `MULTIPLY <INTEGER> BY <MONEY> GIVING ...` doesn't coerce long→BigDecimal
SPEC §8.3: `MULTIPLY quantity BY unit-price GIVING line-total`.
```kobol
MULTIPLY q BY p GIVING t   -- q INTEGER, p/t MONEY
```
Observed: `VerifyError ... long_2nd is not assignable to 'java/math/BigDecimal'`.
Notably `COMPUTE t = p * q` (same operands) **does** coerce and works — the bug is in
the `MULTIPLY ... GIVING` verb's codegen, not the type system.
**Workaround:** use `COMPUTE`. (lesson 03)

### #10 — Integer exponentiation `**` miscompiles
SPEC §1.7 lists `**`. `COMPUTE k = 2 ** 10` (k INTEGER) → `VerifyError`.
**Workaround:** none found for integers; use `POWER` on decimals (lesson 08). (lesson 03)

### #11 — Numeric builtins reject INTEGER-literal arguments
SPEC §12 examples pass bare integers (`SQRT amount`, `POWER base BY exponent`).
```kobol
COMPUTE r = SQRT(16)      -- VerifyError: long not assignable to BigDecimal
COMPUTE r = SQRT(16.0)    -- OK
COMPUTE r = POWER(2, 8)   -- VerifyError
```
A builtin whose parameter is `DECIMAL` will not coerce a `long` argument.
**Workaround:** pass decimal literals (`SQRT(16.0)`). (lesson 08)

### #13 — `SUM` pipeline terminal miscompiles
SPEC §13.1 / §12.5. `COMPUTE tot = sales FILTER WHERE NOT paid TRANSFORM TO amount SUM`
→ `VerifyError: Type 'java/util/List' is not assignable to 'java/math/BigDecimal'`.
The reduce result handling treats the list itself as the scalar. `FILTER`/`SORT`/`TAKE`
pipelines (no `SUM`) work correctly.
**Workaround:** accumulate with an explicit `FOR EACH` + `ADD`. (lesson 09)

---

## 🟨 Parser rejects documented syntax

### #2 — `DIVIDE x BY y GIVING z` is not accepted
SPEC §8.3 shows it. Compiler: `Expected INTO in DIVIDE (got 'BY')`. Only
`DIVIDE x INTO y` (y = y / x) parses.
**Workaround:** `COMPUTE` or `DIVIDE ... INTO`. (lesson 03)

### #3 — `DEFINE TYPE Name IS <type>` can never parse
SPEC §5.2, and even the form used in the compiler's own `TypeCheckerTest`
(`DEFINE TYPE Rate IS DECIMAL(18, 8)`). Compiler: `Expected IS after type alias name`.
Root cause in `Parser.Declarations.kt:188`: it checks `check(IDENTIFIER) && value == "IS"`,
but `IS` is a reserved keyword (§1.4) so the lexer never emits it as an identifier —
the condition is unsatisfiable. **Type aliases are completely unusable via the CLI.**
**Workaround:** write the underlying type everywhere. (lesson 02)

### #4 — `PERFORM ... GIVING` is rejected for normal procedures
SPEC §14: `PERFORM Utils.CalculateTax USING invoice.amount GIVING tax-due`. Compiler:
`error[E215]: GIVING is only valid for ASYNC PROCEDURE calls`. A `RETURNING` procedure
is captured by calling it as an **expression** with parentheses instead:
`COMPUTE result-tax = ComputeTax(base)` (verified to run).
**Workaround:** function-call expression. (lesson 06)

### #5 — String functions use `FUNC(args)`, not the documented prefix syntax
SPEC §11 documents `SUBSTRING x FROM 1 FOR 10`, `FIND "Smith" IN s`,
`COMBINE a " " b`. All fail (`Unexpected token`). The compiler accepts only C-style
calls: `SUBSTRING(s, 1, 5)`, `FIND(s, "Smith")`, `COMBINE(a, b)`, `UPPERCASE(s)`, etc.
**Workaround:** use the call form. (lesson 07)

### #12 — MAP statements `PUT` / `GET` don't parse
SPEC §13.2: `PUT "active" TO status-map WITH KEY "A"` / `GET status-map KEY "A" INTO d`.
Compiler: `Unexpected token 'PUT' at top level`. The `MAP OF K TO V` type declares fine,
but there are no working statements to populate or read it.
**Workaround:** none for the documented surface. (lesson 09)

### #15 — Struct literals must be single-line, comma-separated
SPEC §17.11 shows fields on separate lines with no commas. The parser requires commas
**and** rejects newlines inside the literal (`Expected field name (got '')`).
**Workaround:** `Invoice { id : 1, who : "Acme", amt : 5000.00 }` on one line. (lesson 12)

### #18 — `VARIANT` construction must be positional, not named
SPEC §21: `Shipped(ship-date: TODAY, tracking: "TRK12345")`. Compiler:
`Expected ')' (got ':')`. Only positional args work: `Shipped("TRK12345")`.
**Workaround:** positional construction. (lesson 19)

### #20 — `DISPLAY JSON ... PRETTY` modifier unsupported
SPEC §26: `DISPLAY JSON invoice-list PRETTY`. Compiler: `Unexpected token 'PRETTY'`.
Plain `DISPLAY JSON inv` works.
**Workaround:** drop `PRETTY`. (lesson 18)

### #21 — `MATCH` arms require block form, not inline
SPEC §22: `WHEN "CREDIT" : DO ApplyCredit USING tx` (inline body after the colon).
Compiler rejects it (`Unexpected token 'WHEN'`). The accepted form (per the compiler's
own tests) puts the body on the following indented line(s):
```kobol
MATCH tx-type:
  WHEN "CREDIT":
    DISPLAY "credit"
  OTHERWISE:
    DISPLAY "other"
END-MATCH
```
**Workaround:** block form. (lesson 19)

---

## 🟦 Behaviour differs from the spec

### #1 — The runnable class name comes from the FILENAME, not `PROGRAM`
`PROGRAM DataTypes` in `01-data-types.kbl` produces class **`01DataTypes`** (filename
PascalCased on `-`), not `DataTypes`. The `PROGRAM` header name appears to be ignored
for codegen. Each `RECORD` is emitted as a nested class `Outer$RecordName`. Not a
failure, but undocumented and necessary to know in order to run the output. (all lessons)

### #23 — `CALL alias.STATIC_FIELD.method` mis-types the static field (e.g. `System.out.println`)
The compiler has a reflective path for `alias.STATIC_FIELD.method(args)` (see
`AsmEmitter.Statements.kt` ~line 331), but it builds the field descriptor as
`L<aliasFqn>;` — it assumes the static field's type equals the owning class. For
`System.out` the field `out` is a `java.io.PrintStream`, not a `java.lang.System`, so:
```kobol
IMPORT java.lang.System
CALL System.out.println WITH "hi"
```
compiles, then at run time throws
`java.lang.NoSuchFieldError: Class java.lang.System does not have member field
'java.lang.System out'`. The most natural way to print via interop is therefore broken.
**Workaround:** use `DISPLAY` for output; for other static fields, none. (probe; not shipped in a lesson)

### #14 — `java.lang` is not auto-imported for `CALL`
SPEC §8.11: `CALL System.currentTimeMillis GIVING start-time` bare. Without an explicit
`IMPORT java.lang.System`, the owner resolves to a missing class `system`
(`NoClassDefFoundError: system`). With the import it works.
**Workaround:** `IMPORT java.lang.System`. (lesson 10)

### #16 — Reserved-word collisions, and §1.4 keyword list is incomplete
`VALIDATE`, `CONFIG`, and `LABEL` are reserved by the lexer but are **not** in the §1.4
keyword list; `UUID` is listed. Any of them used as a `PROGRAM` name or variable name
fails (`Expected program name (got 'VALIDATE')`, `Expected variable name (got 'LABEL')`).
**Workaround:** avoid reserved words as identifiers; treat §1.4 as non-exhaustive.
(lessons 12, 15, 16, 20)

### #17 — `{` in any string literal is always interpolation; no escape
SPEC §17.1 interpolation has no documented escape. Consequently a string literal that
must contain a literal `{` cannot be written: a JSON literal
(`"{""id"":7}"`) fails with `Expected '}' to close interpolation`, and a regex with a
`{n,m}` quantifier (`MUST MATCH "[A-Z0-9]{8,20}"`) fails the same way.
**Impact:** blocks inline `PARSE JSON` of a literal (lesson 18) and brace-quantifier
regexes in `VALIDATE` (lesson 15). **Workaround:** avoid literal braces; e.g. `[A-Z0-9]+`.

### #19 — Uninitialized `DATE` defaults to null, not "current date"
SPEC §6 default table: `DATE → Current date at program start`. Actual: an uninitialized
`DATE` field is null and throws `NullPointerException` when displayed/used.
**Workaround:** initialize explicitly (`CALL LocalDate.now GIVING d`). (lesson 01)

---

## #22 — Not implemented (spec already flags as roadmap)

### UUID (SPEC §17.15, marked 🔲 Roadmap)
`UUID` can be declared as a type, but every UUID expression is missing:
`UUID-GENERATE` → `error[E001]: Undefined name 'UUID-GENERATE'`; `UUID-NIL` likewise;
`TEXT(uuid)` → `Expected expression, got 'TEXT'`. Confirms the roadmap status.
Captured in `20-uuid.kbl` as a deliberate failing probe.

### Not attempted as runnable lessons (spec marks roadmap/partial — flagged honestly)
These are documented but explicitly marked unfinished in the spec, so they were not
built into passing lessons: `WITH PRECISION` blocks, `SCALE OF` / `PRECISION OF`,
extended `ROUND ... USING <mode>` (§12, 🔲 Roadmap); `TEST` runner + `MOCK` (§24,
⚠️ Partial); `MATCH` range/type/guard patterns (§22, ⚠️ Partial); `MENU`/`BROWSE`/`FORM`
TUI (§27, Phase 14); file `OPEN`/`READ`/`WRITE` round-trips and `SERVER`/HTTP (require
external resources / network and were out of scope for a self-contained run harness).

---

## Summary table

| # | Severity | Feature | Spec § | Status |
|---|----------|---------|--------|--------|
| 1 | 🟦 | Class name from filename, not PROGRAM | §2, §7 | undocumented |
| 2 | 🟨 | `DIVIDE x BY y GIVING z` | §8.3 | rejected |
| 3 | 🟨 | `DEFINE TYPE ... IS` | §5.2 | never parses |
| 4 | 🟨 | `PERFORM ... GIVING` | §14 | rejected (use `Proc(args)`) |
| 5 | 🟨 | String-func prefix syntax | §11 | rejected (use `FUNC(args)`) |
| 6 | 🟥 | `OR`/`AND` in `CONDITION` | §4.3 | compiler crash |
| 7 | 🟧 | Negative decimal/money literal | §16/§17.16 | VerifyError |
| 8 | 🟧 | `SMALLINT` | §4 | VerifyError |
| 9 | 🟧 | `MULTIPLY int BY money GIVING` | §8.3 | VerifyError (use COMPUTE) |
| 10 | 🟧 | Integer `**` | §1.7 | VerifyError |
| 11 | 🟧 | Numeric builtins w/ int args | §12 | VerifyError (pass decimals) |
| 12 | 🟨 | MAP `PUT`/`GET` | §13.2 | not parsed |
| 13 | 🟧 | `SUM` pipeline terminal | §13.1 | VerifyError |
| 14 | 🟦 | `CALL System.*` auto-import | §8.11 | needs explicit IMPORT |
| 15 | 🟨 | Multi-line struct literal | §17.11 | single-line/commas only |
| 16 | 🟦 | Reserved words / §1.4 list | §1.4 | incomplete + collisions |
| 17 | 🟦 | `{` in string literals | §17.1 | always interpolation, no escape |
| 18 | 🟨 | Named `VARIANT` construction | §21 | positional only |
| 19 | 🟦 | Uninitialized `DATE` default | §6 | null, not current date |
| 20 | 🟨 | `DISPLAY JSON ... PRETTY` | §26 | rejected |
| 21 | 🟨 | Inline `MATCH` arms | §22 | block form only |
| 22 | — | UUID expressions | §17.15 | roadmap (confirmed) |
| 23 | 🟧 | `CALL System.out.println` (static-field receiver) | §8.11 | NoSuchFieldError (field mis-typed) |

**Bottom line:** the implemented core (records, conditions, arithmetic via COMPUTE,
control flow, procedures, string/numeric call-functions, FILTER/SORT/TAKE pipelines,
TRY/RAISE, LOG, VALIDATE, CONFIG, CONCURRENT, JSON, VARIANT+MATCH, interop) is solid and
runs. But the spec is unreliable as a *literal* coding reference: ~21 documented surfaces
needed a different syntax or had to be avoided, including 1 hard compiler crash and 6
miscompiles that pass the type-checker and only fail at JVM verification.
