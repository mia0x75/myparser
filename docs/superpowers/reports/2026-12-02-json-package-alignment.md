# JSON package alignment verification

Status: implementation, full gates, author review and the single independent review passed. This record accompanies the authorized local main commits; final-head verification follows the handoff below. Date: December 2, 2026.

## Scope

Both actual main checkouts add only types/json/binary_contract_test.go, binary_functions_contract_test.go and path_expr_contract_test.go. MySQL has fifteen new top-level contract tests and PG sixteen, thirty-one total. MySQL also adds this report, the approved design and implementation plan. Every original production, API, comment, test, fuzz, data and consumer file stays byte-identical. Parserkit is unchanged.

Tests fix literal binary type/payload/text fixtures, canonical object ordering and duplicate keys, signed/unsigned boundaries, constructor inputs and nested failures, string prefixes127/128, independent Copy/CreateBinary storage, fresh/reused unmarshalling, trailing-input rejection and nonfinite marshal errors. Function/path tests cover Type/getters/keys, Quote/Unquote, extraction/missing/multiple/wildcard/autowrap/recursive results, all modification modes and numeric operation codes, unchanged input/value bytes, sequential operations and returned intermediate Remove results, comparison signs, merges, containment, depth, peek framing, errors and compatible path grammar. PG adds bounded binary-layout/getter/key-length validation fixtures.

Existing dialect differences remain explicit: GetKeys signatures; MySQL finite-float fallback/epsilon comparison versus PG integer-overflow rejection/precise comparisons; compatibility Unquote versus decoded strings; quoted-star and suffix/Unicode path rules; root/count error exports/construction; unknown Type output; and MySQL peek size estimation versus PG layout validation. PG binary/path compatibility is not PostgreSQL jsonb storage or native SQL/JSON path conformance. Datum still shares its JSON byte slice; the new copy assertions apply only to Copy and CreateBinary(BinaryJSON).

## Evidence and gates

Starting heads: myparser 27605da349e92eba398361698d749e7557e2b025; pgparser 529f74490279f67cb36643ff3030e279efb3cdc1; parserkit f1f049a0d860b7899028c4ec01cd1c02a4b33f6b. Original Git states, tracked-file hashes/absence, APIs, test inventories and consumer references were captured before test additions. Both baseline package/types/driver/ast/tests suites passed.

The task-owned probes captured 156 MySQL and 152 PG output-map entries, 308 total, before tests were added. Saved probe hashes remain unchanged across comparisons. They include binary bytes, parse/create/errors, Quote/Unquote, keys/paths/extraction/modification/removal, comparison/merge/containment/depth/peek, ownership, Datum storage/string output, FieldType inference, actual driver diagnostic formatting and real parser/restore outputs. They are map entries, not 308 independent SQL statements or server validation cases. Each dialect's before/after API text and outputs match its own baseline. The reviewer reproduced live outputs against saved records; that does not independently authenticate the historical capture of otherwise mutable evidence. Original-file hashes and live API checks provide separate preservation evidence.

Thirty-seven compiler overlays, 17 MySQL and 20 PG, each triggered a new owning test's assertion failure. They cover integer/float bytes, both copy contracts, quoting/unquoting, numeric tolerance/precision, extraction, modification/removal, merge/containment/depth/peek, path flags/quoted stars and error conversion; PG additionally exercises validation, overflow and suffix checks. Compile failures, panics and OOM do not count as assertion RED. Original production files were never edited. Both focused suites and ten race/shuffle repetitions passed without overlays.

All three repositories passed go build ./..., go vet ./..., go test -race -shuffle=on -count=1 ./..., make lint with zero issues and git diff --check. Both independent GOWORK=off temporary-modfile tidy/uncached full suites passed; module data excluding the sole parserkit v1.1.0 local replacement and checksum bytes match originals. Real go.mod/go.sum are unchanged. Both make generate-check commands ran after all tests; lint ran sequentially. Normal dialect validation uses /tmp/opencode/parserkit-ast-validation/go.work and parserkit uses GOWORK=off.

