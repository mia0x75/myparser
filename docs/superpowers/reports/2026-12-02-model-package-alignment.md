# Model package alignment verification

Status: implementation, full gates, author review and the single fresh read-only review passed. Date: December 2, 2026.

## Scope and compatibility

Both dialects add model/model_contract_test.go and model/ddl_contract_test.go. MySQL adds eight contract tests and PG nine, including its legacy compatibility test. All original files, existing tests/helpers, production comments, exported declarations, JSON tags and consumers remain byte-identical. Parserkit has no change. Actual working repositories are /opt/github/mia0x75/myparser and /opt/github/mia0x75/pgparser, on their authorized local main branches.

Common contracts cover CIStr construction/string/object JSON and errors, ASCII/Unicode casing, column-name versus index-name lookup differences, fresh bit/default/generated-column behavior, copied and shared clone boundaries, valid public-column offsets with holes, PK/auto-increment/index/view/partition helpers, schema/view/index/partition enums, metadata versions, all nine execution flags, all 27 DDL action names/numeric values, unknown fallbacks, history behavior and fixed packed timestamps. PG additionally checks ExtraHandleID/ExtraHandleName/NewExtraHandleColInfo, OldSchemaID/GetDBID/JSON omission and SchemaDiff JSON keys/numeric values. MySQL KEY/RTREE remain MySQL-only; PG's other legacy APIs remain PG-only.

ColumnInfo.Clone still shares nested maps/slices/interface payloads and embedded FieldType slices. TableInfo.Clone still shares Partition/View pointers. DBInfo.Copy shares table pointers while copying its list container. Other copied metadata nodes, index-column nodes, foreign-key name slices and DB/table list containers retain their existing independence. Tests use synthetic metadata and do not promise universal deep copies, concurrent mutation safety, allocation counts or new lifetime rules.

Bit getters continue preferring a nonnil DefaultValueBit, including an empty slice. Existing repeated-set/error/nil transitions are recorded in the baseline without adding reset or failure-atomicity promises. HistoryInfo.Clean still retains FinishedTS. Timestamp tests use physical Unix milliseconds and preserve the 18-bit logical component without wall-clock or timezone assumptions. Invalid offsets, nil receivers/children, broader metadata hardening and legacy PG AST cleanup are outside this package-verification task.

## Baselines and assertion sensitivity

Starting heads: myparser63dffa156f9eed4167a18335b28433e8c47aa914; pgparsera4e8f6be76dbd8753f8f99654455e35817a93327; parserkitf1f049a0d860b7899028c4ec01cd1c02a4b33f6b. Both initial go test -count=1 ./model ./ast ./parser ./tests commands passed. Original-file/API/test inventories and protected hashes were saved before new tests.

Saved vectors contain320 MySQL and324 PG output entries. Each includes all256 action-byte string results, representative schema/index/partition/view values, name/JSON/default state transitions, clone relationships and metadata JSON, history/time outputs, direct AST index-option restoration and real parsed index/local-view/cascaded-view SQL text/spans/restoration. PG has four extra legacy entries. All644 before/after entries match. This is644 output-map entries, not644 independent SQL queries or complete schema-compatibility cases. Source searches saved168 MySQL and39 PG model reference lines, including grammar/generated uses. No caller changed.

All23 compiler overlays produced actual owning-test assertion RED: ten per dialect for name normalization, bit storage, column/index clones, DB shallow-copy list isolation, public columns, a serialized flag, an action label, history cleanup and timestamp shift; PG adds allocator-ID selection, extra-handle identity and SchemaDiff JSON spelling. No build failure or panic was counted as RED. Actual production files stayed unchanged. Both complete focused suites and go test -race -shuffle=on -count=10 ./model passed without overlays.

The first new database-clone fixture omitted FK RefCols and assumed reflect.DeepEqual would preserve nilness. Existing FKInfo.Clone allocates an empty slice from nil, so that new assertion failed in both dialects. A separate synthetic probe verified the exact cause; the new fixture was completed with matching local/reference name lists. No original file changed, and this test-construction failure is not behavior RED evidence.

## Full gates

All three repositories passed go build ./..., go vet ./..., go test -race -shuffle=on -count=1 ./..., make lint with0 issues and git diff --check. Both make generate-check commands ran after all full suites ended, with no test/generation overlap. Lints ran sequentially. Both consumers passed independent GOWORK=off temporary-modfile go mod tidy and uncached full tests. Temporary resolved module configurations, excluding only the version-specific local parserkit@v1.1.0 replacement, and checksum bytes matched the original files; real go.mod/go.sum remained unchanged.

Normal dialect verification uses /tmp/opencode/parserkit-ast-validation/go.work; parserkit uses GOWORK=off. Post-generation conservation verification rechecked all original files/APIs/tests and644 equal vector entries. No test code changed after final gates.

## Preservation inventory

Protected inventories contain every tracked non-Markdown file outside docs, including hidden configuration, source, tests and fixtures, plus the four planned new test files. Fingerprints hash compact sorted JSON path-to-SHA256 maps. Documentation and ignored task artifacts are excluded.

