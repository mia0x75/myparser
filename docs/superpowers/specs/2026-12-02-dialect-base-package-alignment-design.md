# Dialect base package alignment

Status: approved continuation on December 2, 2026. The user asked to continue the previously presented test-only mysql/postgres design and established inline execution, one independent review and local main commits.

## Goal and approaches

Verify the complete mysql and postgres packages against their own existing contracts after model alignment. Add focused tests without changing any original production, test, configuration or consumer file. The selected approach preserves dialect differences and makes accidental compatibility regressions observable.

Homogenizing the packages would incorrectly equate PostgreSQL compatibility metadata with native OIDs, catalogs or wire protocol. Moving them into parserkit would expand its pure-syntax boundary. Those alternatives are excluded.

## Scope

Work in /opt/github/mia0x75/myparser and /opt/github/mia0x75/pgparser on main. Starting heads are 42a822c8272b1381895ce10e7f7087211f0a5254 and 72b785d75c757f1d6289176e8901a99c61c7b354. Parserkit remains at f1f049a0d860b7899028c4ec01cd1c02a4b33f6b.

- Add const_contract_test.go, type_contract_test.go, util_contract_test.go, error_contract_test.go and locale_format_contract_test.go under each dialect package. Add mysql/charset_contract_test.go and postgres/diagnostic_contract_test.go. New files use external test packages and standard-library assertions. No new runtime interface or dependency.
- Pin public type IDs, field flags and helper isolation, integer classification, normal versus CAST default lengths, compatibility sizing maps, command/status/client values and privilege mappings/scope lists. Literal expectations guard serialized compatibility data; no PostgreSQL server capability is inferred.
- Check SQL mode bit positions, predicates, literal combinations, order/deduplication, empty input, invalid-name errors with accumulated prefixes, and case/whitespace boundaries. MySQL MYSQL323/MYSQL40 remain MySQL-only; PG retains the two unused bit positions. Existing parser consumers remain unchanged.
- Check priority parsing and restoration, including unknown values and writer errors, using the existing dialect format package.
- Check SQL error templates, SQLSTATE fallback and custom formatting; structured error class/code comparison through wrappers, generated-error independence, JSON fields/round trips/malformed input, mapping-based conversion and missing-code fallback. Use a unique synthetic class key, restore it with cleanup and keep state-mutating tests serial. Existing MySQL logging and PG silent conversion remain unchanged. Do not exercise process termination or replace global loggers.
- Check formatting through GetLocaleFormatFunction with grouping, sign/decimal normalization, truncation rather than rounding, precision suffixes, unsupported/case-sensitive locales and safe error boundaries. Preserve MySQL empty/lone-minus normalization and allocation ceiling; preserve PG empty/lone-minus errors and zh_CN not-implemented result. Do not allocate pathological PG precision or add a cap there.
- MySQL only: check charset-name lookup, case sensitivity, UTF-8 classification and representative default collation mappings. Do not copy those helpers into PG.
- PG only: check diagnostic severity, SQLSTATE, message, exact span and cause identity; syntax/default fallback, absent cause and nil receiver. Do not reinterpret compatibility SQLSTATE values as upstream server semantics.

## Preservation and verification

Save starting Git states, tracked-file hashes, package API output, test inventories, consumer references and a task-owned synthetic output program before adding tests. Capture each dialect's own type/default/mode/error/format/map and real parser/restore outputs; compare after implementation. Original file hashes are the authority for unchanged source, data tables and tests.

Compiler overlays deliberately break representative helper/default/mode/priority/error/format/charset/diagnostic behavior. Require owning-test assertion failures rather than build failures or panics; never edit actual production files. Then pass focused tests and repeated race/shuffle tests without overlays.

Run all three repositories' build, vet, uncached race/shuffle suites, then both dialect generation checks after all tests finish, then sequential lint with zero issues. Independently tidy and full-test the dialects with GOWORK=off and temporary modfiles, replacing only parserkit v1.1.0 locally. Real go.mod/go.sum never change. Normal dialect verification uses GOWORK=/tmp/opencode/parserkit-ast-validation/go.work; parserkit uses GOWORK=off.

Complete author ponytail-review and one fresh read-only review before staging explicit file manifests and making the already authorized local commits. Record findings and all rulings in the committed report. Verify committed blobs, original hashes and uncached final-head full tests, then remove only this task's scratch.

Freeze grammar productions, precedence, LR tables, generated parsers, conflict counts, fixtures, API/data tables, dependencies and parserkit. Preserve the seven existing PG document deletions unstaged. No /v2, shim, dependency upgrade, remote operation or unrelated cleanup.

## Boundaries

This verifies compatibility, not server execution or complete protocol correctness. Existing malformed-input behavior, formatter Unicode/pathological-allocation limitations, global-map concurrent mutation and process-exiting helpers are not hardened. Every original byte is retained. English records follow the user's established language requirement; communication remains Chinese.
