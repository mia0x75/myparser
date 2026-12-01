# Hack package alignment verification

Status: implementation, full gates, author review and the single fresh read-only review passed. Date: December 2, 2026.

## Scope and preserved behavior

This alignment adds read-only contract tests to the two existing hack/hack_test.go files. MySQL adds TestSliceContract; PG adds TestSliceContract and TestStringContract. Every production file, public API and original test/helper body remains byte-identical to baseline. MySQL retains only Slice; PG retains Slice, String and the named MutableString type. No helper moves into parserkit.

Both Slice contracts check literal bytes, length and capacity for empty strings, runtime empty windows, ASCII, Unicode, NUL/invalid UTF-8, runtime-built text and offset substrings. Every nonempty view must have the input string's data pointer. PG's explicit nil result for empty Slice remains required. MySQL's empty data pointer and nilness remain unspecified. PG String tests cover nil/empty/window inputs and arbitrary bytes, with exact length/content and nonempty pointer equality for both the named result and ordinary string conversion. A typed comparison preserves the named-result constraint alongside the unchanged API snapshot.

New tests never write through Slice results or modify source bytes while derived strings exist. They retain their backing inputs for the checks. Existing PG TestString/TestMutable source-mutation tests remain verbatim under the approved preservation boundary. The local unsafe.String documentation requires source bytes to remain immutable while its result exists; these historical tests do not establish a safe-mutation promise. Pointer equality, race and checkptr checks do not prove memory safety, allocation counts, general lifetime guarantees or concurrent-mutation safety.

## Baselines and assertion sensitivity

Starting heads: myparser 49fc34bc519e53fdcb3a3ee1bee0415ca999199c; pgparser c6a0b7b366006da1cc3d0ca38d200d0420a0e711; parserkit f1f049a0d860b7899028c4ec01cd1c02a4b33f6b.

Both initial go test -count=1 ./hack ./driver ./types ./types/json commands passed. Original source/test/API bytes, Git states, test inventories and protected file hashes were saved before adding tests. A task-owned read-only program saved 61 helper and real-consumer output entries. These cover raw views, decimal values/diagnostics, JSON parse/quote/key insertion/extraction/removal and PG enum/set metadata. All 61 entries match after the final tests and generation checks. Exact tracked-source searches identify six MySQL helper call sites and ten PG call sites; no consumer changed. This is representative consumer verification, not a complete ownership audit.

Seven compiler overlays independently truncated both Slice results, forced copies of both Slice results, truncated PG String, forced a PG String copy, and returned a nonnil empty PG Slice. Every owning test failed at the expected content, pointer or nilness assertion. No build error or panic was counted as RED. Forced copies use strings.Clone in task-owned overlay files only; actual production bytes stayed unchanged. Removing overlays restored both focused suites to GREEN. Both hack packages passed go test -race -shuffle=on -count=10 ./hack and go test -gcflags=all=-d=checkptr=2 -count=1 ./hack on final test code.

Two construction issues are recorded separately from behavior RED. The first new runtime-text test used a manual length of 22 instead of 23; only that new expected value was corrected. The initial full gate run stopped at PG QF1011 because an explicit MutableString declaration repeated the inferred return type. It was replaced by inference and comparison with MutableString(tc.want), without a lint suppression. All seven overlays, focused/repeated/checkptr tests and the entire full gate sequence were rerun afterward.

## Full gates

All three repositories passed go build ./..., go vet ./..., go test -race -shuffle=on -count=1 ./..., make lint (0 issues) and git diff --check. Both make generate-check commands ran after every full test suite ended, without overlapping tests. Lints ran sequentially. Both consumers passed independent GOWORK=off temporary-modfile tidy and uncached full tests, using only a temporary version-specific local parserkit replacement. The temporary resolved module configuration, excluding that replacement, and checksum contents matched the originals; real go.mod/go.sum files stayed unchanged.

Normal dialect verification uses /tmp/opencode/parserkit-ast-validation/go.work; parserkit uses GOWORK=off. Saved gate records were checked after the interruption, and verify.py freshly reconfirmed all protected bytes, original tests/APIs and the 61 vectors. No code changed after the final gates.

## Preservation inventory

The protected inventory includes every tracked non-Markdown file outside docs, including hidden configuration, source, tests and fixtures. Fingerprints hash compact sorted JSON path-to-SHA256 maps. Documentation and ignored task artifacts are excluded.

