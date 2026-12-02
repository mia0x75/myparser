# GitHub directory alignment verification

Date: December 2, 2026. Status: preservation verification and the explicit-manifest local commit accepted after full gates, author review and the sole independent review. Only plan/report completion records changed after review; final handoff repeats acceptance after this documentation amendment.

## Scope and complete inventory

The user approved preservation verification of the next shared operational directory after cmd. Each dialect tracks six .github files. Parserkit has no tracked .github directory, and ignored local scripts/testdata do not expand this scope. Deliverables are exactly this report, the paired JSON inventory, the approved design and its plan, all in MySQL. No workflow, Makefile, module, runtime/API/consumer/test, grammar/generated parser/conflict or fixture change is made. PG/parserkit receive no changes or commits.

The JSON inventory records both source hashes and the complete decoded configuration for every pair. A common mapping represents each identical pair; separate mappings represent the differing Makefile workflows. BaseLoader preserves all scalars as strings, including the on event key; empty YAML values appear as empty strings. Expressions are source text, never evaluated. Hashes cover comments and formatting that are absent from the decoded mappings. All twelve sources are compared independently against the inventory, with exact native tracked-path checks.

| Paired path under .github | Role | Result |
| --- | --- | --- |
| dependabot.yml | Daily gomod and github-actions updates, labels and commit prefix | Byte-identical |
| workflows/close_stale.yml | Scheduled owner-guarded issue/PR stale maintenance | Byte-identical |
| workflows/codeql-analysis.yml | Go CodeQL init, manual make build and analysis upload | Byte-identical |
| workflows/dependabot-auto-merge.yml | Guarded dependency-PR approval and automatic squash-merge request | Byte-identical |
| workflows/makefile.yml | Makefile matrix, dependency download and supporting steps | Three classified differences below |
| workflows/pr-title.yml | Conventional-commit PR titles, optional scope | Byte-identical |

## Differences and connected command behavior

1. Formatting matrix: MySQL includes fmt; PG omits it. MySQL's make fmt runs gofmt -s -w, then only checks for files still unformatted. There is no subsequent tracked-diff failure in the workflow. Therefore this is a formatter that can successfully change files, not a read-only formatting drift gate. PG has a fmt target but does not include it in this workflow. Current tracked Go files pass a separate local gofmt -l check. The policy asymmetry and formatting-enforcement limitation are retained under the approved scope.
2. Lint bootstrap: MySQL's Makefile invokes pinned golangci-lint v2.15.0 through go run. PG's Makefile requires a binary; its workflow installs that same recorded version only for the lint matrix entry. These different bootstrap steps are required by the connected Makefiles and are not unexplained drift.
3. Module consistency: only PG's test matrix entry runs go mod tidy -diff and a tracked go.mod/go.sum diff check. MySQL has no matching step. This is a retained enforcement asymmetry, not a dialect parser requirement. Both modules are checked locally using task-only temporary modfiles; no CI gate is added.

The remaining normalized Makefile workflow mappings are identical after removing precisely these three deltas. Both matrices reference existing targets. Both workflows download dependencies and read the Go version from go.mod. The source modules require parserkit v1.1.0 without a local replace. MySQL's unchanged README still describes a local dependency; command analysis follows the actual module and Makefile rather than treating that prose as an executable requirement. Published dependency availability and README repair are outside this directory pass.

## Source-level automation boundaries

- Dependabot config covers gomod and github-actions at the repository root on daily schedules. Its configured assignment, labels, limits and commit-message prefix remain unchanged.
- Stale maintenance has an owner guard and job-level issues/pull-requests write requests. It contains an external action call, not a locally rehearsed issue-management operation. Its schedule, messages, thresholds, concurrency and operation limit remain intact.
- CodeQL requests actions/content read and security-events write, has an explicit same-repository condition on pull requests, and uses checkout, setup-go, CodeQL init, make build and analyze. Local gates exercise the build target without executing CodeQL init/upload or certifying the skipped fork path.
- Auto-merge is triggered by pull_request_target and combines actor, PR-author and same-repository head guards. Its job requests contents/pull-requests write. The two run steps use a quoted PR_URL environment variable; their command bodies do not interpolate event text directly. There is no checkout or PR-code execution step in this workflow. No gh command was executed, and these static observations do not certify token policy, branch protection or merge eligibility.
- Makefile workflows request contents read, use the same main-push/PR/manual events and cancellation policy, and keep fail-fast false. PR-title validation requests contents/pull-requests read, retains its action, type list and optional-scope setting. Secret expressions are recorded as unevaluated source references; no secret values were accessed.

Every action reference, schedule, permission block, guard, matrix, command and configuration value is present in the paired JSON. Existing references are preserved, not asserted to be latest releases, immutable artifacts or independently audited action implementations.

## Evidence, sensitivity and gates

Baseline: 949 original tracked path states across three repositories, comprising 942 present contents and the seven original PG absences; both ignored MySQL cmd/mtrcheck Go files are hashed. API snapshots cover parser/AST/format for both dialects. Complete Go-package inventories and test/benchmark/fuzz/example entry counts are 17/14/6 and 1107/587/122 respectively. No test entry is added or removed by these documentation/data deliverables.

