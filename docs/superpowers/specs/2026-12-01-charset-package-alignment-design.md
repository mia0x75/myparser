# Charset package alignment

Status: approved on December 1, 2026. The user selected the recommended design and the established verification, one fresh review and local-commit workflow.

## Goal and current state

Continue complete-package alignment after auth, with charset next. Preserve the existing dialect boundaries and behavior while completing contract coverage and fixing one confirmed test-isolation defect. No production-code change is proposed.

Starting heads: parserkit f1f049a0d860b7899028c4ec01cd1c02a4b33f6b; myparser e27b9d09fccf124a9de7d7c96634614fd5978319; pgparser eba4dc010ceecae42cdf10a9bf97b013485ae173.

MySQL has charset/charset.go, charset/encoding_table.go and charset/charset_test.go. Its public API includes charset/collation descriptors, catalog queries, validation, encoding Lookup, binary/text constants and two typed dialect errors. PG has only charset/charset.go: CharsetBin, CollationBin and GetDefaultCharsetAndCollate, which serve its retained type layer. The shared defaults currently return utf8mb4/utf8mb4_bin through each dialect's constants. The PG postgres/charset.go explicitly retains defaults rather than a full catalog. Parserkit has no charset package.

Complete graph searches returned 59 MySQL and 4 PG charset symbols with no pagination. Current source reads, tracked-source references and coverage checks confirmed the relevant paths. DefaultTypeForValue in both type packages consumes the defaults; MySQL handleIdent consumes GetCharsetInfo for character-set introducers. Graph receiver/name-attribution noise is not used as source evidence.

Fresh go test -count=1 ./charset ./types ./tests passed in both consumers. PG currently has no charset tests. A separate go test -count=2 ./charset -run '^TestGetAllCharsets$' failed on its second run: the test appends to charsetInfos without restoring it, while initialized descriptions retain their original size. This is a test-isolation defect, not a production lookup failure.

## Approach

The user approved contract alignment with preserved dialect scope: cover both common interfaces and the whole MySQL package, repair only the confirmed test-state leak, and leave production source unchanged.

Adding MySQL catalog APIs or encoders to PG would expand its deliberately small facade. Moving catalog/runtime encoders into parserkit would add a shared abstraction outside its syntax boundary. Normalizing all MySQL lookup inputs alike would change existing accepted inputs and errors. Those alternatives do not fit the established preservation goal.

## Contract and boundaries

- Preserve every production file byte-for-byte, including both charset facades, MySQL encoding_table.go, all data tables and initialization, dialect defaults/errors, consumers and dependencies. No public API, alias, runtime type or parserkit package is added.
- Verify CharsetBin and CollationBin remain binary markers and GetDefaultCharsetAndCollate returns each dialect's existing defaults. These labels describe the current compatibility/type-layer contract; no server encoding/catalog completeness claim is made.
- Preserve MySQL descriptor fields, catalog order, IDs, names, aliases, defaults and descriptions. Query getters continue returning independent descriptor/collation copies, including separately returned slices/elements. Tests may mutate returned copies and must prove subsequent lookups remain unchanged.
- Preserve each MySQL API's existing input rules rather than forcing them into one normalization policy: case handling, empty charset behavior, filename special handling, unknown names/IDs, mismatches and error classification/text. In particular, empty validation input is not equivalent to empty input for all query methods.
- Preserve Lookup's existing case folding and exact ASCII whitespace trimming, encoding object/canonical-name results, binary/UTF aliases, unknown-label nil/empty result and representative encoder/decoder behavior. Do not add aliases, adjust mapping tables, transcode SQL input or claim conformance to a new external standard.
- Fix TestGetAllCharsets by saving charsetInfos before its existing append and registering t.Cleanup to restore the original slice. Retain its name, original append and assertion. All other original test/helper bodies remain unchanged; no tests are removed. New catalog tests must not depend on execution order or mutate package data.
- Freeze grammar productions, precedence, LR tables, generated parsers, existing conflicts, AST/types/driver/format/errors/auth, dialect implementation files, fixtures and module files. Preserve the seven pre-existing unstaged PG document deletions. No dependency upgrade, compatibility shim, /v2, push, tag or publication.

## Expected changes and verification

Expected edits are limited to MySQL charset/charset_test.go, a new MySQL charset/encoding_table_test.go, a new PG charset/charset_test.go, and the MySQL design/plan/report records. Preserve original test entries and assertions; the documented state-restoration addition is the sole permitted change inside an original test body.

Before editing, capture Git states, production bytes, public API/test inventories, protected hashes, catalog/lookup vectors and real-consumer behavior. Preserve the repeatability failure as actual RED evidence, then add the two-line state restoration and verify repeated/shuffled charset runs pass. Characterize all new contract tests against unchanged production code. Use bounded temporary compiler overlays to corrupt default/catalog-copy/encoding results and require relevant output/isolation assertions to fail; removing overlays must restore GREEN with actual production bytes unchanged.

Exercise real types.DefaultTypeForValue for string/binary inputs and MySQL introducer parsing in task-owned checks without changing consumers or grammar. Compare saved metadata/lookup/consumer vectors and all protected production hashes.

Run three-repository build, vet, uncached race/shuffle tests and sequential lint. Run generated-parser checks separately after tests finish. Independently tidy/full-test consumers with GOWORK=off temporary modfiles only; parserkit uses GOWORK=off. Complete ponytail-review and one fresh whole-change review before explicit-manifest local commits, then run final-head uncached tests and verify committed blobs, fingerprints and statuses. Clean only this task's scratch after successful closure.

This is a small test-and-contract alignment, not a catalog refresh, encoding feature, runtime redesign, performance optimization or security audit. Exploration changed only this design file; implementation follows the approved boundary and current-checkout inline workflow.
