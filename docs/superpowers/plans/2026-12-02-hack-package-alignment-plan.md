# Hack Package Alignment Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use executing-plans inline under the already approved workflow. Track the single Task 1 in its SDD ledger.

**Goal:** Verify both complete hack packages and their existing memory-view contracts without changing production code or original tests.

**Architecture:** Both consumers retain Slice; PG alone retains String and MutableString. New tests use read-only views and pointer equality to verify nonempty zero-copy behavior. No new shared or runtime interface.

**Tech Stack:** Existing Go modules/toolchain; standard testing, unsafe and runtime.KeepAlive only. No dependency change.

**Spec:** docs/superpowers/specs/2026-12-01-hack-package-alignment-design.md, approved December 2, 2026.

## Global Constraints

- Every production file, API/type/signature/comment and every original test/helper body stays byte-identical. Append tests only to both hack/hack_test.go files; design/plan/report live in MySQL docs.
- Nonempty views preserve exact bytes/length and the original data pointer; Slice capacity equals input length. PG empty Slice returns nil, while MySQL empty nilness/data pointer remains unspecified. PG empty String returns the empty MutableString.
- New tests and consumer probes never write through borrowed views or change backing bytes while string views exist. Preserve existing PG mutation tests without treating them as a supported safe-mutation promise. No new lifetime/allocation/performance/race-safety guarantee.
- Freeze consumers, module files/dependencies, fixtures, grammar/precedence/LR/generated/conflicts and completed packages. Preserve seven pre-existing unstaged PG document deletions. No /v2, shim, push, tag or publication.
- Use current checkouts and authorized local commits. Run generation only after all tests finish, and lints sequentially. Normal dialect gates use /tmp/opencode/parserkit-ast-validation/go.work; parserkit uses GOWORK=off; independent consumer validation uses temporary modfiles only.

## Review Focus

- Empty strings and zero-length windows must not gain a MySQL nilness guarantee or lose PG's explicit nil result: TestSliceContract owns these cases.
- A copied or offset-wrong view can look equal but break zero-copy callers: TestSliceContract and PG TestStringContract check exact nonempty data pointers and window bounds.
- Unicode, NUL and invalid UTF-8 must preserve raw bytes without decoding: literal byte expectations in both contract tests own these cases.
- PG's named result and ordinary string conversion must retain the same nonempty byte window without endorsing mutation: TestStringContract checks the declared type and read-only alias behavior with backing inputs kept alive.
- Decimal, JSON key/quote and PG enum/set consumers must retain diagnostics and output: a task-owned consumer vector program and focused driver/types/JSON suites cover this without consumer edits.

### Task 1: Verify both complete hack packages

**Files:** append to /opt/github/mia0x75/myparser/hack/hack_test.go and /opt/github/mia0x75/pgparser/hack/hack_test.go; create MySQL design/plan/report records only. Original implementation and test bodies remain unchanged.

**Interfaces:** consume Slice(string) []byte in each dialect and PG String([]byte) MutableString plus MutableString's existing string underlying type. Produce no production interface.

- [x] Captured Git states, original source/tests/APIs, protected hashes and61 helper/consumer vectors. Both focused baselines passed at49fc34b/c6a0b7b; parserkitf1f049a unchanged.
- [x] Appended TestSliceContract in both files with literal contents/lengths/capacities and nonempty pointer checks. PG empty nilness pinned; MySQL empty nilness not asserted. No new borrowed writes or original-test changes. GREEN on unchanged production.
- [x] Appended PG TestStringContract with a named-type comparison, nil/empty/window/raw-byte cases and named/plain string pointer checks. Input backing kept alive; no mutation. The original explicit typed assignment triggered QF1011; the typed comparison plus unchanged API snapshot preserves its purpose without suppression.
- [x] Seven overlays caused actual assertion RED: both truncated Slice views, both forced Slice copies, PG truncated/copied String and PG nonnil empty Slice. Real source unchanged. Both focused suites, ten race/shuffle helper repetitions and checkptr=2 helper suites passed without overlays; all61 vectors equal. All production/APIs/original test bodies unchanged.
- [x] All three build/vet/uncached race-shuffle suites passed; both generate-check commands followed completed suites, with no overlap. Sequential lints reported 0 issues; diff checks and both GOWORK=off temporary-modfile tidy/full-test validations passed. Final source/API/original-test fingerprints and all 61 vectors were rechecked after generation and after resuming the interrupted session.
- [x] Author ponytail-review passed with zero findings. The single fresh read-only whole-change reviewer returned Ready / Ship, zero Critical/Important/Minor. It independently passed focused suites and all 61 vectors, checked all 817 protected files and the five reviewed-file hashes. All three exclusions have recorded rulings. No fix pass, deferred minor or second review was needed; the executor reconfirmed reviewed hashes and preservation before staging.
- [x] Finalized records, six rulings and explicit commit manifests after zero-finding review. PG revision: a4e8f6be76dbd8753f8f99654455e35817a93327. The MySQL commit containing this completed plan includes its reviewed test, design and report. Before final handoff, task-done must pass uncached full tests on all three final heads; the executor then verifies committed blobs, original test entries, reviewed fingerprints and exact statuses before removing only this task scratch. Required final state: MySQL/parserkit clean, PG exactly its seven original unstaged deletions; no remote actions.

## Plan Self-Review

One bounded task, no cross-task interfaces. All five Review Focus items have named tests or a real-consumer check. Mutation overlays prove equal-content copies are rejected; they never edit actual source. MySQL empty nilness is deliberately not pinned. PG old mutation tests remain untouched; new tests do not repeat that pattern. Approved current-checkout inline execution/local commits continue without another handoff.