Before the inventory existed, its validator failed with the intended missing-file assertion. After writing the inventory, eight in-memory corruptions (missing path, duplicate path, wrong hash, omitted difference, lost event key, changed permissions, changed guard and changed command) each triggered an owning assertion failure. The correct inventory passed. These checks establish sensitivity of delivery evidence, not runtime correctness or new persistent CI enforcement. No new project dependency or test framework is added.

Initial and final actionlint v1.7.12 checks passed on all ten workflow files. Installed yamllint checked syntax and duplicate keys across all twelve YAML files; this does not introduce a new YAML style policy. Installed PyYAML 6.0.2 BaseLoader supplies the explicitly declared scalar-string inventory representation. Tracked-file gofmt -l checks reported no paths in either dialect. In a task-owned tracked MySQL export, a deliberately unformatted Go probe changed to canonical formatting while the actual make fmt target returned 0. No formatter ran in the live checkout, and no privileged/hosted command was rehearsed.

All gates passed: all three build/vet/uncached full race-shuffle suites, both independent temporary-modfile tidy/full suites, generation checks after tests, sequential lint with 0 issues in each repository, configuration/inventory validation and conservation. All 33 gate records exited 0; generation follows the completed tests and lint intervals do not overlap. Dialects use GOWORK=/tmp/opencode/parserkit-ast-validation/go.work; parserkit uses GOWORK=off. Independent tests use temporary modfiles with only a local parserkit replacement; normalized module data and checksum bytes matched the originals apart from that replacement. Actual module/checksum/configuration files remain frozen. Mutable scratch is local evidence, not independently authenticated execution history.

Post-generation conservation preserved every original tracked state, both ignored sources, all API outputs and complete package/test inventories. The protected path-to-SHA256 maps exclude Markdown/docs and use compact sorted JSON hashing: MySQL 306 files, 5cff25533b23fdcedd196655975be20989d986a97b6b22318c33ace95cc19819; PG 474 files, d7525a4046705dda6af5a266f2f1da7c24ac0250ef4ab0ea486309193bbce253; parserkit 78 files, d937b780ccc1582102fd9337a675ffa36dc7dd723da6ca27ed7503ddcf2494a1. Design SHA-256 is 63a74d3a594be5a3660e025549506ac13c4465dff8b43275465a1bf2a58ab495; JSON inventory SHA-256 is 7d3aeb9114a549248e5b32459577003725d58bec50966f9d2ac34741266c4dd6.

## Rulings and retained limits

- R1: Use the authorized actual-main inline workflow and exact four-path local commit after gates and one review. Cost if wrong: only local MySQL main advances.
- R2: Preserve all twelve configurations and classify the three differences rather than unify policy. Cost if wrong: existing formatting and module-check asymmetries remain.
- R3: Use installed validators and task-owned assertion checks without a project framework. Cost if wrong: evidence checks are delivery-only, not new persistent CI tests.
- R4: Keep new records/scripts in English under the prior instruction. Cost if wrong: records have no translation.
- R5: Inspect source without executing hosted or privileged automation. Cost if wrong: actual hosted behavior, repository settings and external action provenance remain unverified.
- R6: Use actual modules/Makefiles as command authority and preserve the stale root README. Cost if wrong: its outdated local-dependency installation guidance remains visible; this task does not certify published module availability.

No remote workflow dispatch, PR approval/merge, issue closure, CodeQL upload, dependency/action upgrade, repository-setting change, push, tag or publication is performed. Local validation cannot certify configured secrets, effective hosted permissions, branch protection, external action or module availability, runner behavior, moving action tags or artifact provenance. Parser behavior and all previously recorded runtime limitations remain unchanged.

## Reviews and handoff

Author ponytail-review: What this change does: records all twelve existing GitHub configurations and every paired difference without changing automation. It validates the evidence with existing tools and isolated rehearsal. Looks good. Ship. Zero concrete findings after reading all four additions, the twelve source configurations, connected Makefiles/modules and relevant README text, and checking the successful gate records and preservation hashes. Expected use is a human reading a static verification report; no new runtime or automation load is introduced. Not checked: hosted permissions/settings/runs, external action or published-module availability/provenance, and runtime guarantees beyond the unchanged suites.

The sole independent read-only whole-change review returned Ready: Yes, Verdict: Ship, with zero Critical, Important or Minor findings. The executor accepted that grading after checking all four review-manifest hashes, reconstructing the complete review diff and confirming original heads, main branches, exact Git state and empty indexes. Design/inventory hashes remain as recorded above. No content correction or second independent review was needed; only plan/report completion records change after review.

