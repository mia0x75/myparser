# Types root package alignment verification

Date: December 2, 2026. Status: implementation and explicit-manifest local commits accepted after full gates, author review and the sole independent review. Only completion records changed after review; final handoff repeats acceptance after that documentation amendment.

## Scope and result

Each dialect adds nine external `types_test` files in its types root: datum, field_type, decimal, time, binary_literal, enum, set, convert and errors contracts. Each set has nineteen top-level tests, thirty-eight total. Related classification, evaluation, comparison, overflow, FSP and dialect-time files are exercised through these groups. MySQL also adds this report, the approved design and plan. No original production, API, test/fuzz, JSON subpackage, consumer, dependency or configuration file changes; parserkit remains unchanged.

Literal assertions cover value dispatch/width/formatting, borrowed versus copied storage, decimal arithmetic/rounding/fixed binary bytes, decimal parsing/validation differences, type inference/equality/aggregation/restoration/storage, fractional seconds/duration/calendar helpers, bit/hex padding and order, enum/set canonical names and numeric fallback, numeric clamps/overflow and generated SQL errors. The new cases supplement the complete original suites rather than enumerate all APIs or inputs.

The binary decimal fixtures are independently derived: DECIMAL(5,2) stores a two-byte big-endian integer plus one-byte fraction, toggling the high sign bit and complementing negative bytes. Thus 123.45 is 807b2d, -123.45 is 7f84d2, and 0.00 is 800000. Decoder tests start from those literal bytes and verify unchanged input storage, so an encoder/decoder round trip cannot conceal a shared encoding mistake.

## Preservation and evidence

Starting heads: myparser f834282e04261a28ef1ec77e2b4ee81e57d85523; pgparser 7663333cb79c0c1732b8bc849afdc757b2e767a7; parserkit f1f049a0d860b7899028c4ec01cd1c02a4b33f6b. All are local main checkouts. Original state, tracked hashes/absence, APIs and test inventories were captured before test additions. Both focused baseline suites passed.

Task-owned readonly probes saved 142 MySQL and 139 PG output-map entries, 281 total, before adding tests. These include root decimal/text/binary/hash/conversion outputs, Datum dispatch, FieldType/parameter inference, literal/enum/set/time/FSP behavior, actual driver construction/diagnostic formatting and real parser/restore output. Entries are output vectors, not 281 SQL statements or server conformance cases. Each dialect is compared with its own baseline. Saved/live probe comparison, unchanged API text and all original file hashes provide complementary preservation evidence; mutable task scratch is not independently authenticated historical evidence.

All 924 originally tracked paths must retain their starting state: 917 present file hashes and seven absent PG documents. Protected inventories exclude Markdown/docs and hash compact sorted JSON path-to-SHA256 maps. New root contracts are the only additional protected files.

| Repository | Protected files before / after | Test entries before / after | Removed entries |
| --- | --- | --- | --- |
| parserkit | 78 / 78 | 122 / 122 | 0 |
| myparser | 296 / 305 | 1082 / 1101 | 0 |
| pgparser | 465 / 474 | 568 / 587 | 0 |

Final protected inventory SHA-256: parserkit d937b780ccc1582102fd9337a675ffa36dc7dd723da6ca27ed7503ddcf2494a1; myparser 7b1aa3edcff7a1816f1edd5f08fa0bb9f094d7f650d2615b1b2bf9bd7043027e; pgparser d7525a4046705dda6af5a266f2f1da7c24ac0250ef4ab0ea486309193bbce253. Test inventory entries include tests, benchmarks, fuzz targets and examples; they are not assertion counts.

PG's original unstaged deletions remain CHANGELOG.md, CODE_OF_CONDUCT.md, CONTRIBUTING.md, GRAMMAR_ALIGNMENT_BATCHES.md, GRAMMAR_RULE_MAPPING.md, PARSER_ALIGNMENT_TODO.md and SECURITY.md. Exclude all seven from commits. Grammar productions/precedence/LR/generated parsers/conflict counts/fixtures and all real module/checksum/configuration files remain frozen.

## Sensitivity and gates