| Repository | Protected files before / after | Test entries before / after | Removed entries |
| --- | --- | --- | --- |
| parserkit | 78 / 78 | 122 / 122 | 0 |
| myparser | 285 / 287 | 1041 / 1049 | 0 |
| pgparser | 454 / 456 | 530 / 539 | 0 |

| Repository | Final protected inventory SHA-256 |
| --- | --- |
| parserkit | d937b780ccc1582102fd9337a675ffa36dc7dd723da6ca27ed7503ddcf2494a1 |
| myparser | cc65f72578e6c777255bc37e9057ce08785aa37b4d4079179843ad31d6f936ed |
| pgparser | efc61c60b9532276bfb70de53b9a946d87a714289ad078d47a749b7bda698155 |

No original protected file differs. All source/APIs/JSON tags, original tests/helpers, dependencies/module/configuration files, AST consumers, grammar productions/precedence/LR/generated parsers, existing conflicts and fixtures match baseline. The only new protected files are the four specified tests.

Seven pre-existing PG document deletions remain excluded and unstaged: CHANGELOG.md, CODE_OF_CONDUCT.md, CONTRIBUTING.md, GRAMMAR_ALIGNMENT_BATCHES.md, GRAMMAR_RULE_MAPPING.md, PARSER_ALIGNMENT_TODO.md and SECURITY.md.

## Review and execution rulings

Author ponytail-review: Ship, zero concrete findings. Read complete tests/diffs, original model files/tests and relevant consumers, README usage and gate evidence. Expected load is ordinary in-process parser-library use; only valid synthetic metadata is mutated by new serial tests. No new runtime state, I/O or performance claim.

The single fresh read-only whole-change review returned Ready / Ship with zero Critical, zero Important and zero Minor findings. It read all four new tests, both complete model packages/original tests, the three records and relevant consumers. It independently passed go test -mod=readonly -race -shuffle=on -count=3 ./model in both dialects, reran and compared all644 vectors, compared APIs with baseline and verified all817 protected original files, original test inventories, seven reviewed-file hashes, actual main HEADs, empty indexes and exact statuses. It checked saved full gate/order and23 assertion-RED records without repeating expensive full gates or generation. The executor freshly rechecked all reviewed hashes and preservation after receiving the result. No code fix, deferred minor or second review was needed.

- Continue inline in the actual MySQL/PG main checkouts with local commits, under the user's explicit design/workflow approval. Cost if wrong: local main branches advance; remote state remains untouched.
- Review live uncommitted files before staging and match reviewed hashes to committed blobs afterward, following repository SOP. Cost if wrong: evidence depends on hashes until committed contents are verified.
- D1: Limit checks to well-formed metadata, preserving nil-receiver/child and invalid-offset behavior without adding recovery. The approved task freezes production and does not harden malformed metadata. Cost if wrong: pre-existing panics or other malformed-input limitations remain unassessed.
- D2: Preserve existing shallow-sharing boundaries without a universal deep-clone or concurrent-mutation guarantee. Current tests distinguish copied fields from shared fields rather than redesigning ownership. Cost if wrong: aliases remain shared and broader isolation/concurrency properties remain unproved.
- D3: Preserve repeated-default-setter partial updates and retained bit state without new reset/failure-atomicity guarantees. Baseline state transitions match and no setter implementation changes. Cost if wrong: existing stale/partial default state may persist after nil/error transitions and would require a separate behavior change.
- D4: Preserve PG legacy APIs and existing AST model references without judging server execution semantics or migrating metadata into parserkit. This task verifies compatibility only and leaves shared syntax unchanged. Cost if wrong: legacy API semantics and AST/runtime separation debt remain unassessed outside this package boundary.
- D5: Preserve the seven pre-existing PG document deletions without judging contents or necessity, as explicitly excluded. Cost if wrong: their rationale and any resulting documentation gaps remain unassessed.

## Local revisions and final handoff

- pgparser main:72b785d75c757f1d6289176e8901a99c61c7b354, containing only the two reviewed new model test files.
- myparser main: the commit containing this report, approved design, completed plan and both reviewed new model tests. The protected fingerprint above avoids a self-referential commit hash.
- parserkit main: unchanged at f1f049a0d860b7899028c4ec01cd1c02a4b33f6b.

Only explicit manifests are staged after gates and the single independent review pass. Final handoff requires uncached go test -count=1 ./... on all three final heads through task-done, followed by matching committed blobs, reviewed new-test hashes, every original-file hash, test inventories, protected fingerprints and exact Git statuses. The final verifier then removes only this task's ignored scratch. All checkouts, sibling tasks and committed records remain; the required status is clean MySQL/parserkit and exactly the seven original unstaged PG deletions. All execution rulings survive in this committed report and final handoff.

No /v2, compatibility shim, dependency upgrade, push, tag, publication or unrelated cleanup is included.
