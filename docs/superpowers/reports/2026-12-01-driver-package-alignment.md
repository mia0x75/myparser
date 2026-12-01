# Driver package alignment verification

Status: final gates and both reviews passed. Date: December 1, 2026.

## Scope and behavior

Both drivers now use a private valueExprString(*ValueExpr) string to produce complete diagnostic text, followed by the same fmt.Fprint call in Format. MySQL's inline conversion switch was extracted without changing its branches or decimalString helper. PostgreSQL's existing helper now owns quoting and the <unsupported> placeholder, eliminating its unused private error protocol and the errors import.

The existing public API is preserved: all ValueExpr fields, native Datum/FieldType types, constructor signatures, and exported methods remain unchanged. ValueExpr remains a runtime value outside parserkit Node/ExprNode/Visitor; it exposes neither Restore nor Accept. Comments that still described pending AST removal or a shared Restore helper were corrected.

No public behavior change is intended. MySQL retains boolean formatting, charset introducers, 73-81 digit fraction handling, and ToString/GetValue fallback. PostgreSQL retains its own decimal text and unsupported-kind placeholder. Both retain fmt.Fprint writer dispatch and their void Format signature; writer failures remain unreported by this existing diagnostic API.

NewDecimal, NewHexLiteral, NewBitLiteral, and NewValueExpr bodies are byte-for-byte unchanged. In particular, MySQL keeps its truncation/overflow conversion and warning behavior through parser.toDecimal, while PostgreSQL keeps its native decimal errors through ast.NewDecimal. No shared runtime type, dependency, compatibility API, parser/AST caller edit, grammar change, or fixture change is included.

## Test and mutation evidence

Both original driver/AST/types/parser-test suites passed before edits. New public-behavior characterization tests passed on the original sources, before either refactor:

- TestValueExprDiagnosticContract pins literal output for null, booleans, signed/unsigned limits, floats, string/byte escaping, empty/binary/hex/bit values, and charset metadata. MySQL additionally asserts exact raw/interface/sentinel fallback text.
- TestValueExprDecimalDiagnostics covers scale, 72/73/81 digit positive fractions, and negative long fractions, with deliberately different dialect expectations.
- TestNewValueExprRetainsRuntimeMetadata covers the default -1 projection offset, existing pointer/typed-nil reuse, flags/offset retention, SetType copy semantics, and GetType live mutation observed by Format.
- TestLiteralConstructors checks concrete dialect result types, decoded bytes, empty/odd/invalid inputs, and the first Format consumer result.
- TestNewDecimalDiagnostics fixes native decimal result types and values, trailing-text policy, invalid numbers, fractional truncation, and signed overflow. MySQL asserts SQL error 1292 and its truncated-value message; PG asserts its native error sentinels and result values.
- TestValueExprFormatWriterFailure verifies the existing void failure/short-write policy and fmt.Fprint's Write dispatch, including writers that also implement WriteString.
- PG gains TestValueExprIsNotANode and exact <unsupported> assertions for every publicly constructible unsupported kind in its driver test cases: duration, enum, set, time, bit-column, interface, and JSON.

To prove the new output assertion detects a regression, a temporary Go compiler overlay replaced each original formatter's NULL result with WRONG_NULL. TestValueExprDiagnosticContract/null failed for the expected output mismatch in each dialect. Removing the overlay restored complete driver test success. Finally checks verified tracked source bytes never changed during this mutation check; no temporary formatting mutation is retained.

The first PG characterization build exposed a test-only reference to the MySQL-only charset-introducer flag. After checking the current PG flag declarations, the test was corrected to use PG's existing charset metadata. This compile error was not counted as behavior RED evidence.

After extracting MySQL's helper, its focused suites passed while PG source still matched baseline. After the PG refactor, its focused suites passed too. All 27 saved diagnostic/constructor vectors per dialect remained identical after each step, including concrete result types, values, errors, and formatting.

## Preservation and final gates

Starting heads: parserkit f1f049a0d860b7899028c4ec01cd1c02a4b33f6b; myparser 5611bbec7599bd4e1c14fcadb4f7da2ef164281a; pgparser c8f9e3b7f9dc9bcb08c2e3e89641d1572592a89f.

All 13 public declaration entries per driver match the saved inventory, including field structure. Every original driver test function body remains verbatim; no original test entry or case was removed.

| Repository | Original test entries | Current entries | Removed |
| --- | ---: | ---: | ---: |
| parserkit | 122 | 122 | 0 |
| myparser | 1012 | 1018 | 0 |
| pgparser | 508 | 516 | 0 |

