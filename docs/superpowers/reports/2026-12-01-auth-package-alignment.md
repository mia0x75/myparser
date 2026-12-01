# Auth package alignment verification

Status: all gates passed; the single fresh review's documentation finding is corrected and author-verified. Date: December 1, 2026.

## Changes and compatibility

The common identity facade is complete. MySQL adds (*UserIdentity).AuthIdentityString() string and (*RoleIdentity).String() string with the existing PG signatures. Each dialect uses its own private identityString helper. No shared runtime identity type or parserkit package is introduced.

Matched identity text uses only AuthUsername/AuthHostname, including empty matched fields, without falling back to supplied fields. Nil receivers return the empty string. CurrentUser continues to affect SQL Restore only. MySQL retains raw backtick-delimited diagnostics, including its existing handling of embedded backticks, separators and controls. PG retains backslash/@ escaping. These strings are diagnostic output, not SQL quoting or reversible identity serialization; the updated comments make the boundary explicit.

MySQL *RoleIdentity now implements fmt.Stringer. Direct pointer formatting, typed-nil pointer formatting and role pointer containers intentionally use identity text instead of their former default struct/pointer rendering. RoleIdentity values retain their default formatting. Existing supplied-user diagnostics and every existing PG string method retain their output.

Both identity structs, both dialects' Restore bodies, PG escapeIdentityPart and all four MySQL password helper bodies are byte-identical to baseline. RestoreFlags, CURRENT_USER handling, missing-host omission and sticky writer errors/short writes are preserved. MySQL's legacy password validation, algorithm, logging and errors remain unchanged; they are not copied into PG.

Production changes are confined to auth/auth.go in both consumers. Both auth/auth_test.go files append six public-behavior tests without changing any original test/helper function body. AST/model/parser/format/errors/driver/types consumers, parserkit, fixtures, grammar, precedence, LR tables, generated parsers, module configuration and dependencies are unchanged.

## Test-first evidence

Fresh go test -count=1 ./auth ./ast ./model ./tests baselines passed in both consumers before production edits. Original auth bytes, exported declarations, structs, complete test entry inventories, protected tracked files and caller references were captured in task-owned scratch.

Before implementation, four characterization tests passed on the unchanged production sources: TestIdentityDiagnosticContract, TestIdentityRestoreContract, TestIdentityRestoreWriterContract and TestIdentityJSONContract. They cover nil/empty/current/matched fields, missing components, Unicode, embedded backticks, separators, slashes and controls; native defaults, zero/case/keyword flags; contextual errors, late write failures, short writes and sticky errors; and JSON field/metadata preservation.

The first characterization draft incorrectly copied MySQL's default quote expectations into PG and expected raw rather than wrapped writer errors. Current PG format constants and parserkit RestoreWriter established double-quoted PG defaults and contextual %w wrapping. Tests were corrected to literal dialect defaults and errors.Is while requiring exact ctx.Err identity and no post-error writes. The vector program was also corrected to exercise each native default before production edits. These test-construction failures are not claimed as behavior RED.

TestMatchedIdentityContract and TestRoleIdentityStringerContract then ran before implementation. Existing public interfaces made missing methods testable without compilation errors: MySQL failed matched-method and role Stringer assertions, together with real direct/container fmt output assertions; PG passed. No vet bypass was needed. The smallest implementation restored both complete auth suites to GREEN.

Temporary compiler overlays subsequently prefixed each private helper's output. TestIdentityDiagnosticContract failed by output assertion in both dialects, with actual source bytes unchanged. Complete auth/AST/model/tests suites passed without overlays. All 252 saved identity, Restore, JSON and real-consumer vectors match before and after.

The first full-gate run reached MySQL lint after all build/vet/race-shuffle/generate checks passed. S1025 flagged the new bare fmt.Sprintf("%s", user) assertion as redundant. Both dialect tests were changed to a contextual identity=%s format so they still exercise fmt dispatch without a suppression. All full gates were rerun successfully after this test-only correction; production source is unchanged.

A task-owned synthetic program checks actual ast.UserSpec.SecurityString with absent, supplied and hashed authentication material: identity text is preserved and both credential representations remain redacted. It also checks model.ViewInfo.Definer serialization and roundtrips for nil, empty and fully populated identities. Password helper tests run unchanged with the full package and repository suites.

## Preservation inventory

Starting heads: parserkit f1f049a0d860b7899028c4ec01cd1c02a4b33f6b; myparser 68ab066c3c523285491638f3e4a4a735cc8a1a2d; pgparser 0f06cfa593b0e575e481f4573511527f5cd19830.

All exported declaration signatures are retained. The MySQL inventory grows from 9 to 11 only for the approved methods; PG stays at 7. Struct fields and types are retained verbatim. This count includes both identity type declarations and methods/functions, not individual fields.

| Repository | Protected files | Original test entries | Current entries | Removed |
| --- | ---: | ---: | ---: | ---: |
| parserkit | 78 | 122 | 122 | 0 |
| myparser | 284 | 1027 | 1033 | 0 |
| pgparser | 453 | 521 | 527 | 0 |

The protected inventory covers every tracked non-Markdown file outside docs, including hidden build/configuration files, source and fixtures. This is broader than the prior errors report's inventory, so file counts are not directly comparable. Original tests and protected function bodies match baseline. Generation has finished; all protected files outside the two auth files per dialect match baseline, including grammar, generated parsers and module configuration.

