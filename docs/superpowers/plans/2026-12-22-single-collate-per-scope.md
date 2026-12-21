# Single COLLATE per Scope Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Reject repeated `COLLATE` clauses in each SQL syntax scope during parsing.

**Architecture:** Keep one shared grammar and reject a second collation while reducing column, database, table-option, and expression productions. Remove MySQL-only post-parse duplicate-column detection because the grammar now rejects that input for every target.

**Tech Stack:** Go 1.27.3, goyacc v0.52.0, existing parser tests.

**Spec:** `docs/superpowers/specs/2026-12-22-single-collate-per-scope-design.md`

## Global Constraints

- Reject repeats in all dialect modes, even if a server accepts them.
- Preserve one `COLLATE` per scope and allow independent scopes to each have one.
- Change no unrelated source, CI, or dependencies.

## Review Focus

- Repeated column collations fail for both `CREATE TABLE` and `ALTER TABLE ADD COLUMN`.
- Repeated database and table options fail without rejecting one valid option.
- Collation on separate columns or separate expression operands remains accepted.
- A second collation on one expression fails, including a parenthesized collated expression.
- The removed compatibility scan leaves no obsolete issue code or tests.

---

### Task 1: Reject repeated collations in DDL grammar

**Files:**
- Modify: `parser/grammar.y`
- Modify: `parser/parser_generated.go` (regenerate)
- Modify: `tests/ddl_test.go`
- Modify: `tests/dialect_test.go`
- Modify: `parser/dialect.go`

- [x] Add parse-error cases for duplicate column, CREATE/ALTER DATABASE, and CREATE/ALTER TABLE collations. Keep single-collation cases valid.
- [x] Run the focused DDL tests and confirm the new duplicate cases fail against current behavior.
- [x] Add grammar reduction checks for duplicate column and option-list collations; keep one collation accepted per list.
- [x] Regenerate `parser/parser_generated.go` using the repository target.
- [x] Remove the obsolete MySQL-only duplicate-column issue path and its compatibility tests.
- [x] Run focused DDL and dialect tests.

### Task 2: Reject repeated expression collations

**Files:**
- Modify: `parser/grammar.y`
- Modify: `parser/parser_generated.go` (regenerate)
- Modify: `tests/expression_dialect_test.go`

- [x] Add a parse-error case for a second `COLLATE` on the same expression and an accepted case with separate collated operands.
- [x] Run focused expression tests and confirm the duplicate case fails before the grammar change.
- [x] Reject a second collation during expression grammar reduction without affecting independent operands.
- [x] Regenerate parser output and run focused expression tests.

### Task 3: Verify the complete change

**Files:**
- Verify: `parser/grammar.y`, `parser/parser_generated.go`, `parser/parser.output`, and the affected tests.

- [x] Run `make verify` and `make generate-check`.
- [x] Run `git diff --check` and confirm changes stay within parser grammar/generated parser, affected parser/AST tests, obsolete compatibility code, this spec and plan.
