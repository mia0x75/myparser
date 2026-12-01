# Auth package alignment

Status: approved on December 1, 2026. The user selected the recommended design, including implementation, verification, one independent review and local commits.

## Goal and current evidence

Continue package alignment after errors. The executor recommends auth next: align its common identity facade while preserving dialect-specific rendering and MySQL's existing password-protocol helpers. This is a small, bounded package change.

Starting heads: parserkit f1f049a0d860b7899028c4ec01cd1c02a4b33f6b; myparser 68ab066c3c523285491638f3e4a4a735cc8a1a2d; pgparser 0f06cfa593b0e575e481f4573511527f5cd19830.

Both auth packages contain auth.go and auth_test.go. Complete graph searches returned 30 MySQL and 16 PG symbols, with no continuation; current source reads confirmed both complete packages. UserIdentity fields and both identity Restore implementations match structurally. PG additionally has UserIdentity.AuthIdentityString and RoleIdentity.String. MySQL additionally exposes CheckScrambledPassword, Sha1Hash, EncodePassword and DecodePassword.

MySQL UserIdentity.String renders raw components between backticks; PG escapes backslashes and @ characters without adding quotes. Neither diagnostic representation is SQL restoration. Both Restore methods use the dialect RestoreCtx writer and return its sticky error.

Direct consumers include ast.UserSpec.SecurityString, model.ViewInfo.Definer, MySQL ast.AuthOption-related password encoding, and PG role parsing. Current source reads verified these paths. Fresh go test -count=1 ./auth ./ast ./model ./tests passed in both consumers. Coverage checks found no recorded scope gaps; PG ast/misc.go and parser/names.go metadata is stale, so their current source, rather than old graph line numbers, is the evidence.

## Approaches

1. Complete the common identity facade while preserving existing dialect output. Add MySQL's missing matched-user and role string methods and give each dialect a private identityString(username, hostname string) string used by its identity diagnostic methods. Add contract coverage for identity rendering, Restore, consumer redaction and JSON preservation. This is the executor's recommendation: it aligns the API with a small localized change and keeps existing consumers stable.
2. Add characterization tests and document the differences without changing production code. This avoids new APIs but leaves the common facade incomplete.

The user approved approach 1, including MySQL RoleIdentity's new fmt.Stringer behavior. Moving these identities into parserkit is unnecessary and would mix matched privilege metadata into its pure-syntax boundary. Applying PG escaping to MySQL would change existing diagnostic output, so that is outside the approved approach.

## Recommended contract

- Preserve every existing public function, method, struct field, field type and concrete dialect type. Keep UserIdentity and RoleIdentity in their existing auth packages; do not introduce parserkit/auth or aliases to shared runtime identity types.
- Add MySQL (*UserIdentity).AuthIdentityString() string using AuthUsername/AuthHostname, and (*RoleIdentity).String() string using Username/Hostname, matching the existing PG method shapes. No fallback from matched fields to supplied username/hostname is added.
- Nil receivers of the new string methods return the empty string, matching existing identity string methods. Non-nil empty identities retain the dialect's ordinary two-component rendering. CurrentUser affects Restore only; diagnostic string methods continue to render their stored fields.
- MySQL's private identityString retains the current fmt.Sprintf backtick representation exactly, including the current treatment of embedded backticks, separators, slashes and control characters. PG's helper preserves its existing escapeIdentityPart behavior byte-for-byte. Do not claim either diagnostic string is safe SQL or a reversible identity serialization.
- Adding MySQL RoleIdentity.String deliberately makes *RoleIdentity implement fmt.Stringer. Generic fmt output that uses Stringer, including roles inside formatted containers, will use the new backtick identity text instead of the former default struct representation. This is the only intentional change to existing generic formatting behavior and must be tested explicitly.
- Preserve Restore bodies and their current nil-receiver policy. Retain CURRENT_USER handling, omission of @ when hostname is empty, dialect RestoreFlags, escaping and ctx.Err()/short-write propagation. Fix stale Node-interface comments without adding AST Node/Visitor methods.
- Keep MySQL CheckScrambledPassword, Sha1Hash, EncodePassword and DecodePassword bodies byte-for-byte unchanged, including validation, accepted hash forms, errors, logging and legacy protocol behavior. They remain MySQL-only public APIs; do not copy them into PG or replace their algorithm as part of identity alignment.
- Preserve ast.UserSpec.SecurityString redaction of supplied or hashed authentication material and its identity text. Preserve identity JSON fields and model.ViewInfo.Definer serialization; Stringer is not a new JSON or text marshaling interface.

## Scope and verification

Expected production edits are confined to both auth/auth.go files. Extend both existing auth/auth_test.go files without removing or rewriting original test function bodies. No consumer, model, AST, parser, format, errors, driver, type, fixture, module or dependency changes are expected.

Before production changes, save API/test inventories, original auth bytes, identity diagnostic/Restore/JSON vectors and protected hashes. Characterize existing strings for nil/empty/current-user/matched metadata and difficult component text, plus Restore flags and writer-error behavior. Preserve the MySQL password helper bodies and run their existing tests unchanged.

Add public-behavior tests for the missing MySQL methods and fmt.Stringer consumer behavior. Missing-symbol compilation failures establish the absent API only, not behavior RED. Verify output assertions through a temporary compiler-overlay mutation, requiring actual assertion failures and then complete auth GREEN with real source bytes unchanged. Refactor helper usage only after existing-output characterization passes.

Run focused auth/AST/model/parser tests and a task-owned real consumer check for SecurityString password redaction and ViewInfo.Definer JSON, using synthetic input only. Verify all baseline vectors, exported declarations, original tests and password helper bodies. Then run three-repository build, vet, race/shuffle tests, sequential lint, separate generated-parser checks after all tests, and independent GOWORK=off temporary-modfile tidy/full tests.

Complete ponytail-review and one fresh whole-change review before explicit-manifest local commits, followed by uncached tests on final heads, blob/fingerprint/status checks and cleanup of only this task's scratch. Continue the established inline/current-checkout method after approval.

Freeze grammar productions, precedence, LR tables, generated parsers, existing conflicts, parserkit, real module files and dependencies. Preserve the seven pre-existing unstaged PG document deletions. No new authentication protocol, security guarantee, dependency, compatibility shim, /v2 module, push, tag, publication or unrelated cleanup is included. This is not a password-protocol security audit or a redesign of identity escaping.

Exploration changed only this design file. Implementation follows the approved contract above and the established inline/current-checkout method.
