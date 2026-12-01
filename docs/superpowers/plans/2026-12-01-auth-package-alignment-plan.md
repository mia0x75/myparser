# Auth Package Alignment Implementation Plan

> **For agentic workers:** Use executing-plans inline under the established approved method. Track Task 1 below and in its SDD ledger.

**Goal:** Complete the common identity facade without changing dialect rendering, SQL restoration, metadata serialization or password-protocol functions.

**Architecture:** Both packages retain their concrete identities and private dialect-specific identityString(username, hostname string) string. MySQL gains the two existing PG method shapes. Identity rendering remains diagnostic-only; AST/parser/model consumers and parserkit remain unchanged.

**Tech Stack:** Existing Go 1.27.3 modules, Go 1.27.4 verification toolchain, standard-library formatting/tests; no new dependency.

**Spec:** docs/superpowers/specs/2026-12-01-auth-package-alignment-design.md.

## Global Constraints

- Preserve all exported declarations/fields and original test function bodies; add only MySQL (*UserIdentity).AuthIdentityString() string and (*RoleIdentity).String() string.
- Preserve MySQL raw backtick diagnostic rendering and PG backslash/@ escaping exactly. Nil string receivers return empty; non-nil empty components render as before. Matched identity uses only AuthUsername/AuthHostname; CurrentUser affects Restore only.
- MySQL RoleIdentity deliberately gains fmt.Stringer behavior, including formatted containers. No other existing diagnostic/JSON/Restore output is changed.
- Keep both Restore bodies and PG escapeIdentityPart byte-for-byte unchanged. Keep all four MySQL password helper bodies unchanged, including validation/errors/logging and protocol algorithm.
- Freeze parserkit, all consumers/model/AST/parser/types/driver/errors/format production code, fixtures, module configuration, grammar/generated sources and conflicts. Preserve seven unstaged PG document deletions.
- Continue current checkouts and authorized local commits. Tests finish before generation; lints run sequentially. No dependency, compatibility shim, /v2, push, tag, publication or new security guarantee.

## Review Focus

- Matched and supplied identities must stay separate, including empty/mismatched fields and CurrentUser: TestMatchedIdentityContract and TestIdentityDiagnosticContract own these cases.
- New MySQL RoleIdentity.String affects fmt.Stringer dispatch, including nil pointers and containers: TestRoleIdentityStringerContract must assert real fmt output rather than only direct method calls.
- Embedded backticks, @, backslashes and control characters retain dialect output; they are not SQL quoting: TestIdentityDiagnosticContract and saved Restore vectors distinguish the two paths.
- Sticky errors/short writes and RestoreFlags must survive unchanged: TestIdentityRestoreContract and TestIdentityRestoreWriterContract cover both identity types and CURRENT_USER.
- Metadata and sensitive authentication fields must not leak or change serialization: TestIdentityJSONContract and the task-owned SecurityString/ViewInfo consumer program check stored fields, redaction, nil/empty definers and original password-helper behavior.

### Task 1: Align both complete auth packages

**Files:** modify both auth/auth.go and auth/auth_test.go; add the MySQL design/plan/report records. No caller, configuration or fixture changes.

**Interfaces:** retain concrete UserIdentity and RoleIdentity fields/types and existing public methods/functions. Add MySQL matched-user/role string methods with PG signatures. Produce private identityString(username, hostname string) string in each dialect; it owns only diagnostic formatting.

- [x] Capture Git state, exported declarations, original tests, protected hashes and original auth bytes. Saved 252 identity/Restore/JSON/consumer vectors and protected bodies. Both focused baselines passed at68ab066/0f06cfa; parserkit remains f1f049a.
- [x] Added TestIdentityDiagnosticContract, TestIdentityRestoreContract, TestIdentityRestoreWriterContract and TestIdentityJSONContract. Corrected test-only assumptions about PG default quotes and contextual writer errors; all characterization passed before production edits. Original test bodies are unchanged.
- [x] Added TestMatchedIdentityContract and TestRoleIdentityStringerContract using existing public interfaces and actual fmt output. Observed executable assertion RED in MySQL for both absent methods and role/container output; PG passed. No build failure or vet bypass was used.
- [x] Added MySQL's two nil-safe methods and private identityString; refactored PG's three string methods through its dialect helper. Complete auth GREEN. Restore and escape bodies are byte-identical; stale comments corrected.
- [x] Temporary helper-output overlays triggered TestIdentityDiagnosticContract assertion RED in both dialects with real source unchanged. Both complete auth/AST/model/tests suites passed without overlays. All 252 baseline vectors match, including real SecurityString redaction and ViewInfo.Definer metadata roundtrips. Password helpers, structs, Restore and PG escape bodies are unchanged.
- [x] All three repositories passed build/vet/race-shuffle tests, sequential lint (0 issues) and diff-check. Both generate-check commands ran after all race/shuffle tests ended, without overlap. Both GOWORK=off temporary-modfile tidy/full tests passed. All protected hashes outside auth match, including real module/config/grammar/generated/fixture files.
- [x] Author ponytail-review passed. The one fresh reviewer found no runtime issue and one Minor factual report error about the role method set. Corrected that prose and verified pointer/value method sets and formatting with a task-owned assertion program; final author review has no outstanding findings or deferred minor. All independent preservation checks passed. The zero-issue SOP exception to generic minor deferral and every reviewer exclusion are recorded as rulings; no source/test code changed after gates and no second review was dispatched.
- [x] Record all gate/review results and rulings and finalize explicit local-commit manifests. PG revision: eba4dc010ceecae42cdf10a9bf97b013485ae173; the MySQL commit containing this completed plan records the reviewed implementation and report. The executor closes the task ledger using fresh uncached three-repo task-done tests, verifies committed blobs/heads/fingerprints/statuses, and removes only this task scratch. Required final state: MySQL/parserkit clean, PG exactly seven original unstaged deletions, no remote actions.

## Plan Self-Review

One task owns the additive facade, private helper extraction, public-behavior tests and preservation checks. No cross-task interface exists. Each Review Focus item has an owning test/check. Only the role Stringer change is an intentional existing formatting extension. Public interfaces let new-method tests execute before implementation without missing-symbol build errors. Baseline characterization precedes all production edits, and only this task's evidence is cleaned after final verification.
