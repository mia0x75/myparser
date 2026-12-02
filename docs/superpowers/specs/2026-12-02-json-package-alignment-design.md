# JSON package alignment

Status: approved on December 2, 2026 by the user's instruction to continue with this design. Execution remains inline in the user's actual main checkouts with the established full-gate, one-independent-review and explicit-manifest local-commit workflow.

## Goal and directory order

Continue after dialect-base alignment with the complete types/json package in both dialects. Address this dependency before the separate types root package, whose Datum and FieldType consumers already import it. This is one bounded contract-verification task, not a rewrite of all runtime type handling.

Starting heads: myparser 27605da349e92eba398361698d749e7557e2b025; pgparser 529f74490279f67cb36643ff3030e279efb3cdc1; parserkit f1f049a0d860b7899028c4ec01cd1c02a4b33f6b. MySQL/parserkit are clean; PG has exactly the seven pre-existing unstaged document deletions. Fresh go test -count=1 ./types/json ./types ./driver ./ast ./tests passed in both dialects through the existing validation workspace.

Each JSON package has binary.go, binary_functions.go, constants.go and path_expr.go. MySQL has two existing test files and PG three, including its error-code tests. Preserve them all. The JSON package has its own binary values and compatibility path grammar; PG explicitly does not expose PostgreSQL jsonb storage or native SQL/JSON path semantics here.

## Approaches

Recommended: add contract tests to both complete JSON packages, retain each dialect's production/API/byte behavior and record differences explicitly. This extends the established preservation approach without changing consumers or erasing PG's additional safeguards.

Copying PG implementation into MySQL would alter number conversion/comparison, escaping, malformed-input acceptance and error behavior. Making one shared implementation would additionally require resolving the different public GetKeys signature and error exports. Both are substantive behavior/API changes rather than the proposed bounded verification. Moving binary JSON/runtime values into parserkit would violate its pure-syntax boundary. These alternatives are not selected.

## Files and common contracts

Add exactly types/json/binary_contract_test.go, types/json/binary_functions_contract_test.go and types/json/path_expr_contract_test.go per dialect. Use external json_test packages, standard-library assertions and existing public APIs; keep shared test helpers local to each new test set. MySQL also receives the approved design, implementation plan and final report. No existing file is edited.

- Binary values: literal type/literal/modify codes, supported CreateBinary inputs and unsupported-type errors, parse/marshal round trips, canonical key ordering and duplicate-key behavior, signed/unsigned integer boundaries, representative scalar/array/object binary bytes, long-string length-prefix boundaries, JSON string escaping and trailing-input rejection. Derive persisted assertions from literal fixtures rather than reusing the implementation to calculate expected results.
- Ownership: Copy must copy the Value storage; CreateBinary(BinaryJSON) retains its existing copied-byte behavior. Check original input bytes remain unchanged by well-formed modification/removal operations. Do not turn every accessor/extraction/Datum path into a deep-copy guarantee; Datum setters/getters currently retain the byte slice and are consumer evidence only in this task.
- Functions: Type, scalar getters on correctly typed values, object keys with each native signature, Quote/Unquote, Extract found/missing/multiple/wildcard/autowrap results, ModifyInsert/Replace/Set and Remove, CompareBinary ordering, MergeBinary, ContainsBinary, GetElemDepth and PeekBytesAsJSON. Compare ordering signs where the API can return values other than -1 or 1. Verify original inputs and modification values without introducing rollback guarantees for returned intermediate results after a later Remove error.
- Paths: root, ASCII whitespace, keys/quoted keys/escapes, array indices, wildcards and recursive descent, lookup results, malformed common inputs, and operation-specific wildcard/root errors. Verify exported error identity/code/SQLSTATE through each dialect's existing error APIs without replacing package-global registries or loggers.
- Consumers: save and compare representative Datum JSON storage/string output, FieldType inference and actual driver diagnostic formatting, plus real parser/restore outputs. Keep types, driver, AST and parser source unchanged and do not move execution metadata into parserkit.

## Differences to preserve

