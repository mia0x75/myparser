# Errors package alignment verification

Status: all gates and both reviews passed. Date: December 1, 2026.

## Scope and intentional behavior changes

Both errors facades now traverse single-error Unwrap links before falling back to legacy Cause links. A present Unwrap method wins even when it returns nil. Cause stops at a multi-error branch rather than choosing an arbitrary leaf. MySQL stack detection uses this same traversal, so a standard wrapper around a recorded stack no longer triggers another capture.

MySQL Errorf delegates formatting and single/multiple %w semantics to fmt.Errorf and records a stack at the public Errorf caller. Ordinary non-wrapping errors retain their own root identity and the existing stack formatter. PG Annotatef now returns immediately on nil input without invoking formatting callbacks. These are the explicitly approved extensions; ordinary error messages and annotation formatting remain unchanged.

MySQL adds Diagnostic and AsDiagnostic with the existing PG signatures, reusing parserkit/diagnostic and parserkit/loc directly. The constructor preserves the supplied code, message, span and cause, with SeverityError. Lookup preserves standard errors.As behavior, including joined chains and typed-nil matches. No code/SQLSTATE inference or new shared error type is added.

MySQL Frame/StackTrace and stack.go are unchanged. PG retains identity Trace/AddStack and message-only ErrorStack. MySQL retains existing stack policies for New, ordinary Errorf, Trace, AddStack, Annotate and Annotatef, including the existing Trace first frame and multiline annotation format. A standard fmt.Errorf wrapper does not forward an inner error's custom %+v output; detecting its existing stack avoids duplicate capture but does not restore formatting suppressed by that standard wrapper. No new guarantee is made for cyclic/malformed chains, nil receiver methods or invalid program counters.

Production changes are limited to errors/errors.go in each consumer. No callers, parserkit, dialect SQL-error types, AST, driver/types implementations, fixtures, grammar productions, precedence, LR tables, generated parsers, module configuration, or dependencies are intentionally changed.

## Test-first and compatibility evidence

Fresh focused errors/dialect/types/parser-test baselines passed before edits. MySQL initially had no errors package tests; PG's two original test function bodies remain verbatim.

Before production edits, ordinary error text, identity, annotation chains, nil behavior, and MySQL stack reuse/caller attribution/Frame/StackTrace formatting were characterized and passed. Caller positions are derived from runtime metadata, without fixed line numbers or absolute paths. The first test draft incorrectly assumed Error() colon order in annotation stacks; current withMessage.Format confirmed its existing root-newline-annotation behavior, and expectations were corrected before production edits. This test error is not counted as RED evidence.

Observed behavior RED preceded fixes:

- MySQL Cause failed on standard/mixed chains and Unwrap precedence, including a nil standard link; Errorf lost single/multiple %w chains; standard wrapping led to duplicate stack capture.
- PG Cause failed on legacy/mixed chains, and nil Annotatef invoked its Stringer argument.
- Automatic vet initially rejected %w calls to the old MySQL Sprintf-based Errorf before tests ran. The RED command temporarily used -vet=off to observe actual assertion failures. Normal-vet errors tests and all final vet commands remain required; no static bypass is retained.

After minimal fixes, normal-vet errors tests and both complete focused suites passed. New Diagnostic contract tests were written before adding MySQL's missing functions. A test draft used loc.InvalidSpan as a value; source confirmed it is a function and the calls were corrected. PG passed the shared contract and MySQL reported the intended missing symbols; these compilation errors are not claimed as behavior RED. After adding the facade, a compiler overlay changed SeverityError to SeverityWarning and triggered the expected contract assertion in each dialect; removing the overlay restored full errors test success without changing tracked source bytes.

Permanent tests cover standard/legacy/mixed chains, protocol precedence, joined-branch identity, sentinel/typed errors through %w and errors.Is/As, nil annotation callbacks, diagnostic metadata/pointer identity/joined lookup/typed-nil matching, ordinary message formatting, and dialect stack policies. MySQL also checks the first frame for wrapped Errorf and retains Frame/StackTrace formatting coverage.

All 16 saved ordinary message/format vectors match before and after. A task-owned temporary consumer program passed real mysql/postgres Error.Equal, ErrClass.EqualClass and ErrorEqual checks through standard, dialect and mixed wrappers, including negative class checks and errors.As lookup. Consumer production files are unchanged.

## Preservation inventory

Starting heads: parserkit f1f049a0d860b7899028c4ec01cd1c02a4b33f6b; myparser acf7015c6941da39007d6e392afa022a69025a89; pgparser 8bceafd19dbcad3a2548f3d65575ad64e49c0269.

All existing exported declarations are retained. MySQL's inventory grows from 24 to 26 entries only for Diagnostic/AsDiagnostic; PG stays at 10. The count includes exported receiver methods and MySQL Frame/StackTrace declarations.

| Repository | Original test entries | Current entries | Removed |
| --- | ---: | ---: | ---: |
| parserkit | 122 | 122 | 0 |
| myparser | 1018 | 1027 | 0 |
| pgparser | 516 | 521 | 0 |

