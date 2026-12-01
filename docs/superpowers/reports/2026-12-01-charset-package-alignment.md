# Charset package alignment verification

Status: implementation, full gates, author review and the single fresh read-only review passed. Date: December 1, 2026.

## Scope and runtime compatibility

This directory alignment preserves MySQL's complete metadata/encoding package and PG's minimal type-layer facade. Every production file and public API is byte-identical to baseline. No shared charset type, parserkit package, new PG catalog/encoding API, data refresh or input-normalization change is introduced.

MySQL charset/charset_test.go retains every original test, helper, benchmark and assertion. Its sole original-body change saves charsetInfos and registers t.Cleanup to restore the original slice. The existing TestGetAllCharsets appended a synthetic entry without restoring global state, so the next run compared the41 initialized descriptions against an expected42. Repeated execution reproduced this assertion failure before the two-line fix. The original append and assertion remain.

Seven MySQL tests were added: TestDefaultCharsetContract, TestCharsetQueryContract, TestCharsetErrorsContract, TestCatalogRoundTrip, TestCharsetResultsIsolation, TestLookupContract and TestLookupConversionContract. The two encoding tests occupy the new charset/encoding_table_test.go. PG's new charset/charset_test.go adds TestDefaultCharsetContract. No test was removed. Tests stay serial because an original same-package test intentionally mutates charsetInfos during its execution; t.Cleanup prevents that mutation escaping the test.

Contracts cover literal utf8mb4/utf8mb4_bin defaults and binary markers; per-API case/empty/filename handling; missing names/IDs and typed collation errors; all catalog description/collation roundtrips and relevant dialect aliases; all four public returned-copy boundaries; label/canonical-encoding selection; exact ASCII whitespace trimming; representative literal UTF-8, binary, Windows-1252, GBK and UTF-16 conversions; and unrepresentable input. Returned-copy tests mutate every field of returned objects and slice entries and check fresh queries remain unchanged.

MySQL's empty validation charset still means utf8, whereas empty metadata/default queries fail. The filename special case remains outside catalog validation/descriptions. Charset metadata names and HTML-style encoding labels remain distinct: ascii/latin1 map to Windows-1252, gb2312 maps to GBK, UTF-8 aliases use encoding.Nop, and binary preserves arbitrary bytes. These are current contracts, not a new SQL byte-transcoding or encoding-standard conformance claim. Encoder tests sample representative mappings; they do not exhaust every external codec's byte space.

## Evidence and gates

Starting heads: myparser e27b9d09fccf124a9de7d7c96634614fd5978319; pgparser eba4dc010ceecae42cdf10a9bf97b013485ae173; parserkit f1f049a0d860b7899028c4ec01cd1c02a4b33f6b.

Both initial go test -count=1 ./charset ./types ./tests runs passed. The repeated TestGetAllCharsets command failed by the expected41/42 assertion on original code, then the approved restoration made ten shuffled runs pass. All new contract tests passed on original production code. Final complete charset suites passed go test -race -shuffle=on -count=10 ./charset in both consumers.

Eight temporary compiler overlays independently corrupted both default-return functions, each of the four copy getters, the canonical encoding result, and the ascii encoding mapping. Each owning test failed by an output/isolation assertion, with no compilation failure or panic counted as RED. Actual production files stayed unchanged. Removing overlays restored both complete charset/types/tests suites to GREEN.

The saved113 baseline vector entries contain complete JSON arrays for all41 charset descriptions and224 collations, representative uppercase/lowercase metadata lookups and encoding selections, and real type/parser consumer outputs. The113 before/after entries are identical. A task-owned program directly checks both types.DefaultTypeForValue implementations for string and binary inference and MySQL parser introducers for utf8mb4, latin1 and gbk, including restored SQL. It checks the current syntax-only LiteralExpr.Introducer and literal text rather than obsolete evaluated-value/type AST metadata.

The first temporary consumer draft assumed obsolete FieldList.Fields and ast.ValueExpr APIs; current FieldList.Items and LiteralExpr source established the correct syntax boundary before baseline vectors were saved. The first contract draft combined identical literal/dialect-default comparisons in one boolean expression, which vet flagged as suspect-or; separate assertions preserve both checks without suppression. The first default-overlay target matched two return statements, so its script failed closed and was narrowed to the exact function. These construction failures are recorded separately and are not behavior RED evidence.

All three repositories passed go build ./..., go vet ./..., go test -race -shuffle=on -count=1 ./..., make lint (0 issues), and git diff --check. Both make generate-check commands ran after all full test suites ended, with no test/generation overlap. Lints ran sequentially. Both consumers passed independent temporary-modfile go mod tidy and uncached full tests with GOWORK=off and only a temporary local parserkit replacement. Real go.mod/go.sum files and resolved module configuration/checksum contents remain unchanged. Dialect verification uses /tmp/opencode/parserkit-ast-validation/go.work; parserkit uses GOWORK=off.

