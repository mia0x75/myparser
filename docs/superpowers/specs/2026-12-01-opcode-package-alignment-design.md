# Opcode package alignment

Status: approved on December 1, 2026. The user selected the recommended design, including the MySQL unknown-opcode diagnostic change and the subsequent verification, review, and local commits.

## Intent and scope

Continue the directory-by-directory alignment after parser, tests, ast, and format. Align the complete opcode packages in myparser and pgparser while preserving valid SQL output and PostgreSQL-only operations. Use the existing parserkit operator numbering as the authority rather than maintaining a third independent sequence.

The next directory is the executor's recommendation; the user requested continuing to the next directory without naming one. This is a small package alignment covering two source files and their tests, not a new expression model.

## Current evidence

- Starting commits: parserkit f1f049a0d860b7899028c4ec01cd1c02a4b33f6b; myparser 6e9db53bf89fd644d49d61a540a9f23bc8c18684; pgparser 5adb77a7db0106574867918f9e97686f733321c8.
- Both directories contain opcode.go and opcode_test.go. Both define Op as int, an exported Ops name map, a private SQL literal map, and String, Format, and Restore methods.
- Both have the same first 30 constants and values. PostgreSQL adds nine JSON operation constants. parserkit/ast.Operator already defines all corresponding values, including zero as OperatorUnknown.
- Both String methods consult Ops. Unknown values return an empty string in MySQL and Op(n) in PostgreSQL. Their Format methods have the same difference. Both Restore methods reject unknown values and preserve context writer errors for known values.
- AST binary/unary nodes explicitly convert shared Operator values to dialect Op during formatting/restoration. Other consumers include comparison nodes, parser helpers, and types.InvOp2 diagnostics. PostgreSQL textual operators remain on OpName and are separate from this numbered API.
- Current tracked-source searches found no Ops element writes outside its declaration. Its public mutability remains part of the existing API.
- Fresh go test -count=1 ./opcode ./ast ./types passed in both consumers with the established temporary workspace. Graph-assisted discovery covered both entire opcode directories; exact source reads supply the current PostgreSQL AST evidence where graph metadata is stale.

## Approaches

1. Bind existing dialect constants explicitly to their corresponding parserkit/ast.Operator constants. Retain the dialect-defined Op type, maps, and methods; align unknown-value diagnostics to PostgreSQL's existing behavior. This is the executor's recommended approach: one numbering authority, unchanged valid syntax, and no new package or API.
2. Align only the methods and tests while retaining independent iota sequences. This is a smaller source change but leaves the existing numeric coupling dependent on three independently maintained lists. It is not recommended for the requested package alignment.

A new parserkit/opcode package or a new formatting abstraction would duplicate an existing shared enum or add indirection without removing the dialect tables. Neither is proposed.

## Proposed contract

- Keep each public type, constant name, constant value, Ops entry, method signature, and underlying int representation. Keep Op as a dialect-defined type; use explicit constant conversions to link it to the existing shared enum.
- Keep PostgreSQL's nine JSON operations on the PostgreSQL facade. Do not add them to MySQL or change shared enum membership.
- Keep every valid operator's String, Format, and Restore output byte-for-byte unchanged, including whitespace, punctuation, and restore flag behavior.
- Unify unknown String and Format results as Op(n), including zero, negative values, and values beyond the last supported opcode. Restore continues to return an error and emit no operator text for an unsupported value. MySQL's unknown-value diagnostic change is intentional and also becomes visible in errors produced by types.InvOp2.
- Preserve Ops as the existing mutable exported map. Do not replace it with a copy, accessor, immutable table, or registration mechanism. Preserve each map's current interaction with String and SQL restoration.
- Align method organization and test responsibilities across both packages. Preserve existing test function names and valid cases; update the MySQL zero-value expectation for the approved diagnostic change. Add explicit tests for frozen numeric mappings, complete supported-operation output, unsupported values, restore flags, and observable writer failures. Test expectations must not derive their expected SQL from the same production literal map.

## Boundaries

Expected production changes are confined to myparser/opcode/opcode.go and pgparser/opcode/opcode.go. Existing callers should keep compiling without source changes. Their affected behavior must still be exercised by full tests. An unexpected need to change caller code is a scope finding, not permission for a broad rewrite.

Keep parserkit source, both grammars, generated parsers, AST storage, fixtures, dependency files, and dialect parsing rules unchanged. Preserve PostgreSQL's seven pre-existing unstaged document deletions. Add no compatibility shim, dependency, new module path, push, tag, or publication.

## Verification and completion

- Save complete public declaration/value inventories, original test entries, source/config/fixture hashes, and starting Git states before implementation.
- Observe the MySQL unknown-opcode regression fail before changing production code, then verify the aligned contract. Confirm all 30 common constants and all nine PostgreSQL extensions retain their saved integer values and shared mappings.
- Run focused opcode/AST/type tests, then full build, vet, race/shuffle tests, and lint. Run lints sequentially and generated-parser checks separately from tests.
- Verify both consumers independently with GOWORK=off and temporary modfiles; leave real module files and checksums untouched.
- Complete ponytail-review and one fresh whole-change review, fix material findings with a failing regression, and rerun applicable gates.
- Record intentional differences, conservation evidence, and verified revisions. Finish under the established inline execution and local-commit authorization, using explicit file manifests that exclude the protected deletions.

Continue with the established inline execution method. The design approval covers the diagnostic behavior change, verification, review, and local commits; no additional implementation-method decision is open.