The first new-test run exposed two draft assertion mistakes: MySQL contains-path type uses default HY000, and PG creates a wildcard error compared with Error.Equal rather than pointer identity. Only new assertions changed. An additional explicit operation-code assertion was added during author checking; complete three-repository gates, independent tidy/full suites, generation checks, sequential lint and conservation were rerun afterward. No production defect or behavior change was introduced.

## Preservation

All 915 originally tracked paths retain their starting state: 908 existing file hashes and seven absent PG documents. Protected inventories below exclude Markdown/docs and hash compact, sorted JSON path-to-SHA256 maps. The six new tests are the only additional protected files.

| Repository | Protected files before / after | Test entries before / after | Removed entries |
| --- | --- | --- | --- |
| parserkit | 78 / 78 | 122 / 122 | 0 |
| myparser | 293 / 296 | 1062 / 1077 | 0 |
| pgparser | 462 / 465 | 552 / 568 | 0 |

| Repository | Final protected inventory SHA-256 |
| --- | --- |
| parserkit | d937b780ccc1582102fd9337a675ffa36dc7dd723da6ca27ed7503ddcf2494a1 |
| myparser | 0ff426ce31707fc064bfc3e7128d49aae6b05e826f404219d6dcea473b0c7d55 |
| pgparser | a92efa045a7d9d8c2fec01cb150ebfe1d34faf6639e2d8cb2a9ecb17fa7dcbe7 |

Grammar productions, precedence, LR tables, generated parsers, conflicts, fixtures, dependencies, configuration, all original tests/fuzz seeds and consumers match the baseline. PG's original unstaged deletions remain CHANGELOG.md, CODE_OF_CONDUCT.md, CONTRIBUTING.md, GRAMMAR_ALIGNMENT_BATCHES.md, GRAMMAR_RULE_MAPPING.md, PARSER_ALIGNMENT_TODO.md and SECURITY.md; exclude them from commits.

## Reviews and execution rulings

Author ponytail-review: What this change does: adds external contracts to both complete JSON packages. It keeps production and consumers unchanged. Looks good. Ship. Zero concrete findings after reading all MySQL additions, normalized PG differences, connected original implementations/errors/paths, README usage and gate/RED/conservation evidence. Assumed load is concurrent in-process parser-library use; tests use private buffers, never global-registry/logger replacement or shared-buffer concurrent mutation.

The sole fresh read-only whole-change review returned Ship / Ready with zero Critical, zero Important and zero Minor findings. It read all nine additions and connected original code/consumers, reconstructed the 69,101-byte live diff and verified all nine file hashes and six test hashes. It independently checked all 915 original path states, 908 live hashes/HEAD blobs, protected fingerprints, test inventories, empty indexes, starting heads/main branches and exact statuses. No Go fix, deferred minor or second review was needed.

The reviewer reran both unchanged readonly probes and API captures and matched all 308 outputs. It independently passed each dialect's JSON/types/driver/ast/tests race-shuffle suite and parserkit's full race-shuffle suite. It examined all 37 actual new-test assertion-RED outputs and overlay diffs, final gate timing/order, temporary modfiles/checksums and live consumer code, including the two PG driver files whose graph metadata had changed. Best-effort graph coverage was supplementary to direct source and hashes. It inspected recorded generation/lint/tidy/mutation evidence without rerunning those writes. The executor freshly matches reviewed Go hashes before staging and against committed blobs; only completion records change after review.

- R1: Continue inline on the user's actual main checkouts and make explicit-manifest local commits after gates/review, as already authorized. Cost if wrong: local main advances; no remote state changes.
- R2: Use representative compiler-overlay assertion RED for existing behavior because production is frozen. Cost if wrong: sensitivity is established only for selected mutations, not exhaustive correctness.
- R3: Retain English records under the user's instruction. Cost if wrong: records are not translated into Chinese.
- R4: Review live uncommitted additions before staging to satisfy pre-commit review, then verify reviewed hashes against committed blobs. Cost if wrong: until the final blob check, review identity depends on the saved manifest.

The approved boundaries remain: no universal malformed-input safety or accessor/Datum deep-copy guarantee, returned-value rollback atomicity, shared-buffer concurrency, global-registry mutation, performance/allocation improvement, native-server conformance or exhaustive input/fuzz/mutation guarantee. Existing PG safeguards and fuzz bodies/seeds remain unchanged and run normally. Broader hardening requires a separately approved behavior change.

