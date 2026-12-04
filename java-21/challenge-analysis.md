# Kobol — Challenge Analysis & Ergonomics Review

This document does three things:

1. For each challenge recorded in [challenges.md](challenges.md), it contrasts **what I
   expected following the spec** with **what the compiler actually did**, scores the
   **developer-ergonomics impact (0–10)**, and gives a verdict on **whether the spec or
   the compiler is the "right" one** — i.e. which side should change.
2. It aggregates those scores into an overall ergonomics picture.
3. It reviews [kobol/docs/ANALYSIS.md](../../kobol/docs/ANALYSIS.md) as a hostile outsider
   would — the design pitch versus what a first-time author actually hits.

**The framing that matters.** The researcher's premise was: *"I follow the spec and the
code, so I get compilable and runnable examples."* That premise failed 21 out of ~22
times. This is the single most important finding in this folder. The spec is not a
reference a developer can type from — it is marketing-grade prose describing a language
that is *adjacent to* the one the compiler implements. A newcomer copying spec examples
verbatim will hit an error on nearly every feature they try. That is the "sample problem"
the user named: **the first contact between a real developer and Kobol is a wall of
errors, every one of which makes the developer — not the compiler — feel wrong.**

Scoring rubric (developer ergonomics, 0 = hostile, 10 = excellent):

| Score | Meaning |
|-------|---------|
| 0–2 | Actively misleading or crashes; developer cannot self-recover from the error message |
| 3–4 | Documented feature does not work; error is unhelpful; needs source-diving or luck |
| 5–6 | Works after a non-obvious deviation; error eventually guides you |
| 7–8 | Minor friction; deviation is small and discoverable |
| 9–10 | Spec and compiler agree; works as written |

---

## Part 1 — Per-challenge analysis

### #6 — `OR`/`AND` in a `CONDITION` crashes the compiler   🟥   ✅ FIXED — 2026-06-06, verified by `JvmIntegrationTest."CONDITION with OR compiles runs and short-circuits"` + `"CONDITION with OR false branch"` + `"CONDITION with AND and NOT compiles and runs"` (root cause was the short-circuit AND/OR codegen in `emitBinaryExpr`: it jumped to the merge label after consuming the left int, leaving the two incoming paths with mismatched stack heights — `{}` vs `{int}` — which crashed ASM `COMPUTE_FRAMES` with the `ArrayIndexOutOfBoundsException`. Now emits a proper short-circuit that pushes a `0/1` int on **both** paths. Fixes named top-level CONDITIONs and synthetic record-CONDITION predicate methods, which share the same expression path)
- **I expected (spec §4.3):** `CONDITION Inactive WHEN s = "I" OR s = "D"` to compile —
  it is the literal example in the spec, and multi-value conditions are *the entire point*
  of the level-88 feature it descends from (the ANALYSIS.md example is literally
  `88 INACTIVE VALUE 'I' 'D'`).
- **What actually happened:** `java.lang.ArrayIndexOutOfBoundsException: Index 0 out of
  bounds for length 0` from inside ASM frame computation. No diagnostic, no line number in
  the user's file — a raw compiler stack trace.
- **Ergonomics: 0/10.** The flagship example of a flagship feature crashes the compiler
  with an internal exception. A developer has no path forward and no reason to suspect
  their own code. This is the worst possible first impression.
- **Verdict:** **Spec is right, compiler is broken.** Multi-value conditions are the
  feature's reason to exist. The compiler must implement them; until then it must at least
  emit a real diagnostic instead of crashing.

### #7 — Negative decimal/money literals emit `ineg` on a `BigDecimal`   🟧   ✅ FIXED — 2026-06-06, verified by `JvmIntegrationTest."negative money literal loads"` + `"negate decimal expression"` (NEGATE on Money/Decimal now emits `BigDecimal.negate()`; LNEG/INEG kept for long/int)
- **I expected:** `MOVE -5.00 TO m` to store negative five. Negative money is routine
  (refunds, adjustments, credits) — the domain this language targets.
- **What actually happened:** Compiles clean, then `VerifyError` at class load: the integer
  negate opcode is applied to a `BigDecimal`. Positive literals and negative *integers*
  work.
- **Ergonomics: 1/10.** Passes the type-checker, so the developer believes it is correct,
  ships it, and the JVM rejects the class at load time with a message about operand stacks
  that means nothing to a business programmer. A finance language that cannot write a
  negative amount literal is a contradiction.
- **Verdict:** **Spec is right, compiler is broken.** Unary minus on a decimal literal must
  fold into the literal (or emit `BigDecimal.negate()`).

### #8 — `SMALLINT` stores a `long` into an `int` field   🟧   ✅ FIXED — 2026-06-06, verified by `JvmIntegrationTest."SMALLINT field initializes"` + `"SMALLINT MOVE from integer literal"` (new `coerceIntToTarget` emits `L2I` when a long-typed source reaches a SMALLINT slot; field descriptor stays `I`. Applied at all 3 init/store sites — both field-init paths + MOVE + local-var-decl)
- **I expected (ANALYSIS.md §4 type table):** `SMALLINT` → JVM `int`, usable like any
  integer.
- **What actually happened:** Field emitted as `int`, literal pushed as `long`, `VerifyError`
  in `<clinit>`. The type is essentially undeclared-usable.
- **Ergonomics: 1/10.** A type listed in the headline type table cannot be initialized.
  Silent type-check pass → load-time crash again.
- **Verdict:** **Spec is right, compiler is broken** — or, pragmatically, `SMALLINT`
  should be cut from the type table until it works, because a documented-but-broken type is
  worse than an absent one.

