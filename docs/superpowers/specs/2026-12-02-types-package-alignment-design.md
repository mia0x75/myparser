# Types root package alignment

Status: approved by the user's instruction to continue on December 2, 2026. Execution is inline on the actual local main checkouts under the previously authorized verification, single independent review and explicit local commit workflow.

## Goal and scope

Verify the complete `types` root package in both dialects after `types/json`. Each root has seventeen production files. Add nine external contract test files per dialect: `datum_contract_test.go`, `field_type_contract_test.go`, `decimal_contract_test.go`, `time_contract_test.go`, `binary_literal_contract_test.go`, `enum_contract_test.go`, `set_contract_test.go`, `convert_contract_test.go`, and `errors_contract_test.go`. Related small files (comparison, evaluation, overflow, helpers, FSP, dialect time and type classification) belong in these nine groups. MySQL also receives this design, its plan and the final report. No original file changes.

Starting revisions: myparser `f834282e04261a28ef1ec77e2b4ee81e57d85523`, pgparser `7663333cb79c0c1732b8bc849afdc757b2e767a7`, parserkit `f1f049a0d860b7899028c4ec01cd1c02a4b33f6b`. Preserve PG's seven original unstaged document deletions exactly. Preserve the current APIs, implementations, all old tests and fuzz inputs, consumers and binary/text representations. Keep runtime Datum, FieldType, Decimal and time implementations outside parserkit.

## Approach

Use standard-library assertions in external `types_test` packages. Literal inputs and independently checked expected values pin observable behavior. Compare each dialect with its own saved baseline rather than imposing a common implementation. Existing tests continue to cover broader historical arithmetic, temporal and metadata cases. The new tests strengthen public boundary, ownership, error and consumer contracts; this is representative contract verification rather than exhaustive API/input enumeration.

Merging or copying implementations would change known decimal validation, metadata ownership, rounding and temporal behavior. A new shared runtime implementation would also breach parserkit's pure syntax boundary. Neither alternative is selected.

## Contracts and preserved differences

- Datum: supported value dispatch and numeric widths, formatting and special values, metadata, evaluation, copied bytes/decimals versus borrowed setters/getters and opaque interfaces. PG uses Decimal and Pg-prefixed APIs; MySQL retains raw/auto-ID/CopyRow/ToBytes/ToMysqlJSON. Never mutate PG's borrowed Enum/Set string storage.
- FieldType: inference and parameter lengths, binary charset/flags, evaluation/classification, aggregation, restoration, equality and ownership. MySQL Clone retains shallow Elems; PG clones Elems/PGName/PGModifiers/PGArrayBounds and preserves PGSetOf/PGPercentType/PGInterval. Retain MySQL GeometryType/CastTypeName/CastPrecision and each side's Init behavior.
- Decimal: literal parse/format and binary fixtures, signed values and scales, arithmetic/rounding, integer conversions, hash normalization and errors. Retain MyDecimal versus Decimal/PgDecimal, PG ModeCeiling and PG's stricter receiver reset, suffix/exponent and binary validation. Do not change MySQL's compatibility acceptance or infer failed-receiver atomicity.
- Time/FSP: literal civil fields, strings and numbers, fractional precision/overflow, duration arithmetic/formatting, calendar helpers and valid-zone conversion. Both FromGoTime implementations round to microseconds. PG normalizes a second-boundary carry; MySQL computes `(Nanosecond()+500)/1000` and can retain 1000000 microseconds without advancing the second. This source-verified correction supersedes the exploration summary's truncation description. Preserve existing Weekday zone choices and century leap behavior without claiming native-server or universal calendar conformance.
- BinaryLiteral: big-endian width/truncation, safe invalid sizes, bit/hex spellings, padding, numeric comparisons and representations.
- Enum/Set: case-folding, original names, numeric fallback and range errors; Set deduplicates and orders names by declaration.
- Conversion/evaluation: clamping/error results, overflow boundaries, mixed signed arithmetic, rounding, comparison and string conversions. Preserve MySQL legacy RoundFloat and float-to-int boundaries versus PG math.Round and exclusive 2^63 bound. Division by zero remains a caller precondition, not a new panic-required fixture.
- Errors: actual generated failures and exported error conversion code/SQLSTATE using existing dialect error APIs. No global registry/logger mutation.
- Consumers: save real driver diagnostics/FieldType inference and parser/restore outputs, plus root conversion/decimal/time/metadata byte output vectors before additions and compare after. Keep all consumer source unchanged.

## Verification

Capture all tracked hashes/absence, Git state, API text, test inventories and representative output vectors before additions. Use compiler overlays only in task scratch to break representative real production paths. Each selected overlay must produce a new owning assertion failure, not a build error or panic. Restore by omitting the overlay; real production files never change.

Pass focused root/JSON/driver/model/AST/tests suites and repeated race/shuffle root tests. Run build, vet, uncached race/shuffle full suites in all three repositories, independent GOWORK=off temporary-modfile tidy/full consumer tests, generation checks after tests, and lint sequentially. Dialects use `/tmp/opencode/parserkit-ast-validation/go.work`; parserkit uses GOWORK=off. Temporary consumers resolve only parserkit v1.1.0 locally and preserve actual go.mod/go.sum.

Complete author ponytail-review and exactly one fresh read-only whole-change review. Preserve findings and all material rulings in the report. Verify reviewed hashes, stage explicit file manifests and commit locally as already authorized. Run final-head uncached full tests and verify committed blobs, original inventories, APIs, saved outputs and exact statuses before deleting only task-owned scratch.

## Boundaries

Freeze grammar productions, precedence, LR tables, generated parsers, conflict counts, fixtures, JSON subpackages, parserkit and dependencies/configuration. No /v2, shim, upgrade, remote push, tag, publication or unrelated cleanup. No new universal malformed-input safety, arbitrary precision/depth/size, failed-receiver rollback, opaque deep copy, shared-buffer concurrency, allocation/performance, cross-platform or native-database conformance guarantee. Existing precision, calendar, ownership and malformed-input limitations remain; report newly discovered material risks without silently changing production.
