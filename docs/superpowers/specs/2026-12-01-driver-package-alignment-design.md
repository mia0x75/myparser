# Driver package alignment

Status: approved on December 1, 2026. The user selected the recommended design, including implementation, verification, review, and local commits, then requested continuation.

## Intent and scope

Continue the directory-by-directory alignment after parser, tests, ast, format, and opcode. Align the complete driver packages while preserving their dialect-specific runtime values and public behavior. The executor recommends driver as the next directory; the user requested the next alignment without naming a directory.

This is a small structural and contract-test change. It introduces no new public API or diagnostic policy.

## Starting evidence

- Starting commits: parserkit f1f049a0d860b7899028c4ec01cd1c02a4b33f6b; myparser 5611bbec7599bd4e1c14fcadb4f7da2ef164281a; pgparser c8f9e3b7f9dc9bcb08c2e3e89641d1572592a89f.
- Both directories contain value_expr.go and value_expr_test.go. Both expose NewDecimal, NewHexLiteral, NewBitLiteral, NewValueExpr, and the same ValueExpr fields and public methods.
- ValueExpr is a runtime value outside the shared Node/ExprNode/Visitor contract. MySQL already tests this boundary; PostgreSQL lacks an equivalent driver test.
- MySQL's Format contains its kind switch inline. PostgreSQL delegates to valueExprString returning a string/error pair, although Format is its only caller and turns errors into the literal <unsupported>. Comments mentioning a shared Restore helper are stale; neither driver type exposes Restore.
- MySQL preserves decimal truncation/overflow policy, long fractional diagnostic text, charset introducers, and its ToString/fallback handling for special kinds. PostgreSQL retains its own Decimal constructor policy and renders unsupported kinds as <unsupported>.
- Both constructors retain an existing ValueExpr pointer and initialize new projection offsets to -1. NewDecimal/NewHexLiteral/NewBitLiteral are explicit adapters, with MySQL parser consumers and PostgreSQL ast wrapper consumers.
- Fresh go test -count=1 ./driver passed in both modules. Graph discovery covered both whole driver directories; exact current source reads verified the PostgreSQL ast wrappers where graph metadata is stale.

## Approaches

1. Give both dialects the same private diagnostic pipeline: valueExprString(*ValueExpr) string produces the complete diagnostic text, including kind-specific quoting, and Format writes that string with fmt.Fprint. Preserve dialect-specific switch branches and constructor policies. Add matched public-contract tests while retaining each dialect's existing cases. This is the recommended approach because it aligns responsibilities and removes PostgreSQL's unused internal error protocol without changing output.
2. Add missing tests and correct comments while retaining the current inline-versus-helper split. This changes fewer production lines but leaves the package architecture different. It is a valid smaller alternative, not the recommended complete structural alignment.

Moving Datum, FieldType, or a runtime formatting abstraction into parserkit would cross the established syntax-only boundary and is not proposed. Neither approach changes shared AST ownership.

## Proposed contract

- Preserve all exported names, signatures, fields, concrete dialect types, pointer reuse, flags, metadata access, and projection offsets. Preserve current typed-nil constructor behavior; add no new nil-receiver or nil-argument policy.
- Preserve every currently supported diagnostic output byte-for-byte: null, signed/unsigned integers, boolean flags, floats, strings/bytes, decimal values, and binary literals. Keep MySQL charset introducers, long-fraction decimal formatting, and special-kind fallback. Keep PostgreSQL's <unsupported> output for its currently unsupported kinds.
- Use the same private helper signature and small Format body in both source files. Helpers remain in their dialect packages. Keep Format's existing void signature and writer-error behavior; retain fmt.Fprint so writer dispatch is unchanged.
- Keep NewDecimal and both binary literal decoders unchanged. Preserve MySQL warning/truncation/overflow handling and PostgreSQL's existing exact constructor results and errors. Test these boundaries with literal inputs and expected dialect outcomes rather than unifying their semantics.
- Retain the same public ValueExpr constructor and metadata methods. Characterize default projection offset, existing-pointer identity, typed-nil passthrough, and the live type-metadata accessor without changing their behavior.
- Add the missing PostgreSQL non-AST boundary and formatting/special-kind tests. Preserve all original test function names and cases. Common input classes and assertions should line up; explicit dialect-only expectations should remain visible.
- Replace obsolete migration and Restore-sharing comments with accurate runtime-only diagnostic descriptions.

## Boundaries and compatibility

Expected production edits are limited to myparser/driver/value_expr.go and pgparser/driver/value_expr.go, with tests in their existing value_expr_test.go files. Existing callers should require no edits. An unexpected caller change is a scope finding, not permission for a larger rewrite.

Keep parserkit source, grammars, generated parsers, AST storage, types implementations, fixtures, dependency files, and PostgreSQL's seven pre-existing unstaged document deletions unchanged. Add no global registration, compatibility shim, dependency, push, tag, or publication. No public behavior change is intended.

## Verification and completion

- Save complete public declarations, source/config/fixture hashes, original test entries, diagnostic baseline vectors, and starting Git states.
- Run added public-behavior characterization tests before restructuring; expect them to pass on the current implementation. Use a temporary, fully restored formatting mutation to confirm the new assertions detect wrong output. Do not add permanent tests coupled to the private helper's source shape.
- Reorganize one dialect at a time, then compare literal diagnostic expectations, constructor results/errors, non-AST identity, and affected real parser/AST consumers.
- Run focused driver/AST/types/parser tests, then full build, vet, race/shuffle tests, lint, and both generated-parser checks. Keep generation separate from tests and run lints sequentially.
- Independently tidy/test both consumers with GOWORK=off temporary modfiles; keep real module files and checksums unchanged.
- Complete ponytail-review and one fresh whole-change review. Fix material findings with failing regressions, repeat applicable gates, and make authorized local commits with explicit file manifests.
- Record dialect boundaries, preservation evidence, rulings, and verified revisions. Continue the established inline execution/local-commit method after design approval.

Continue the established inline execution and local-commit method. No additional design or execution-method decision is open.
