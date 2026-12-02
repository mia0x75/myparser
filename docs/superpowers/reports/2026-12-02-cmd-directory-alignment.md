# Command directory alignment verification

Date: December 2, 2026. Status: implementation and the explicit-manifest local commit accepted after full gates, author review and the sole independent review. Only completion records changed after review; final handoff repeats acceptance after this documentation amendment.

## Scope and directory boundary

The preceding pass covered the existing common library package directories. This pass verifies the existing tracked MySQL SQL CLI, cmd/main.go, through one new cmd/main_contract_test.go. The user explicitly selected this bounded scope after the executor explained the directory asymmetry. PG has no tracked cmd counterpart; parserkit/cmd/yaccspan is an independent grammar-generation tool. Neither needs an invented matching SQL command or a command framework.

Only four MySQL additions are permitted: this report, the approved design, the implementation plan and the new test file. PG/parserkit remain unchanged. All original production files, tests, public APIs, consumers, dependencies, configuration, grammar/generated parsers/conflict counts and fixtures are frozen. The two existing ignored cmd/mtrcheck Go files are hashed and preserved, not audited or edited.

## Contract tests and baseline

The six top-level tests are TestCLIInputSources, TestCLIUsage, TestCLIResults, TestCLIJSON, TestCLIDialectNames and TestCLIWriteResult. Cases use owned readers/buffers, per-call FlagSets and real parser/restore calls. Parallel cases do not mutate global streams, flags or parser constructors. A read-count wrapper verifies that higher-priority SQL sources do not consume stdin. Error and partial-error readers exercise the existing missing-input behavior.

Literal expectations cover trimmed flag/positional/stdin priority, end-of-flags handling, usage/help/unsupported names, union multiple statements versus strict single-statement parsing, window syntax, real warnings and typed compatibility issues, exact output streams and status 0/1/2/3, JSON omission/escaping and ordered arrays, and issue/warning/error text ordering. Tests do not derive expected SQL or diagnostics by calling the production formatter or parser a second time.

Before adding the test file, a separately built real SQL executable saved 31 exit/stdout/stderr triples. Its corpus exercises the actual main/os.Exit path, not go run's exit-status wrapper. Focused baseline CLI/parser/tests race/shuffle execution passed; the tracked CLI originally had no test file. Real executable vectors are compared again after additions and on the final committed content.

The first candidate compatibility fixture, CREATE SEQUENCE s, is accepted by the existing strict checker and did not produce status 3. Source-verified LAST_VALUE(NULL,e) instead supplies the MySQL compatibility rejection; MariaDB accepts the scalar. Sequence acceptance remains in the corpus. Empty LAST_VALUE() is a syntax error with the CLI's window mode enabled, so ordered issues use two valid scalar calls. These are baseline fixture corrections, not parser fixes or native-server compatibility claims.

Starting heads: myparser 553e9da8e154f2198bad499280164fb5e8495759; pgparser d1172078a34b8fa45c9c80419722093599af54b0; parserkit f1f049a0d860b7899028c4ec01cd1c02a4b33f6b. Baseline preservation covers 945 original tracked path states: 938 present hashes and seven PG absences. Original test/benchmark/fuzz/example inventory counts are 1101/587/122. Expected final counts are 1107/587/122, with zero original entries removed. Parser/AST/format API text and complete Go-package inventories are also compared.

PG's pre-existing unstaged deletions remain CHANGELOG.md, CODE_OF_CONDUCT.md, CONTRIBUTING.md, GRAMMAR_ALIGNMENT_BATCHES.md, GRAMMAR_RULE_MAPPING.md, PARSER_ALIGNMENT_TODO.md and SECURITY.md. Do not stage or restore them.

## Sensitivity and gates

Twenty selected compiler overlays target source precedence/spacing/consumption, input trimming, default and normalized dialect selection, usage/parse/compatibility exit codes, compatibility classification, warning forwarding, JSON selection/schema/omission/newline, text routing, issue order and error labeling. All twenty caused the owning new assertion to fail; build failures, panics and OOM did not count. Production sources remain unchanged, and the full suites passed without overlays.

