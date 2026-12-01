# Model package alignment

Status: approved on December 2, 2026. The user selected the recommended test-only design and established inline/full-gate/one-review/local-commit workflow on both main checkouts.

## Goal and current state

Continue complete-directory alignment after hack by verifying both model packages without changing production behavior, public APIs, serialized metadata or existing tests. Work in the actual main checkouts at /opt/github/mia0x75/myparser and /opt/github/mia0x75/pgparser.

Starting heads: myparser 63dffa156f9eed4167a18335b28433e8c47aa914; pgparser a4e8f6be76dbd8753f8f99654455e35817a93327; parserkit f1f049a0d860b7899028c4ec01cd1c02a4b33f6b. MySQL and parserkit are clean. PG retains the seven pre-existing unstaged document deletions. Both fresh go test -count=1 ./model ./ast ./parser ./tests baselines passed.

Each dialect has model.go, ddl.go, flags.go and model_test.go. They share names, schema/table/column/index/foreign-key metadata, enums, DDL history and timestamp helpers. MySQL retains PartitionTypeKey and IndexTypeRtree. PG additionally retains OldSchemaID/GetDBID, ExtraHandleID/ExtraHandleName/NewExtraHandleColInfo and SchemaDiff. Existing MySQL tests cover several helpers that lack equivalent PG tests. The AST and parser use model enums; PG also retains legacy model-bearing AST fields. None of those consumers changes in this task.

## Approaches

Recommended: add focused contract tests to both model packages and preserve all existing files byte-for-byte. This verifies the common behavior and dialect-specific compatibility without widening the runtime change.

Homogenizing exported structures or copying one dialect's additional APIs into the other would change public and JSON compatibility without a consumer requirement. Moving metadata into parserkit would expand its pure-syntax responsibility. Changing shallow clones into universal deep clones would alter ownership and allocation behavior. These alternatives are excluded from this bounded alignment.

## Verification boundary

- Preserve every production file, comment, public declaration, enum value, JSON tag, existing test/helper body and consumer. Add model/model_contract_test.go and model/ddl_contract_test.go in each dialect; retain all original model_test.go files verbatim. PG-specific checks remain in PG's new tests, with no corresponding MySQL API addition.
- Pin current numeric values and string/fallback results for schema states, DDL actions, view options, index/partition kinds, metadata versions and execution flags. Retain MySQL-only KEY/RTREE and PG's narrower enums rather than interpreting equal integer casts as equal capabilities.
- Verify NewCIStr/String and both supported JSON input forms with literal ASCII/Unicode expectations, preserved explicit O/L object fields, output field names, and malformed-input errors. FindColumnInfo lowercases its query; FindIndexByName compares the supplied query directly with stored Name.L. Tests must preserve this difference.
- Cover generated/default column helpers on fresh metadata, including bit strings, nil/non-bit values and typed invalid-default errors. Preserve the current getter's preference for a nonnil DefaultValueBit. Do not invent failure atomicity, reset semantics or automatic cleanup of previously stored bit defaults; baseline probes record existing state transitions separately.
- Verify clone and copy boundaries precisely: new outer objects, copied table/DB list containers, copied index columns and foreign-key name slices, and DBInfo.Copy's shared table pointers. ColumnInfo.Clone remains shallow for nested maps/slices/interface payloads and embedded FieldType slices; TableInfo.Clone retains its existing shared Partition/View pointers. Record these as existing ownership boundaries, not a new general deep-copy or concurrent-mutation guarantee. Synthetic checks may mutate fields that the implementation actually copies to detect an accidental alias; no real caller metadata is used.
- Cover table primary-key/auto-increment/index/public-column/view/partition helpers, partition-name lookups and absent results using well-formed metadata. Public columns are ordered by their valid offsets and can leave holes. No new support for nil receivers, nil child entries or out-of-range offsets is introduced.
- Cover all DDL action names and unknown-action fallback, history pointer assignment/cleanup, constructor limits and timestamp conversion. HistoryInfo.Clean clears SchemaVersion, DBInfo and TableInfo but currently retains FinishedTS. Timestamp tests use fixed packed values and Unix/millisecond comparisons, preserving the 18-bit logical component without depending on wall-clock time or adding a timezone guarantee.
- For PG only, verify old_schema_id decoding/omitempty and allocator-ID selection, the existing extra-handle fields/defaults, and SchemaDiff JSON field names/numeric values. Do not remove legacy identifiers, reinterpret these APIs as PostgreSQL server execution semantics or add them to MySQL.
- Keep all grammar productions, precedence/LR/generated parsers, conflict counts, fixtures, dependencies and real module files frozen. Preserve existing AST/runtime metadata boundaries in place; do not move binding metadata into parserkit or expand existing shared syntax nodes. Preserve all seven PG deletions unstaged. No /v2, dependency upgrade, compatibility shim, push, tag or publication.

## Evidence and delivery

Before adding tests, save Git states, APIs, original source/test bytes, test inventories, protected hashes and representative model/JSON/consumer outputs. A task-owned synthetic program checks model behavior plus real index/view/check-option restoration and representative parser results in each dialect. Compare each dialect with its own baseline; identical cross-dialect metadata layouts or SQL strings are not required.

Use bounded temporary compiler overlays to break representative enum/flag values, name/default handling, clone/copy ownership, timestamp/history behavior and PG compatibility fields. Require actual owning-test assertion failures, never build failures or panics counted as RED. Actual production files remain unchanged. Remove overlays and pass complete focused suites plus repeated shuffled/race model tests.

Run three-repository build/vet/uncached race-shuffle suites; run both generation checks only after all tests end; run lint sequentially with zero issues. Independently tidy/full-test both consumers with GOWORK=off temporary modfiles only. Normal dialect validation uses /tmp/opencode/parserkit-ast-validation/go.work; parserkit uses GOWORK=off. Recheck every protected production/API/original-test byte and all baseline outputs afterward.

Finish author ponytail-review and one fresh read-only whole-change review before staging or commits. Record all findings, exclusions and execution rulings. Use explicit local commit manifests, verify uncached full tests on final heads, match committed blobs/fingerprints/statuses and remove only this task's scratch. Required final status is clean MySQL/parserkit and exactly the seven original unstaged PG deletions.

This is a bounded test-only package verification. Exploration created only this design; implementation follows the approved boundary. Broader metadata ownership redesign, malformed-metadata hardening, legacy AST cleanup and complete server-schema validation are outside its scope.