Final SHA-256 fingerprints below cover compact sorted JSON path-to-SHA256 maps for these inventories. Markdown records and task-owned ignored artifacts are excluded.

| Repository | Final protected inventory fingerprint |
| --- | --- |
| parserkit | d937b780ccc1582102fd9337a675ffa36dc7dd723da6ca27ed7503ddcf2494a1 |
| myparser | ca617ddffc272833e4d5a0868abce71b3787272d490f8bfec7744efe48bbe9a9 |
| pgparser | eb7bd8f804ac7866d9b9645587adf884b5c89af3d2771724feaf41bb700112cf |

The seven pre-existing PG document deletions remain protected and unstaged: CHANGELOG.md, CODE_OF_CONDUCT.md, CONTRIBUTING.md, GRAMMAR_ALIGNMENT_BATCHES.md, GRAMMAR_RULE_MAPPING.md, PARSER_ALIGNMENT_TODO.md, SECURITY.md.

## Gates, reviews and revisions

All three repositories passed go build ./..., go vet ./..., go test -race -shuffle=on -count=1 ./..., make lint (0 issues), and git diff --check. Both consumers passed make generate-check after every race/shuffle test run ended. No tests overlapped generation, and lints ran sequentially. Both consumers passed independent temporary-modfile tidy and uncached full tests; excluding the temporary parserkit replacement, module configuration and checksum bytes match their real files.

The toolchain is Go 1.27.4; real module directives remain 1.27.3. Dialect commands use the external validation workspace; parserkit uses GOWORK=off. Independent consumer commands use GOWORK=off and temporary modfiles only.

Author ponytail-review: Ship, zero concrete findings. It covers both complete auth diffs/tests, SecurityString/ViewInfo and role parsing, the real vector program, native formatting/writer behavior, README-described library usage and full gates. Assumed load is normal diagnostic formatting of finite identity names. No new shared state, network/storage or authentication mechanism is introduced. The independent review result is recorded below.

The one fresh read-only reviewer found zero Critical, zero Important and one Minor issue: this report incorrectly said RoleIdentity values retained a pointer method set. It returned Not Ready under the repository's zero-issue rule until that documentation was corrected. The report now states exactly that *RoleIdentity implements fmt.Stringer and RoleIdentity values retain default formatting. A task-owned assertion program confirmed the method sets with reflection and verified value output `{r h}` versus pointer output `` `r`@`h` ``; the pointer also has a compile-time fmt.Stringer assertion. No production or permanent test code changed after the successful full gates.

The final author pass verified the corrected report against the receiver declaration and assertion output: Ship, no outstanding findings or deferred minors. No second independent review was dispatched. The reviewer independently confirmed all three protected fingerprints, original structs/tests/helpers/Restore/password/escape bodies, the 252 equal vectors, saved gate records, empty indexes and preserved PG deletions. Its exclusions were the legacy password protocol's full security, new diagnostic/log sanitization or reversible encoding, nil Restore policy redesign, unrelated repository behavior and the rationale for PG's pre-existing document deletions. The corresponding decisions and limits are recorded below.

Local revisions:

- pgparser: eba4dc010ceecae42cdf10a9bf97b013485ae173.
- myparser: the commit containing this report, approved design and completed plan; its reviewed protected source fingerprint is above, avoiding a self-referential commit hash.
- parserkit: unchanged at f1f049a0d860b7899028c4ec01cd1c02a4b33f6b.

Each consumer revision uses its explicit file manifest after passing gates and review closure. Committed source blobs are matched to the reviewed files. Final handoff runs fresh uncached full tests on all three final heads through task-done, then verifies heads, committed manifests, original test inventories, source fingerprints and repository status before deleting only this task's ignored scratch. Existing checkouts, sibling tasks' evidence and the seven pre-existing unstaged PG deletions are preserved. All execution rulings remain in this committed report.

## Execution rulings

- Continue inline in current main checkouts with authorized local commits under the user's explicit approval. Cost if wrong: local branches advance; remote state stays untouched.
- Review live uncommitted diffs with saved source fingerprints before committing, as repository SOP requires. Cost if wrong: review evidence depends on file hashes until final committed blobs are matched.
- Correct the reviewer's Minor factual API documentation error instead of deferring it: the user's zero-issue SOP takes precedence over the generic executor's deferred-minor rule. Only prose changed, verified against actual pointer/value method sets and formatting. Cost if wrong: there is no second independent review of that final prose correction; author verification is the closure evidence.
- Preserve the MySQL legacy password protocol and limit this task to identity facade alignment, rather than undertaking a new password security audit. Cost if wrong: existing legacy-protocol security limitations remain unassessed by this task.
- Preserve approved diagnostic rendering without adding SQL/log sanitization or reversible encoding guarantees. Existing and new diagnostic strings retain their documented formatting boundary. Cost if wrong: untrusted identity text still requires appropriate handling at SQL/log/serialization boundaries.
- Preserve nil Restore policy and PG's seven pre-existing deletions, and leave unrelated repository functionality outside this bounded review. Cost if wrong: existing nil-Restore behavior, deletion rationale and unrelated defects remain unassessed.

No new dependency, compatibility shim, module version, authentication protocol, password security guarantee, performance claim, push, tag, publication or unrelated cleanup is included.