Forty-eight compiler overlays, 23 MySQL and 25 PG, each triggered the owning new test's assertion failure. They cover dispatch, byte/decimal copying, addition scale, FieldType clone/length/equality/storage, decimal sign bytes/arithmetic/rounding, time and duration precision, FSP rounding, binary endianness, enum/set folding, conversion clamps, float rounding, integer arithmetic, binary type names, EOF normalization and SQL error mapping. PG additionally checks strict decimal suffix validation and the exclusive 2^63 float boundary. Build failures, panics and OOM do not count. Real production files were never edited.

Draft assertion corrections were confined to the new tests: Shift retains result scale; EOFAsNil wraps non-EOF errors; PG ToBin(0,scale) infers precision; and the MySQL FromGoTime description needed the correction below. An initial round-mode overlay changed the selector after switch selection and therefore did not change behavior; the final overlay changes roundDigit and produces assertion RED. These are verification-development findings, not production fixes.

The gate harness also corrected missing-versus-empty Replace JSON comparison after temporary modfile tidy. The normalized module data must match except for the single parserkit v1.1.0 local replacement, and temporary checksum bytes must match the originals. A conservation read overlapped make generate's temporary file rewrite and flagged an intermediate generated file; once generation finished, baseline/live/HEAD hashes matched exactly. Final conservation runs only after all generation completes.

PG lint found import grouping and a redundant typed alias declaration in the new tests. Those were corrected without changing assertions or production; full three-repository gates, independent consumers, generation and sequential lint were rerun on the final Go content. No suppressions, lint configuration changes or dependency upgrades are used.

All final gates passed on the final Go content: go build ./..., go vet ./..., go test -race -shuffle=on -count=1 ./... in all three repositories; focused root/JSON/driver/model/AST/tests suites; ten root race/shuffle repetitions; both independent temporary-modfile tidy/uncached full suites; both generation checks after all tests; sequential make lint with zero issues and git diff --check. Dialects use GOWORK=/tmp/opencode/parserkit-ast-validation/go.work; parserkit uses GOWORK=off. After all generation finished, conservation verified every original tracked hash/absence, unchanged APIs, no removed test entries and all final fingerprints. Both probe outputs match their saved baseline.

## Preserved behavior and rulings

- R1: Continue inline on the actual local main checkouts and use explicit local commits after gates/review, as already authorized. Cost if wrong: local main advances; no remote state changes.
- R2: Use selected compiler-overlay assertion RED while production is frozen. Cost if wrong: sensitivity covers those mutations, not exhaustive correctness.
- R3: Keep new records in English under the prior user instruction. Cost if wrong: records are not translated.
- R4: Review uncommitted additions before staging, then compare reviewed Go hashes with committed blobs. Cost if wrong: review identity depends on the saved manifest until blob verification.
- R5: Correct the exploration's MySQL nanosecond truncation description. Both dialects round; MySQL directly computes (Nanosecond()+500)/1000 without normalizing second carry. At 56.999999600 it retains second 56/microsecond 1000000, and current String/ToNumber expose the existing 56.100000 representation; PG returns second 57/microsecond 0. Cost if wrong: the existing MySQL invalid civil carry is retained rather than silently fixed.

Other approved boundaries remain explicit: MySQL shallow FieldType Elems versus PG independent metadata slices; MyDecimal versus Decimal/PgDecimal and PG stricter validation/ceiling mode; MySQL legacy large-float rounding/upper-bound success versus PG math.Round/overflow; each side's FieldType Init retention; and Datum borrowed setters/getters versus copied byte/decimal storage. Opaque interface Copy remains shallow and PG Enum/Set borrowed string storage is never mutated through bytes. Native PostgreSQL numeric/time/enum/set compatibility is not claimed by these internal runtime types.

No new universal malformed-input safety, failed-receiver rollback, arbitrary precision/size/depth, opaque deep copy, shared-buffer concurrency, performance/allocation, cross-platform or native-server conformance guarantee is introduced. Integer division by zero remains a documented caller precondition; no test requires panic. Existing calendar and precision differences, including MySQL's second-carry behavior, remain. JSON's previously recorded malformed-Unicode risk is unchanged and outside this root-only addition.

## Reviews and final handoff

