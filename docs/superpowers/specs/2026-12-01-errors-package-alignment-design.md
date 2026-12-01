# Errors package alignment

Status: approved on December 1, 2026. The user selected the recommended design, including implementation, verification, review, and local commits.

## Intent and scope

Continue the directory-by-directory alignment after parser, tests, ast, format, opcode, and driver. The executor recommends errors next. Align the common error-chain and diagnostic facade without removing existing stack diagnostics or changing SQL parsing behavior.

This is a bounded package change, not a redesign of dialect SQL errors or parser error reporting. It deliberately extends previously inconsistent wrapping behavior; those changes require design approval.

## Starting evidence

- Starting heads: parserkit f1f049a0d860b7899028c4ec01cd1c02a4b33f6b; myparser acf7015c6941da39007d6e392afa022a69025a89; pgparser 8bceafd19dbcad3a2548f3d65575ad64e49c0269.
- MySQL errors contains errors.go and stack.go, with no package tests. PostgreSQL contains errors.go and errors_test.go. Complete graph searches returned 40 and 14 nodes respectively, with no continuation; current source reads verified all package files.
- Both expose New, Errorf, Annotate, Annotatef, Trace, AddStack, Cause, and ErrorStack. MySQL also exposes Frame and StackTrace; PostgreSQL additionally exposes Diagnostic and AsDiagnostic using existing parserkit types.
- MySQL New/Errorf and wrappers record stack traces. Its Cause and stack detection follow legacy Cause() links; ordinary standard-library Unwrap() links are not followed. Its Errorf uses fmt.Sprintf, so it does not preserve %w error chains.
- PostgreSQL uses standard-library wrapping, keeps Trace/AddStack as identity operations, follows Unwrap() in Cause, and returns Error() from ErrorStack. Its Annotatef currently formats arguments before Annotate notices a nil error.
- Real consumers include MySQL mysql.Error.Equal/ErrClass.EqualClass/ErrorEqual and corresponding PG helpers, decimal conversions, AST restoration, and diagnostic logging. These rely on root-cause identity and messages. PostgreSQL's separate postgres/diagnostic.go and parser ParseError adapter remain outside this change.
- Fresh go test -count=1 ./errors ./mysql ./types ./tests passed in MySQL; ./errors ./postgres ./types ./tests passed in PG. MySQL reports no errors package test files. All evidence paths and whole errors scopes have matching graph metadata with no recorded gap, a best-effort signal confirmed by current source.

## Approaches

1. Preserve MySQL stack extensions and PG's existing stack-free policy while aligning common chaining and diagnostic APIs. Add the missing MySQL Diagnostic/AsDiagnostic functions, make MySQL Errorf preserve %w, and give both Cause functions a documented single-chain traversal contract. This is the executor's recommendation: it improves interoperability while retaining existing public types, logging detail, and ordinary error text.
2. Add characterization tests and document existing differences without changing production behavior. This is smaller but leaves standard wrapping and diagnostic capabilities inconsistent across the package facades.
3. Replace MySQL's implementation with the PG standard-library facade and remove its stack implementation. This would remove stack output plus public Frame/StackTrace types. It is not recommended because that compatibility loss is unnecessary for common API alignment.

The user approved approach 1. No new parserkit/errors package or generic wrapping abstraction is needed. Continue the established inline execution method and explicit local-commit authorization.

## Recommended contract