### #9 — `MULTIPLY <INTEGER> BY <MONEY> GIVING` doesn't coerce long→BigDecimal   🟧   ✅ FIXED — 2026-06-06, verified by `JvmIntegrationTest."MULTIPLY integer BY money GIVING coerces"` + `"MULTIPLY agrees with COMPUTE on same operands"` (`emitArith` now keys decimal-vs-long on the *result* type and coerces both operands — the verb path matches COMPUTE; also fixes int×int GIVING money)
- **I expected (spec §8.3):** `MULTIPLY quantity BY unit-price GIVING line-total` — the
  canonical invoice line-total, in the spec verbatim.
- **What actually happened:** `VerifyError`. Yet `COMPUTE line-total = unit-price * quantity`
  with the *same operands* coerces correctly and runs.
- **Ergonomics: 2/10.** The two ways to express the same arithmetic disagree, and the one
  the spec foregrounds for readability (the English verb) is the broken one. The developer
  who follows the "readable business syntax" pitch is punished; the one who uses the
  algebraic `COMPUTE` is rewarded. That inverts the language's stated value proposition.
- **Verdict:** **Spec is right, compiler is broken.** The `... GIVING` verbs share codegen
  with `COMPUTE`'s working path or they are not pulling their weight.

### #10 — Integer exponentiation `**` miscompiles   🟧   ✅ FIXED — 2026-06-06, verified by `JvmIntegrationTest."integer power operator computes 2 ** 10"` + `"decimal power operator is exact for integer exponent"` (+ CLI: `2 ** 10` → `1024`, `2.0 ** 3.0` → `8.00`). **Two bugs, both fixed.** Integer `**`: codegen emitted `L2D; L2D` — but the 2nd `L2D` converted the already-produced double, not the 2nd-from-top long → `VerifyError: Bad type on operand stack`. Now routes through `KobolMath.power(JJ)J` (the same helper the builtin `POWER` uses). **Decimal `**` was also broken** (found while fixing): it fell to the arithmetic `else` branch and emitted nothing, leaving the wrong operand — `2.0 ** 3.0` silently printed `3.00`. Now uses `KobolMath.power(BigDecimal, Int)` with `intValueExact()` on the exponent, which throws on a fractional/oversized exponent rather than flooring or floating it (never lose decimal exactness). **New finding (logged):** the dormant JavaTranspiler emits lossy `(long)Math.pow(...)` for int `**` and uncompilable `$l.pow((int)(<BigDecimal>))` for decimal `**`.
- **I expected (spec §1.7 lists `**`):** `COMPUTE k = 2 ** 10`.
- **What actually happened:** `VerifyError` for integer operands. No working integer form
  found.
- **Ergonomics: 2/10.** Operator is listed; using it on the most natural operand type
  (integers) breaks at load time.
- **Verdict:** **Spec is right, compiler is broken.** Either implement integer `**` or
  remove it from the operator table and document `POWER` on decimals as the only path.

### #11 — Numeric builtins reject INTEGER-literal arguments   🟧   ✅ FIXED — 2026-06-06, verified by `JvmIntegrationTest."SQRT accepts integer argument"` + `"FLOOR accepts integer argument"` (new `emitDecimalArg` widens INTEGER/SMALLINT args at the BigDecimal-parameter position of SQRT/FLOOR/CEIL/TRUNCATE/ROUND/SCALE-OF/PRECISION-OF; type-routed builtins MAX/MIN/MOD/SIGN/IS-* already picked the correct overload)
- **I expected (spec §12):** `SQRT amount`, `POWER base BY exponent` with bare integer
  arguments.
- **What actually happened:** `SQRT(16)` → `VerifyError`; `SQRT(16.0)` works. A `DECIMAL`
  parameter will not accept a `long` argument.
- **Ergonomics: 3/10.** Recoverable once you guess "add `.0`", but nothing tells you that —
  the type-checker accepts the int, so the failure is again a load-time `VerifyError` rather
  than a type error at the call site.
- **Verdict:** **Spec is right, compiler is broken.** Implicit `long`→`BigDecimal` widening
  at call boundaries is table stakes for a language that says decimal is the default
  numeric type.

### #13 — `SUM` pipeline terminal miscompiles   🟧   ✅ FIXED — 2026-06-06, verified by `JvmIntegrationTest."SUM pipeline with filter and transform"` (=175.00) + `"SUM over plain decimal list"`. Root cause was a **parser** bug: the FILTER predicate (`NOT paid`) greedily swallowed the enclosing `TRANSFORM TO amount SUM` stages, so the pipeline had no SumStage and left a `List` on the stack. Fix: `suppressPipelineStages` flag stops stage-parsing inside a FILTER predicate. Also implemented `TRANSFORM TO field` (runtime `mapField`), negated `FILTER WHERE NOT` (runtime `rejectByMember`), and keyed the SUM reduce on the *transformed* element type. ⚠️ Note: a separate **record-aliasing** bug means `ADD <record-buffer> TO list` appends a reference, not a copy — see new row in Part 1 / fix plan
- **I expected (spec §13.1 / ANALYSIS.md §3.6, the marquee example):**
  `total = invoice-list FILTER WHERE NOT paid TRANSFORM TO amount SUM`.
- **What actually happened:** `VerifyError: List is not assignable to BigDecimal` — the
  reduce treats the list as the scalar result. `FILTER`/`SORT`/`TAKE` (no terminal reduce)
  work fine.
- **Ergonomics: 2/10.** This exact snippet appears in ANALYSIS.md as the proof that Kobol
  has modern stream operations. It does not compile. The workaround (manual `FOR EACH` +
  `ADD`) is exactly the imperative loop the pipeline was sold to replace.
