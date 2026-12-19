# Kobol — Challenge Analysis v2 (post-fix re-validation)

After all 22 challenges in [challenge-analysis.md](challenge-analysis.md) were marked
`✅ FIXED`, the tutorial examples in [examples/](examples/) were **rewritten from the spec
again**, as an outsider would: take [LANGUAGE_SPEC.md](https://github.com/kobol-lang/kobol/blob/main/docs/LANGUAGE_SPEC.md) as
the source of truth, type the documented form, compile + run. The v1 workarounds were
removed and the spec-canonical syntax restored everywhere.

**Result: 21 / 21 lessons compile and run** (was 19 / 20). All v1 challenges are genuinely
fixed — negative money, OR/AND conditions, `MULTIPLY/DIVIDE … GIVING`, integer `**`,
`SQRT(int)`, the `SUM` pipeline terminal, `DEFINE TYPE … IS`, `MAP PUT/GET`, multi-line
struct literals, named `VARIANT` construction, the `\{ \}` brace escape, `DISPLAY JSON …
PRETTY` *parsing*, prose **string** ops, the `PROGRAM`-derived class name, `java.lang`
auto-import, and UUID expressions all now work as the spec describes.

This pass surfaced **10 new findings** (`#v1`–`#v10`) that the first pass did not reach —
mostly because the v1 examples worked *around* the feature entirely, so the spec form was
never typed. Toolchain: freshly built + installed `kobol 0.1.3`
(`./gradlew :compiler:installLocal`), installed jar newer than all source. Each finding
below is reproduced on that build.

Severity legend (same as v1): 🟥 compiler crash · 🟧 miscompile (type-checks, then
`VerifyError` at class load/run) · 🟨 parser rejects documented syntax · 🟦 behaviour /
diagnostic differs from spec.

Ergonomics rubric (0 = hostile … 10 = spec and compiler agree).

---

## Part 1 — Per-finding analysis

### #v1 — A bare `TODAY` initializer (`DATE = TODAY`) mis-compiles; `W019` even suggests it   🟧  ✅ FIXED — 2026-06-07
- **I expected (spec §6):** the default table note says *"Initialize temporal fields
  explicitly, e.g. `started : DATE = TODAY`."* So I wrote `a-date : DATE = TODAY`.
- **What actually happened:** compiles clean, then `VerifyError` in `<clinit>`:
  `Type 'java/lang/Object' … is not assignable to 'java/time/LocalDate'`. The `TODAY`
  builtin's result is `putstatic` into the `LocalDate` field with no cast. The call form
  `a-date : DATE = TODAY()` (with parens) works. Worse: the `W019` "uninitialized DATE"
  diagnostic literally suggests the broken bare form
  (`Initialize it explicitly (e.g. `D : DATE = TODAY`)`).
- **Ergonomics: 1/10.** The spec's own example and the compiler's own fix-it hint both point
  at a form that detonates at class load — a type-check-pass→`VerifyError` landmine, the
  exact category v1 called the most dangerous.
- **Verdict:** **Compiler is broken on two surfaces.** (a) A bare builtin used as a DATA
  initializer must be cast/boxed to the field type (or rejected at type-check). (b) The
  `W019` message must suggest `TODAY()`, the form that compiles. Spec §6 should also show
  `TODAY()`.
- **Repro:** `DATA: d : DATE = TODAY` + `DISPLAY d` → `<clinit>` `VerifyError`.
- **✅ FIXED — 2026-06-07.** A bare nullary builtin (`TODAY`, `NOW`, `UUID-GENERATE`,
  `UUID-NIL`) now lowers to the builtin call in both the type checker (`resolveRefType`) and
  codegen (`loadRef`), kept in lock-step by a shared `NULLARY_BUILTINS` set in the semantic
  layer — so `DATE = TODAY` yields a `LocalDate`, not a phantom `Object`-typed field load.
  A real local/field/constant of the same name still shadows it. The `W019` fix-it text now
  suggests `TODAY()` / `NOW()`. Verified by `JvmIntegrationTest."bare nullary builtin as a
  DATE field initializer (v1)"` (load+run) and lesson `01-data-types.kbl` (`= TODAY` →
  `2026-06-07`). The spec form was always right; the compiler now honours it.

### #v2 — Numeric builtins and `SPLIT` have no prose form; only `FUNC(args)`   🟨  ✅ FIXED — 2026-06-07
- **I expected (spec §11.2, §12):** the English-prose surface that is *the readability
  thesis* — `SQRT amount`, `ROUND amount TO 2`, `MAX a, b`, `MOD total BY divisor`,
  `POWER base BY exponent`, `SPLIT csv-line BY ","`.
- **What actually happened:** every prose numeric/SPLIT form is rejected at parse
  (`Expected expression, got 'ROUND'`; `Unexpected token '16'`; `Unexpected token 'CSV'`).
  Only the C-style call form parses: `ROUND(amount, 2)`, `SQRT(16)`, `MAX(a, b)`,
  `MOD(17, 5)`, `SPLIT(csv, ",")`.
- **Ergonomics: 4/10.** This is the *same* gap v1 logged as #5 — but #5 was fixed for
  **string** builtins only (`UPPERCASE x`, `SUBSTRING x FROM 1 FOR 10`, `FIND … IN …` work).
  The numeric and split builtins were left on the call form, so the spec now has prose
  examples in §11.2/§12 that don't parse while §11's string prose does. The inconsistency is
  worse than a uniform rule.
- **Verdict:** **Spec is right, compiler is incomplete.** Extend the `parseProseStringOp`
  lowering (the #5 fix) to the numeric builtins and `SPLIT`, or drop prose from §11.2/§12 so
  one rule holds. (Lessons 07, 08 use the call form and note this.)
- **✅ FIXED — 2026-06-07.** Added `parseProseNumericOp` alongside `parseProseStringOp` (the #5
  fix), extending the same readability surface to the numeric builtins and `SPLIT`:
  `ABS`/`SQRT`/`SIGN`/`FLOOR`/`CEIL x`, `ROUND x TO n [USING mode]` (the `USING` form lowers to
  the existing `ROUND-WITH-MODE` builtin), `TRUNCATE x TO n`, `MOD x BY y`, `POWER base BY
  exponent`, `MAX a, b` / `MIN a, b` (exactly two — they lower to a 2-arg `KobolMath` call), and
  `SPLIT text BY delim [LIMIT n]`. The `FUNC(args)` call form still parses (a following `(`
  defers to `parsePrimary`). The head operand of a keyword-delimited form parses as a full
  expression bounded by `TO`/`BY`/`,` (so the spec's `ROUND amount * rate TO 2` works); the unary
  forms keep the `LENGTH name + 1` precedence. The three rounding-mode `when`s were collapsed into
  one shared `parseRoundingMode` helper (priority 1 — no third copy). No codegen change: every
  form lowers to a `BuiltinCall` the emitter already handles. Verified by
  `JvmIntegrationTest."prose numeric builtin forms compile load and run (v2)"` and
  `"SPLIT prose form with list indexing (v2 plus v7)"` (load+run), 8 `ParserTest` cases, and
  lessons `07-strings.kbl` / `08-numeric.kbl` (prose forms, correct values:
  `ROUND 2.545 TO 2` → `2.55`, `MOD 17 BY 5` → `2`, `POWER 2 BY 8` → `256.0000`). Spec §11.2/§12
  were right; the compiler now implements them.

### #v3 — `MATCH` range patterns over `DECIMAL`/`MONEY` mis-compile   🟧  ✅ FIXED — 2026-06-07
- **I expected (spec §22.2):** `WHEN 1000 .. 9999.99:` on a `MONEY` subject — the spec's own
  range example is over `inv.amount`.
- **What actually happened:** `VerifyError` at run:
  `Type 'java/math/BigDecimal' … is not assignable to 'java/lang/String'` in `main`. The
  range bound comparison is emitted against a `String`, not a `BigDecimal`. **Integer
  range patterns work** (`WHEN 1 .. 99:` on an `INTEGER` runs correctly).
- **Ergonomics: 2/10.** Type-checks, then dies at load — and the broken type is `MONEY`, the
  language's flagship type and the spec's own example subject.
- **Verdict:** **Spec is right, compiler is broken** for decimal/money range bounds. The
  range comparison must use `BigDecimal.compareTo`, matching the integer path. (Lesson 21
  uses an integer range and notes this.)
- **✅ FIXED — 2026-06-07.** Added a `DECIMAL`/`MONEY` arm to the `RangePattern` codegen
  (`AsmEmitter.Control.kt`) that compares the bounds with `BigDecimal.compareTo` (the old
  `else` branch hard-coded `String.compareTo`). Bounds are widened via `emitDecimalArg`, so an
  `INTEGER` literal bound (`WHEN 1000 .. 9999.99`) coerces to `BigDecimal` first. Verified by
  `JvmIntegrationTest."MATCH range pattern over MONEY (v3)"` (load+run, `5000.00 → MEDIUM`) and
  lesson `21-match-patterns.kbl` (MONEY range restored). Spec was right; compiler now matches.

### #v4 — `DISPLAY JSON x PRETTY` runs but is not pretty   🟦  ✅ FIXED — 2026-06-07
- **I expected (spec §26):** `DISPLAY JSON invoice PRETTY` → indented multi-line JSON.
- **What actually happened:** parses and runs (v1 #20 fixed the parse), but emits the same
  single-line compact output as plain `DISPLAY JSON x`
  (`{"invoiceId":7,"amount":50.00}`). The `PRETTY` modifier is accepted and then ignored at
  codegen/runtime.
- **Ergonomics: 5/10.** No crash and no wrong data — you just silently don't get the
  formatting you asked for, which is misleading in the opposite direction from a hard error.
- **Verdict:** **Spec is right, compiler is incomplete.** Either route `DISPLAY_JSON_PRETTY`
  through Gson's `setPrettyPrinting()` or drop `PRETTY` from §26. (Lesson 18 shows both and
  notes the no-op.)
- **✅ FIXED — 2026-06-07.** Root cause was narrower than "PRETTY ignored": the parse, the
  `DISPLAY_JSON_PRETTY` lowering, and `KobolJson.toPrettyJson` all existed and the List/Map
  arms of `prettySerialize` already indented — but **records/objects** routed through the
  shared `serializeObject` reflection helper, which only ever emitted compact `{a:b,c:d}`. So a
  top-level record (the spec's `invoice` example) came out compact. Fixed by giving
  `serializeObject` an optional `pretty = (pad, next)` argument and, when present, emitting the
  same `{\n  "k": v,\n …\n}` shape the Map arm uses (the compact path is byte-for-byte
  unchanged) — one helper, both modes, no fork (priority 1/6). Verified by new
  `KobolJsonTest` (compact object stays single-line; pretty object/nested-object indent
  exactly; pretty ≠ compact for a record), a strengthened
  `JvmIntegrationTest."DISPLAY JSON PRETTY after expression"` (now asserts the indented
  `\n  "name": "widget"`, not just substring presence — the weak assertion is what let the
  no-op slip), and lesson `18-json.kbl` (record now prints multi-line indented; compact line
  and round-trip parse unchanged). Full suite green; tutorial 21/21.

### #v5 — `POWER(base, exponent)` builtin call form mis-compiles   🟧  ✅ FIXED — 2026-06-07
- **I expected (spec §12):** `POWER(2, 8)` → 256, the decimal exponentiation builtin.
- **What actually happened:** `VerifyError` at load **regardless of argument types**
  (`POWER(2,8)`, `POWER(2.0,8)`, `POWER(2.0,8.0)` all fail). Root cause:
  [`AsmEmitter.Expr.kt`](https://github.com/kobol-lang/kobol/blob/main/compiler/src/main/kotlin/org/kobol_lang/codegen/AsmEmitter.Expr.kt)
  emits the integer overload `KobolMath.power(JJ)J` for the `POWER` *builtin*, while the
  TypeChecker types `POWER` as `DECIMAL`   ([`TypeChecker.kt`](https://github.com/kobol-lang/kobol/blob/main/compiler/src/main/kotlin/org/kobol_lang/semantic/TypeChecker.kt)).
  The args/return are `BigDecimal` but the call is `(JJ)J` → operand-stack mismatch. The
  `**` *operator* path (`AsmEmitter.Expr.kt:297`, `KobolMath.power(BigDecimal, I)`) is
  correct — `2.0 ** 8.0` → `256.0000`.
- **Ergonomics: 2/10.** A listed builtin with **no working argument form** and no passing
  test (v1 #10 only tested `**`, never `POWER(...)`). Type-checks, dies at load.
- **Verdict:** **Spec is right, compiler is broken.** Route the `POWER` builtin through the
  same `BigDecimal` helper the `**` operator uses. (Lesson 08 uses `**` and notes this.)
- **✅ FIXED — 2026-06-07.** Extracted a shared `emitDecimalPow(mv)` helper
  (`intValueExact` + `KobolMath.power(BigDecimal, int)`) and routed BOTH the `**` operator and
  the `POWER` builtin through it (the builtin widens both args with `emitDecimalArg` first).
  The integer `power(JJ)J` overload no longer serves the `DECIMAL`-typed builtin. One lowering,
  no fork (priority 6). Verified by `JvmIntegrationTest."POWER builtin computes a decimal
  result (v5)"` (load+run, `POWER(2,8) → 256`) and lesson `08-numeric.kbl` (`POWER(2,8)` →
  `256.0000`, restored alongside `**`).

### #v6 — UUID→text: spec's `TEXT(uuid)` can't parse; the builtin is `UUID-TO-TEXT`   🟨  📄 SPEC-ONLY (doc corrected) — 2026-06-07
- **I expected (spec §17.15 table):** `TEXT(uuid-expr)` — *"Convert UUID to its hyphenated
  string representation."*
- **What actually happened:** `COMPUTE t = TEXT(transaction-id)` → `Expected expression, got
  'TEXT'` (`TEXT` is a type keyword, not callable). The working builtin is
  `UUID-TO-TEXT(uuid)` (present in the lexer/typechecker/codegen and used by tests).
- **Ergonomics: 4/10.** Discoverable, but the spec names a conversion that is
  *syntactically impossible*, and only source-diving reveals the real name.
- **Verdict:** **Spec is wrong.** §17.15 should document `UUID-TO-TEXT(uuid)` (the
  implemented builtin); the `TEXT(uuid-expr)` row is unusable. (Lesson 20 uses
  `UUID-TO-TEXT` and notes this.)
- **📄 SPEC-ONLY (doc corrected) — 2026-06-07.** §17.15 now documents
  `UUID-TO-TEXT(uuid-expr)` everywhere the unusable `TEXT(uuid-expr)` appeared — the
  `uuid-expr` grammar, the string-conversion example (`LET id-text =
  UUID-TO-TEXT(transaction-id)`), the built-in functions table, the type-rule line, and the
  JVM-mapping line (`→ java.util.UUID.toString()`). No compiler change — the spec row was the
  wrong one; the builtin always existed. Lesson `20-uuid.kbl` already used `UUID-TO-TEXT` and its
  note now records the correction (runs: `UUID-TO-TEXT(UUID-NIL())` →
  `00000000-0000-0000-0000-000000000000`).

### #v7 — `LIST` element indexing (`list[i]`) does not parse   🟨  ✅ FIXED — 2026-06-07
- **I expected (spec §11.2):** `LET first = fields[1]` / `LET second = fields[2]` — the
  spec's own `SPLIT` example reads elements back by index.
- **What actually happened:** `Unexpected token '['` anywhere an index follows a list
  expression — in `LET`, in `DISPLAY`, everywhere. There is no bracket-index operator.
- **Ergonomics: 3/10.** A list you can build and iterate but cannot subscript. The spec's
  marquee `SPLIT` snippet (`fields[1]`) is itself un-typable.
- **Verdict:** **Spec is right, compiler is incomplete.** Implement `expr '[' expr ']'`
  indexing (1-based per the spec examples) or remove subscripting from §11.2. (Lesson 07
  iterates with `FOR EACH` and notes this.)
- **✅ FIXED — 2026-06-07.** Implemented `expr '[' expr ']'`, 1-based per the spec. A new
  `IndexExpr` AST node, a postfix `[ … ]` parse in `parsePipelineOrPrimary` (binds tighter than a
  pipeline; chains like `grid[1][2]` loop naturally), a TypeChecker arm (the target must be a
  `LIST` → its element type; a non-list subject is `E032`, a non-`INTEGER` index is `E033`), and
  codegen (`emitIndex`) that subtracts 1 and calls `java.util.List.get`, then unboxes/casts the
  `Object` result to the element type through the **shared** `castFromObject` (the same helper the
  mock path uses — priority 1, so String/Long/BigDecimal/record elements all land typed).
  Verified by `JvmIntegrationTest."SPLIT prose form with list indexing (v2 plus v7)"` (TEXT
  elements: `parts[1]` → `GL`) and `"list indexing unboxes an INTEGER element (v7)"`
  (`nums[2]` → `20`, Long unbox), `ParserTest."list index parses to IndexExpr"`, and lesson
  `07-strings.kbl` (`parts[1..3]`). Out of scope for now: `expr[i].field` (index then field
  access) — §11.2's examples read scalar elements. Spec was right; the compiler now implements it.

### #v8 — `SIGN(decimal)` mis-compiles (int result not widened to long)   🟧  ✅ FIXED — 2026-06-07
- **I expected (spec §12):** `COMPUTE s = SIGN balance` → `-1`, `0`, or `1` (an `INTEGER`).
- **What actually happened:** `VerifyError` at load:
  `Type integer … is not assignable to long_2nd` on the `putstatic` into the `INTEGER`
  field. `SIGN` produces a Java `int` (`BigDecimal.signum()`); Kobol `INTEGER` is a JVM
  `long`; the missing `I2L` makes the store invalid. Same class as v1 #8 (`SMALLINT`), here
  on a builtin's *result*.
- **Ergonomics: 2/10.** Type-checks, dies at load; a documented numeric builtin is unusable.
- **Verdict:** **Spec is right, compiler is broken.** Emit `I2L` when an `int`-producing
  builtin (`SIGN`, and audit `SCALE OF`/`PRECISION OF`/`FIND`/`LENGTH` for the same) feeds a
  Kobol `INTEGER` slot. (Lesson 08 omits `SIGN` and notes this.)
- **✅ FIXED — 2026-06-07.** Fixed at the stdlib boundary rather than patching the store site:
  `KobolMath.sign` now returns `Long` (Kobol `INTEGER` *is* a JVM `long`), matching the
  `scaleOf`/`precisionOf` precedent — so the result drops into the `long` slot with no widening
  gap. Emitter descriptors updated to `(J)J` / `(BigDecimal)J`; the decimal arg is widened via
  `emitDecimalArg` (SMALLINT also works). Audited the other `int`-producing builtins: `SCALE
  OF`/`PRECISION OF` already return `J`; `LENGTH` does `I2L` in `loadRef`; `FIND` casts to long
  at its call sites — no other landmine. Verified by `JvmIntegrationTest."SIGN of a decimal
  yields an INTEGER (v8)"` (load+run, `SIGN(-8.50) → -1`), updated `KobolMathTest` (now expects
  `Long`, incl. a decimal case), and lesson `08-numeric.kbl` (`SIGN` restored).

### #v9 — `MATCH` guard clauses (`WHEN Type WITH cond …`) are rejected   🟨  ✅ FIXED — 2026-06-07
- **I expected (spec §22.4):** `WHEN Invoice WITH amount > 10000 AND NOT paid:` — guarded
  arms are a documented pattern kind.
- **What actually happened:** `Expected ':' after WHEN pattern (got '>')`. The parser accepts
  `WHEN Variant WITH field` (deconstruction, §22.3) but not a boolean guard expression after
  `WITH`.
- **Ergonomics: 4/10.** Clear error, but a whole documented §22.4 sub-feature is absent.
- **Verdict:** **Spec is ahead.** Either implement guard expressions after `WITH` or mark
  §22.4 as roadmap. (Lesson 21 notes this; v1's challenges.md already flagged guards as
  "⚠️ Partial", so this confirms rather than discovers.)
- **✅ FIXED — 2026-06-07.** Implemented `WHEN <Type> WITH <boolean>` end-to-end (and unified it
  with the existing `WHEN <pattern> IF <cond>` form). The `GuardPattern`/`TypePattern` AST and
  the guard type-check + codegen already existed but were unreachable from `WITH` and never run.
  Three layers: **(1) parser** — after `WITH`, a comma-separated identifier list terminated by
  `:`/`IF` stays a §22.3 deconstruction binding; anything else (a comparison, `NOT`, `AND`, a
  literal) is parsed as a §22.4 guard expression and wrapped in `GuardPattern`. **(2) field
  scoping** — in a guard over a record subject, bare field names (`amount`, `paid`) read the
  subject's fields. Reused the record-CONDITION machinery: generalised
  `rewriteFieldRefsToSelf` into a shared `rewriteBareFieldRefs(expr, fields, prefix)` (parser.ast)
  that prepends an arbitrary prefix — record conditions pass `["__self"]`, MATCH guards pass the
  subject's reference parts, so `amount` → `inv.amount` (priority 1, one rewriter). The case name
  is a static type assertion on the subject's sole record type (always true — records have no
  subtypes), so the inner check is skipped. **(3) one rewrite, shared** — the rewrite happens once
  in the TypeChecker, which stashes the resolved, already-typed guard in `resolvedGuards`
  (identity map); the emitter reuses that *same* node so the identity-keyed type cache hits.
  (The first cut rewrote independently in both phases → codegen's fresh `inv.amount` node missed
  the type cache → typed `Unknown` → the `MONEY > INTEGER` numeric branch was skipped → `LCMP` on
  a `BigDecimal` → `NegativeArraySizeException`/ASM frame error. Caught by the runnable test;
  fixed by sharing the node — exactly the "never run the bytecode" gap from Part 3.) Verified by
  `JvmIntegrationTest."MATCH guard clause over a record subject (v9)"` (load+run, the spec's
  `amount > 10000 AND NOT paid` → `escalate`) and `"…falls through to a later guard arm"`
  (small amount → `remind`), `TypeCheckerTest` (record guard clean + `E024` on a non-boolean
  `WITH`), 3 `ParserTest` cases (WITH-guard → `GuardPattern`, binding list still
  `VariantPattern`, `WITH NOT field` → guard), and lesson `21-match-patterns.kbl`
  (`guard match: escalate to review`). Limitation: field-scoped guards require the subject to be
  a plain reference (`MATCH inv:`); the case name must be the subject's record type. Full suite
  green; tutorial 21/21.

### #v10 — `WITH PRECISION <integer>` block rejected; presets also fail to close   ✅ FIXED
- **I expected (spec §12.4):** `WITH PRECISION 34 ROUNDING HALF-EVEN:` … `END-WITH`.
- **What actually happened:** an integer precision is rejected outright —
  `Expected precision name (DECIMAL32, DECIMAL64, DECIMAL128, UNLIMITED) (got '34')` — so the
  spec's literal-precision form is unusable. Switching to the named preset
  (`WITH PRECISION DECIMAL128:`) then fails at the block terminator
  (`Unexpected token 'END-WITH'`), so the block did not parse as a unit either.
- **Ergonomics: 3/10.** The spec's primary example (`WITH PRECISION 34`) cannot be typed,
  and the documented escape (presets) does not close cleanly in this minimal form.
- **Verdict:** **Spec is ahead / compiler partial.** v1's challenges.md already listed
  `WITH PRECISION` under "🔲 Roadmap"; this records that even the named-preset form is not
  yet a working block. No lesson exercises it.
- **✅ FIXED (2026-06-07).** Two independent gaps, both closed. (a) Parser `parseWithStatement`
  (Parser.Statements.kt:417) now accepts an `INTEGER_LIT` precision (`check(INTEGER_LIT) ->
  advance().value`) in addition to the four named presets, carrying the numeric text as
  `precisionName`; runtime `KobolMathContext.nameToContext`/`nameToContextWithRounding` parse a
  numeric `precisionName` → `MathContext(n[, rm])` (0 → `UNLIMITED`). (b) Lexer keyword map
  (Lexer.kt:443) gained `"END-WITH" → END_PRECISION`, so the spec §12.4 terminator now closes
  the block; `END-PRECISION` stays valid (alias, no regression — all existing tests use it). No
  new token type, no codegen change, `emitWithPrecision` untouched (priority 1/6: one parser
  branch + one runtime path + one lexer alias). The block's MathContext is applied to each
  intermediate divide/add/sub/mul via the existing `KobolMathContext.current()` lowering.
- **This was the first end-to-end test of `WITH PRECISION`.** Like #v9's guard codegen, the
  emit path had type-check/codegen coverage but had never been *loaded and run* — so the
  feature's actual arithmetic effect was unverified until now. The new integration tests prove
  it: `WITH PRECISION 5 ROUNDING HALF-UP` makes `10.0 / 3 = 3.3333` (5 sig digits), versus the
  dividend-scale `3.3` with no block active.
- **Verified:** new `ParserTest` (`precisionName == "34"`, `roundingMode == "HALF-EVEN"`,
  `END-WITH` closes), `TypeCheckerTest` (integer precision + `END-WITH` clean), 2
  `JvmIntegrationTest` load+run (`PRECISION 5` → `3.3333`; `DECIMAL128` + `END-WITH` →
  `3.333333333333333`), spec §1.4 keyword list re-synced for `KeywordSpecSyncTest`. Lesson 08
  now runs a `WITH PRECISION 5` block (output `10.0/3 @ prec 5 : 3.3333000000`). Full suite
  green (434 compiler tests + stdlib, 0 failures); tutorial 21/21.
- **⚠ Separate pre-existing bug found while testing — see #v11.** `COMPUTE q = 10 / 3` where
  *both* operands are integer literals and the target is `DECIMAL` mis-compiles to a
  `VerifyError` regardless of any `WITH PRECISION` block. It is unrelated to #v10 (reproduces
  with a plain `COMPUTE`), so it is logged as its own finding and the #v10 tests deliberately
  use a `DECIMAL` dividend (`a : DECIMAL = 10.0`) to exercise the precision path cleanly.

### #v11 — integer-literal `/` integer-literal into a `DECIMAL` target mis-compiles   ✅ FIXED (2026-06-07)
- **I expected:** `COMPUTE q = 10 / 3` (target `q : DECIMAL`) to compile and run — either as an
  exact/divide-to-target-scale decimal, matching how `a / 3` works when `a` is `DECIMAL`.
- **What actually happened:** `java.lang.VerifyError: Bad type on operand stack … Type
  long_2nd … is not assignable to 'java/math/BigDecimal'`. The class fails the bytecode
  verifier at load, before any output. Reproduces with a *bare* `COMPUTE` (no `WITH PRECISION`):
  ```kobol
  DATA:
    q : DECIMAL(20,10) = 0.0
  PROCEDURE Main:
    COMPUTE q = 10 / 3      -- both operands integer literals → VerifyError
  ```
  With a `DECIMAL` dividend (`a : DECIMAL = 10.0`, `COMPUTE q = a / 3`) it compiles and runs
  (`3.3`), so the trigger is *both operands being non-decimal* while the result is consumed as
  `DECIMAL`. Root: in `emitBinaryExpr` (AsmEmitter.Expr.kt:299) the `numeric` (BigDecimal) path
  is selected only when an *operand* is `Money`/`Decimal`; with two `INTEGER` operands it takes
  the integer `LDIV` path, but the surrounding COMPUTE/assignment still expects a `BigDecimal`
  divide-with-rounding — the two halves disagree and emit a frame where a `long` sits where a
  `BigDecimal` is required. Same family as v1's and v2's type-check-pass→`VerifyError` class
  (the result type isn't honoured at the operator boundary when operands are narrower).
- **Verdict:** **Genuine miscompile, pre-existing.** Now next P0.
- **✅ FIX (2026-06-07):** made `emitBinaryExpr` honor the *result/contextual* type, mirroring
  `emitArith` which already keys decimal-vs-long off the destination type (#9) — `emitBinaryExpr`
  was the lone arithmetic site keying off operand types only. One shared decision, reuses the
  existing `emitBigDecimalOp` unchanged (priority 1/6):
  1. `emitBinaryExpr` gained optional `contextType: KobolType? = null` (AsmEmitter.Expr.kt). When
     `contextType` is `Decimal`/`Money` AND the op is arithmetic (`+ - * / **`) AND both operands
     `isNumeric()`, it takes the BigDecimal path; `coerceToDecimalIfNeeded` already widens each
     `INTEGER`/`SMALLINT` operand → `BigDecimal`.
  2. New shared helper `emitExprForTarget(ctx, expr, targetType)` (AsmEmitter.Statements.kt) —
     routes a `BinaryExpr` through `emitBinaryExpr(contextType=targetType)`; else `emitExpr` +
     result coercion. `emitCompute` resolves the target field type (`resolveRefFinalType`) and
     uses it for the existing-local, data-section, and dotted-target branches (the bare `LET`
     new-local branch keeps inferring its type from the expression — no target context).
  3. `emitExpr`'s dispatch stays `emitBinaryExpr(ctx, expr)` (contextType defaults null) → **zero
     behavior change** for every non-target-typed call site (priority 7, no regression).
  - **Semantics (spec §12):** `/` uses the shared decimal path → spec's HALF-EVEN default applies.
    Division keeps the *dividend's* scale (same rule as decimal operands, #v10): so `10 / 3`
    (literal scale 0) → `3.00`, `7 / 2` → `4.00` (HALF-EVEN at scale 0, *not* integer-truncated 3);
    a `DECIMAL` *variable* dividend already carries the field scale → real fractions (`a=10.0` →
    `3.3`). `+ - *` are exact BigDecimal (`10+3`→`13.00`, `7*6`→`42.00`). Fractional quotients from
    bare integer literals need a decimal literal (`10.0 / 3`) or `WITH PRECISION` — the same knob
    as everywhere else. NOT divide-to-target-scale (that would diverge from existing
    decimal-operand division → regression).
  - **Verified:** 5 new `JvmIntegrationTest` load+run tests (the bug was a load-time `VerifyError`,
    so load+run is the proof): int `/`→`3.00`; the `7/2`→`4.00` HALF-EVEN discriminator (vs integer
    truncate 3); int `+`/`*` exact into DECIMAL and MONEY; int `**` into DECIMAL (`256.00`); and a
    regression guard that a DECIMAL-*variable* dividend still keeps its scale (`3.3`). Full suite
    green (compiler + stdlib, 0 fail); tutorial 21/21; lesson 08 now runs `7 / 2 (decimal) : 4.00`
    and `10 + 3 (decimal) : 13.00`. No spec edit (spec §12 was right).

---

## Part 2 — Aggregate

| Band | Count | Findings | Status |
|------|-------|----------|--------|
| 🟧 miscompile (type-check → `VerifyError`) | 5 | #v1, #v3, #v5, #v8, #v11 | ✅ ALL FIXED — 2026-06-07 (#v11 found via #v10, fixed same day) |
| 🟨 parser rejects documented syntax | 5 | #v2, #v6, #v7, #v9, #v10 | ✅ #v2, #v7, #v9, #v10 FIXED · 📄 #v6 spec corrected — 2026-06-07 |
| 🟦 behaviour/diagnostic differs | 1 | #v4 | ✅ FIXED — 2026-06-07 |

**P1 complete (2026-06-07):** the prose / surface gaps are closed. The numeric builtins and
`SPLIT` now have the same English-prose surface the string builtins got in v1 #5
(`parseProseNumericOp`, #v2); `LIST` elements are readable by 1-based `[i]` index (`IndexExpr` +
`emitIndex` reusing the shared `castFromObject`, #v7); and the spec's `TEXT(uuid)` row is
corrected to the implemented `UUID-TO-TEXT` (#v6, doc-only). Verified end-to-end (compile **and
load AND run**) by new `JvmIntegrationTest` cases + 9 `ParserTest` cases, and lessons 07/08 use
the prose + indexing forms with correct values. Remaining: #v4/#v9/#v10 (P2). Full suite green;
tutorial 21/21.

**P0 complete (2026-06-07):** all four type-check-pass→`VerifyError` miscompiles are fixed and
verified end-to-end (compile **and load AND run**). The shared root — type-driven codegen not
honouring the assigned type at the builtin call boundary / field-init site — was closed with
shared lowerings (`emitDecimalPow`, `emitDecimalArg` on range bounds, `NULLARY_BUILTINS`,
`KobolMath.sign : Long`) rather than four spot-patches (priority 6). Regression coverage now
**runs** the bytecode (`JvmIntegrationTest`), which is exactly what would have caught all four
(Part 3, action 1). Full suite: 412 compiler tests + stdlib, 0 failures; tutorial 21/21
compile+load+run.

Mean ergonomics ≈ **3.1 / 10** for the *newly-surfaced* surfaces — but note the denominator
shrank dramatically: the implemented core that v1 measured at ≈3.2/10 across 22 challenges
now works as written, so the *whole-language* picture is far better than this slice suggests.

Patterns, ranked by damage:

1. **The type-check-pass→`VerifyError` class is not extinct (#v1, #v3, #v5, #v8).** Four new
   members of v1's most-dangerous category. The common thread is **type-driven codegen that
   doesn't honour the type it was given**: a builtin typed `DECIMAL` emitted with a `long`
   call (#v5), an `int` result stored into a `long` slot without `I2L` (#v8), a `BigDecimal`
   compared as a `String` (#v3), an `Object` stored into a `LocalDate` field (#v1). A
   bytecode-verifier gate in CI (compile **and load** every example) would catch all four —
   the existing `SpecExamplesCompileTest` compiles but does not run them.
2. **The readability thesis is still half-applied (#v2, #v6, #v7).** v1 #5 added prose for
   *string* builtins; numeric builtins, `SPLIT`, list indexing, and the UUID→text conversion
   were left on call/keyword forms the spec doesn't show. Every place the spec leans on prose
   to prove "a business manager can read this," the numeric/collection half still wants the
   C-style form.
3. **Spec rows that are syntactically impossible (#v6, #v7, #v10).** `TEXT(uuid)`,
   `fields[1]`, and `WITH PRECISION 34` are written in the spec but cannot be typed — the
   same "feature exists only on paper" failure mode v1 called out, now in narrower corners.

The encouraging half: the headline fixes are real and verified end-to-end by the rewritten
lessons (21/21 run). The remaining gaps are concentrated in **builtin call-boundary codegen**
and the **un-prose-ified numeric/collection surface**, not in the language core.

---

## Part 3 — Recommended next actions

1. **Make the docs-in-CI gate also *run* each example** (not just compile). #v1/#v3/#v5/#v8
   pass `SpecExamplesCompileTest` today and only fail at class load. Add a JVM load+run step.
2. **One shared int→decimal / int→long coercion at every builtin call boundary.** #v5 and
   #v8 are the same omission v1 fixed for #9/#11 — apply the rule generally
   (`emitDecimalArg` / a matching `widenIntResult`) instead of per-builtin.
3. **Finish the prose surface or drop it (#v2, #v6, #v7).** Extend the #5 prose lowering to
   numeric builtins + `SPLIT`, add `[]` indexing, and fix the §17.15 UUID→text row — or make
   §11.2/§12/§17.15 show only the forms that parse.
4. **Fix the `W019` fix-it text (#v1)** to suggest `TODAY()`, and decide §6's example form.

## Part 4 — Fix governance (carried from `CHALLENGE_FIX_PLAN.md`)

The same governing rules that drove the v1 fixes apply to closing `#v1`–`#v10`. Reproduced
here verbatim so this document is self-contained.

### Governing priorities (STRICT — reorient against these at every step)

These are the decision lens for every fix. When two designs compete, the higher
priority wins. Re-read this list **before** starting a fix and **before** closing it.

0. **`/caveman` always active (standing rule, bookends every step).** Confirm `/caveman`
   mode is enabled at the START and END of every step. Not a tie-break item — a
   non-negotiable communication mode that must never lapse. If unsure whether it is on,
   re-enable it. Applies to all chat output; code/commits/spec text stay normal prose.
1. **Kotlin best practices — modular, maintainable code.** Idiomatic Kotlin. Small
   focused functions, sealed types over flag soup, no copy-paste between transpiler
   and ASM emitter — share the lowering. A fix that adds a special-case branch where
   a shared helper belongs is rejected.
2. **English-like syntax.** Prefer the prose form the spec sells. When restoring a
   feature, restore the readable surface (`DIVIDE x BY y GIVING z`), not just a
   C-style escape hatch.
3. **Developer ergonomics.** No type-check-pass→load-time crash. Errors name the
   file/line/cause and suggest the fix. A documented feature either works or is
   removed from docs — never a silent landmine.
4. **Large-precision fixed-point decimal.** `BigDecimal` correctness is
   non-negotiable. Never narrow silently, never `ineg`/float a decimal, never lose
   scale. Widen only the safe direction (int→decimal).
5. **Big-O awareness.** No accidental O(n²) (e.g. list-rebuild per pipeline stage,
   re-scan per lookup). Pipeline stages stay single-pass/lazy where possible; MAP
   ops O(1); SUM one pass. Note the complexity in the fix if non-obvious.
6. **Composable.** Features combine without special cases — a pipeline terminal
   works after any stage; a coercion works at any call boundary; an escape works in
   any string. Fix the general rule, not the one reported case.
7. **No regression.** 365 tests stay green. Every fix ships with a new test AND a
   re-run of the full suite. Additive grammar/lexer changes must keep old forms valid.

**Tie-break order is the numbering above.** Example: a faster design (5) that forces
a non-composable special case (6) loses only if it also hurts a higher item; between
6 and 7, never trade a regression for composability — find a design that keeps both.

### Per-fix workflow (follow for EVERY item)

1. **Reorient.** Confirm `/caveman` is active (P0). Re-read Governing Priorities. State
   which priorities this fix serves and which it risks.
2. **Pre-doc.** Before coding, in `challenge-analysis-v2.md` mark the item
   `🔧 IN PROGRESS — <date>` (no other claim). Do NOT pre-mark spec as done.
3. **Implement.** Smallest change honoring priorities 1–7. Prefer shared lowering over
   duplicated branches (transpiler + ASM).
4. **Verify.** New regression test + `./gradlew test` (full suite, 0 failures) +
   runnable example (or probe fixture) compiles AND runs with expected output.
5. **Post-doc — honest close.** Only after verify passes:
   - `challenge-analysis-v2.md`: change the item to `✅ FIXED — <date>, verified by <test/example>`. If partial, write `⚠️ PARTIAL — <what works> / <what doesn't>`. Keep the original symptom text; append the status — do not rewrite history.
   - `LANGUAGE_SPEC.md`: update only the section the fix touches, to match real behavior. If spec was the wrong one (e.g. #v6 UUID→text), correct the spec text.
   - Confirm `/caveman` still active (P0 bookend) before reporting the close.
6. **Honesty rules (hard):**
   - No ✅ without a passing test + runnable example. Unverified = `⚠️` or leave open.
   - No false self-congratulation, no "fully implemented" prose. State exactly what runs.
   - If a fix reveals a new bug, log it as a new row — don't bury it.
   - `--version` is not evidence; never cite it as proof of a build.

### Status legend

`⬜ TODO` · `🔧 IN PROGRESS` · `⚠️ PARTIAL` · `✅ FIXED (test + example verified)` · `📄 SPEC-ONLY (doc corrected)`

All findings `#v1`–`#v10` started `⬜ TODO`. **P0 — `#v1`, `#v3`, `#v5`, `#v8` —** are
`✅ FIXED — 2026-06-07` (test + runnable example verified). **P1 — `#v2`, `#v7` —** are now
`✅ FIXED — 2026-06-07` and **`#v6`** is `📄 SPEC-ONLY (doc corrected) — 2026-06-07`. The
remaining three (`#v4`, `#v9`, `#v10`) stay `⬜ TODO` under P2. Status is updated inline with each
finding above.

### Ordering principle

**Foundation bugs first, then surface depth.** The JVM moat = exact `BigDecimal` and
type-faithful codegen. The four type-check-pass→`VerifyError` miscompiles (#v1, #v3, #v5,
#v8) break exactly that — they emit bytecode that contradicts the type the checker assigned
(`Object`→`LocalDate`, `BigDecimal` compared as `String`, `DECIMAL` builtin called as
`(JJ)J`, `int` stored into a `long` slot). They share one root — the call-boundary
coercion/widening layer — so fix them as one pass, not four spot-patches (priority 6,
composable). Do that before the prose surface.

Phase gates for the v2 backlog:

- **P0 — foundation miscompiles (#v1, #v3, #v5, #v8).** Trust-killers; one shared
  coercion/widening + cast layer at the builtin call boundary and field-init site.
- **P1 — prose / surface gaps (#v2, #v6, #v7).** Extend the #5 prose lowering to numeric
  builtins + `SPLIT`, add `[]` indexing, correct the §17.15 UUID→text row.
- **P2 — partial / roadmap (#v4, #v9, #v10).** `PRETTY` codegen, `MATCH` guards, `WITH
  PRECISION` blocks — implement or demote in the spec.

Each fix needs a regression test + a runnable tutorial lesson (or probe) that **compiles AND
loads AND runs** before close — the load+run step is what would have caught all four P0
miscompiles (Part 3, action 1).

---

## Bottom line

The 22 v1 challenges are genuinely fixed — typing the spec now yields 21/21 runnable
lessons, a real turnaround from v1's "fails ~21 of 22 times." Of the 10 v2 findings, **seven are
now closed and verified end-to-end** (2026-06-07): the four builtin-call-boundary miscompiles
(#v1/#v3/#v5/#v8, the dangerous type-check-pass→`VerifyError` class) as one shared-lowering pass
(P0), and the prose / surface gaps (#v2 numeric+`SPLIT` prose, #v7 `[]` indexing, #v6 the
`UUID-TO-TEXT` spec row) as P1. The residue is three partial/roadmap items (#v4 `PRETTY` no-op,
#v9 `MATCH` guards, #v10 `WITH PRECISION` blocks, P2). None blocks the core; the readability
surface the spec sells now parses for numeric, string, and collection builtins alike.