Every independent-review exclusion was regraded by effect and retained as an explicit boundary, with no newly introduced defect:

- D1: No native-server conformance claim; probes do not execute databases. Cost if wrong: server execution differences remain unassessed.
- D2: PG bytes/paths remain internal/compatibility formats, not native jsonb/SQL-JSON. Cost if wrong: native storage/path interoperability is not established.
- D3: Preserve GetKeys signatures, error exports and implementations as approved. Cost if wrong: callers still use dialect-specific APIs.
- D4: Preserve MySQL integer precision loss, epsilon and finite-float fallback. Cost if wrong: numeric comparison is not exact mathematical equality.
- D5: Preserve MySQL compatibility Unquote, quoted-star extraction and suffix acceptance. Cost if wrong: callers cannot assume strict/native semantics.
- D6: Do not extend quoted-key validation or unquoted Unicode identifiers. Cost if wrong: other path spellings remain unproved.
- D7: Do not claim universal validation of hand-built binary receivers. Cost if wrong: invalid external bytes can still cause failures.
- D8: Preserve the existing unsafe MySQL short/surrogate Unicode escape decoder; no crash-required fixtures or unapproved hardening. Cost if wrong: some malformed inputs can panic; removing that risk needs a separate production change.
- D9: Getters require correctly typed values and GetKeys requires objects, except explicit bounded PG truncation checks. Cost if wrong: wrong-type calls remain unsafe or undefined.
- D10: No new MySQL oversize-key, multi-gigabyte-length or arbitrary-nesting guarantee; keep existing PG limit tests. Cost if wrong: large/deep input limitations remain unassessed.
- D11: Copy guarantees apply only to Copy and CreateBinary(BinaryJSON). Cost if wrong: accessors, extraction, Datum and other results can share storage.
- D12: Preserve intermediate returned Remove results after a later error. Cost if wrong: callers cannot assume returned-value rollback.
- D13: No new receiver-state guarantee after failed UnmarshalJSON or guarantee for undefined ModifyType values. Cost if wrong: other states/modes remain unproved.
- D14: Numeric, escape, varint and nonfinite fixtures are representative. Cost if wrong: other combinations remain unproved.
- D15: No concurrent shared-byte, registry or logger mutation guarantee. Cost if wrong: callers must synchronize such mutation themselves.
- D16: Preserve String logging/error behavior; negative fixtures use MarshalJSON. Cost if wrong: logging/fatal-related behavior is not newly covered.
- D17: No performance, allocation, adversarial-load or cross-platform guarantee. Cost if wrong: those properties remain unmeasured.
- D18: Preserve original fuzz bodies/seeds and use representative mutations without extended fuzzing. Cost if wrong: unexplored inputs/mutations remain unproved.
- D19: Independent modules use a temporary local parserkit replacement only. Cost if wrong: published standalone installation is not established.
- D20: Preserve the seven previous PG deletions unstaged. Cost if wrong: their documentation rationale remains unassessed.
- D21: Task-owned scripts are scratch evidence tools, not deliverables. Cost if wrong: their production reuse/quality is not promised; remove only this task's scratch after checks.
- D22: Complete post-review commits, final-head suites, blob checks and cleanup before claiming completion. Cost if wrong: stop on failure; no unverified completion claim is authorized.

## Local revisions and final handoff

PG main: 7663333cb79c0c1732b8bc849afdc757b2e767a7, containing exactly its three reviewed new tests. MySQL main receives exactly its three reviewed new tests and these design/plan/report records. Parserkit stays at f1f049a0d860b7899028c4ec01cd1c02a4b33f6b. The MySQL revision is the commit containing this report; protected hashes avoid a self-referential commit ID. There is no /v2, shim, dependency upgrade, push, tag, publication or unrelated cleanup.

After authorized local commits, run uncached full tests on all three final heads through task-done, verify committed blobs against reviewed hashes, original inventories, protected fingerprints and exact Git states, then delete only this task's ignored scratch. Required final state: clean MySQL/parserkit and exactly the seven original unstaged PG deletions.