- **Verdict:** **Spec is right, compiler is broken.** Terminal reducers (`SUM`, presumably
  `COUNT`/`AVERAGE`/`MIN`/`MAX`) are the payoff of the whole pipeline feature.

### #2 — `DIVIDE x BY y GIVING z` rejected   🟨   ✅ FIXED — 2026-06-06, verified by `JvmIntegrationTest."DIVIDE BY GIVING English direction"` + `ParserTest."DIVIDE BY GIVING parses with English direction"` (INTO form kept green by `"DIVIDE INTO ... no regression"`)
- **I expected (spec §8.3):** `DIVIDE total BY count GIVING average`.
- **What actually happened:** `Expected INTO in DIVIDE (got 'BY')`. Only `DIVIDE x INTO y`
  (the COBOL-direction form) parses.
- **Ergonomics: 4/10.** The error at least names the token, but it directly contradicts the
  spec, and `BY` reads far more naturally than `INTO` for division. A developer reasonably
  trusts the spec over the parser here.
- **Verdict:** **Spec is right, compiler is incomplete.** `BY ... GIVING` is the readable
  form; the parser should accept both directions.

### #3 — `DEFINE TYPE Name IS <type>` can never parse   🟨   ✅ FIXED — 2026-06-06, verified by `ParserTest."DEFINE TYPE alias parses (IS is a keyword)"` + `JvmIntegrationTest."DEFINE TYPE alias compiles and runs"` (one-line fix: `expect(IS, …)` replaces the unsatisfiable `check(IDENTIFIER)` branch; alias also wired through codegen end-to-end)
- **I expected (spec §5.2, *and the compiler's own `TypeCheckerTest`*):**
  `DEFINE TYPE Rate IS DECIMAL(18, 8)`.
- **What actually happened:** `Expected IS after type alias name`. Root cause: the parser
  checks for an *identifier* whose text equals "IS", but `IS` is a reserved keyword, so the
  lexer never produces it as an identifier. The branch is **unsatisfiable** — type aliases
  cannot be declared at all through the CLI.
- **Ergonomics: 1/10.** A documented feature that is *provably impossible* to use, whose
  error message blames the developer for omitting the very keyword they typed. The fact that
  the project's own test suite contains this syntax means the tests are not exercising the
  same path the CLI uses — a credibility problem on top of the bug.
- **Verdict:** **Spec is right, compiler is broken** — and the broken-ness is a one-line
  parser fix (`check(IS)` instead of `check(IDENTIFIER) && value == "IS"`). High
  embarrassment-to-effort ratio.

### #4 — `PERFORM ... GIVING` rejected for normal procedures   🟨   ✅ FIXED (📄 spec) — 2026-06-06, verified by CLI e2e (`COMPUTE tax-due = CalculateTax(100.00)` → `100.00`) + reproduced reject `error[E215]`. **Decision: compiler model kept, spec corrected.** §8.5 now documents expression-call capture (`COMPUTE x = Proc(args)`, incl. module-qualified) as the way to capture a sync procedure's return; states `GIVING` on `PERFORM` is ASYNC-only (binds `FUTURE OF T`). The stale module example (§13) switched from `PERFORM Utils.CalculateTax … GIVING` to `COMPUTE tax-due = Utils.CalculateTax(invoice.amount)`. **New finding (✅ FIXED — 2026-06-06, verified by `CrossModuleTypeCheckTest."cross-module PERFORM GIVING on sync procedure raises E215 (not silently dropped)"` + `"… on async procedure raises E218 (capture unsupported)"`):** for *module-qualified* `PERFORM … GIVING`, the type-checker returned before any `GIVING` check, so it neither errored (E215) nor wrote the target — silently dropped. Fix: the module branch now validates GIVING symmetrically with the local path — sync proc → `E215` (matches local), async proc → new `E218` (cross-module async capture not yet implemented; clear diagnostic, no silent path). Required threading `isAsync` into `ModuleRegistry.ModuleProcedure` (was dropped at build time). Not in #4's spec scope; tracked in plan cross-cutting. **Update (F10, 2026-06-06):** `E218` was a stopgap — cross-module async capture is now fully implemented (`PERFORM Mod.AsyncProc … GIVING fut` → `AWAIT fut INTO r`), verified end-to-end by `CrossModuleJvmIntegrationTest."cross-module async PERFORM GIVING then AWAIT yields the value (F10)"`. `E218` is retired; the async branch now validates GIVING identically to the local path (non-future target → `E216`). Enabled by the new cross-module run harness (E1) + the descriptor fix (F9) + the async-wrapper box-order fix (F19).
- **I expected (spec §14):** `PERFORM Utils.CalculateTax USING invoice.amount GIVING tax-due`.
- **What actually happened:** `error[E215]: GIVING is only valid for ASYNC PROCEDURE calls`.
  Capture works only via expression call: `COMPUTE tax = CalculateTax(amount)`.
- **Ergonomics: 5/10.** The error is *good* — it names the rule clearly. But it contradicts
  the spec, and the working alternative (function-call syntax) is never shown in the spec's
  `PERFORM` section, so you only find it by reading tests.
- **Verdict:** **Compiler's model is defensible, spec is wrong/stale.** Expression-style
  capture (`x = F(args)`) is cleaner than `PERFORM ... GIVING`. The spec should document the
  expression form as primary and stop showing `PERFORM ... GIVING` for sync procedures.

### #5 — String functions use `FUNC(args)`, not documented prefix syntax   🟨   ✅ FIXED — 2026-06-06, verified by `JvmIntegrationTest."prose string ops UPPERCASE LENGTH SUBSTRING FIND COMBINE"` and `"prose and call string ops agree and builtin-named var still works"` (+ CLI end-to-end). **Decision (maintainer): keep the readability thesis — added the prose forms, kept `FUNC(args)` as an equivalent option.** Parser now accepts `UPPERCASE/LOWERCASE/TRIM/REVERSE/LENGTH x`, `SUBSTRING x FROM s FOR n`, `FIND needle IN text` (lowers to `FIND(text, needle)`), and variadic `COMBINE a b c`; all lower to the *same* `BuiltinCall` nodes as the call form, so no codegen/typecheck change. Gated so a variable whose name collides with a builtin (e.g. `len`) still parses as a plain reference (prose only triggers when an argument atom follows).
- **I expected (spec §11):** `SUBSTRING x FROM 1 FOR 10`, `FIND "Smith" IN s`,
  `COMBINE a " " b` — the English-prose forms that *are the entire readability thesis*.
- **What actually happened:** All rejected. Only C-style calls work: `SUBSTRING(s, 1, 5)`,
  `FIND(s, "Smith")`, `COMBINE(a, b)`.
- **Ergonomics: 4/10.** Discoverable once, then consistent — but it quietly abandons the
  language's defining promise. `SUBSTRING(s, 1, 5)` is just Java with COBOL keywords; it is
  not "readable by a business manager." This is the deepest *philosophical* gap, even though
  it is mechanically minor.
- **Verdict:** **Split.** The compiler's call form is fine *as an option*, but if the spec's
  prose syntax is the selling point and it does not work, the spec is writing cheques the
  compiler does not honour. Pick one and make both docs agree.

### #12 — MAP `PUT`/`GET` don't parse   🟨   ✅ FIXED — 2026-06-06, verified by `JvmIntegrationTest."MAP PUT and GET round-trip with overwrite"` (+ CLI: PUT/GET/overwrite → `alice=42`, `bob=7`, `alice2=99`). Implemented the full statement: lexer tokens `PUT`/`GET`, parser (`PUT v TO map WITH KEY k` / `GET map KEY k INTO dest`), AST (`MapPutStatement`/`MapGetStatement`), type-checks (E027 not-a-map, E028 key mismatch, E029 value mismatch, E030 target can't hold value), and codegen over `java.util.Map` (`put`/`get` with boxing via `boxValue` and unboxing via `castFromObject`). JavaTranspiler got parity branches too. **Design pivot (honest):** first tried `PUT`/`GET` as *contextual* identifiers (not reserved) to avoid breaking `put`/`get` as names — but Kobol filters NEWLINE, so a preceding `DISPLAY "…"` greedily swallowed the following `GET map` as extra display values. With no statement terminator, a statement-leading verb **must** be a reserved keyword (as every other verb is), so `PUT`/`GET` are now reserved; §1.4 regenerated and the `KeywordSpecSyncTest` guard updated. Implementation matches spec §13.2 exactly. **Adjacent, unverified (logged, not in scope):** §13.1/§13.2 also show `ADD … AT FIRST`, `REMOVE … FROM`, `REMOVE map KEY`, and `LENGTH` on a map.
- **I expected (spec §13.2):** `PUT "active" TO status-map WITH KEY "A"` /
  `GET status-map KEY "A" INTO d`.
- **What actually happened:** `Unexpected token 'PUT' at top level`. You can *declare* a
  `MAP OF K TO V`, but there is no statement to put anything in it or read it back.
- **Ergonomics: 2/10.** A collection type you can declare and never use. The declaration
  compiling gives a false sense that the feature exists.
- **Verdict:** **Spec is right, compiler is incomplete.** Either ship map operations or
  remove `MAP` from the collections section. A read-only/write-nothing map is dead weight.

### #15 — Struct literals must be single-line, comma-separated   🟨   ✅ FIXED — 2026-06-06, verified by `JvmIntegrationTest."multi-line struct literal parses and runs"`. **True root cause was deeper than the symptom:** the parser was newline-sensitive inside `{…}` (INDENT/DEDENT tokens read as `got ''`) AND `RecordLiteralExpr` codegen only `NEW`ed the instance — it dropped every field value, so even the working single-line form produced all-zero fields (`Point { x: 4 }` → `x = 0`). Fix: skip INDENT/DEDENT in the struct-literal loop (commas already optional) and emit a PUTFIELD per field.
- **I expected (spec §17.11):** multi-line field-per-line struct literal, no commas.
- **What actually happened:** Parser *requires* commas and *rejects* newlines inside the
  literal (`Expected field name (got '')`).
- **Ergonomics: 5/10.** The single-line form is tolerable for small records but ugly for
  large ones, and it directly contradicts the spec's formatting. The error message is
  cryptic (`got ''` = "I hit a newline").
- **Verdict:** **Spec is right, compiler is incomplete.** Allowing newlines inside a
  brace-delimited literal is standard; the parser should not be newline-sensitive there.

### #18 — `VARIANT` construction must be positional, not named   🟨   ✅ FIXED — 2026-06-06, verified by `JvmIntegrationTest."VARIANT positional construction matches in MATCH"` and `"VARIANT named construction matches in MATCH"` (also end-to-end via tutorial `19-variant-match.kbl`, now using the named form). **The plan's premise was wrong: positional construction did not actually work either.** `Shipped("X")` fell through to "unknown builtin", its args were left dangling, so `MOVE` stored a non-case value and *every* MATCH arm missed silently (example 19's first MATCH printed nothing). Variant construction was simply never implemented in `AsmEmitter`. Fix: index case names, emit `NEW` + field constructor (reordering named args to declared field order), parse `field: value` args, and type-check arity / field names (E023/E025/E026) returning `VariantRefType`.
- **I expected (spec §21):** `Shipped(ship-date: TODAY, tracking: "TRK12345")`.
- **What actually happened:** `Expected ')' (got ':')`. Only positional: `Shipped("TRK12345")`.
- **Ergonomics: 5/10.** Positional works and is fine for arity 1–2, but named arguments are
  exactly what makes variant construction self-documenting — the spec's value-add over a
  bare tuple. Losing them erodes the readability case again.
- **Verdict:** **Spec is right, compiler is incomplete.** Named variant fields are declared;
  construction should accept them by name.

### #20 — `DISPLAY JSON ... PRETTY` unsupported   🟨   ✅ FIXED — 2026-06-06, verified by `JvmIntegrationTest."DISPLAY JSON PRETTY after expression"` (parser now accepts `PRETTY` after the expression — the spec §26 position — as well as before; codegen `DISPLAY_JSON_PRETTY` was already present)
- **I expected (spec §26):** `DISPLAY JSON invoice-list PRETTY`.
- **What actually happened:** `Unexpected token 'PRETTY'`. Plain `DISPLAY JSON x` works.
- **Ergonomics: 6/10.** Minor — you lose pretty-printing, not the feature. Error is clear.
- **Verdict:** **Spec is slightly ahead.** Low-stakes; either implement the modifier or drop
  it from the doc.

### #21 — `MATCH` arms require block form, not inline   🟨   ✅ FIXED (📄 spec) — 2026-06-06, verified by reproduced reject (inline `WHEN "X" : stmt` → `Unexpected token 'OTHERWISE' at top level`) + block form compiles & runs (`P21Block` → `applying credit`; tutorial 19 variant block). **Decision: compiler form kept (it matches Kobol's `:`-plus-indent grammar), spec corrected.** §22 grammar EBNF + all four example sub-sections (22.1 literal, 22.2 range, 22.3 variant, 22.4 guard) rewritten to block form (`WHEN pattern:` then indented body), with an explicit note that an inline body on the `WHEN … :` line is not accepted.
- **I expected (spec §22):** inline `WHEN "CREDIT" : DO ApplyCredit USING tx`.
- **What actually happened:** Inline body after the colon rejected; body must be on the
  following indented line(s).
- **Ergonomics: 6/10.** The block form is arguably *cleaner* and consistent with the rest of
  the language's `:`-plus-indent style — but the spec shows the inline form, so the
  developer is again told the spec is wrong.
- **Verdict:** **Compiler's form is better; spec should change.** Indented-block arms match
  Kobol's own block grammar. Fix the spec, not the compiler.

### #1 — Class name comes from the FILENAME, not `PROGRAM`   🟦   ✅ FIXED — 2026-06-06, verified by `ParserTest."PROGRAM name preserves original case in rawName"` + `MainTest."sanitizeJavaClassName *"` (4 cases). Codegen now derives the class name from the PROGRAM name (original source case, preserved in new `Program.rawName`), not the file stem. `sanitizeJavaClassName` PascalCases kebab names and prefixes a leading digit (`01-data-types` → `_01DataTypes`, never the unrunnable `01DataTypes`)
- **I expected:** `PROGRAM DataTypes` → runnable class `DataTypes`.
- **What actually happened:** `01-data-types.kbl` → class `01DataTypes` (filename
  PascalCased on `-`); the `PROGRAM` header name is ignored for codegen. Records become
  nested `Outer$Record`.
- **Ergonomics: 3/10.** Completely undocumented, and you cannot *run your own program*
  without discovering it — `java ... DataTypes` throws `ClassNotFoundException` and nothing
  tells you the real name. A leading digit even yields an identifier (`01DataTypes`) that is
  not a legal Java class name to type confidently.
- **Verdict:** **Compiler behaviour is surprising and under-documented; spec is silent.**
  Either honour the `PROGRAM` name (preferred — it is *right there* and intentional) or
  document the filename rule loudly and reject filenames that produce illegal class names.

### #14 — `java.lang` not auto-imported for `CALL`   🟦   ✅ FIXED — 2026-06-06, verified by `JvmIntegrationTest."CALL System currentTimeMillis without import"`. New `JAVA_LANG_OWNERS` map seeds common `java.lang.*` classes (System, Math, Thread, Runtime, Object, StringBuilder, Character) for bare single-part CALLs, checked after locals so a same-named variable still wins. Unresolved owners now emit with **original case** so the resulting error names the real class (not the misleading lowercase `system`). Excludes type-keyword collisions (String/Integer/Boolean lex as type tokens — use explicit IMPORT)
- **I expected (spec §8.11):** `CALL System.currentTimeMillis GIVING start-time` bare.
- **What actually happened:** Without `IMPORT java.lang.System`, the owner resolves to a
  missing lowercase class `system` → `NoClassDefFoundError: system`.
- **Ergonomics: 4/10.** The runtime error (`NoClassDefFoundError: system`, lowercased) is
  actively misleading — it looks like a classpath problem, not a missing-import problem.
  Java programmers expect `java.lang` for free.
- **Verdict:** **Spec is right, compiler is incomplete.** Auto-import `java.lang`; at
  minimum, resolve the casing so the diagnostic points at the real cause.

### #16 — Reserved-word collisions; §1.4 keyword list incomplete   🟦   ✅ FIXED — 2026-06-06, verified by `KeywordSpecSyncTest` (runs in CI via `./gradlew test`). §1.4 regenerated from `Lexer.KEYWORDS` (the single source of truth): **75 reserved words that were missing** (ASYNC, AWAIT, CONFIG, LABEL, MATCH, MODULE, OTHERWISE, VALIDATE, VARIANT, WHEN, all `END-*`, HTTP/NoSQL/test words, log levels, …) added, and the bogus `COBALT` (no such keyword) removed. The new drift-guard test fails the build if §1.4 ever diverges from the lexer table — missing *or* extra — and prints a paste-ready canonical 5-column block, so the list can never silently drift again. **Bonus (found via the docs-in-CI gate, below):** the spec's flagship §15 full program used `record` as a variable — a reserved word — so it never compiled; fixed to `inv-record`, plus a multi-line `DISPLAY` continuation that the parser rejects was joined to one line.
- **I expected:** the §1.4 keyword list to be the complete set of names I must avoid.
- **What actually happened:** `VALIDATE`, `CONFIG`, `LABEL` are reserved by the lexer but
  absent from §1.4; `UUID` is listed but barely usable. Using any reserved word as a
  `PROGRAM`/variable name fails (`Expected program name (got 'VALIDATE')`).
- **Ergonomics: 4/10.** The keyword list is the *contract* for what names are safe. An
  incomplete list means the contract lies, and you only learn a word is reserved by tripping
  over it. Errors are clear once hit, but the list should have prevented the trip.
- **Verdict:** **Spec is wrong (incomplete); compiler is the source of truth.** Generate the
  §1.4 list from the lexer's token table so it cannot drift.

### #17 — `{` in any string literal is always interpolation; no escape   🟦   ✅ FIXED — 2026-06-06, verified by `JvmIntegrationTest."escaped braces are literal in string"`. Added `\{` / `\}` escapes to the string scanner (alongside the existing `\n`/`\t`/`\\`/`\"`), so JSON literals (`"\{\"id\":7\}"`) and regex `{n,m}` quantifiers survive in an interpolating string. Backward-compatible — bare `{` still starts interpolation. Spec §17.1 updated
- **I expected (spec §17.1):** interpolation, with *some* way to write a literal brace.
- **What actually happened:** Every `{` starts interpolation. No escape exists. So a JSON
  literal (`"{""id"":7}"`) and a regex quantifier (`"[A-Z0-9]{8,20}"`) both fail with
  `Expected '}' to close interpolation`.
- **Ergonomics: 2/10.** This silently amputates two extremely common real-world strings —
  JSON payloads and regexes with `{n,m}` quantifiers — in a language that *ships a JSON
  feature and a `MUST MATCH` regex feature*. The two headline features collide with the
  string syntax and the spec never warns you. There is no escape hatch documented or
  implemented.
- **Verdict:** **Both wrong.** The spec must define an escape (`\{` or `{{`), and the
  compiler must implement it. Until then, the security example in ANALYSIS.md §3.9
  (`MUST MATCH "[A-Z0-9]{8,20}"`) is itself un-compilable — see Part 3.

### #19 — Uninitialized `DATE` defaults to null, not "current date"   🟦   ✅ FIXED — 2026-06-06, verified by `TypeCheckerTest."uninitialized DATE warns W019"` + `"initialized DATE does not warn W019"`. Chose **remove the auto-default** (the "current date" promise was COBOL hidden state, against §1.7; the value was actually null). Compiler now emits declaration-site warning `W019` for any uninitialized `DATE`/`TIME`/`DATETIME` — a visible compile-time signal instead of a silent runtime NPE — while keeping the declare-then-MOVE idiom compiling (warning, not error). Spec §6 default table corrected
- **I expected (spec §6 default table):** uninitialized `DATE` → "Current date at program
  start".
- **What actually happened:** It is null; first use throws `NullPointerException`.
- **Ergonomics: 2/10.** A documented default that is actually a null landmine. The NPE has
  no field name and no hint that a "default" was supposed to apply. A developer trusting the
  default table ships a program that crashes on first run.
- **Verdict:** **Spec is right (or the spec is wrong) — pick one, but a documented default
  that is silently null is the worst case.** Either initialize `DATE` to today as the table
  promises, or delete that row and force explicit initialization with a clear "field is
  uninitialized" error.

### #22 — UUID expressions unimplemented   (roadmap, honestly flagged)   ✅ FIXED — 2026-06-06, verified by `JvmIntegrationTest."UUID generate compare and display"` + `"UUID nil equals nil"`. `UUID-GENERATE`/`UUID-NIL` codegen + the `Ljava/util/UUID;` type-slot entries were already present; the real crash was `<>`/`=` on two UUIDs falling through to `LCMP` on object refs (invalid bytecode → frame crash). Fix: EQ/NEQ now uses `Object.equals` for *all* JVM reference types (was String-only) via new `isJvmReference`. Spec §17.15 UUID should move 🔲 Roadmap → implemented
- **I expected:** spec §17.15 already marks UUID 🔲 Roadmap, so this is fair.
- **What actually happened:** Type declares; `UUID-GENERATE`/`UUID-NIL`/`TEXT(uuid)` all
  missing. Matches the stated status.
- **Ergonomics: 7/10.** This is how a gap *should* feel: the spec told the truth, the
  failure matched the label. No deception. The only ding is that the type is declarable,
  which slightly implies usability.
- **Verdict:** **Spec and compiler agree.** Model for how every other gap should have been
  labelled.

### #23 — `ADD <record-buffer> TO list` appends a reference, not a copy   🟧   ✅ FIXED — 2026-06-06, verified by `JvmIntegrationTest."ADD record buffer to list snapshots the value"` (+ CLI: buffer reused for two appends → list holds `apple 1` then `banana 2`, not `banana 2` twice). Each record class now gets a synthetic `public <Record> copy()` shallow-clone method (new instance, fields copied across); `ADD <record> TO <list>` calls `copy()` before `List.add`, so the append snapshots the buffer instead of aliasing it. **Adjacent, unverified (logged, not in scope):** the same aliasing applies to `PUT <record> TO <map>` and `MOVE <record> TO <record>`; `copy()` is reusable there when those are addressed. Variant-typed list elements are also mutable.
- **How found:** The marquee SUM probe reused one `one-sale` buffer (`MOVE … TO one-sale` then
  `ADD one-sale TO sales`, ×3). All three list entries ended up pointing at the *same* object,
  so after the last `MOVE` every element read as Gizmo/75/unpaid → `SUM` returned 225.00, not 175.00.
- **What it is:** `ADD record TO list` does `List.add(ref)` with no copy. COBOL working-storage
  idiom (mutate one record buffer, append repeatedly) silently produces N aliases of the final state.
- **Why it matters:** Value semantics. A list of records built from a reused buffer is a very common
  pattern; aliasing gives wrong results with no error. Likely needs a shallow copy on `ADD record TO list`.
- **Status:** Not part of #13 (which was pipeline codegen + the parser greediness). Logged separately so
  the #13 SUM fix is verified with distinct record variables. See fix plan cross-cutting.

---

## Part 2 — Aggregate ergonomics

Mean score across the 22 challenges: **≈ 3.2 / 10.**

| Band | Count | Challenges |
|------|-------|-----------|
| 0–2 (hostile) | 9 | #6, #7, #8, #9, #10, #13, #12, #17, #19, #3 |
| 3–4 (broken/unhelpful) | 6 | #11, #2, #5, #1, #14, #16 |
| 5–6 (works after deviation) | 6 | #4, #15, #18, #20, #21, #22-adjacent |
| 7–10 (good) | 1 | #22 |

Patterns that hurt most, ranked by damage to a real developer:

1. **Type-checker passes, JVM rejects at load (#7, #8, #9, #10, #11, #13).** Six features
   look correct, ship "green", and detonate at class load with operand-stack errors that
   are meaningless to the target audience. This is the most dangerous category because the
   developer's own tooling told them they were right. **A type system that lets `BigDecimal`
   negation, decimal/long mixing, and list-as-scalar through is not type-checking the
   things that actually break.** The gap between "type-checks" and "verifies" is where trust
   dies.
2. **The readability thesis is the most-broken part (#5, #9, #2, #18, #21).** Every place
   the spec leans on English-prose syntax to prove "a business manager can read this," the
   compiler instead wants C-style calls. The language that survives in the compiler is
   "Kotlin with COBOL keywords," not the readable-business-spec language ANALYSIS.md sells.
3. **Documented features that are impossible, not merely buggy (#3, #12, #17-for-JSON/regex,
   #19).** Type aliases *cannot* be declared. Maps *cannot* be populated. Literal braces
   *cannot* be written. A documented `DATE` default *is* a null crash. These are not "rough
   edges" — they are features that exist only on paper.
4. **Compiler crashes with no diagnostic (#6).** The single worst data point. The headline
   condition example throws an internal `ArrayIndexOutOfBoundsException`.

The encouraging half: the *implemented* core (records, single-condition 88-levels,
`COMPUTE` arithmetic, control flow, expression-call procedures, call-form string/numeric
functions, `FILTER`/`SORT`/`TAKE`, `TRY`/`RAISE`, `LOG`, `VALIDATE`, `CONFIG`,
`CONCURRENT`, `DISPLAY JSON`, `VARIANT`+`MATCH`, interop) genuinely compiles and runs. The
problem is not that Kobol does nothing — it is that **the spec describes a different, more
polished language than the one that exists, and gives the developer no way to tell which
sentences are real.**

---

## Part 3 — Hostile review of ANALYSIS.md

Reviewed as an outsider evaluating whether to adopt Kobol. No benefit of the doubt.

### 3.1 The document grades its own homework, and the grades are wrong
ANALYSIS.md is littered with **✅ Implemented** / **✅ Done** badges. Several mark features
that this tutorial proved do not work as documented:

- **§3.6 Pipeline / Stream Operations** shows `... FILTER WHERE NOT paid TRANSFORM TO amount
  SUM` as the proof of modern collections. **It does not compile (challenge #13).** The
  marquee example of an advertised feature `VerifyError`s.
- **§3.9 Security Primitives ✅ Implemented** shows `VALIDATE account-id: MUST MATCH
  "[A-Z0-9]{8,20}"`. That string **cannot be lexed** because `{8,20}` is parsed as
  interpolation (challenge #17). The flagship security example in a section claiming
  "implemented" is itself un-compilable as written. The same section shows
  `ENCRYPT(...)`/`DECRYPT(...)`, `TEXT SENSITIVE ENCRYPTED USING AES-256-GCM`, file-level
  `OPEN ... ENCRYPTED`, and JDBC parameterised-query bridges — **none of which the tutorial
  could exercise**, and none of which carry a roadmap caveat. They are presented as shipped.
- **§3.11 Structured Logging ✅ Implemented** — the key-value form (`LOG INFO "..." WITH
  invoice-id : ..., amount : ...`) was only partially validated; the basic form works, the
  structured-block form was not confirmed runnable in this pass.
- **§7 capability matrix** marks "Built-in security primitives ✅ Done" and "Encryption at
  field/file level ✅ Done". Encryption was **never demonstrated runnable anywhere in this
  exercise**; there is no lesson that compiles an `ENCRYPT`/`DECRYPT` round-trip. A ✅ Done
  on an undemonstrated, crypto-sensitive feature is the most dangerous claim in the
  document — security features that "work in the doc" are how real breaches happen.

**Outsider's conclusion:** the ✅/🔲 badges are not trustworthy. At least three "✅
Implemented/Done" claims are contradicted by their own example code failing to compile.
Once a reader catches one ✅ that is false, every other ✅ becomes suspect — including the
ones that are actually true. The badge system actively destroys the document's credibility.

### 3.2 Examples are aspirational, not tested
Every code block in ANALYSIS.md reads as if copied from a finished language. None appears to
have been run through the compiler — if it had, #6/#13/#17 would have been caught before
publication. **A design doc whose code samples do not compile is a liability**: it is the
first thing a prospective adopter reads, and it teaches them syntax the tool rejects. The
spec and this analysis doc have the same disease: prose describing an idealized Kobol.

### 3.3 Self-congratulation without evidence
The document spends §1, §5, §6, §7, §8, §9 arguing *why Kobol should win* (COBOL is trapped,
Java endures, here is our quadrant) — competitive positioning, salary statistics, TIOBE
ranks. That is a pitch deck, not an engineering analysis. **What is missing is any honest
ledger of what does not yet work.** There is no "Known Limitations," no "Spec vs.
Implementation" section, no bug list. The one place gaps appear (🔲 Roadmap badges) is
exactly where some of them are *miscategorised as done*. An outsider reads confident
marketing and finds, on first contact, a compiler that crashes on the §4.3 condition
example. That gap between tone and reality is the fastest way to lose a technical evaluator.

### 3.4 Specific unsupported or overstated claims
- **"SQL injection is impossible by construction" (§3.9).** Strong, absolute, security-
  critical claim. There is no demonstrated `CALL java.sql.*` parameterised bridge in the
  tutorial, no test cited, no mechanism shown beyond a sentence. An absolute security
  guarantee with zero runnable evidence is a red flag, not a feature.
- **"Config values are validated at startup. Missing required ENV variables produce a clear
  error" (§3.13).** `CONFIG` compiles (lesson 16) but the "clear error on missing required
  ENV" path was not exercised — the claim of *clarity* is unverified.
- **"< 50 ms startup" GraalVM native launcher (§3.16).** The launcher is explicitly *not
  built* ("remaining work"), yet a precise performance number is quoted for it. You cannot
  benchmark a binary that does not exist.
- **Type table lists `TIME`, `DATETIME`, `SET OF T` (§4)** with JVM backings as if usable.
  None was demonstrated; `SMALLINT` from the same table is outright broken (#8). The table
  presents broken and unverified types side by side with working ones, undifferentiated.
- **"Backward compatibility ✅ / Syntax stability post v1.0" (§6).** The language is
  `0.1.0-dev` and the spec already disagrees with the compiler on ~21 surfaces. Promising
  post-v1.0 stability while pre-v1.0 spec and compiler are this far apart is premature.

### 3.5 What the document never asks
The hardest outsider question — **"if I sit down and type the examples from your own docs,
what happens?"** — is never addressed. This tutorial answered it empirically: **you hit an
error on nearly every feature, and one of them crashes your compiler.** ANALYSIS.md has no
mechanism (no CI gate, no doctest, no "examples are tested" statement) ensuring its code
samples stay true. Until every code block in both ANALYSIS.md and LANGUAGE_SPEC.md is
extracted and run by the build, the docs will keep drifting ahead of the compiler, and
every new reader will repeat the researcher's failed premise.

### 3.6 What ANALYSIS.md genuinely gets right (credit where due)
- The **diagnosis of COBOL's trap** (§5) and the **"preserve correctness, drop the
  punch-card baggage" thesis** (§1–§2) are sound and well-argued. The *motivation* is real.
- **Exact-decimal-by-default** (§1.3) is the correct core bet — and it mostly works in the
  compiler (`COMPUTE` on money is fine).
- The **non-goals section** (§9) is the most honest part of the document: it draws clear
  scope lines (no mainframe, no full web framework, API tier not presentation tier). More of
  the document should be written in that voice.

### 3.7 The fix ANALYSIS.md needs
1. **Demote every ✅ that is not backed by a runnable, tested example to ⚠️ Partial or 🔲
   Roadmap.** Specifically: pipelines-with-reducers, the security regex/encryption examples,
   and field/file encryption.
2. **Add a "Spec vs. Implementation" section** linking to this tutorial's
   [challenges.md](challenges.md) so readers see the real state before they type.
3. **Make the docs executable.** Extract every fenced `kobol` block in ANALYSIS.md and
   LANGUAGE_SPEC.md and compile them in CI. Any block that does not compile is either fixed
   or marked. This single discipline would have caught #3, #6, #13, and #17 before a reader
   ever did.
4. **Replace performance/security absolutes with evidence or hedges.** "< 50 ms startup"
   becomes "target: < 50 ms (not yet measured; launcher pending)." "SQL injection impossible
   by construction" becomes a claim with a linked, runnable example or it comes out.

---

## Bottom line

Kobol's *idea* is defensible and its implemented core runs. But following the documentation
literally — the exact thing a new developer does on day one — fails ~21 of 22 times, scores
**≈ 3.2/10** on ergonomics, and includes a compiler crash, six type-check-passing
miscompiles, and four features that exist only on paper. ANALYSIS.md compounds this by
grading itself ✅ on features whose own example code does not compile. The highest-leverage
fix is not more features — it is **making the docs tell the truth**, ideally by compiling
every example in CI so the spec can never again describe a language that does not exist.