Original source/configuration/fixture inventories contain 76 parserkit, 273 MySQL and 443 PG files. MySQL adds errors/errors_test.go; only errors/errors.go and errors/errors_test.go per consumer differ. All other protected source/configuration/fixture hashes, including grammar and generated files, match baseline after generation finished.

All three repositories passed go build ./..., go vet ./..., go test -race -shuffle=on -count=1 ./..., make lint (0 issues), and git diff --check. Both consumers passed make generate-check after every test run had finished. Lints ran sequentially. Both consumers independently passed tidy and uncached full tests using GOWORK=off temporary modfiles; excluding the temporary parserkit replacement, configuration and checksum bytes match their real module files.

The first full gate run stopped at MySQL lint's ST1008 warning in new caller-characterization closures. Their error-first return order was changed to error-last, and all full gates above were rerun successfully. No warning suppression or production change was used for this correction.

The following SHA-256 fingerprints cover compact sorted JSON path-to-SHA256 maps for the final source/configuration/fixture inventories. Markdown records and ignored task artifacts are excluded. MySQL's new errors test is included.

| Repository | Files | Verified source fingerprint |
| --- | ---: | --- |
| parserkit | 76 | 3f3416dee5f546f8df21527c0b30170ca2e411685679148b20c41d19a3c35bfc |
| myparser | 274 | 0871238cb6dd5e42b20e94e9c801f8635d999ae4594ba566d7ad075665041815 |
| pgparser | 443 | f571fb7af4e583b89d9bd41b31d65bbc0d5a9cdca851fd76cb4e4867cbeff6e9 |

The seven original PG document deletions remain protected and unstaged: CHANGELOG.md, CODE_OF_CONDUCT.md, CONTRIBUTING.md, GRAMMAR_ALIGNMENT_BATCHES.md, GRAMMAR_RULE_MAPPING.md, PARSER_ALIGNMENT_TODO.md, SECURITY.md.

## Review and local revisions

Author ponytail-review: Ship, zero concrete findings. The review covered both production diffs, complete tests, real consumer classification, stack capture/formatting and gate evidence. Assumed load is ordinary parser-library errors with finite chains. No new shared mutable state or I/O is introduced.

The one fresh, read-only whole-change reviewer returned Ready with zero Critical, Important and Minor findings. It independently checked protocol precedence, nil standard links, joined-branch stopping, single/multiple %w chains, ordinary root identity/caller attribution, stack reuse/output, nil annotation formatting, diagnostic metadata/lookup and real dialect classification. It recomputed the three source fingerprints and test inventories and verified MySQL stack.go and PG's original tests are unchanged. No fix pass, re-review or deferred minor was needed.

The reviewer verified saved full-gate results against the source fingerprints rather than rerunning full gates or generation. It set aside hardening for malformed/cyclic chains, nil receivers and invalid PCs, high-throughput/concurrency guarantees, and unrelated repository functionality or the rationale for PG's existing document deletions. The corresponding scope decisions and their limits are recorded below. Local revisions follow the explicit manifests after this review.

The verification toolchain is Go 1.27.4; module directives remain 1.27.3. Dialect tests use the external validation workspace, parserkit uses GOWORK=off, and independent consumer checks use temporary modfiles only.

Local revisions:

- pgparser: 0f06cfa593b0e575e481f4573511527f5cd19830.
- myparser: the commit containing this report and completed plan. Its reviewed source fingerprint is recorded above to avoid a self-referential commit hash.
- parserkit: unchanged at f1f049a0d860b7899028c4ec01cd1c02a4b33f6b.

Both consumer revisions use explicit file manifests after successful gates and review. Committed source blobs are matched to the verified files. Final handoff runs fresh uncached full tests on all three final heads through task-done, then checks repository heads, source fingerprints, committed manifests and final statuses before removing only this task's ignored scratch directory. Existing checkouts and sibling tasks' evidence remain in place; all rulings are retained in this report.

## Execution rulings

- Continue the established inline/local-main method under the user's approved implementation/review/local-commit authorization. Cost if wrong: local branches advance; remote state remains untouched.
- Review uncommitted live diffs with source fingerprints before commits, as required by repository SOP. Cost if wrong: review is tied to file hashes until committed blobs are checked.
- Disable automatic vet only for pre-fix RED because it rejects %w calls to the old Errorf before execution. Cost if wrong: RED alone does not establish static correctness; normal vet is required for GREEN and final gates.
- Keep cyclic/malformed-chain, nil-receiver and invalid-PC hardening outside this approved alignment. Cost if wrong: those unsupported inputs retain existing panic/nontermination limits.
- Do not claim high-throughput or additional concurrency guarantees without benchmark/stress work. Cost if wrong: extreme workloads remain unmeasured.
- Preserve the seven pre-existing PG document deletions and leave unrelated functionality outside this review. Cost if wrong: deletion rationale and unrelated defects remain unassessed.

No new dependency, compatibility shim, module version, push, tag, publication, performance claim or unrelated cleanup is included.
