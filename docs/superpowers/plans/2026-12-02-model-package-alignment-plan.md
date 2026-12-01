# Model Package Alignment Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use executing-plans inline under the already approved workflow. Track the single Task 1 in its SDD ledger.

**Goal:** Verify both complete model packages while preserving every production/API/JSON/consumer/original-test byte.

**Architecture:** Each dialect retains its local metadata and current ownership boundaries. Two new test files per dialect cover common contracts and PG-only legacy compatibility. No shared runtime or parserkit interface is introduced.

**Tech Stack:** Existing Go modules; standard testing, encoding/json, reflect and time. No dependency upgrade.

**Spec:** docs/superpowers/specs/2026-12-02-model-package-alignment-design.md, approved December 2, 2026.

## Global Constraints

- Work on /opt/github/mia0x75/myparser and /opt/github/mia0x75/pgparser main. Preserve all original files including model_test.go, production implementations/comments/APIs/JSON tags and consumers. Only add model/model_contract_test.go and model/ddl_contract_test.go per dialect and MySQL design/plan/report records.
- Preserve shallow ColumnInfo nested data, shared TableInfo Partition/View, DBInfo.Copy table pointers and existing deep-copied list/node boundaries. No new deep-copy, lifetime, allocation or concurrency guarantee.
- Preserve MySQL KEY/RTREE; PG OldSchemaID/GetDBID, extra-handle APIs and SchemaDiff stay PG-only. No mutation of ExtraHandleName or other package globals. Preserve default-bit preference and partial-update behavior without new reset/atomicity promises.
- Freeze module/dependency/configuration files, AST consumers, grammar/precedence/LR/generated/conflicts/fixtures, parserkit and seven existing PG unstaged document deletions. No /v2, shim, push, tag or publication.
- Normal dialect tests use GOWORK=/tmp/opencode/parserkit-ast-validation/go.work; parserkit uses GOWORK=off. Independent consumers use temporary modfiles only. Finish all tests before generation; run lint sequentially.

## Review Focus

- A clone can compare equal while still sharing a supposedly copied node or list: TestModelCloneContract distinguishes copied nodes/containers from documented existing shallow fields, including DBInfo.Copy.
- Bit defaults and mixed-case names have API-specific behavior: TestModelColumnContract and TestModelNameContract preserve fresh bit errors, explicit JSON O/L fields and differing column/index normalization.
- Numeric metadata/enum values and JSON tags are compatibility data: TestModelEnumContract, TestModelDDLContract and PG TestModelLegacyContract use literal values/keys, retaining each dialect's extra surface.
- Empty/public-column holes and absent lookups must not gain new malformed-input support: TestModelTableContract uses only valid offsets and preserves original pointer/absence behavior.
- DDL cleanup must not silently erase FinishedTS or timestamp logical bits affect physical time: TestModelHistoryContract and TestModelTimestampContract check retained fields and fixed millisecond expectations; a real consumer program preserves AST/parser restoration.

### Task 1: Verify both complete model packages

**Files:** create model/model_contract_test.go (names/defaults/ownership/table helpers) and model/ddl_contract_test.go (enums/flags/DDL/history/time/PG legacy) in both dialects; create MySQL records only. Original files remain verbatim.

**Interfaces:** consume existing model structs/functions/methods and each dialect's types/default/error definitions. Produce no production interface.

- [x] Captured all baseline source/test/API bytes, Git states, inventories and protected hashes; both focused baselines passed at63dffa1/a4e8f6b. Saved320 MySQL/324 PG model/JSON/real AST/parser vector entries, including every action-byte value. Parserkitf1f049a unchanged.
- [x] Added all four model contract tests per dialect. They cover literal name/JSON/default errors, copied nodes/containers versus existing shallow fields, valid public-offset holes and all table helper boundaries. Final characterization GREEN on unchanged production. A nil-versus-empty FK fixture assumption was corrected after an independent synthetic probe; no original file changed.
- [x] Added four DDL/enum/history/time tests per dialect plus PG legacy checks. All27 action values/names and nine execution flags, view/schema/index/partition versions/fallbacks, FinishedTS retention, fixed packed timestamps and PG compatibility JSON/defaults passed on original code.
- [x] All23 compiler overlays caused expected assertion RED, with no build/panic-only RED and original source unchanged. Both no-overlay focused suites and ten model race/shuffle repetitions passed. All644 baseline vector entries, original source/API/test bytes and test inventories were rechecked.
- [x] All three build/vet/uncached race-shuffle suites passed. Both generate-check commands followed completed suites without overlapping tests; sequential lint reported0 issues in every repository. Diff checks and both GOWORK=off temporary-modfile tidy/full suites passed. Post-generation verification reconfirmed all original files/APIs/tests and644 vectors unchanged.
- [x] Author ponytail-review and the single fresh read-only whole-change reviewer passed with zero findings; independent verdict Ready / Ship,0 Critical/Important/Minor. Reviewer passed three readonly race/shuffle model repetitions per dialect and all644 vectors, checked APIs/all817 original files/seven reviewed-file hashes and saved full gates. Five exclusions have explicit rulings. Executor freshly matched reviewed hashes and preservation. No fix pass, deferred minor or second review.
- [x] Finalized explicit manifests, report and all seven rulings after zero-finding review. PG main revision:72b785d75c757f1d6289176e8901a99c61c7b354. The MySQL main commit containing this completed plan includes both reviewed tests and the approved design/report. Final handoff requires task-done uncached full tests on all three final heads, then matching committed blobs/reviewed hashes/original inventories/exact statuses before removing only this task scratch. Required final state: clean MySQL/parserkit; PG exactly seven original unstaged deletions; no remote action.

## Plan Self-Review

One bounded package-verification task and no cross-task interfaces. Every spec boundary has a named test or baseline consumer check. Complete original-file hashing complements tests and preserves out-of-scope historical behavior. Clone checks exercise only valid synthetic metadata and do not promise universal deep copies. Five Review Focus items map to explicit tests. Existing approved inline execution/main checkouts/local commits require no further handoff.