All gates passed: all three build/vet/uncached full race-shuffle suites; focused CLI/parser/tests race-shuffle and ten CLI repetitions; both independent temporary-modfile tidy/uncached full suites; all 31 rebuilt real CLI output vectors; generation checks after tests; sequential lint with zero issues; diff-check and complete conservation. Dialects use GOWORK=/tmp/opencode/parserkit-ast-validation/go.work; parserkit uses GOWORK=off. Only temporary modfiles resolve parserkit@v1.1.0 locally, and normalized module data and checksum bytes matched the originals apart from that replacement.

Conservation after all generation verified every original tracked hash/absence, both ignored tooling sources, parser/AST/format APIs, complete package inventories and original test-entry retention. Final test entries are 1107/587/122. Protected inventories exclude Markdown/docs and hash compact sorted JSON path-to-SHA256 maps: MySQL 306 files, 5cff25533b23fdcedd196655975be20989d986a97b6b22318c33ace95cc19819; PG 474 files, d7525a4046705dda6af5a266f2f1da7c24ac0250ef4ab0ea486309193bbce253; parserkit 78 files, d937b780ccc1582102fd9337a675ffa36dc7dd723da6ca27ed7503ddcf2494a1. Final Go SHA-256 is 9738b4853d7b7a1aa97def99714f9f2df11e592d7b55fef48c0150a9adb8b67d. Environment: go1.27.4-X:nodwarf5 linux/amd64. Mutable task scratch is local evidence, not independently authenticated history.

## Rulings and retained limits

- R1: Use actual local main and the four-path explicit local commit under the existing authorization. Cost if wrong: only local MySQL main advances; no remote changes.
- R2: Verify the tracked SQL CLI and preserve absent/different/ignored commands as distinct roles. Cost if wrong: no new PG CLI or audit of ignored tooling is delivered.
- R3: Use compiler-overlay assertion RED while production is frozen. Cost if wrong: only selected mutation sensitivity, not exhaustive correctness, is established.
- R4: Keep code, comments and records in English under the prior user instruction. Cost if wrong: records have no translation.
- R5: Preserve the observed I/O and help contract. Cost if wrong: read errors still collapse to missing-input diagnostics (discarding partial SQL), output writer failures can remain silent with a success exit, and help still exits 2. This addition does not improve those user-visible reliability limits.

The strict parser path also drops warnings that the union path exposes, and the checker accepts the recorded sequence fixture. These existing observable differences are preserved explicitly. No universal malformed-input, unbounded-input, signal/terminal, cross-platform, allocation/performance or native-server guarantee is introduced. No existing limitations are repaired by these tests.

## Reviews and handoff

Author ponytail-review: What this change does: adds six groups of contracts for the existing SQL CLI. It preserves the one-sided directory boundary and all runtime behavior. Looks good. Ship. Zero concrete findings after reading the complete additions, main.go, the connected public parser paths, README, existing dialect/warning fixtures and final gate/overlay/conservation evidence. Expected use is one CLI invocation per process plus concurrent in-process test calls with owned input/output; no new runtime or performance path is introduced. Not checked: native-server, terminal/signal, exhaustive malformed-input or cross-platform conformance.

The sole fresh read-only independent review returned Ready: Yes, Verdict: Ship, with zero Critical, Important or Minor findings. The executor accepted that grading after comparing all four current files with the review manifest and confirming the original heads, main branches, empty indexes and exact Git state. No Go/spec correction or second independent review was needed. The reviewed Go SHA-256 remains 9738b4853d7b7a1aa97def99714f9f2df11e592d7b55fef48c0150a9adb8b67d.