## Preservation inventory

The protected inventory includes every tracked non-Markdown file outside docs, including hidden build/configuration files, source and fixtures, plus the planned new test files. Fingerprints hash compact sorted JSON path-to-SHA256 maps; documentation and ignored task artifacts are excluded.

| Repository | Files before/after | Test entries before/after | Removed entries |
| --- | --- | --- | --- |
| parserkit | 78 / 78 | 122 / 122 | 0 |
| myparser | 284 / 285 | 1033 / 1040 | 0 |
| pgparser | 453 / 454 | 527 / 528 | 0 |

| Repository | Final protected inventory SHA-256 |
| --- | --- |
| parserkit | d937b780ccc1582102fd9337a675ffa36dc7dd723da6ca27ed7503ddcf2494a1 |
| myparser | 8a485fc4c9a7acee42f0ae6d669654073d846bacad3f4b315f6673cb8f217cf0 |
| pgparser | 580ad080e9f402c549e52be2f2028f8dad29ec3cca1b610e2269253888e95486 |

Only the existing MySQL charset test file differs in the original-file inventory. Both new files are tests. Every production source, catalog/mapping table, error/default/API declaration, original other test/helper body, module/configuration file, grammar/precedence/LR/generated parser, existing conflict artifact and fixture matches baseline. No parserkit file changes. Original TestGetAllCharsets matches after removing only the exact two approved restoration lines.

The seven pre-existing PG document deletions remain protected and unstaged: CHANGELOG.md, CODE_OF_CONDUCT.md, CONTRIBUTING.md, GRAMMAR_ALIGNMENT_BATCHES.md, GRAMMAR_RULE_MAPPING.md, PARSER_ALIGNMENT_TODO.md, SECURITY.md.

## Review and execution rulings

Author ponytail-review: Ship, zero concrete findings. Reviewed complete package test changes, production APIs and their default/error/encoding dependencies, the consumer program, type inference/introducer source, README library usage and gate evidence. Expected load is ordinary in-process parser-library use of immutable catalog/encoding data. This test-only change adds no runtime state, I/O, normalization or performance claim.

The one fresh read-only review returned Ready with zero Critical, zero Important and zero Minor findings. It independently checked the full changes and consumers, the original-body cleanup exception, all113 equal vectors, actual RED/overlay evidence and saved full gate outputs. It also ran go test -mod=readonly -race -shuffle=on -count=10 ./charset in both consumers, with both exit0, then confirmed stable hashes for all six reviewed files, unchanged heads, empty indexes, exact status paths and clean diff checks. No fix pass or second reviewer was needed; no minor findings are deferred. Full repository gates were not repeated by the reviewer; it checked their saved evidence.

- Continue inline in current main checkouts with authorized local commits under the approved design/workflow. Cost if wrong: local branches advance; remote state stays untouched.
- Review live uncommitted files against saved fingerprints before staging/committing to follow repository SOP. Cost if wrong: review evidence depends on file hashes until committed blobs are matched.
- Preserve the seven pre-existing PG document deletions without judging their contents or necessity. The user explicitly excluded them, and the reviewer confirmed their unchanged unstaged status. Cost if wrong: their rationale and any resulting documentation gaps remain unassessed.
- Limit codec/metadata verification to the approved preserved contracts and representative conversions rather than every external codec byte sequence, server encoding conformance, universal catalog completeness or a whole-repository security/performance audit. Every production byte remains unchanged. Cost if wrong: pre-existing codec, catalog, security or performance limitations outside these checks remain unassessed.

Local revisions:

- pgparser: c6a0b7b366006da1cc3d0ca38d200d0420a0e711, containing only the new charset test file.
- myparser: the commit containing this report, approved design, completed plan and two reviewed test files. Its protected fingerprint is above, avoiding a self-referential commit hash.
- parserkit: unchanged at f1f049a0d860b7899028c4ec01cd1c02a4b33f6b.

Each revision uses its explicit reviewed file manifest after all gates and review pass. Committed files are matched to reviewed source. Final handoff runs uncached full tests on all three final heads through task-done, verifies heads/committed manifests/test inventories/fingerprints/statuses, and removes only this task's ignored scratch. Current checkouts, sibling-task evidence and the seven pre-existing PG deletions remain preserved. Execution rulings survive in this committed report.

No dependency upgrade, /v2, compatibility shim, performance/security claim, remote push, tag, publication or unrelated cleanup is included.