Only driver/value_expr.go and driver/value_expr_test.go are changed among existing tracked source/configuration/testdata files in either consumer. All protected grammar, generated-parser, shared-source, AST/type, fixture, module, Makefile, and lint-configuration hashes match baseline.

All three repositories passed go build ./..., go vet ./..., go test -race -shuffle=on -count=1 ./..., make lint (0 issues), and git diff --check. Both consumers passed make generate-check after all three repository test runs finished. Lints ran sequentially. Both consumers independently passed tidy and uncached full tests using GOWORK=off temporary modfiles; after excluding the temporary parserkit replacement, their module configuration and checksum bytes match the real files.

These SHA-256 fingerprints cover compact sorted JSON path-to-SHA256 maps of saved source/configuration/testdata inventories. Markdown records and ignored task artifacts are excluded; generated files were rechecked after generation completed.

| Repository | Files | Verified source fingerprint |
| --- | ---: | --- |
| parserkit | 76 | 3f3416dee5f546f8df21527c0b30170ca2e411685679148b20c41d19a3c35bfc |
| myparser | 273 | cdc55a1172be0e2a94cb302987969c27c4d53e89f124b319c000ea05851f974a |
| pgparser | 443 | 7eb8344b866a6e2b712beb89049efd3b5faf4a241c7271d090427e580a5459f4 |

The seven original PostgreSQL deletions remain protected and unstaged: CHANGELOG.md, CODE_OF_CONDUCT.md, CONTRIBUTING.md, GRAMMAR_ALIGNMENT_BATCHES.md, GRAMMAR_RULE_MAPPING.md, PARSER_ALIGNMENT_TODO.md, SECURITY.md.

## Review and local revisions

Author ponytail-review: Ship, zero concrete findings. Assumed load is ordinary parser-library diagnostic formatting with per-call writers. No new shared state, registration, or traversal is introduced.

The single fresh, read-only whole-change reviewer returned Ready with zero Critical, Important, and Minor findings. It independently confirmed the MySQL switch is unchanged, PG output/writer dispatch remains equivalent, all public declarations and original constructor/test bodies are preserved, the three source fingerprints match, and all 54 vectors agree. It checked saved full-gate results rather than rerunning full gates, generation, or benchmarks. No fix pass, re-review, or deferred minor findings were necessary.

The reviewer set aside pre-existing README/deletion questions, redesign of nil/writer-error policies, and fabrication of non-public PG Datum states. These decisions follow the approved scope and are recorded below.

Local revisions:

- pgparser: 8bceafd19dbcad3a2548f3d65575ad64e49c0269.
- myparser: the commit containing this report and completed plan. Its verified source fingerprint appears above, avoiding a self-referential commit hash.
- parserkit: unchanged at f1f049a0d860b7899028c4ec01cd1c02a4b33f6b.

Both commits use explicit file manifests after verification and review; all committed driver blobs are matched to the tested source. No source or test changes followed the successful gates or either review. Final handoff includes a fresh uncached test run on all three repositories and verification of heads, source fingerprints, indexes, and final statuses. Only this plan's ignored scratch directory is removed after that check; the existing checkouts and earlier tasks' evidence remain in place.

## Execution rulings

- Continue inline in the existing main checkouts and make explicit local commits after verification/review, under the user's existing authorization. Cost if wrong: local branches advance; remote state remains untouched.
- Use public-behavior characterization plus a restored formatting mutation for RED-to-GREEN because behavior is intentionally preserved. Cost if wrong: structural helper shape is verified by inspection, while permanent tests guard observable behavior.
- Review live working-tree diffs before commits because repository SOP requires review before any commit. Cost if wrong: reviewed file fingerprints remain the evidence until final committed blobs are matched to them.
- Leave existing README installation/registration text and the seven protected PG document deletions outside this change. Cost if wrong: existing documentation inaccuracies and deletion rationale remain unassessed here.
- Preserve existing nil-receiver/argument and writer-error policies, as approved. Cost if wrong: callers retain the existing panic/error-reporting limits of diagnostic methods.
- Do not fabricate private sentinel or invalid PG Datum kinds through unsafe/reflection. Cost if wrong: those internal states have no new executable test; their unchanged placeholder mapping is checked by source inspection.

No push, tag, publication, dependency upgrade, nil-receiver policy change, unsafe Datum construction, or performance study is included. parserkit v1.1.0 continues to resolve through external temporary validation wiring; real module files contain no local replacement.