The reviewer independently built the real CLI before and after its test runs and matched all 31 exit/stdout/stderr vectors both times; reran the focused CLI/parser/tests race-shuffle suite and ten CLI race-shuffle repetitions; recaptured all Go-package and test-entry inventories (17/14/6 packages and 1107/587/122 entries); compared all six parser/AST/format API outputs; and rechecked all 945 original tracked states, both ignored tooling sources, all protected fingerprints, whitespace and exact Git/index state. Independent runs used readonly modules, disabled module-network access and a private temporary build area that the reviewer removed. These are independent current-state checks, not a certification of every historical gate.

The reviewer read the twenty overlay diffs, ownership assertion-failure outputs, all gate records and outputs, and temporary modules/checksums. Those records were internally consistent and successful, but the reviewer did not rerun mutations, three-repository full build/vet/race suites, independent-module tidy/full suites, generation or lint. They remain mutable local historical evidence. The executor will freshly run final-head uncached full suites and delivery conservation after committing.

The executor ruled on every Declined to judge item in order:

- D1: Preserve the approved one-sided command boundary and do not recertify all earlier alignment work. PG has no tracked SQL CLI and yaccspan has another role. Cost if wrong: no PG CLI or renewed certification of earlier package work is delivered.
- D2: Preserve both ignored cmd/mtrcheck sources by hash without auditing them. Presence in full package/test inventories is not a tooling review. Cost if wrong: defects in that local tool remain unassessed.
- D3: Keep the seven original PG document deletions unstaged and absent. They predate this change and remain the user's state. Cost if wrong: those documents remain unavailable in the working tree; restoring or committing them would alter unrelated work.
- D4: Retain the approved read-error loss, possible silent writer failure/success status and help exit 2. This is preservation verification, and no robust-I/O guarantee follows. Cost if wrong: partial SQL can still be discarded and output failures can still be missed by callers.
- D5: Preserve strict warning omission, strict multi-statement rejection, current sequence acceptance and the empty-LAST_VALUE syntax result under window mode. These are observed parser contracts, not native-server semantics. Cost if wrong: callers retain these differences and may not get the server behavior they expect.
- D6: Bound evidence to the selected assertions and real-executable corpus; do not add a subprocess framework or infer Restore/writer-fault coverage that was not run. Cost if wrong: untested failure paths remain and the delivery-only main-entry corpus is not a new persistent CI regression test.
- D7: Treat frozen APIs, consumers, old tests, grammar, generated parser, precedence, conflicts, fixtures, modules and configuration as preservation evidence. Do not infer semantic repairs, generator auditing, arbitrary/unbounded-input safety, terminal/signal, cross-platform, performance/allocation or native-server guarantees. Cost if wrong: those existing risks and unmeasured properties remain.
- D8: Keep the expressly authorized actual-main/inline/English-record/one-review workflow and require postcommit acceptance before completion. Pending commit/final-head steps were accurate at review time. Cost if wrong: only local MySQL main advances, records remain untranslated, and a delivery identity or cleanup error could escape the review unless the final checks pass.

Deferred minors: none.

Delivery record: the explicit-manifest local MySQL main commit contains exactly the new test file and the design, plan and report. The Go blob and design match the independent review hashes; only plan/report completion records changed after review. PG remains d1172078a34b8fa45c9c80419722093599af54b0 and parserkit remains f1f049a0d860b7899028c4ec01cd1c02a4b33f6b. The MySQL commit includes this completion record, so its final identity is supplied at handoff. Initial postcommit acceptance passed all three uncached full suites, the exact four-path committed manifest, reviewed blobs, all original state/API/package/test/tooling inventories, all 31 rebuilt executable vectors and exact Git/index status. MySQL/parserkit were clean, PG retained exactly the seven original unstaged deletions, and all indexes were empty.

Final handoff procedure: repeat uncached full tests on all final heads through task-done after this completion-only MySQL documentation amendment, then repeat blob/review-hash/CLI/conservation/fingerprint/status checks. Delete only this task's ignored scratch after success and recheck the required Git state. No push, tag, publication or unrelated cleanup occurred or is authorized. The executor must withhold completion if this final repetition fails.