The reviewer independently ran actionlint on both complete workflow sets; YAML syntax/duplicate-key validation on all twelve files plus a rejected duplicate-key counterexample; strict JSON duplicate-key checking; complete source hash/mapping/pair/difference checks; all eight in-memory negative inventory probes; tracked Go read-only formatting checks; fresh API/package/test inventories; all 949 original states, both ignored-source hashes and all protected fingerprints; and review-file/Git/index preservation checks. Package/test listing was not a full Go test rerun. Its private temporary directory was removed, and it reported no shared file or scratch changes.

The reviewer inspected all 33 successful historical gate records and outputs, temporary modules/checksums, the original-matching exported tree plus formatted probe, and the missing-inventory assertion traceback. It did not rerun the full build/vet/race/lint suites, generation, tidy or fmt, and did not authenticate mutable scratch history. These limits are distinct from the independently repeated current-source checks. The executor will freshly run final-head uncached full suites and conservation after committing.

The executor ruled on every Declined to judge item in order:

- D1: Keep hosted settings and execution outside local verification. No branch-protection, effective-token, secret configuration, runner, scheduling or fork-path certification follows. Cost if wrong: hosted policy or execution failures may remain undetected.
- D2: Preserve external action references without remote availability, moving-tag or artifact/provenance certification. Cost if wrong: action availability or supply-chain problems remain unassessed.
- D3: Keep published parserkit v1.1.0 availability outside local workspace/replacement evidence. Cost if wrong: a published-module consumer or hosted runner can still encounter resolution failures not exercised here.
- D4: Retain the approved formatting limitation: MySQL can rewrite files and exit 0; PG does not run fmt in its matrix. Cost if wrong: formatting drift can pass the existing hosted workflows despite the clean local baseline.
- D5: Retain the PG-only module consistency gate. Cost if wrong: equivalent module drift need not be rejected automatically by MySQL CI.
- D6: Preserve the stale root MySQL README while disclosing the actual module requirement. Cost if wrong: users retain misleading installation guidance until a separately scoped documentation correction.
- D7: Preserve the seven original unstaged PG document deletions. Cost if wrong: those documents remain absent; restoring or committing them would alter unrelated user state.
- D8: Preserve both specified ignored Go sources by hash and leave other ignored/untracked scripts/testdata outside this pass. Cost if wrong: local tool/data defects remain unaudited.
- D9: Do not invent parserkit GitHub workflows when its tracked inventory has none. Cost if wrong: this delivery adds no parserkit hosted CI coverage.
- D10: Keep the explicitly declared BaseLoader scalar-string/empty-string/unevaluated-expression representation. Cost if wrong: consumers expecting an Actions type checker or expression evaluator receive only source-preservation data.
- D11: Keep the eight negative probes as delivery evidence without adding a persistent framework. Cost if wrong: future configuration drift is not newly guarded in CI by this task.
- D12: Treat the original RED, 33 gate records and fmt rehearsal as mutable local historical evidence, checked for consistency rather than authenticated. Cost if wrong: their historical execution order and authenticity cannot be independently proven from those files.
- D13: Preserve frozen production and prior runtime limits without claiming a new semantic audit. The independent reviewer did not repeat the executor's full Go gates. Cost if wrong: existing parser/input/runtime issues remain beyond the added documentation and source-preservation evidence.
- D14: Use native Git inventories and direct source for bounded count/absence claims; graph metadata is navigation evidence only. Cost if wrong: graph coverage can still omit relationships or files outside those native checks.
- D15: Retain the authorized actual-main/inline/one-review/four-path/English-record workflow. Cost if wrong: only local MySQL main advances and the records remain untranslated.
- D16: Require postcommit final-head, committed-blob, conservation and task-only cleanup checks before completion. They were accurately pending during review. Cost if wrong: a staging, delivery identity or cleanup error could escape a review of uncommitted additions.
- D17: Correct review-package length metadata to 38,515 bytes: 38,512 bytes of four diff bodies plus three separating newlines. The executor reconstructed and matched the entire package and all four file hashes. Cost if wrong: a size-only check could obscure an identity mismatch; complete byte/hash comparisons establish identity here.

Deferred minors: none.

Delivery record: the explicit-manifest local MySQL main commit contains exactly this report, the paired JSON inventory, the design and the plan. Design/inventory blobs match the independent review hashes; only plan/report completion records changed after review. PG remains d1172078a34b8fa45c9c80419722093599af54b0 and parserkit remains f1f049a0d860b7899028c4ec01cd1c02a4b33f6b. The MySQL commit includes this completion record, so its final identity is supplied at handoff. Initial postcommit acceptance passed all three uncached full suites, exact four-path committed manifest, reviewed/committed blobs, fresh inventory/source checks, all original/API/package/test/tooling states and exact Git/index state. MySQL/parserkit were clean, PG retained exactly its seven original unstaged deletions, and all indexes were empty.

Final handoff procedure: repeat all three final-head uncached full suites through task-done after this completion-only MySQL documentation amendment; then repeat blob/review-hash/inventory/conservation/fingerprint/status checks. Delete only this task's ignored scratch after success and recheck the required Git state. No push, tag, publication, hosted operation or unrelated cleanup occurred or is authorized. The executor must withhold completion if this final repetition fails.
