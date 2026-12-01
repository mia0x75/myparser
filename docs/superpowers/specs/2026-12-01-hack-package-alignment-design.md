# Hack package alignment

Status: proposed on December 1 and approved on December 2, 2026. The user selected the recommended design and established inline verification, one fresh review and local-commit workflow.

## Goal and current state

Continue complete-package alignment after charset, using the next small common helper package, hack. Verify the existing borrowed-memory contracts without changing runtime behavior, public APIs, consumers or original tests.

Starting heads: myparser 49fc34bc519e53fdcb3a3ee1bee0415ca999199c; pgparser c6a0b7b366006da1cc3d0ca38d200d0420a0e711; parserkit f1f049a0d860b7899028c4ec01cd1c02a4b33f6b. MySQL and parserkit are clean; PG retains exactly the seven pre-existing unstaged document deletions.

MySQL hack exposes Slice(string) []byte through unsafe.StringData/unsafe.Slice. PG exposes Slice plus the existing named string type MutableString and String([]byte) MutableString. PG explicitly returns nil for every empty Slice input and the empty named string for every empty String input. MySQL's empty result follows unsafe.StringData rather than an explicit nil branch. Do not introduce a universal nilness guarantee for empty MySQL views: the local Go documentation says the data pointer for an empty string is unspecified.

Current source references show six MySQL hack call sites and ten PG call sites, excluding declarations and package tests. They serve decimal construction, JSON parsing/key operations and PG enum/set metadata. PG also uses String for JSON quoting. Graph traces contain extra unrelated Slice/String-name matches, so exact current-source references take precedence over raw graph caller counts. PG driver source was read directly because its graph metadata is stale.

Both fresh go test -count=1 ./hack ./driver ./types ./types/json baselines passed. Existing MySQL hack tests only check one Slice payload. Existing PG tests check Slice and the legacy String/MutableString alias behavior.

## Approaches

The recommended approach is additive contract tests only, preserving every production byte and original test/helper body. This closes the package's missing boundary and zero-copy coverage while retaining intentional dialect asymmetry.

Copying PG's additional unsafe APIs into MySQL would expand its public surface without an existing consumer need. Replacing PG's helpers with safe copying conversions would change alias behavior, API expectations and consumer ownership outside this bounded alignment. Moving them into parserkit would add shared runtime memory helpers unrelated to its syntax responsibility. None is recommended for this task.

## Contract and safety boundary

- Preserve both hack.go files byte-for-byte, including the named type, signatures, implementations, existing empty branches and comments. No new production declaration, wrapper, compatibility shim or parserkit helper.
- Preserve every original test/helper body and test entry verbatim. Append tests only to each existing hack/hack_test.go.
- Verify Slice content, length and capacity for ordinary text, Unicode, embedded NUL/invalid UTF-8 bytes, runtime-built strings and substring windows. For nonempty input, compare the returned byte-data pointer with the input string-data pointer without modifying either view. An accidental copying implementation must fail the zero-copy assertion.
- Verify both empty Slice results have zero length/capacity/content, including runtime-produced empty substrings. Preserve PG's explicit nil result. Do not assert a specific MySQL empty data pointer or normalize the two dialects' nil behavior.
- For PG only, verify String's existing MutableString return type, exact byte content and length for nil/empty inputs and nonempty slice windows, including arbitrary bytes. Nonempty views and their ordinary string conversions must point at the original byte window. No new MySQL String or MutableString declaration is proposed.
- New tests treat all borrowed views as read-only. In particular, they must not write through Slice results or modify a byte buffer while a derived String value exists. Keep backing inputs alive for the checks; do not invent a broader lifetime or ownership-transfer guarantee. No allocation count, throughput, race-safety or memory-safety proof is claimed by pointer equality.
- The existing PG TestString/TestMutable tests modify source bytes while observing a string alias. The current local unsafe.String documentation requires those bytes to stay immutable while the returned string exists. Preserve these historical tests as explicitly required, but do not reproduce the pattern in new tests or treat their passing as a supported safe-mutation promise. A memory-ownership/API redesign is outside this proposed test-only task.
- All decimal, driver, JSON, enum/set and AST/type consumers stay unchanged. Freeze module files/dependencies, grammar/precedence/LR/generated parsers, conflicts, fixtures, other completed packages and the seven PG document deletions. No /v2, dependency upgrade, push, tag or publication.

## Verification and delivery

Before adding tests, capture heads/statuses, original source/test bytes, API/test inventories, protected hashes and representative read-only helper/real-consumer vectors. Characterize tests on unchanged production code. Use temporary compiler overlays to force incorrect contents, a guaranteed copy for nonempty views and an incorrect PG empty branch; require the owning assertions to fail rather than counting build failures as RED. Remove overlays and require both focused suites to pass with original production bytes unchanged.

A task-owned program exercises real decimal construction and JSON parsing/quoting/key behavior in both consumers and PG enum/set getters/setters. Use synthetic literals, retain backing inputs and avoid adding writes through borrowed memory. Compare before/after outputs; this program does not constitute a full ownership audit of the consumer packages.

Run three-repository build/vet/uncached race-shuffle tests, then both generation checks without overlap, followed by sequential lint and diff checks. Include focused checkptr-enabled helper tests as a useful check, not proof of safety. Independently tidy/full-test consumers using GOWORK=off temporary modfiles only; normal dialect verification uses the established external workspace and parserkit uses GOWORK=off. Real module files and all protected production files must match baseline.

Complete author ponytail-review and one fresh whole-change review before staging/commits. Record all findings, exclusions and rulings, make the approved explicit-manifest local commits, run final-head uncached full tests, verify committed blobs/fingerprints/statuses, then clean only this task's scratch. Expected edited files are both hack/hack_test.go files and the MySQL design/plan/report records.

This is a small test-only alignment. Exploration changed only this design file; implementation follows the approved boundary. Existing unsafe API limitations remain; passing tests do not authorize concurrent mutation, borrowed-memory writes or expanded lifetime guarantees.