- MySQL GetKeys() returns (BinaryJSON, error); PG GetKeys() returns BinaryJSON. Keep both signatures, with no shim or added API.
- PG rejects integers beyond int64/uint64 during parsing and compares integers/floats without MySQL's float epsilon conversion. MySQL retains its existing finite-float fallback outside integer ranges and existing comparison tolerance. Use bounded, explicit numeric fixtures and compare each dialect against its own baseline.
- PG Unquote returns already decoded string contents; MySQL performs its existing additional compatibility unescape/outer-quote handling. Verify safe literal-backslash/quoted-content cases separately rather than imposing identical results.
- PG distinguishes a quoted literal star key from a wildcard, rejects trailing path junk, and validates Unicode surrogate pairs. MySQL retains its existing parser and original acceptance tests. Do not add tests that require a panic or turn unsafe malformed inputs into a newly promised interface.
- MySQL root removal uses ErrJSONVacuousPath and exports ErrWrongParamcountToNativeFct; PG root removal uses ErrInvalidJSONPathEmpty and constructs its parameter-count error through postgres. Preserve error exports, numeric values, messages and conversion registrations locally.
- PG validates binary layouts on the existing validation entry points, limits nesting and object-key length, handles truncated scalar getters, and validates PeekBytesAsJSON input. MySQL PeekBytesAsJSON can report the required length without possessing the complete payload. Do not silently add PG's validation contract to MySQL or claim every PG helper validates arbitrary externally constructed values.
- Unknown Type() remains UNKNOWN(code) in MySQL and UNKNOWN in PG. String() logging behavior also stays as implemented; use explicit MarshalJSON errors for negative fixtures rather than changing the global logger.

## Verification and completion

After approval, capture Git states, every original tracked-file hash/absence, package APIs, test inventories, original JSON bytes and representative consumer outputs before adding tests. Preserve existing test and fuzz bodies verbatim. Each dialect is compared with its own baseline; common valid fixtures may also be compared across dialects where their contracts actually match.

Use task-owned compiler overlays to break representative binary encoding, ownership, path/wildcard/extraction, numeric comparison, modification/removal, merge/containment/depth/peek and error conversion behavior. Require owning new-test assertion RED rather than build failures, panics or out-of-memory failures. Actual production files remain unchanged. Then pass focused suites and repeated race/shuffle tests without overlays.

Run three-repository build/vet/uncached race-shuffle suites. Independently tidy and full-test both consumers using GOWORK=off temporary modfiles with only parserkit v1.1.0 resolved locally. Keep real go.mod/go.sum unchanged. Normal dialect verification uses GOWORK=/tmp/opencode/parserkit-ast-validation/go.work; parserkit uses GOWORK=off. Complete tests before both dialect generation checks and run lint sequentially. Recheck APIs, original hashes, test inventories and saved outputs afterward.

Complete author ponytail-review and one fresh read-only whole-change review, record every finding and ruling, then stage only explicit manifests and make the already authorized local main commits. Verify all final-head uncached suites, committed blobs, reviewed test hashes and exact statuses before removing only this task's scratch. Keep MySQL/parserkit clean and PG at exactly the seven original unstaged deletions.

## Constraints and non-goals

Freeze all original production/comments/APIs/JSON bytes/data/test/fuzz/consumer files, parserkit, dependencies/configuration and grammar productions/precedence/LR/generated/conflicts/fixtures. No /v2, compatibility shim, dependency upgrade, push, tag, publication or unrelated cleanup.

This task does not promise native database conformance, universal malformed-binary safety, arbitrary-depth/size support, new failure atomicity, concurrent mutation of shared buffers or registries, allocation/performance improvements, exhaustive fuzzing or complete input/mutation enumeration. Preserve existing safety checks and report any material newly discovered risk; broader hardening would require a separately approved behavior change. Existing PG regressions and fuzz seeds still run in the normal test suites.

The approved boundary is test/document additions only. Carry it through the previously agreed inline workflow without reconfirming repository paths, execution method or local-commit authorization.