Author ponytail-review: What this change does: adds external contracts for the two complete types roots. It leaves production and consumers unchanged. Looks good. Ship. Zero concrete findings after reading the additions as written, final normalized PG differences, connected original implementations and consumers, baseline and final gate/conservation/RED evidence. Expected load is concurrent in-process parser-library use; tests own their mutable buffers and do not change global registries, loggers or time.Local. No performance, adversarial-input or native-server claim was checked.

The sole independent read-only whole-change review returned Ready: Yes, Verdict: Ship, with zero Critical, Important or Minor findings. The executor accepted that grading after checking the exact working-tree state and reviewed Go hashes. No Go correction or second independent review was needed. The reviewed go-manifest.json SHA-256 is 16af79923baadff91e7dcee0898446c4a60c7e922cefbed9949820a6e3fd1940.

The reviewer independently read all 21 additions and connected source, reconstructed the current diff, checked all 18 Go hashes, reran all 48 overlays as owning assertion RED, ran both focused race/shuffle suites and three complete race/shuffle suites with readonly temporary modules, and recaptured APIs, inventories and all 281 live output entries. The reviewer also checked all 924 original tracked states, protected fingerprints, module/checksum preservation and exact precommit Git status. Build, vet, tidy, generation and lint were assessed from the final 33 distinct successful gate records and corresponding outputs, not rerun by the reviewer. Those records span December 2, 2026, 03:55:56-03:57:51 UTC and follow the final Go modifications. Mutable scratch remains local evidence, not independently certified history.

The executor ruled on every Declined to judge item in order:

- D1: Retain MySQL's unnormalized microsecond carry. The frozen implementation and live probe agree, and R5 already preserves this behavior. Cost if wrong: callers retain the existing malformed civil-time representation.
- D2: Retain the existing decimal parsing/reset, FieldType copy/Init and large-float differences. This addition verifies each public dialect contract and does not change runtime behavior. Cost if wrong: users expecting the two dialects to agree still observe those differences.
- D3: Limit the new guarantee to the asserted representative cases, retaining all original tests. No arbitrary-input safety, precision or receiver rollback guarantee follows. Cost if wrong: untested malformed or extreme values can retain existing failures.
- D4: Keep integer division by zero as a caller precondition; do not add a panic contract. No production arithmetic path changes. Cost if wrong: callers violating the precondition can still panic.
- D5: Preserve opaque shallow copies and borrowed-storage ownership. Ordinary concurrent parser use does not make shared mutable Datum buffers safe. Cost if wrong: callers who share and mutate borrowed storage retain aliasing or race risks.
- D6: Keep calendar assertions bounded to the explicit safe dates and UTC/fixed zones. No universal calendar, DST, regional or cross-platform guarantee is introduced. Cost if wrong: untested dates, zones or platforms retain existing differences.
- D7: Leave the previously recorded JSON Unicode risk, performance and native-server conformance outside this root-only change. Their production paths are unchanged. Cost if wrong: those known risks and unmeasured properties remain.
- D8: Require committed-blob identity, uncached final-head tests, original/API/output/inventory preservation and exact final Git state before handoff. The review covers uncommitted additions, so its Ship verdict alone does not close delivery. Cost if wrong: a commit or cleanup mistake could escape the review; the executor must withhold completion until these checks pass.

Deferred minors: none.

Delivery record: explicit-manifest local main commits contain exactly nine new PG tests and nine new MySQL tests plus its three records. PG commit is d1172078a34b8fa45c9c80419722093599af54b0; parserkit remains f1f049a0d860b7899028c4ec01cd1c02a4b33f6b. The MySQL commit includes this completion record, so its final identity is supplied at handoff. All eighteen Go blobs match the independent review manifest. Initial postcommit acceptance passed three uncached full suites and committed-blob, original/API/output/inventory/fingerprint/status verification. MySQL/parserkit were clean, PG retained exactly seven original unstaged deletions, and all indexes were empty.

Final handoff procedure: repeat uncached full tests on all final heads through task-done after this completion-only MySQL documentation amendment, then repeat exact blob, review-hash, conservation and Git-state checks. Delete only this task's ignored scratch after those checks pass; preserve every other workspace. Required final state remains clean MySQL/parserkit and exactly seven original unstaged PG deletions. No push, tag, publication or unrelated cleanup occurred or is authorized. The executor must not claim completion if this final repetition fails.