- Preserve every existing exported name and signature, including MySQL Frame/StackTrace and their formatting. Keep MySQL's stack capture, stack reuse, %+v/ErrorStack output, and caller attribution for existing supported calls. Keep PG Trace/AddStack identity and ErrorStack message-only behavior.
- Extend MySQL Errorf to standard fmt.Errorf %w semantics while recording a stack at the existing public caller boundary. Ordinary formats retain their existing text. Single/multiple %w wrapping must preserve errors.Is/errors.As behavior; this intentionally changes previously unsupported %w results.
- Align Cause on both sides: follow a single standard Unwrap() error link first, otherwise fall back to a legacy Cause() error link, stopping when neither provides a next error. Return nil for nil and the same object for an ordinary root. When an object exposes both protocols, prefer Unwrap. This precedence is intentional and may change results for custom objects whose two methods disagree.
- Do not pick an arbitrary leaf from errors.Join/multiple-error branches. A multi-error wrapper without a single-error Unwrap or Cause link remains the root returned at that branching point. Standard errors.Is/As still handle its branches normally.
- Make MySQL stack detection recognize stacks reached through standard as well as legacy single-chain wrappers. Avoid adding a second stack merely because fmt.Errorf surrounds an existing stack-bearing error. Preserve current stack capture behavior for existing legacy chains.
- Keep Annotate/Annotatef nil-in/nil-out and ensure nil input does not evaluate formatting callbacks. This brings PG Annotatef's otherwise unused formatting side effects into line with MySQL. Ordinary annotation text and error-chain behavior remain unchanged.
- Add MySQL Diagnostic(code, message string, span loc.Span, cause error) *diagnostic.Diagnostic and AsDiagnostic(error) (*diagnostic.Diagnostic, bool), matching the existing PG signatures and behavior. Reuse parserkit/diagnostic and parserkit/loc directly; do not add a dialect diagnostic type.
- Diagnostic stores caller-supplied Code, Message, Span, Cause, and SeverityError unchanged; it does not infer or translate MySQL numeric codes, PostgreSQL SQLSTATE, or unknown spans. AsDiagnostic uses standard errors.As, including joined chains and its existing typed-nil matching semantics. Existing parser/dialect code-to-diagnostic adapters are not rewritten.
- Preserve all existing test entries and valid cases. Add common error-chain/diagnostic tests to both packages and MySQL-specific stack, caller-attribution, and public Frame/StackTrace characterization tests. Test public behavior, not private wrapper names.

## Boundaries

Expected production changes are limited to myparser/errors/errors.go and pgparser/errors/errors.go. MySQL errors/stack.go should remain byte-for-byte unchanged; its exported behavior gains tests. Add myparser/errors/errors_test.go and extend pgparser/errors/errors_test.go. Direct consumer checks should use existing real mysql/postgres APIs without changing their production implementations.

Keep parserkit, grammars, precedence, LR tables, generated parsers, conflict counts, AST storage, driver output, type implementations, fixtures, and real module files unchanged. Preserve the seven pre-existing unstaged PG document deletions. Add no compatibility shim, dependency, global registration, module version, push, tag, or publication.

No new guarantee for cyclic or malformed custom error chains, invalid program counters, nil receiver methods, or concurrency is introduced. Preserve existing behavior outside the explicitly extended cases; report any unexpected need to change unrelated code before expanding scope.

## Verification and completion

- Save public declarations, original tests, error-message/stack baselines, caller locations, protected source/configuration/fixture hashes, and Git states before implementation.
- First add behavioral regressions for existing APIs: MySQL Cause on a standard wrapped error, MySQL Errorf %w interoperability, PG Cause on a legacy chain, and nil annotation behavior. Observe real assertion failures before minimal fixes. Add missing diagnostics only after the existing-API regression gate; missing-symbol build errors do not count as behavioral RED evidence.
- Verify mixed standard/legacy chains, protocol precedence, single and joined %w, errors.Is/As, nil inputs, unchanged ordinary messages, diagnostic metadata/pointer identity, and real dialect error classification through wrappers.
- Characterize MySQL stack capture/reuse/caller attribution and Frame/StackTrace formatting before changing error wrappers. Keep expectations portable rather than pinning absolute paths or incidental line numbers.
- Run focused errors/dialect/types/parser tests, then three-repository build, vet, race/shuffle tests, and lint. Run lints sequentially and both generated-parser checks separately from all tests.
- Independently tidy/test both consumers with GOWORK=off temporary modfiles; leave real module files/checksums unchanged.
- Complete ponytail-review and one fresh whole-change review, fix material findings with RED-to-GREEN, record preservation results/rulings, and make explicit-manifest local commits under the established inline method after design approval.

Exploration changed only this design file. Implementation follows the approved contract above.
