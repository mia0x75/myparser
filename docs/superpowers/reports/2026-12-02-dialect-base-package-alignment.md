# Dialect base package alignment verification

Status: implementation, full gates, author review and the single independent review passed. This record accompanies the authorized local main commits; final-head verification follows the handoff below. Date: December 2, 2026.

## Scope

Both actual main checkouts add const_contract_test.go, type_contract_test.go, util_contract_test.go, error_contract_test.go and locale_format_contract_test.go. MySQL additionally adds charset_contract_test.go; PG adds diagnostic_contract_test.go. There are thirteen top-level contract tests per dialect, twenty-six total. Every original file remains byte-identical, including existing tests, public declarations, comments, error/state/charset/privilege data and callers. Parserkit is unchanged.

Tests pin type IDs, all field-flag helper isolation, integer classification and default lengths for all 256 type bytes, normal versus CAST defaults, sizing maps, command IDs/names, client bits, all 65,536 cursor-status masks, privilege mappings/scope order, SQL mode bits/predicates/normalization/invalid-prefix behavior, priorities and writer errors, SQL error construction/formatting/fallback, structured generation/wrapped equality/JSON/conversion, and locale output/error boundaries. MySQL adds charset/collation helpers. PG adds its four extra privileges, removed-mode rejection and diagnostic severity/code/message/span/cause/nil paths.

PG retains compatibility values rather than native OIDs, catalogs or protocol definitions. MYSQL323/MYSQL40 and charset-introducer behavior remain MySQL-only; PG's removed mode bits stay unused. MySQL empty/lone-minus numbers normalize to zero with a precision cap. PG retains its distinct short-input errors and zh_CN not-implemented result. SQLSTATE compatibility values are not reinterpreted as upstream server semantics. Tests use serial, unique synthetic error classes with cleanup and never replace a logger or terminate the test process.

## Evidence and full gates

Starting heads: myparser 42a822c8272b1381895ce10e7f7087211f0a5254; pgparser 72b785d75c757f1d6289176e8901a99c61c7b354; parserkit f1f049a0d860b7899028c4ec01cd1c02a4b33f6b. Both baseline package/types/driver/ast/parser/tests suites passed. Original tracked-file hashes, APIs, test inventories and consumer-reference searches were captured before adding tests. Best-effort graph lookups and targeted traces were supplemented with direct source and hash checks.

The saved synthetic program produces 326 MySQL and 325 PG output-map entries, 651 total. These cover all 256 type-byte helper results per dialect, mode formatting/parsing, complete exported mode/combination/error-template/SQLSTATE/privilege/command/sizing maps, formatter fixtures, priority restoration and four real parser/restoration inputs. MySQL also includes its charset tables. These are output-map entries, not 651 independent SQL statements or server validation cases. All before/after outputs and package API text match.

Twenty-eight compiler overlays, fourteen per dialect, each triggered an owning new test's assertion failure: type IDs, flag isolation, defaults, command labels, privileges, mode expansion, invalid-mode prefix, priority writer errors, SQLSTATE fallback, error JSON, conversion, fractional formatting, short-number behavior and MySQL charset/PG diagnostic cause. No build failure or panic-only failure counts as RED. Original production files were never modified. Both focused suites and ten race/shuffle repetitions passed without overlays.

All three repositories passed go build ./..., go vet ./..., go test -race -shuffle=on -count=1 ./..., make lint with zero issues and git diff --check. Both independent GOWORK=off temporary-modfile tidy/uncached full suites passed; resolved module data excluding the single parserkit v1.1.0 local replacement and checksum bytes matched the originals. Real go.mod/go.sum never changed. Both dialect make generate-check commands ran only after all suites finished; lint ran sequentially. Normal dialect tests use /tmp/opencode/parserkit-ast-validation/go.work; parserkit uses GOWORK=off.

The first PG lint found goimports grouping in the new files. Its formatter configuration and existing imports identified the cause. Only import grouping was corrected in the twelve new files, then all three build/vet/race gates, independent tidy/full suites, generation checks, sequential lint and conservation checks reran successfully. There were no runtime or assertion failures in the no-overlay suites.

## Preservation

All 900 originally tracked paths retain their starting state: 893 existing file hashes and seven absent PG documents. Protected non-Markdown, non-docs inventories include 821 original files and the twelve new tests; fingerprints hash compact, sorted JSON path-to-SHA256 maps.

| Repository | Protected files before / after | Test entries before / after | Removed entries |
| --- | --- | --- | --- |
| parserkit | 78 / 78 | 122 / 122 | 0 |
| myparser | 287 / 293 | 1049 / 1062 | 0 |
| pgparser | 456 / 462 | 539 / 552 | 0 |

| Repository | Final protected inventory SHA-256 |
| --- | --- |
| parserkit | d937b780ccc1582102fd9337a675ffa36dc7dd723da6ca27ed7503ddcf2494a1 |
| myparser | f6b281acf9ec4e85ee8b8e488b87936fe1c278e5f3fa132e67ab7a43fc22e634 |
| pgparser | f84437e200f4aa2d5f38289af156785841a7e9c51608949678772783e04850e5 |

