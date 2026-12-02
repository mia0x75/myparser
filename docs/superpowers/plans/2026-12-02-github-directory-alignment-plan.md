# GitHub Directory Alignment Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use executing-plans inline under the established user authorization. Track this bounded verification task in its SDD ledger.

**Goal:** Verify and document the twelve existing dialect GitHub configuration files without changing automation behavior.

**Architecture:** A complete paired inventory records source hashes, configuration structure, connected Makefile commands and all differences. Existing local validators and task-owned self-checks validate the inventory; no new project test framework or dependency is added.

**Tech Stack:** Installed actionlint/yamllint, Python and existing Go/Make gates. All temporary scripts and exported command rehearsals belong to this task's ignored scratch.

**Spec:** docs/superpowers/specs/2026-12-02-github-directory-alignment-design.md, approved December 2, 2026.

## Global Constraints

- Execute inline on actual local main under existing authorization. Add only this plan, its design, docs/superpowers/reports/2026-12-02-github-directory-alignment.md and the same-basename .json inventory, all in MySQL.
- Preserve all original tracked contents/absences, including every configuration, API, consumer, old test, module/checksum, grammar/generated parser/conflict and fixture. PG/parserkit receive no edits or commits.
- Preserve PG's seven original unstaged document deletions and both ignored MySQL cmd/mtrcheck Go sources. Do not extend this task to ignored scripts or testdata.
- Keep the five identical file pairs identical; retain the three observed Makefile workflow differences and describe their actual effects. Do not promote the current fmt behavior to a read-only formatting gate.
- Never run make fmt, go mod tidy or privileged GitHub commands against live checkouts. Rehearse formatting only in task-owned tracked exports; tidy uses temporary modfiles. Do not dispatch workflows, approve/merge PRs, close issues, change repository settings or inspect credentials.
- No action/tool/dependency upgrade, new project framework, push, tag or publication. New records and task scripts use English; user communication uses Chinese.
- Dialects use GOWORK=/tmp/opencode/parserkit-ast-validation/go.work; parserkit uses GOWORK=off. Run generation after tests, then lint sequentially.
- Complete author ponytail-review and exactly one independent whole-change review before the four-path local commit. Final-head uncached full tests and conservation precede task-only scratch cleanup.

## Review Focus

- YAML event keys, empty mappings and folded expressions can be misrepresented by a parser: self-check every decoded event/guard against source, use duplicate-key validation and require all twelve paths exactly once.
- Similar-looking automation can have different privilege or execution boundaries: read every job permission, actor/author/repository guard, checkout and command; the report must distinguish source inspection from hosted behavior.
- Makefile workflow differences can be mislabeled as justified dialect differences: verify both lint bootstrap paths, PG-only tidy and MySQL-only mutating fmt independently; report policy gaps without changing them.
- A generated report can omit source changes or disagree with prose: recompute every hash/paired diff and validate the JSON inventory against the current sources and explicit expected file/difference counts.
- Rehearsal can mutate user files or trigger real automation: isolate fmt in tracked exports, use temporary modfiles, never execute gh or hosted/upload actions, and verify original/ignored/absent paths and exact Git state after gates.

### Task 1: Verify the GitHub directory

**Files:** create only the four specified MySQL records. Read both complete .github inventories, both connected Makefiles/modules and relevant README text; parserkit remains an unchanged validation dependency.

**Interfaces:** consume native tracked-file inventories, YAML configuration and Makefile targets. Produce a versioned JSON object with repository heads, per-file role/hash/configuration, all paired equality/difference classifications, local check results and explicit verification limits. No runtime interface is produced.

- [x] Capture three-repository original hashes/absences/state, ignored-source hashes, parser/AST/format APIs, complete Go-package/test inventories and exact allowed additions. Expected: 949 original tracked path states, exactly seven PG absences, empty indexes and understood original state.
- [x] Build an in-memory inventory validator before the inventory. Require exactly six expected paths per dialect, zero tracked parserkit .github paths, five identical pairs, one differing pair and exactly the three understood semantic differences. Check decoded on/event/permission/guard/command values against source. Watch deliberate missing/duplicate-path, wrong-hash and omitted-difference inputs fail assertions, then require the actual inventory to pass. Expected: sensitivity errors are assertion failures, not parser/build errors; no production test or framework added.
- [x] Write the English JSON inventory and report from verified source. Validate every action/tool reference and Makefile target, distinguish lint bootstrap from fmt/tidy policy asymmetry, and disclose all privileges/guards/commands without certifying remote settings. Expected: all twelve files and all differences accounted for; no changed YAML, Makefile or module file.
- [x] Run actionlint on both complete workflow sets and YAML syntax/duplicate-key checks on all twelve files. Rehearse MySQL's existing fmt step on an exported tracked tree with a deliberately unformatted probe to demonstrate successful mutation without failure; verify PG's matrix omits fmt. Verify guard/command source boundaries without executing gh, CodeQL upload or hosted automation. Expected: validators exit 0, the probe changes only the export, and source safety claims stay bounded.
- [x] Run all three build/vet/uncached full race-shuffle suites, both independent temporary-modfile tidy/full suites, generation after tests, then sequential zero-issue lint and diff-check. Revalidate configuration inventory/report, all original/API/package/test/tooling states and protected fingerprints. Expected: no changes beyond the four records and zero unresolved problems; inventory test-entry counts remain 1107/587/122.
- [x] Perform author ponytail-review and the sole independent read-only review of all four additions plus connected configuration. Record all findings/exclusions/rulings, and preserve reviewed design/inventory hashes. Expected: zero unresolved findings before staging.
- [x] Commit exactly the four MySQL additions locally. Run three final-head uncached full suites and verify committed/reviewed blobs, fresh inventory checks, original/API/package/test/tooling conservation and exact Git state. Expected: clean MySQL/parserkit, exactly seven original unstaged PG deletions, empty indexes and no remote action. Initial postcommit acceptance passed.

**Final handoff:** After the completion-record-only MySQL amendment, repeat final-head uncached full tests through task-done and exact blob/review-hash/inventory/conservation/fingerprint/status verification. Delete only this plan's scratch after success and confirm the required Git state once more. Withhold completion if any final check fails.

## Plan Self-Review

One bounded task with no shared implementation interfaces. Each spec requirement maps to a named inventory self-check, source inspection, isolated rehearsal or existing gate above. No runtime behavior is added; assertion sensitivity validates the generated evidence rather than inventing product tests. The user selected the exact scope and retained the existing inline/commit workflow, so no new execution-method or commit approval is needed. Preserve the final review package until committed-blob acceptance succeeds.
