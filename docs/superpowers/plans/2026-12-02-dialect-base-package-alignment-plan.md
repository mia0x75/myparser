# Dialect Base Package Alignment Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use executing-plans inline under the already approved workflow. Track Task 1 in its SDD ledger.

**Goal:** Verify both complete dialect base packages while retaining all original source, APIs, data and tests.

**Architecture:** External contract tests call existing dialect APIs. Each dialect retains its own compatibility surface; no shared runtime or parserkit change.

**Tech Stack:** Existing Go modules and standard testing/errors/encoding/json/strings/fmt packages. No dependency upgrades.

**Spec:** docs/superpowers/specs/2026-12-02-dialect-base-package-alignment-design.md

## Global Constraints

- Work on /opt/github/mia0x75/myparser and /opt/github/mia0x75/pgparser main under the established local-commit authorization. Preserve every original file and all seven pre-existing unstaged PG deletions.
- Add exactly const_contract_test.go, type_contract_test.go, util_contract_test.go, error_contract_test.go and locale_format_contract_test.go per dialect, plus mysql/charset_contract_test.go and postgres/diagnostic_contract_test.go; MySQL also receives design/plan/report records.
- Preserve MySQL-only charset helpers/introducer flag/modes and PG-only privileges/diagnostics/locale behavior. Do not equate compatibility constants with native PG semantics.
- Do not modify global loggers, terminate processes or allocate pathological PG precision. Synthetic error mapping keys are restored and stateful tests remain serial.
- Freeze parserkit, grammar/precedence/LR/generated/conflicts/fixtures/consumers, public APIs, data tables, real module/config files. No /v2, shim, upgrade, push, tag or publication.
- Dialect tests use GOWORK=/tmp/opencode/parserkit-ast-validation/go.work; parserkit uses GOWORK=off. Independent consumers use temporary modfiles. Finish tests before generation; run lint sequentially.

## Review Focus

- Flag predicates can accept unrelated bits: TestBaseFieldFlags checks zero, isolated bits, full masks and removed bits; TestBaseTypeDefaults checks all 256 type-byte inputs with independent literal defaults.
- Mode normalization can erase ordering or accept internal whitespace: TestBaseSQLModes pins exact ANSI/TRADITIONAL expansion, duplicates, invalid prefixes and retained PG bit holes.
- Error generation can mutate base errors or leak test registration: TestBaseStructuredErrors and TestBaseErrorConversion check wrapper identity, independent messages/JSON, a unique class and cleanup; no t.Parallel on map writers.
- Formatting may round, allocate excessively or flatten dialect differences: TestBaseLocaleFormat and TestBaseLocaleBoundaries use safe fixtures, exact results/errors and MySQL ceiling tests without giant PG output.
- Priority writer failures and PG diagnostic causes can be lost: TestBasePriority and TestBaseDiagnostic verify error identity, empty/unknown priority, exact spans/severity and nil/default-state paths.

### Task 1: Verify mysql and postgres package contracts

**Files:** create the twelve test files listed above; create MySQL design/plan/report only. Original files remain byte-identical.

**Interfaces:** consume existing exported constants, maps, funcs, SQLMode/PriorityEnum/Error/SQLError methods and format.RestoreCtx; PG also consumes parserkit loc/diagnostic. Produce no production interface.

- [x] Captured starting states, every original tracked file hash, APIs/test inventories and consumer references; both focused package/consumer baselines passed. Saved 326 MySQL/325 PG synthetic output-map entries before new tests.
- [x] Added TestBaseTypeCodes, TestBaseFieldFlags, TestBaseTypeDefaults, TestBaseCompatibilityConstants, TestBasePrivileges, TestBaseSQLModes and TestBasePriority. Literal expectations include type 245/246/255, uint masks, normal/CAST JSON 4294967295/4194304, ANSI bit 1<<19, and invalid-prefix preservation.
- [x] Added TestBaseSQLErrors, TestBaseStructuredErrors and TestBaseErrorConversion; formatter tests, MySQL TestBaseCharsets and PG TestBaseDiagnostic. All original tests, APIs and implementations remain unchanged. Thirteen top-level tests per dialect.
- [x] All 28 bounded compiler overlays failed by owning-test assertions, without build/panic-only RED. Both no-overlay focused suites and go test -race -shuffle=on -count=10 on each full base package passed.
- [x] All three build/vet/uncached race-shuffle suites passed. Both independent GOWORK=off temporary-modfile tidy/full suites passed with unchanged module/checksum content. Both generation checks followed all tests; sequential lint reported zero issues in all three repositories. All original tracked-file/API bytes and 651 vectors match. First PG lint found import grouping only; after correcting new-file imports, all these gates reran and passed.
- [x] Author ponytail-review and the single fresh read-only whole-change review returned Ship / Ready with zero Critical, Important or Minor findings. The reviewer independently passed three readonly race/shuffle repetitions per base package, live API/vector and original-file/inventory/diff/hash/status checks. Executor freshly matched all fifteen reviewed file hashes and original states. All exclusions have explicit report/ledger rulings; no fix pass, deferred minor or second review.
- [x] Finalized explicit manifests, report and all execution/review rulings after zero-finding review. PG main revision: 529f74490279f67cb36643ff3030e279efb3cdc1. The MySQL main commit containing this completed plan includes its six reviewed tests and approved design/report. Final handoff requires task-done uncached full tests on all three final heads, matching committed blobs/reviewed test hashes/original inventories/protected fingerprints/exact statuses, and removal of only this task's scratch. Required final state: clean MySQL/parserkit; PG exactly seven original unstaged deletions; no remote action.

## Plan Self-Review

One bounded verification task, no shared task interfaces. Each spec boundary maps to named tests or original-file/API/vector conservation. Mutation RED is appropriate for the approved test-only scope: production is already implemented and must remain frozen. Existing inline/main/local-commit authorization governs execution without another method/path confirmation.
