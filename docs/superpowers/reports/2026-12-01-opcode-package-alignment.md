# Opcode package alignment verification

Status: final verification and both reviews passed. Date: December 1, 2026.

## Scope and result

Both dialect opcode packages retain their native Op int type, public Ops map, names, literal tables, and String/Format/Restore signatures. Every constant now explicitly references the corresponding existing parserkit/ast.Operator value. MySQL keeps its 30 operations; PostgreSQL keeps those 30 plus its nine JSON operations. No parserkit source or public API was added.

MySQL now matches PostgreSQL for unsupported values: String and Format produce Op(n), including zero and negative values. Restore continues to reject unsupported operations without emitting operator text. The user approved that diagnostic change. Valid operator names, SQL output, whitespace, and restore flags remain unchanged.

The name map remains mutable. String observes public name overrides; Format continues to use the private literal for supported operations and the diagnostic name for unsupported operations. Restore does not reinterpret a public name-map entry as a supported SQL operator. No new synchronization or map access API is introduced.

## Test evidence

- TestUnknownOpcode first failed in MySQL for 0, -1, and 1024 because String and Format returned empty strings. PostgreSQL passed before the change. Both focused suites passed after the MySQL fix.
- TestOperatorContract characterizes every integer value, shared counterpart, public name, Format literal, and zero/uppercase/lowercase Restore mode with literal expected rows. All 30 MySQL and 39 PostgreSQL operations are covered. These tests passed both before and after the constant-binding change.
- TestOpRestoreWriterErrors verifies failed writes, short writes, nil writers, and typed-nil writers through observable errors.Is results.
- TestOperatorNameOverride checks both a supported and an unsupported custom name without changing SQL literals; cleanup restores or removes each modified public map entry.
- The original test function names and valid cases remain present. MySQL TestT now expects Op(0) and no longer swallows unexpected panics. Existing TestOpRestore remains unchanged.
- A task-owned consumer check exercised the real types.InvOp2 function in both modules: unsupported values include Op(n), while Plus retains the exact original error message. This check is temporary and adds no production dependency or caller API.

The MySQL behavior-only tree passed build, vet, full race/shuffle tests, lint, generation, and whitespace checks before either dialect's constants were rebound. The separate behavior commit records that tested intermediate tree. Before staging it, an exact comparison confirmed that the intermediate and final sources differ only in constant bindings and their import; the test files are identical. Staging used the verified snapshot without reverting the current working tree.

## Preservation and final gates

Starting commits: parserkit f1f049a0d860b7899028c4ec01cd1c02a4b33f6b; myparser 6e9db53bf89fd644d49d61a540a9f23bc8c18684; pgparser 5adb77a7db0106574867918f9e97686f733321c8.

Before/after source assertions confirmed the saved numeric values, public names, and SQL literals. Every original test entry is retained:

| Repository | Original entries | Current entries | Removed |
| --- | ---: | ---: | ---: |
| parserkit | 122 | 122 | 0 |
| myparser | 1008 | 1012 | 0 |
| pgparser | 504 | 508 | 0 |

Only opcode/opcode.go and opcode/opcode_test.go change among existing tracked source files in either consumer. Each consumer adds the same four tests named above; PostgreSQL's test table includes its extra nine operations. All protected grammar, generated-parser, AST, fixture, dependency, shared-source, Makefile, and lint-configuration hashes match the starting inventory. Method signatures, underlying int representation, and public map declarations are unchanged.

All three repositories passed go build ./..., go vet ./..., go test -race -shuffle=on -count=1 ./..., make lint (zero issues), and git diff --check. Both consumers passed make generate-check, separately from their tests. Lints ran sequentially. Both consumers also independently passed GOWORK=off tidy and uncached full tests with temporary modfiles; after removing the temporary replacement, module configurations and checksum files matched the original files. No real local replacement or fabricated release checksum was added.

The following SHA-256 fingerprints cover the compact, sorted JSON path-to-SHA256 inventories of saved source, configuration, and testdata files; Markdown reports and ignored task artifacts are excluded. Final sources were rechecked against these fingerprints after generation finished.

| Repository | Files | Verified source fingerprint |
| --- | ---: | --- |
| parserkit | 76 | 3f3416dee5f546f8df21527c0b30170ca2e411685679148b20c41d19a3c35bfc |
| myparser | 273 | bee250a4b763c97bb8b23d529528d584089bf67b7a5bd4b3488db8aa83af5006 |
| pgparser | 443 | 35132b0caf2833578634bb0b6b53b4580c617f4966de4d91eabd787f155b3c80 |

## Review and local revisions

The author completed ponytail-review with a Ship verdict. The single fresh, read-only whole-change reviewer returned Ready with zero Critical, Important, or Minor findings. It independently checked all 30/39 bindings, frozen values, mapping tables, source fingerprints, test-entry conservation, whitespace, and direct AST/InvOp2 consumers. It read the executed gate outputs rather than rerunning the full suite. No fix pass, re-review, or deferred minor findings were necessary.

The reviewer set aside Ops concurrent-write synchronization and the rationale of the seven protected PostgreSQL document deletions. Both exclusions follow the approved scope and are recorded below.

Local revisions:

- MySQL behavior change and regression coverage: fad9cee76891df8fea06cc99529b208c0fe97078.
- PostgreSQL shared-numbering bindings and contract tests: c8f9e3b7f9dc9bcb08c2e3e89641d1572592a89f.
- MySQL shared-numbering bindings: the commit containing this report and completed plan; its final verified source fingerprint appears above, avoiding a self-referential commit hash.
- parserkit remains unchanged at f1f049a0d860b7899028c4ec01cd1c02a4b33f6b.

Each commit used an explicit file manifest after passing gates and review. The first MySQL commit's source/test blobs were matched to the fully tested intermediate snapshots; the final trees were matched to the reviewed fingerprints. Only this task's ignored scratch directory is removed after completion. Existing main checkouts and earlier tasks' evidence remain in place.

The seven pre-existing PostgreSQL document deletions remain outside the implementation and commit manifests. Grammar, generated parser, AST, fixture, dependency, and shared implementation changes are outside this task.

## Execution rulings

- Continue the established inline execution and local-main commit workflow under the user's approved implementation/review/commit choice. Cost if wrong: local branches advance; remote state stays unchanged.
- Reuse parserkit/ast.Operator as the numbering authority while retaining dialect Op types and tables. Cost if wrong: opcode imports the existing shared syntax package; its native type identity and output remain stable.
- Preserve the existing synchronization requirements of the exported Ops map. Cost if wrong: callers must still synchronize concurrent writes; this task adds no concurrent map API or guarantee.
- Exclude the seven pre-existing PostgreSQL document deletions from implementation and review, as requested. Cost if wrong: their content and deletion rationale are not assessed here and stay outside the commits.

No push, publication, tag, compatibility shim, new dependency, new shared formatting abstraction, or performance study is included. parserkit v1.1.0 remains unpublished and is resolved only through external temporary workspace/modfile wiring during local tests.
