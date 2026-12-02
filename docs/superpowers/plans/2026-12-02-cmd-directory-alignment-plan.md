# Command Directory Alignment Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use executing-plans inline under the established user authorization. Track this bounded task in its SDD ledger.

**Goal:** Verify the existing tracked MySQL CLI without introducing a PG command or changing any original implementation.

**Architecture:** One package-main contract test file exercises the existing run, parseDialect and writeResult functions. A separately built real command supplies before/after exit/stdout/stderr vectors and main-entry verification. No production API, command framework or shared runtime is added.

**Tech Stack:** Existing Go modules and standard-library testing, bytes, strings, io and encoding/json; task-owned Go compiler overlays and Python verification scripts.

**Spec:** docs/superpowers/specs/2026-12-02-cmd-directory-alignment-design.md, approved December 2, 2026.

## Global Constraints

- Execute inline on the actual local main checkouts under the existing authorization. Add only MySQL cmd/main_contract_test.go and its design/plan/report records.
- Preserve every original tracked hash/absence, existing APIs/tests/consumers, grammar/generated parsers/conflict counts/fixtures and real module/checksum/configuration files. Preserve existing ignored cmd/mtrcheck sources and PG's seven original unstaged document deletions.
- PG has no tracked SQL CLI; parserkit/cmd/yaccspan remains a separate unchanged generation tool. No PG/parserkit edits or forced command symmetry.
- Preserve existing read/write error and help-status behavior. No robust-I/O, signal, terminal, arbitrary-input, cross-platform, performance or native-server guarantee.
- Dialects use GOWORK=/tmp/opencode/parserkit-ast-validation/go.work; parserkit uses GOWORK=off. Independent consumers use task-only temporary modfiles, with no actual dependency changes. Run generation after tests and lint sequentially.
- Complete author ponytail-review and exactly one independent whole-change review before explicit local commit. No push, tag, publication or unrelated cleanup.

## Review Focus

- Source precedence and flag parsing can accidentally consume stdin or retain state: TestCLIInputSources and TestCLIUsage pin flag/positional/stdin selection, empty/error readers, unknown flags and help without global stream/flag mutation.
- Union and strict paths have different statement-count and compatibility behavior: TestCLIResults pins literal restored SQL, multiple statements and typed compatibility errors against actual baseline fixtures.
- JSON may hide diagnostics or change omission/order semantics: TestCLIJSON and TestCLIWriteResult assert exact JSON bytes/keys and diagnostic ordering, including empty and escaped values.
- A parse error can be mistaken for a usage or dialect error: TestCLIResults and TestCLIUsage assert output streams and exit 0/1/2/3 as applicable, and actual executable vectors check main's os.Exit wiring.
- Test-only mocks or process-state mutation could conceal real behavior: all parser cases invoke real parser/restore, readers are bounded owned values, and the separately built command is validated before and after tests without replacing the real CLI.

### Task 1: Verify the tracked command directory

**Files:** create cmd/main_contract_test.go and the three specified MySQL records; read cmd/main.go and relevant parser/format consumers. Record but do not alter ignored tooling.

**Interfaces:** consume run(args []string, stdin io.Reader, stdout, stderr io.Writer) int, parseDialect(name string) (parser.Dialect, error), writeResult(stdout, stderr io.Writer, res result, asJSON bool) and the existing result fields. Produce no production interface.

- [x] Capture three-repository state, original hashes/absence, protected/test inventories and ignored tooling hashes. Build the current real SQL CLI into task scratch and save literal exit/stdout/stderr vectors for input sources, successful text/JSON, syntax failure, usage/help, strict success and compatibility failure. Expected: clean MySQL/parserkit, exactly seven original PG deletions and understood current outputs.
- [x] Add TestCLIInputSources, TestCLIUsage, TestCLIResults, TestCLIJSON, TestCLIDialectNames and TestCLIWriteResult in cmd/main_contract_test.go. Require SELECT 1 to restore as SELECT 1 with one newline, trimmed input in JSON, input priority -sql then positionals then stdin, exact omission/escaping/order, actual baseline warning/compatibility/error strings, and exit 0/1/2/3. Expected: original command and parser files unchanged; no global stream/flag mutation.
- [x] Apply selected task-only compiler overlays for source precedence, dialect normalization/default, output routing/JSON schema, warning/issue/error rendering and exit selection. Require each owning new assertion to fail, then rerun without overlays. Expected: assertion RED for every selected mutation, never build/panic/OOM counted; GREEN without overlay.
- [x] Run focused CLI/parser-consumer suites and ten CLI race/shuffle repetitions; rebuild the real command and compare every saved vector. Run all three build/vet/uncached full race/shuffle suites, both independent temporary-modfile tidy/full suites, generation after tests, then sequential lint and diff-check. Recheck originals, APIs, tests and tooling hashes. Expected: all gates pass, zero issues and no original drift or test removal.
- [x] Perform author ponytail-review and the sole independent read-only whole-change review. Record findings, exclusions, rulings and reviewed Go hashes; verify hashes immediately before staging. Expected: zero unresolved findings.
- [x] Commit the exact four MySQL additions locally; leave PG/parserkit unchanged. Run three final-head uncached full suites and verify reviewed/committed blobs, rebuilt CLI vectors, original inventories and exact Git states. Expected: clean MySQL/parserkit, exactly seven original unstaged PG deletions, empty indexes and no remote action. Initial postcommit acceptance passed.

**Final handoff:** After the completion-record-only MySQL amendment, repeat final-head uncached full tests through task-done and exact blob/review-hash/CLI/conservation/fingerprint/status verification. Delete only this plan's scratch after success and confirm the required Git state once more. Withhold completion if any final check fails.

## Plan Self-Review

One bounded task; no shared task interfaces. Each spec contract has an owning named test or independent real-executable check. Source and parser error fixtures are captured before test additions and encoded as literal expected values rather than generated by the tested function. Existing behavior uses the approved compiler-overlay assertion RED method because production is frozen. The user already selected the scope and retained the existing inline/commit workflow, so no additional execution-method approval is needed.