| Repository | Protected files | Test entries before / after | Removed entries |
| --- | --- | --- | --- |
| parserkit | 78 | 122 / 122 | 0 |
| myparser | 285 | 1040 / 1041 | 0 |
| pgparser | 454 | 528 / 530 | 0 |

| Repository | Final protected inventory SHA-256 |
| --- | --- |
| parserkit | d937b780ccc1582102fd9337a675ffa36dc7dd723da6ca27ed7503ddcf2494a1 |
| myparser | d7345b27df6971b937cd78373babb47f7532632a905d6cacae2827ec793bf94a |
| pgparser | 6ffd5172a4846ef315d306b0f62254e0179ef6aa48eb6abd169cf64c79125763 |

Only each hack/hack_test.go differs in its original protected inventory. Original test/helper bodies remain identical, including all historical PG tests. Production implementations/comments, public declarations, consumers, module/dependency configuration, grammar productions/precedence/LR tables, generated parsers, existing conflicts and fixtures all match baseline. Parserkit is unchanged.

Seven pre-existing PG document deletions remain excluded and unstaged: CHANGELOG.md, CODE_OF_CONDUCT.md, CONTRIBUTING.md, GRAMMAR_ALIGNMENT_BATCHES.md, GRAMMAR_RULE_MAPPING.md, PARSER_ALIGNMENT_TODO.md and SECURITY.md.

## Review and execution rulings

Author ponytail-review: Ship, zero concrete findings. Checked complete helper source/tests/diffs, exact source call sites, driver/JSON/enum/set consumers, README library usage, local unsafe documentation and full gate evidence. Expected load is ordinary in-process parser-library use; the added serial tests introduce no runtime state or I/O.

The single fresh read-only review returned Ready / Ship with zero Critical, zero Important and zero Minor findings. It checked all 817 protected files, original tests/helpers, both complete helper implementations/tests, three documents and all 16 consumer call sites. It independently passed both focused hack/driver/types/JSON suites with readonly modules, compared all 61 consumer-program outputs in memory, checked API documentation against baseline, and verified the five reviewed-file hashes, unchanged heads, empty indexes and exact Git statuses. The executor freshly matched the same hashes and reran preservation verification after receiving the review. No code fix, deferred minor or second review was needed. The reviewer checked saved full gate evidence instead of repeating the expensive full gates or generation.

- Continue inline in the current main checkouts with authorized local commits. The user approved this design and workflow. Cost if wrong: local branches advance; remote state stays untouched.
- Review live uncommitted files against saved fingerprints before staging/committing, following repository SOP. Cost if wrong: evidence depends on file hashes until committed blobs are matched.
- Use a typed comparison and the unchanged API snapshot instead of a redundant typed declaration rejected by QF1011. Cost if wrong: compile-time type failures may point at the comparison instead of the declaration; runtime API behavior does not change.
- Preserve historical PG TestString/TestMutable source-mutation tests under the approved original-test freeze, without endorsing their pattern or copying it into new tests. Cost if wrong: pre-existing tests still demonstrate a usage pattern outside unsafe.String's immutability precondition; a future ownership redesign must address it separately.
- Limit this alignment to read-only helper contracts and representative consumer outputs. Whole-repository ownership, general lifetime, concurrent mutation, allocations and performance remain unproved by these tests. Cost if wrong: pre-existing limitations outside the checked boundaries remain unassessed; no expanded safety guarantee is supplied.
- Preserve the seven pre-existing PG document deletions without judging their contents or necessity, as explicitly excluded. Cost if wrong: their rationale and any resulting documentation gaps remain unassessed.

## Local revisions and final handoff

- pgparser: a4e8f6be76dbd8753f8f99654455e35817a93327, containing only the reviewed hack/hack_test.go additions and imports.
- myparser: the commit containing this report, approved design, completed plan and reviewed hack/hack_test.go. The protected fingerprint above avoids a self-referential commit hash.
- parserkit: unchanged at f1f049a0d860b7899028c4ec01cd1c02a4b33f6b.

Only explicit reviewed manifests are staged after gates and review pass. Final handoff requires uncached go test -count=1 ./... runs on all three final heads through task-done, followed by matching committed blobs, original test inventories, reviewed test hashes, protected fingerprints and exact statuses. The final verifier then removes only this task's ignored scratch; the three checkouts, sibling tasks and committed records remain. Expected status is clean MySQL/parserkit and exactly the seven original unstaged PG deletions. Execution rulings remain in this committed report.

No /v2, compatibility shim, dependency upgrade, remote push, tag, publication or unrelated cleanup is included.
