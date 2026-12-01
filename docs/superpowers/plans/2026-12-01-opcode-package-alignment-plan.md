# Opcode Package Alignment Implementation Plan

> **For agentic workers:** Use executing-plans inline, preserving the existing execution method. Track completion below and in the task ledger.

**Goal:** Align both complete opcode packages with one shared numbering authority and consistent unknown-value diagnostics.

**Architecture:** Keep dialect-defined Op, Ops, SQL literal maps, and methods. Bind constants explicitly to parserkit/ast.Operator; use PostgreSQL's existing Op(n) fallback in both packages. No new shared package or API.

**Tech Stack:** Existing Go 1.27.3 module floor, standard library, current Go/lint tools.

**Spec:** docs/superpowers/specs/2026-12-01-opcode-package-alignment-design.md.

## Global Constraints

- Preserve all constant names, integer values, public maps, method signatures, and underlying int representation. Keep the 30 common operations and nine PostgreSQL-only JSON operations in their current facades.
- Preserve valid String, Format, and Restore output, spacing, case flags, and writer-error propagation. Unknown String/Format become Op(n); unsupported Restore still fails without writing operator text.
- Preserve public Ops mutability and its existing role in String. Do not add an API, compatibility shim, package, dependency, or shared algorithm.
- Keep parserkit, grammars, generated parsers, AST storage, fixtures, module files, and PostgreSQL's seven unstaged document deletions unchanged.
- Continue the existing inline execution and local-commit authorization. Keep generation separate from tests and run lints sequentially. Never push, tag, or publish.
- Added code and documents use English. Scope consists of both opcode.go files and their tests, plus design/plan/report records.

## Review Focus

- Shared numbering must preserve conversions already used by AST and parser callers: pin every numeric value and shared constant in TestOperatorContract.
- PostgreSQL JSON operations must remain present and their spellings distinct: include all nine in the PostgreSQL TestOperatorContract table.
- Unknown diagnostic changes must reach nested callers without affecting valid errors: cover zero/negative/high values in TestUnknownOpcode and the actual types.InvOp2 caller through existing full tests and a task-owned consumer check.
- Restore must honor case flags and retain writer errors: cover each supported operation with default/lowercase flags, plus failed/short/nil/typed-nil writers in TestOpRestoreWriterErrors.
- String and Restore intentionally use different maps; custom public names must not rewrite SQL literals: TestOperatorNameOverride restores the map entry with cleanup and verifies both methods independently.

### Task 1: Align both opcode packages

**Files:** modify myparser/opcode/opcode.go and opcode/opcode_test.go; modify pgparser/opcode/opcode.go and opcode/opcode_test.go. Add docs/superpowers/reports/2026-12-01-opcode-package-alignment.md in myparser. No caller source changes are expected.

**Interfaces:** keep type Op int; constants retain saved names/values; var Ops map[Op]string; (Op).String() string; (Op).Format(io.Writer); (Op).Restore(*format.RestoreCtx) error. Shared counterpart: parserkit/ast.Operator constants.

- [x] Capture initial public names, numeric values, map entries, test entries, source/config/fixture hashes, and Git status. Expected: My 30 operators, PG 39, no removed tests or unrelated source edits.
- [x] Add TestUnknownOpcode to both original opcode_test.go files with 0, -1, and a value above supported opcodes; require String and Format to equal Op(n), and Restore to fail without output. Run both focused tests. Expected RED in MySQL, GREEN in PG.
- [x] Change only MySQL's String fallback and Format delegation to match PostgreSQL, and update TestT's zero-value expectation without removing its original valid cases. Run focused opcode tests. Expected GREEN in both.
- [x] Add TestOperatorContract with literal expected integer/name/SQL rows for every supported operation, linked to the corresponding shared constant; include restore flag variants. Add TestOpRestoreWriterErrors and TestOperatorNameOverride. Run focused tests before changing constants. Expected GREEN characterization.
- [x] Replace both iota blocks with explicit Op conversions from existing shared constants, leaving type Op int and both maps intact. Run a source declaration assertion for each binding and the contract suite. Expected GREEN, unchanged constant values.
- [x] Exercise unknown values through types.InvOp2 using a temporary consumer check. Run go test -count=1 ./opcode ./ast ./types. Expected GREEN and diagnostics containing Op(n) in both dialects.
- [x] Run full build, vet, go test -race -shuffle=on -count=1 ./..., make lint, and both make generate-check gates. Independently tidy/test both consumers through temporary modfiles with GOWORK=off. Expected exit 0, zero lint issues, no real module changes.
- [x] Complete author ponytail-review and one fresh whole-change review. Fix material findings in one regression-based pass; repeat gates after source changes. Both reviews passed without findings; no fix pass was needed.
- [x] Record outcomes and rulings, make authorized local commits with explicit manifests, verify committed source fingerprints and final statuses, and remove only this task's scratch directory. MySQL behavior commit: fad9cee76891df8fea06cc99529b208c0fe97078. PostgreSQL binding commit: c8f9e3b7f9dc9bcb08c2e3e89641d1572592a89f. The MySQL commit containing this completed plan records the final structural bindings and report; only this task's scratch directory is removed after final verification.

## Plan Self-Review

The single task covers the entire two-file package on each side. No cross-task interface exists. All five Review Focus items have an owning check. Runtime RED/GREEN is the intentional unknown-value change; constant binding is a behavior-preserving structural change verified by saved numeric values, explicit source bindings, and shared-mapping tests. The plan does not add new interfaces or change the approved scope.
