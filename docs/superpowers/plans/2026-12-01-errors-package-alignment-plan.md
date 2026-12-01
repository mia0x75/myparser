# Errors Package Alignment Implementation Plan

> **For agentic workers:** Use executing-plans inline under the established approved execution method. Track Task 1 below and in its SDD ledger.

**Goal:** Align common wrapping and diagnostic contracts while preserving dialect stack policies.

**Architecture:** Both existing facades use the standard single-error Unwrap protocol before a legacy Cause fallback. MySQL keeps native stack types and caller attribution; PG stays stack-free. Both expose existing parserkit Diagnostic values directly, with no new shared package.

**Tech Stack:** Existing Go 1.27.3 module directives, Go 1.27.4 verification toolchain, standard-library error APIs and tests; no new dependencies.

**Spec:** docs/superpowers/specs/2026-12-01-errors-package-alignment-design.md.

## Global Constraints

- Preserve all existing exported names/signatures, MySQL Frame/StackTrace, ordinary error messages, stack capture/reuse/caller attribution and formatting. Keep MySQL errors/stack.go byte-for-byte unchanged.
- Extend MySQL Errorf with standard single/multiple %w behavior; preserve ordinary Errorf root identity and stack formatting. Follow standard Unwrap first, legacy Cause second; do not select a leaf from joined branches.
- Nil Annotate/Annotatef returns nil without formatting callbacks. Preserve PG Trace/AddStack identity and ErrorStack message-only policy.
- Add only the missing MySQL Diagnostic/AsDiagnostic public functions using existing parserkit types. Store supplied code/message/span/cause unchanged; preserve standard errors.As typed-nil and joined-chain behavior.
- Freeze parserkit, grammars, generated parsers, AST, driver/types/dialect production code, fixtures, real go.mod/go.sum and seven unstaged PG document deletions. No new dependency, shim, module version, push, tag, or publication.
- Continue in existing checkouts and local branches. Run all tests before generation; run lints sequentially. New code/documents use English; communicate in Chinese.

## Review Focus

- Standard, legacy, mixed and conflicting protocols: TestCauseProtocols must prefer Unwrap even when it returns nil; errors.Join is retained at the branching root.
- %w must preserve typed/sentinel errors without changing ordinary Errorf identity or caller location: TestErrorfWraps and MySQL stack characterization own these checks.
- A standard wrapper around a stack must not cause another capture: TestStackThroughStandardWrap checks Trace/AddStack pointer reuse and unchanged stack output after annotation.
- Nil annotations must skip formatting side effects: TestNilAnnotationSkipsFormatting counts String calls; nil/error/plain-format tests retain old text and chain behavior.
- Structured diagnostics must retain native pointer, code, message, span, cause, joined lookup and typed-nil match: TestDiagnosticContract covers them; the task-owned real mysql/postgres consumer check covers wrapped classification.

### Task 1: Align both complete errors packages

**Files:** modify myparser/errors/errors.go and pgparser/errors/errors.go; create myparser/errors/errors_test.go and extend pgparser/errors/errors_test.go. Preserve myparser/errors/stack.go. Add MySQL design/plan/report records; no caller production changes.

**Interfaces:** existing eight functions and MySQL public stack types stay. Add MySQL Diagnostic(code, message string, span loc.Span, cause error) *diagnostic.Diagnostic and AsDiagnostic(err error) (*diagnostic.Diagnostic, bool). Keep unwrap(error) error private to each facade.

- [x] Capture original declarations/test entries/source/config/fixture hashes, Git states, original package bytes and ordinary-message vectors. Focused errors/dialect/types/tests baselines passed; starting heads matched acf7015/8bceafd/f1f049a.
- [x] Add passing MySQL stack/caller and Frame/StackTrace characterization plus common ordinary-message/nil tests. Verified before source edits; runtime-derived caller locations and existing stack formatting passed.
- [x] Add TestCauseProtocols, TestErrorfWraps, TestNilAnnotationSkipsFormatting, and MySQL TestStackThroughStandardWrap. Observed assertion RED for MySQL standard unwrapping/%w/stack reuse and PG legacy unwrapping/nil callback. RED execution used -vet=off because automatic vet rejected the old Sprintf-based Errorf before tests could run; normal vet is required for GREEN/final gates.
- [x] Implement the minimum facade changes: iterative Cause with Unwrap-first private helper, MySQL stack detection through that helper, fmt.Errorf-backed wrapped Errorf preserving fundamental ordinary errors, and PG nil short circuit. Normal-vet errors tests passed; original stack/ordinary contracts remained GREEN.
- [x] Add TestDiagnosticContract to both facades and MySQL Diagnostic/AsDiagnostic matching existing PG behavior. Full focused suites passed. Missing-symbol build errors were not counted as behavioral RED.
- [x] Real mysql/postgres Equal/EqualClass/ErrorEqual checks passed through standard, dialect and mixed wrappers, including type lookup through errors.As. All16 ordinary message/format vectors match baseline.
- [x] All three repos passed build, vet, race/shuffle tests, sequential lint (0 issues) and diff-check. Both generate-check commands ran after all tests finished. Both GOWORK=off temporary-modfile tidy/full test checks passed. Real module files and protected hashes remain unchanged.
- [x] Author ponytail-review returned Ship; the one fresh whole-change reviewer returned Ready with 0 Critical/Important/Minor findings. Exported API, original tests, stack.go and source fingerprints independently matched. No fix pass or deferred minor was needed.
- [x] Record all verification and review results/rulings and prepare the explicit local-commit manifests. PG revision: 0f06cfa593b0e575e481f4573511527f5cd19830; the MySQL commit containing this completed plan records its reviewed implementation and report. The executor closes the task ledger with fresh uncached three-repo task-done tests, checks final committed blobs/heads/fingerprints/status, and removes only this task scratch directory. No remote action is authorized.

## Plan Self-Review

One task owns both common contracts and MySQL-specific stack preservation. No cross-task interface exists. All five Review Focus items have named owning checks. Behavior changes and missing public APIs are separated in the test sequence, while stack and message characterization precedes all production edits. Existing inline execution/local-commit permission is not reopened.
