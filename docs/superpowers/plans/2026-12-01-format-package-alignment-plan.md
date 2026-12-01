# Format Package Alignment Implementation Plan

> **For agentic workers:** Use executing-plans to implement this approved plan inline. Track completion below and in the plan workspace ledger.

**Goal:** Align both dialect format facades while preserving all formatting behavior.

**Architecture:** Keep algorithms in parserkit/format. Both dialect facades expose the same aliases, flags, and four forwarding functions; dialect default flags remain different.

**Tech stack:** Existing Go 1.27.3 module floor, standard library, current Go and lint tooling.

**Spec:** docs/superpowers/specs/2026-12-01-format-package-alignment-design.md.

## Global constraints

- Keep the existing module paths and unpublished parserkit v1.1.0 requirement; local resolution stays in temporary files.
- Preserve MySQL backticks/backslash escaping and PostgreSQL double quotes/unchanged backslashes.
- Preserve explicit zero flags, flag priority, writer error identity, and original tests.
- No grammar, generated parser, AST, dependency, or shared formatting algorithm changes.
- Keep PostgreSQL's seven unstaged document deletions intact. Continue the existing authorized local-main workflow; never push, publish, or tag.
- Use English for added code and documents. Implement inline; reserve one fresh reviewer for the complete small change.

## Review focus

- Zero flags must not introduce quote policy: existing TestRestoreCtx plus source review of NewRestoreCtx.
- Dialect defaults must not converge: retain both original TestRestoreCtx tables and compare default flag constants.
- Stateful indent/flat formatting must delegate across calls: TestFacadeFormatterForwarding.
- Nil, typed-nil, failed, and short writers must retain observable errors: TestFacadeRestoreWriterErrors.
- Public entry points must be declared functions, with unchanged signatures: before/after declaration inventory and workspace reassignment scan.

### Task 1: Align the complete facade and verify callers

**Files:** modify pgparser/format/format.go; add format/facade_test.go in both dialects; retain both original format_test.go files; add completion reports in this repository.

**Interfaces:** IndentFormatter(w io.Writer, indent string) Formatter; FlatFormatter(w io.Writer) Formatter; OutputFormat(s string) string; NewRestoreCtx(flags RestoreFlags, in io.Writer) *RestoreCtx. Existing aliases and constants keep their identity.

- [x] Capture all exported declarations, original test entries, source/grammar/generated/module hashes, and Git statuses in this plan's workspace.
- [x] Add paired facade forwarding tests, OutputFormat parity samples, and context writer-error tests. Run the focused tests; current behavioral characterization should pass.
- [x] Run the declaration-contract assertion expecting all four entry points to be real functions. Expected RED: PostgreSQL's three exported function variables.
- [x] Replace only those three variables with forwarding functions using the exact signatures above.
- [x] Run the declaration-contract assertion and focused tests again. Expected GREEN; preserve original test entries and all protected hashes.
- [x] Run build, vet, race/shuffle full suites, lint, generated-parser checks, and independent temporary-modfile tests. Expected exit 0, lint 0 issues. Keep generation separate from tests and lints sequential.
- [x] Complete ponytail-review and one fresh whole-change review. Fix material findings with RED-to-GREEN regressions and repeat applicable gates. Both reviews passed with no findings; no fix pass was necessary.
- [x] Record results and exact scope, then make authorized local commits using explicit file lists; exclude the seven PostgreSQL deletions. Verify final status and tested source hashes. PostgreSQL commit: 5adb77a7db0106574867918f9e97686f733321c8; the MySQL commit containing this completed plan and report completes the step.

## Plan review

All production changes are three direct delegation functions. Structural RED/GREEN comes from the declaration inventory; runtime tests characterize unchanged delegation rather than inventing a behavioral defect. No additional design decision or execution-method choice is open after the user's approval.
