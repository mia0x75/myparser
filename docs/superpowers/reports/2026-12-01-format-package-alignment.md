# Format package alignment verification

Verified on December 1, 2026. Scope: the complete public format facade in myparser and pgparser, using the existing parserkit implementation. Design and plan: `../specs/2026-12-01-format-package-alignment-design.md` and `../plans/2026-12-01-format-package-alignment-plan.md`.

## Result

PostgreSQL's IndentFormatter, FlatFormatter, and OutputFormat are now declared functions that delegate directly to parserkit, matching MySQL. Both facades retain the same 18 exported names: three type aliases, four functions, and eleven constants. No exports were removed. Public signatures, argument order, type identity, and flag values remain unchanged.

The only intentional declaration difference between dialects is DefaultRestoreFlags. MySQL retains backtick identifiers and escaped backslashes; PostgreSQL retains double-quoted identifiers and unmodified backslashes. Both pass caller flags and a zero DialectConfig to NewRestoreCtx, including explicit zero flags.

Code that reassigns the three former PostgreSQL function variables will no longer compile. The approved design accepts that declaration change; no such reassignment was found in tracked workspace sources. Existing call syntax and function-value use continue to work. The tracked callers are the original MySQL formatter tests and OutputFormat calls in both types/field_type.go files; all compile and pass.

## Verification

The declaration-contract assertion first failed on the three PostgreSQL variables, then passed with all four callable entry points declared as functions in both facades. Runtime characterization passed before the production change and after it. New paired external-package tests cover:

- TestFacadeFormatterForwarding: forwarding output and byte counts, including formatter state retained across calls.
- TestFacadeOutputFormatForwarding: empty strings, line breaks, percent signs, control bytes, quotes, and backslashes.
- TestFacadeRestoreWriterErrors: failed writes, short writes, nil writers, and typed-nil writers preserve observable error identity.

Original format_test.go files remain byte-for-byte unchanged, including dialect defaults and flag priority cases. New tests are identical after normalizing dialect import paths and gofmt import ordering. Runtime tests verify behavior; the before/after declaration inventory check verified the variable-to-function contract during this migration.

All three repositories passed go build ./..., go vet ./..., go test -race -shuffle=on -count=1 ./..., make lint with zero issues, and git diff --check. Both consumers passed make generate-check, run separately from tests. Lint processes ran sequentially. Both consumers independently passed GOWORK=off tidy and uncached full tests through temporary modfiles; removing the temporary replacement produced the original module configuration, and checksum files matched. Real module files and unpublished v1.1.0 dependency requirements were not changed.

## Preservation

| Repository | Starting revision | Test/benchmark/fuzz/example entries | Changed existing source files |
| --- | --- | ---: | --- |
| parserkit | f1f049a0d860b7899028c4ec01cd1c02a4b33f6b | 122 -> 122 | None |
| myparser | 02356b667d4b7cc546920de246d25fafc385b6c3 | 1005 -> 1008 | None; one new facade test file |
| pgparser | be36080eff54985f684f95474a7c3f215dff4f59 | 501 -> 504 | format/format.go; one new facade test file |

Every starting test entry remains present. All saved source, grammar, generated-parser, module, Makefile, lint configuration, and testdata hashes are unchanged except pgparser/format/format.go. There are no shared algorithm, AST, grammar, fixture, dependency, or generator changes. The seven pre-existing PostgreSQL document deletions remain unstaged and excluded from this task.

Tested source fingerprints use SHA-256 of the compact, sorted JSON path-to-SHA256 inventory for the saved source/config/testdata file set plus each new facade_test.go. The inventory excludes these Markdown reports and the ignored task workspace.

| Repository | Files | Tested source fingerprint |
| --- | ---: | --- |
| parserkit | 76 | 3f3416dee5f546f8df21527c0b30170ca2e411685679148b20c41d19a3c35bfc |
| myparser | 273 | 4e0b08510ba1515875fa9e17de7214894b89a720ec200f027322448f8794ed2c |
| pgparser | 443 | 25c0e863497749749a91caa00d8588d7c849b2a2c2b048707e16965b2acc92a4 |

## Review and local revisions

The author completed ponytail-review with a Ship verdict. The single fresh, read-only whole-change reviewer returned Ready: zero Critical, Important, or Minor findings and no deferred items. The reviewer checked live sources, untracked tests, preserved original tests, saved gate results, and independently recomputed the verified source fingerprints. No fix pass was required. The reviewer did not rerun the full gates; the executor ran them as recorded above.

The reviewer explicitly set aside the approved loss of external reassignment compatibility, the seven protected PostgreSQL document deletions, and a wider shared-algorithm correctness/performance audit. All three exclusions match this task's scope and are recorded in the rulings below.

Local revisions:

- pgparser: 5adb77a7db0106574867918f9e97686f733321c8.
- myparser: the commit containing this report and the completed plan. Its verified source fingerprint appears above, avoiding a self-referential commit hash.
- parserkit: unchanged at f1f049a0d860b7899028c4ec01cd1c02a4b33f6b.

No source changes were needed after verification or review. Both commits used explicit file manifests; the protected document deletions were excluded. The original main checkouts remain in place. Only this task's ignored scratch directory is removed after completion; the preceding AST alignment's evidence is untouched.

## Execution rulings

- Continue the approved short plan inline in the existing local main checkouts, under the established local-commit authorization. Cost if wrong: local branches advance; no remote state changes.
- Use declaration-contract RED/GREEN for the variable-to-function change because runtime calls behave the same before and after. Cost if wrong: declaration kind is checked during this migration; the permanent tests exercise runtime behavior rather than re-parsing source declarations.
- Accept removal of the PostgreSQL function-variable reassignment capability, as approved. Cost if wrong: external code assigning to those former variables needs changes to compile.
- Exclude the seven pre-existing PostgreSQL document deletions from implementation and review, as requested. Cost if wrong: their content is not assessed here and stays outside the commit.
- Keep the shared-algorithm audit and performance study outside this facade alignment. Cost if wrong: this task establishes no new broad algorithm or performance guarantee beyond the tested scope.

No new dialect grammar, compatibility shim, dependency, publication, push, tag, or performance study is included. The existing parserkit v1.1.0 dependency remains unpublished and requires temporary local wiring until release.
