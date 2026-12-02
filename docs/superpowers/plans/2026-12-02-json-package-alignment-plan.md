# JSON Package Alignment Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use executing-plans inline under the already approved workflow. Track Task 1 in its SDD ledger.

**Goal:** Verify both complete types/json packages while retaining every original file, public API, byte layout and consumer behavior.

**Architecture:** Add three external contract test files per dialect. Share no new production code; each dialect retains its own signatures, validation, numeric and path semantics.

**Tech Stack:** Existing Go modules and standard-library testing, bytes, encoding/hex, encoding/json, errors, math, strings and reflect; no dependency upgrades.

**Spec:** docs/superpowers/specs/2026-12-02-json-package-alignment-design.md, approved December 2, 2026.

## Global Constraints

- Work on /opt/github/mia0x75/myparser and /opt/github/mia0x75/pgparser main using the established inline/local-commit authorization. Add only types/json/binary_contract_test.go, binary_functions_contract_test.go and path_expr_contract_test.go per dialect, plus MySQL design/plan/report records.
- Preserve every original production/API/data/test/fuzz/consumer file, GetKeys signatures and exported errors, parserkit, real go.mod/go.sum/configuration and grammar/precedence/LR/generated/conflicts/fixtures. Preserve exactly seven original unstaged PG document deletions. No /v2, shim, upgrade, push, tag, publication or unrelated cleanup.
- Keep each dialect's numeric overflow/comparison, Unquote, quoted-star/suffix/Unicode paths, error behavior, binary validation/getter/peek boundaries and logging. No new malformed-input, atomicity, shared-buffer concurrency or native server/jsonb/SQL-JSON conformance guarantee.
- Use literal valid binary fixtures and bounded negative cases; never require a panic, OOM or massive recursion/allocation. Do not modify global registries or loggers. Retain original fuzz seeds/bodies verbatim.
- Dialect validation uses GOWORK=/tmp/opencode/parserkit-ast-validation/go.work; parserkit uses GOWORK=off. Independent consumers use temporary modfiles only. Finish tests before generation; run lint sequentially.

## Review Focus

- Binary encoders can round-trip their own mistake: TestJSONBinaryContract uses hand-derived hex/type/text fixtures; TestJSONOwnership mutates independent copies and verifies original input buffers.
- Numeric comparison can lose high integer bits or hide the existing dialect epsilon: TestJSONNumbers and TestJSONCompare pin int64/uint64 boundaries, overflow differences, 2^53 neighbors and close finite floats with dialect-specific expectations.
- Extraction can mistake a quoted star for a wildcard or lose flag state: TestJSONPathContract and TestJSONExtract cover both spellings, nested wildcards, recursive descent, safe escapes, absent paths and differing trailing-suffix acceptance.
- Multi-operation modification can mutate inputs or imply rollback: TestJSONModify and TestJSONRemove inspect unchanged original/value bytes, sequential results, wildcard/count/root errors and the existing returned intermediate result after a later Remove error.
- Defensive helpers differ between dialects: TestJSONPeek and PG TestJSONValidation use bounded truncation/layout cases and retain MySQL's length-estimation behavior; TestJSONStrings and TestJSONErrorMappings retain escaping and error identities without changing loggers/registries.

### Task 1: Verify both complete JSON packages

**Files:** create the three specified test files in each types/json package and the MySQL records. All original files remain verbatim.

**Interfaces:** consume BinaryJSON, TypeCode, ModifyType, PathExpression, existing parse/create/compare/merge/contains/peek functions, binary methods and dialect Error APIs. Keep MySQL GetKeys() (BinaryJSON,error) and PG GetKeys() BinaryJSON separate. Produce no production interface.

- [x] Capture original tracked hashes/absence, Git states, APIs, test inventories and consumer references; pass focused package/consumer baselines. Save binary/operation/error/path/Datum/FieldType/driver/parser output vectors before new tests. Expected: original heads/states match the approved design; both baselines pass.
- [x] Add binary contract tests with literal type/hex/text, canonical object and duplicate-key behavior, string prefix lengths127/128, signed/unsigned boundaries, safe overflow differences, Copy/CreateBinary independence, supported/unsupported constructor inputs, parse errors and fresh/reused UnmarshalJSON. Add PG bounded validation fixtures; no production change. Expected: literal assertions cover the first two Review Focus items.
- [x] Add function/path contracts for Quote/Unquote, keys/extraction, all three modification modes/removal, error mapping, ordering/merge/containment/depth/peek and safe path grammar/differences. Expected: original/value buffers stay unchanged and all five Review Focus items have named assertions.
- [x] Run representative compiler overlays against each owning new test, require assertion RED (no build/panic-only RED), then pass both no-overlay focused suites and go test -race -shuffle=on -count=10 ./types/json. Expected: each selected mutation fails and restored suites pass.
- [x] Pass three-repository build/vet/uncached race-shuffle suites, independent GOWORK=off temporary-modfile tidy/full suites, both generation checks after tests and sequential zero-issue lint. Compare real module/checksum bytes, APIs, all original tracked hashes/test inventories and baseline vectors. Expected: no original drift, removed tests or output changes.
- [x] Complete author ponytail-review and one fresh read-only whole-change review, rule on every finding/exclusion and freshly match reviewed test hashes. Expected: zero unresolved findings before explicit-manifest local commits.
- [x] Finalize records and both authorized local main commits. Run task-done with uncached full tests on all final heads, compare committed blobs/reviewed hashes/original inventories/protected fingerprints/statuses, then remove only this task's scratch. Expected: clean MySQL/parserkit; PG exactly seven original unstaged deletions; no remote action.

## Plan Self-Review

One bounded verification task, no shared task interfaces. Every spec area has a named test or before/after consumer/API/hash check. Compiler-overlay assertion RED is the approved sensitivity check for already implemented behavior while production stays frozen. Existing inline/main/local-commit authorization requires no further execution-method or path confirmation.

## Completion Handoff

Author and the sole independent whole-change review both returned Ship with zero findings. All four execution rulings and all twenty-two review-boundary rulings are retained in the report. Go files remain identical to reviewed hashes. This completed plan is included in the authorized local commit; task-done uncached final-head suites and committed-blob/conservation/status checks run immediately afterward. Completion is reported only if that post-commit handoff succeeds; remove only this task's scratch after verification. No remote action is authorized.