Grammar productions, precedence, LR tables, generated parsers, conflict counts, fixtures, dependencies, configuration and all original tests/callers match the baseline. PG's pre-existing unstaged deletions remain CHANGELOG.md, CODE_OF_CONDUCT.md, CONTRIBUTING.md, GRAMMAR_ALIGNMENT_BATCHES.md, GRAMMAR_RULE_MAPPING.md, PARSER_ALIGNMENT_TODO.md and SECURITY.md. They are excluded from commits.

## Reviews and execution rulings

Author ponytail-review: Ship, zero concrete findings. Read the full MySQL additions and normalized PG differences, original helpers/errors/formatters, consumer references, README usage and full gate evidence. Assumed load is concurrent in-process parser-library use with serial tests for mutable registries. New tests add no runtime state, dependency, I/O or performance claim. Existing package tests have no t.Parallel calls that would overlap registration.

The single fresh read-only review returned Ready / Ship: zero Critical, zero Important and zero Minor findings. It read all twelve new tests, the three records, original implementations/data and relevant consumers. It independently passed three readonly race/shuffle repetitions on each base package, compared live go doc API bytes and reran both vector programs in memory against all 651 saved entries. It checked all 900 original tracked path states, 893 existing hashes, test inventories, protected fingerprints, fifteen reviewed file hashes and reconstructed diff contents, empty indexes, unchanged heads/main branches and exact statuses. It also inspected actual gate sequencing, independent module/checksum evidence and all 28 assertion-RED logs. No source/test fix, deferred minor or second review was needed.

The executor freshly matched all fifteen reviewed file hashes and every original tracked state after receiving that review. Only completion records are updated afterward; the twelve reviewed Go files stay byte-identical through committed-blob verification. The reviewer verified that the live task-owned probe reproduces saved outputs; this does not independently authenticate the historical capture of an otherwise mutable probe. Original tracked-file hashes and live API checks provide separate preservation evidence. No broader historical or exhaustive correctness claim is made.

- R1: Continue inline on the user's actual main checkouts and make explicit-manifest local commits after review, following the established authorization. Cost if wrong: local main advances; no remote state changes.
- R2: Treat the continuation as approval of the previously displayed short test-only design and execution method. Cost if wrong: only test/document additions are authorized; no behavior change is made.
- R3: Use representative compiler-overlay assertion RED for the already implemented behavior because production is frozen. Cost if wrong: the mutation checks establish sensitivity, not exhaustive correctness.
- R4: Keep English records under the user's established instruction, overriding the general document-language default. Cost if wrong: the records are not translated into Chinese.
- R5: Review live uncommitted additions before staging to follow the repository's pre-commit review requirement; verify reviewed hashes against committed blobs afterward. Cost if wrong: until the final blob check, review identity depends on the saved manifest.

The following existing behavior boundaries remain explicit, not newly promised:

- D1: Keep PG compatibility IDs/modes/privileges/SQLSTATE and MySQL-specific API boundaries without claiming native server or complete protocol correctness. Cost if wrong: server execution semantics remain outside this verification.
- D2: Preserve process-exiting helpers and library logging behavior without testing os.Exit or replacing the global logger. Cost if wrong: fatal paths and logger output are not newly covered.
- D3: Check registry conversions with restored serial synthetic keys without promising concurrent global-map mutation. Cost if wrong: callers mutating registries concurrently still need their own synchronization.
- D4a: Preserve unlisted formatter Unicode and malformed-number behavior; exercise the specified safe fixtures without comprehensive hardening or fuzzing. Cost if wrong: pre-existing behavior outside those fixtures remains unassessed.
- D4b: Preserve PG precision-allocation behavior; exercise safe overflow without pathological allocations or a new cap. Cost if wrong: existing excessive-allocation limitations remain and require a separate behavior change.
- D5: Preserve the seven unrelated PG deletions unstaged without judging their rationale. Cost if wrong: any documentation gaps from those deletions remain unassessed.
- D6: Make no performance/allocation-improvement or exhaustive-input/mutation claim; no production code changed, and representative assertion RED plus full suites meet the bounded contract-verification scope. Cost if wrong: unmeasured performance and unenumerated cases remain unproved.

## Local revisions and final handoff

- pgparser main: 529f74490279f67cb36643ff3030e279efb3cdc1, containing exactly its six reviewed new tests.
- myparser main: the commit containing this report, approved design, completed plan and its six reviewed new tests. The protected fingerprint above avoids a self-referential commit hash.
- parserkit main: unchanged at f1f049a0d860b7899028c4ec01cd1c02a4b33f6b.

The PG explicit manifest is its six new tests. The MySQL explicit manifest is its six new tests and these design/plan/report records. All five execution rulings and seven review-boundary rulings above are retained in this committed record. Parserkit receives no commit or modification.

After local commits, run uncached full tests on all three final heads through task-done, verify committed blobs against reviewed test hashes, original inventories, protected fingerprints and exact Git states, then remove only this task's ignored scratch. Required final state: clean MySQL/parserkit and exactly the seven original unstaged PG deletions. No /v2, shim, dependency upgrade, push, tag, publication or unrelated cleanup.
