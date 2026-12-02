# Types Root Package Alignment Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use executing-plans inline under the established user authorization. Track this bounded task in its SDD ledger.

**Goal:** Verify both complete types root packages with unchanged original implementations, APIs and consumers.

**Architecture:** Nine external contract files per dialect; no shared runtime implementation or new production interfaces. Supplement literal assertions with before/after conservation evidence and compiler-overlay assertion RED.

**Tech Stack:** Existing Go modules, standard-library testing, bytes, math, reflect, strings and time; task-owned Go/Python verification scripts.

**Spec:** docs/superpowers/specs/2026-12-02-types-package-alignment-design.md, approved December 2, 2026.

## Global Constraints

- Execute inline in /opt/github/mia0x75/myparser and /opt/github/mia0x75/pgparser local main as already authorized. Add only nine specified root contract files per dialect and MySQL design/plan/report records.
- Preserve every original tracked hash/absence, API, consumer, original test/fuzz input, JSON subpackage, parserkit, dependencies and configuration; preserve exactly seven original unstaged PG deletions.
- Freeze grammar productions, precedence, LR tables, generated parsers, conflict counts and fixtures. No /v2, shim, upgrade, push, tag, publish or unrelated cleanup.
- Retain each dialect's Decimal validation, FieldType metadata/copy depth, Datum aliases/storage, float boundaries and time/calendar behavior. No universal malformed-input, rollback, opaque deep-copy, shared-buffer concurrency, performance or native-server guarantee.
- Dialects validate with GOWORK=/tmp/opencode/parserkit-ast-validation/go.work; parserkit with GOWORK=off. Independent consumers use only temporary modfiles. Complete tests before generation and run lint sequentially.

## Review Focus

- Ownership claims must distinguish Datum Copy from borrowed bytes/JSON/opaque interfaces and MySQL shallow versus PG independent FieldType slices: TestTypesDatumOwnership and TestTypesFieldTypeClone.
- Decimal round trips can mask encoding mistakes and dialect validation differences: TestTypesDecimalBinary uses literal hex bytes; TestTypesDecimalParsing pins bounded suffix/reset differences; arithmetic uses literal answers.
- Float boundaries can hide narrowing or differ at large exact integers: TestTypesConversions and TestTypesRounding exercise clamp/error pairs and 2^52/2^63 dialect behavior without architecture-dependent NaN integer casts.
- Temporal helpers must not inherit machine locale or invent calendar semantics: TestTypesTime and TestTypesFraction use explicit UTC/fixed zones and safe literal dates, plus dialect microsecond behavior.
- Value dispatch, metadata inference and generated errors can drift despite compiling: TestTypesDatumValues, TestTypesFieldTypeInference, TestTypesComputePlus and TestTypesErrors pin observable values, flags, result kinds and error conversions; readonly probes include real driver/parser consumers.

### Task 1: Verify the complete types root packages

**Files:** create datum_contract_test.go, field_type_contract_test.go, decimal_contract_test.go, time_contract_test.go, binary_literal_contract_test.go, enum_contract_test.go, set_contract_test.go, convert_contract_test.go and errors_contract_test.go in each types root, plus MySQL records.

**Interfaces:** consume existing exported Datum, FieldType, MyDecimal or Decimal/PgDecimal, Time/Duration, BinaryLiteral, Enum/Set, conversion/evaluation/overflow and error APIs. Produce no production interface. The two dialect test sets do not import each other.

- [x] Capture original state/hashes/absence, package APIs, original test inventories and consumer references; run focused baseline suites; save representative root and real-consumer output vectors. Expected: starting revisions and PG's seven deletions match the spec; tests pass.
- [x] Add nine focused external contract files per dialect with named subtests and literal expectations for the Review Focus cases and spec groups. Expected: no original file changes and all fixture expectations can be independently explained.
- [x] Use task-owned compiler overlays against representative contracts, requiring the named new assertion to fail; rerun no-overlay root/consumer suites and ten root race/shuffle repetitions. Expected: assertion RED for every selected overlay and GREEN without overlays.
- [x] Run build/vet/uncached full race-shuffle in all three repositories, independent temporary-modfile tidy/full suites, generation after tests and sequential lint. Recompare saved outputs/APIs/original hashes/test inventories. Expected: no original drift or removed tests; all gates pass with zero issues.
- [x] Perform author ponytail-review and one independent read-only whole-change review. Record findings, review exclusions and material rulings; verify reviewed hashes before explicit staging. Expected: zero unresolved findings.
- [x] Finalize report and authorized local commits with exact manifests. Compare reviewed hashes/committed blobs/conservation/status and run uncached full tests on the committed content. Expected: clean MySQL/parserkit and exactly seven original unstaged PG deletions; no remote action. Initial postcommit acceptance passed.

**Final handoff:** After the completion-record-only MySQL amendment, repeat final-head uncached full tests through task-done and exact blob/review-hash/conservation/status verification. Remove only this plan's scratch after success and confirm the required Git state once more. Withhold completion if any final check fails.

## Plan Self-Review

One bounded task with no shared task interfaces. All nine spec groups map to files; every review focus has named assertions. Existing behavior uses the approved overlay RED method because production is frozen. The user's continue instruction confirms this design and the established execution/commit workflow; no repeated path or method approval is needed.
