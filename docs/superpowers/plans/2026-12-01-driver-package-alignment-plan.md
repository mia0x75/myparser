# Driver Package Alignment Implementation Plan

> **For agentic workers:** Use executing-plans inline under the already approved execution method. Track each step below and Task 1 in its SDD ledger.

**Goal:** Align both driver formatting pipelines and contract tests without changing public behavior.

**Architecture:** Each dialect keeps its native ValueExpr, Datum, FieldType, constructors, and formatting policy. A private valueExprString(*ValueExpr) string returns complete diagnostic text; Format writes it using fmt.Fprint. Shared AST remains syntax-only.

**Tech Stack:** Existing Go 1.27.3 modules and standard-library tests; no dependency changes.

**Spec:** docs/superpowers/specs/2026-12-01-driver-package-alignment-design.md.

## Global Constraints

- Preserve every exported declaration, field, signature, pointer reuse, typed-nil passthrough, metadata accessor, and projection offset behavior.
- Preserve every diagnostic byte: boolean flags, float notation, quoting, binary format, MySQL charset prefixes/long fractions/special kinds, and PostgreSQL's <unsupported> placeholder.
- Keep NewDecimal, NewHexLiteral, and NewBitLiteral bodies unchanged, including MySQL truncation/overflow and PostgreSQL decimal errors. Keep Format's void signature and fmt.Fprint writer dispatch.
- Keep ValueExpr outside Node/ExprNode/Visitor. Add no Restore, Accept, registration, shared runtime type, compatibility shim, or dependency.
- Freeze grammars, precedence, LR tables, generated parsers, conflict counts, AST/type implementations, fixtures, module files, and parserkit source.
- Preserve the seven pre-existing unstaged PostgreSQL document deletions. Use explicit commit manifests. No push, tag, or publication.
- Use the existing checkouts and established temporary validation workspace; run generation separately from tests and lints sequentially. New code and documents use English; user-facing communication uses Chinese.

## Review Focus

- Quoting and binary flags must survive moving code: TestValueExprDiagnosticContract pins literal string/bytes escapes, boolean values, empty binary, hexadecimal, bit rendering, and charset flags.
- MySQL fractional decimals must retain the special leading-zero handling: TestValueExprDecimalDiagnostics pins positive/negative fractions longer than 72 digits; PG keeps its ordinary Decimal.String result.
- Runtime sentinels and unsupported kinds must keep their dialect output: exact MySQL fallback cases and PG duration/enum/set/time/bit/interface/JSON placeholders are asserted without unsafe access to Datum internals.
- Constructor reuse must retain offsets, flags, and live type metadata: TestNewValueExprRetainsRuntimeMetadata covers existing pointers, typed nil, default -1 offset, SetType copy, GetType mutation, and formatting from updated metadata.
- Constructor errors and writer failures must keep their policy: decimal/binary adapter tests fix concrete types, values, and error classes; TestValueExprFormatWriterFailure exercises both Write/StringWriter failure paths without changing the void API.

### Task 1: Align both complete driver packages

**Files:** modify myparser/driver/value_expr.go and driver/value_expr_test.go; modify pgparser/driver/value_expr.go and driver/value_expr_test.go. Add the MySQL report at docs/superpowers/reports/2026-12-01-driver-package-alignment.md. No caller/config/fixture/exports file changes are expected.

**Interfaces:** preserve NewDecimal(string) (any, error), NewHexLiteral(string) (any, error), NewBitLiteral(string) (any, error), NewValueExpr(any) *ValueExpr, all ValueExpr fields and exported methods. Produce only the private valueExprString(*ValueExpr) string in each driver package; Format remains (*ValueExpr).Format(io.Writer).

- [x] Capture Git states, public declaration inventories, original test entries, protected source/config/fixture hashes, original driver bytes, and diagnostic vectors. Run go test -count=1 ./driver ./ast ./types ./tests in both consumers. Expected: all pass; initial heads remain 5611bbe/c8f9e3b and parserkit f1f049a.
- [x] Add TestValueExprDiagnosticContract and TestValueExprDecimalDiagnostics with literal output expectations. Add TestNewValueExprRetainsRuntimeMetadata, TestLiteralConstructors, TestNewDecimalDiagnostics, and TestValueExprFormatWriterFailure. Preserve all old tests; add PG's missing TestValueExprIsNotANode and special-kind exact output coverage. Expected: characterization tests pass before source changes.
- [x] Temporarily mutate each original formatter's NULL output through a Go compiler overlay; run only TestValueExprDiagnosticContract/null and require an assertion failure. Finally verify exact source bytes remain unchanged, then rerun complete driver tests without the overlay. Observed: RED followed by GREEN in both dialects; no real source mutation was written.
- [x] Extract MySQL's inline conversion into valueExprString(*ValueExpr) string; retain decimalString and all switch behavior. Use fmt.Fprint(w, valueExprString(n)) in Format; remove obsolete ValueExpr migration comments. Run focused driver/AST/types/tests. Expected: GREEN and baseline diagnostic vectors identical.
- [x] Change PG valueExprString to return complete string output, including quoting and <unsupported>; simplify Format to the same write call and remove the unused errors import/stale Restore comments. Run focused driver/AST/types/tests. Expected: GREEN and baseline vectors identical; no caller edits.
- [x] Run go build ./..., go vet ./..., go test -race -shuffle=on -count=1 ./..., make lint, and git diff --check in all three repositories. Run both make generate-check commands only after tests finish. Independently tidy/test consumers with GOWORK=off temporary modfiles. Expected: exit 0, lint 0 issues, original real mod/sums unchanged.
- [x] Verify all original test entries and protected hashes, public API inventory, constructor bodies, and diagnostic vectors. Complete ponytail-review and one fresh whole-change review. Both returned Ship/Ready with no findings; no fix pass was needed.
- [x] Record all results and rulings and make authorized local commits using explicit driver/doc manifests. PG commit: 8bceafd19dbcad3a2548f3d65575ad64e49c0269; the MySQL commit containing this completed plan records its reviewed implementation and report. The executor closes the ledger with a fresh uncached three-repository task-done run, verifies final committed blobs/fingerprints/statuses, and removes only this plan's scratch directory. No push, tag, or publication is authorized.

## Plan Self-Review

One task owns both tiny dialect packages and their single private interface; no cross-task interface exists. All five Review Focus items have owning public-behavior tests. The approved behavior-preserving change uses characterization GREEN, controlled mutation RED, exact restoration GREEN, then one-dialect-at-a-time refactoring. No permanent test depends on private source shape. Existing inline execution and explicit local-commit authorization are retained.
