# Charset Package Alignment Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use executing-plans inline under the already approved method. Track the single Task 1 in its SDD ledger.

**Goal:** Complete charset contract coverage and restore repeatable tests without changing any production behavior or API.

**Architecture:** MySQL retains its complete catalog and encoding lookup; PG retains binary markers and defaults only. Tests pin these boundaries and real consumer behavior. No shared runtime abstraction or production refactor.

**Tech Stack:** Existing Go 1.27.3 modules, Go 1.27.4 verification toolchain, standard testing plus the already-installed x/text encoding APIs; no dependency change.

**Spec:** docs/superpowers/specs/2026-12-01-charset-package-alignment-design.md.

## Global Constraints

- All production files, tables, initialization, APIs/constants/types/error values, dependencies and real module files remain byte-identical.
- Preserve catalog ordering, alias/ID/default/description values, independent getter results, existing per-API empty/case/filename/error behavior and exact Lookup trimming/mapping.
- Preserve PG's minimal facade; no MySQL catalog/encoding API or parserkit/charset package is added.
- Keep every original test entry and assertion. Only TestGetAllCharsets may change internally, adding a saved original slice and t.Cleanup restoration around its original append/assertion. All other original test/helper bodies remain unchanged.
- Freeze all consumers, grammar/precedence/LR/generated/conflicts/fixtures. Preserve seven existing unstaged PG document deletions.
- Use current checkouts and authorized local commits. Test runs and generation never overlap; lints run sequentially. No new dependency/shim, /v2, push, tag, publication, performance or security claim.

## Review Focus

- A test run must not leak its appended charset into a later run: the existing TestGetAllCharsets repeated/shuffled command owns the RED-to-GREEN check and cleanup exception.
- Empty/case/filename inputs have different contracts across APIs: TestCharsetQueryContract and TestCharsetErrorsContract must preserve those differences rather than normalize them away.
- Mutating returned metadata or slices must not affect later catalog lookups: TestCharsetResultsIsolation and TestCatalogRoundTrip cover the boundary, with a copy-breaking compiler overlay proving assertion sensitivity.
- Encoding labels are not charset metadata names: TestLookupContract and TestLookupConversionContract preserve canonical names, binary/UTF aliases, ASCII-only trimming, representative bytes and conversion errors.
- String and binary inference plus MySQL charset introducers must retain consumer behavior: TestDefaultCharsetContract in both packages and a task-owned types/parser program verify this without consumer/grammar changes.

### Task 1: Verify both complete charset packages

**Files:** modify MySQL charset/charset_test.go; create MySQL charset/encoding_table_test.go and PG charset/charset_test.go; create MySQL design/plan/report records. No production source edit.

**Interfaces:** consume the existing public functions/constants and descriptors only. Produce no new production interface. TestLookupContract uses existing encoding.Encoding identities and independently written expected canonical names/bytes.

- [x] Captured Git states, original files/API/test inventories, protected hashes and113 vectors including all41 charset descriptions and224 collations plus lookup/consumer samples. Both baseline charset/types/tests commands passed at e27b9d0/eba4dc0; parserkit f1f049a unchanged.
- [x] Observed repeated TestGetAllCharsets assertion RED (41 versus42), then added only saved-slice/t.Cleanup restoration. Ten shuffled package runs passed with original append/assertion retained.
- [x] Added TestDefaultCharsetContract in both packages and MySQL TestCharsetQueryContract, TestCharsetErrorsContract, TestCatalogRoundTrip and TestCharsetResultsIsolation. They cover literal native defaults, case/empty/filename/input errors, IDs, catalog/dialect-alias consistency and all four returned-copy boundaries. GREEN on unchanged production code.
- [x] Added MySQL TestLookupContract/TestLookupConversionContract: exact trimming, aliases/canonical names/encoding identities, binary byte preservation, literal UTF/Windows-1252/GBK/UTF-16 conversion vectors and unrepresentable input. GREEN using existing x/text only.
- [x] Eight temporary compiler overlays produced actual assertion RED: both defaults, all four copy getters, lookup canonical name and encoding mapping/conversion. Real production bytes unchanged. Both focused suites GREEN without overlays; all113 vectors match and real string/binary inference plus syntax-only introducer checks pass. Original tests are byte-identical after removing only the approved cleanup insertion.
- [x] All three build/vet/uncached race-shuffle suites passed. Both generate-check commands ran after all suites ended; lints ran sequentially with0 issues. Both independent GOWORK=off temporary-modfile tidy/full tests passed. Final charset suites passed10 race/shuffle repetitions. Protected production/module/grammar/generated/fixture bytes remain unchanged.
- [x] Author ponytail-review passed with0 findings. The single fresh read-only reviewer returned Ready,0 Critical/Important/Minor, independently verified the preserved tests/production/contracts/vectors/evidence and passed ten readonly race/shuffle charset repetitions in both consumers. All exclusions are recorded as rulings; no outstanding finding, deferred minor or extra reviewer round.
- [x] Results/rulings and explicit commit manifests finalized. PG revision: c6a0b7b366006da1cc3d0ca38d200d0420a0e711. The MySQL commit containing this completed plan records the reviewed tests and report. The executor closes the ledger with fresh uncached three-repository task-done tests on final heads, matches committed blobs/fingerprints/statuses, then removes only this task scratch. Required final state: MySQL/parserkit clean; PG exactly its seven original unstaged deletions; no remote actions.

## Plan Self-Review

One task owns the single test-state fix and complete package contract verification; no cross-task interface exists. Each Review Focus item names a concrete test or real-consumer command. Production files stay immutable even during mutation checks, which use compiler overlays only. The only original-test-body change is explicitly approved state restoration; no original assertion is removed. Existing inline/local-commit approval is retained without another handoff.
