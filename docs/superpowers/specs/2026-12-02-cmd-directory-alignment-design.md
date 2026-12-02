# Command directory alignment

Status: approved on December 2, 2026. The user selected the recommended existing-CLI preservation scope. The established inline execution, full gates, one independent review and explicit local commit workflow remains unchanged.

## Goal and current state

Continue directory alignment after types. The existing common Go package directories in myparser and pgparser have completed this pass. The next tracked application directory is myparser/cmd, containing main.go. PG has no tracked cmd counterpart. Parserkit/cmd/yaccspan is a grammar-generation tool with a separate responsibility, not an alternate SQL CLI.

MySQL's CLI already routes flags, positional arguments and stdin through run, selects union/mysql/mariadb, invokes the public parser APIs, restores statements and emits text or a stable JSON result. Its existing exit paths distinguish success (0), parse/restore failure (1), usage or argument failure (2), and strict dialect incompatibility (3). The current help path also returns 2. Preserve actual source behavior rather than infer a new CLI convention.

Starting revisions: myparser 553e9da8e154f2198bad499280164fb5e8495759; pgparser d1172078a34b8fa45c9c80419722093599af54b0; parserkit f1f049a0d860b7899028c4ec01cd1c02a4b33f6b. Preserve PG's seven original unstaged document deletions and all original tracked contents. Existing ignored cmd/mtrcheck sources are local tooling outside the tracked CLI scope and must remain unchanged.

## Approaches and recommendation

1. Add preservation contracts for the existing tracked SQL CLI, and explicitly document PG's absence and yaccspan's separate role. This reaches the next directory without inventing a product surface or changing parsing behavior. Recommended.
2. Introduce a matching PG CLI. This adds a new user-facing command, design decisions and maintenance beyond verifying the current directory; defer unless specifically requested.
3. Merge the SQL CLI with yaccspan or extract a common command framework. Their inputs, consumers and roles differ, so this supplies no justified shared implementation.

The recommendation is a small change: one MySQL cmd/main_contract_test.go plus this design, an implementation plan and a report. Existing production files and tests stay unchanged; no PG or parserkit file additions are planned. Internal package-main tests can exercise the existing unexported functions without exporting APIs or restructuring main.go.

## Contracts

- Input selection: trimmed nonempty -sql, then joined positional arguments, then stdin; empty-input diagnostics and existing reader-error behavior. Do not change global os.Stdin/os.Stdout/os.Stderr or the global flag registry in tests.
- Dialect selection: accepted names, trimming/case handling, default union and unsupported-name diagnostics. Preserve the existing union multi-statement and strict parser routing, including actual baseline behavior for multiple statements.
- Results: exact restored SQL and stdout/stderr routing; JSON keys, omission rules and array order; warning, parse-error and typed compatibility-issue rendering. Derive literal expected outputs from small understood fixtures and retain independent pre-addition executable output vectors.
- Exit behavior: exercise codes 0/1/2/3, argument errors and help. Check the actual main entry in an isolated child process or independently built executable as well as direct run calls.
- State isolation: repeated and race/shuffle runs use owned buffers/readers and per-call flags. Preserve all original parser consumers, grammar, generated files, conflict counts and fixtures.

## Verification and handoff

Capture tracked hashes/absence, package and test inventories, relevant ignored-source hashes, Git state and representative real CLI stdout/stderr/exit triples before additions. Use selected task-owned compiler overlays to require actual new owning assertion RED; compiler errors, panics and OOM do not count. Compare actual CLI outputs without overlays against the baseline after additions.

Run focused CLI/parser-consumer tests, repeated CLI race/shuffle checks, all three repositories' build/vet/uncached full race suites, independent temporary-modfile tidy/full tests for both dialects, generation checks after tests, and sequential lint with zero issues. Dialects use GOWORK=/tmp/opencode/parserkit-ast-validation/go.work; parserkit uses GOWORK=off. Real module/checksum/configuration files remain unchanged.

Complete author ponytail-review and exactly one fresh read-only whole-change review. Resolve and record findings and exclusions, compare reviewed hashes with committed blobs, stage only the explicit MySQL additions and commit locally under the existing authorization. Run final-head uncached full tests and preservation/status checks before cleaning only this task's scratch. Final state: clean MySQL/parserkit, PG with exactly its seven original unstaged deletions. No push, tag, publication, dependency upgrade or unrelated cleanup.

## Boundaries and retained risks

This is preservation verification, not a new command framework or a PG feature. Existing read-error handling, ignored output-writer errors and help status are not silently fixed, and no new robust-I/O, unbounded-input, terminal, signal, cross-platform, performance or native-server guarantee is introduced. Report any material newly observed risk with its actual user effect. SQL/parser/AST/runtime semantics remain those of the existing implementations.
