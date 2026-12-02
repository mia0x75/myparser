# GitHub directory alignment

Status: approved on December 2, 2026. The user selected the recommended existing-configuration preservation scope. The already authorized inline actual-main, full-gates, one-review and explicit local-commit workflow remains unchanged.

## Goal and current state

Continue tracked-directory alignment after cmd. The next shared operational directory is .github: myparser and pgparser each track dependabot.yml and five workflows (close_stale, codeql-analysis, dependabot-auto-merge, makefile and pr-title). Parserkit has no tracked .github directory. Local scripts/testdata directories outside the tracked inventory do not become part of this task.

Five file pairs are byte-identical. Only workflows/makefile.yml differs: MySQL includes fmt in its matrix; PG installs golangci-lint for its lint target and checks go.mod/go.sum consistency for its test target. The actual Makefiles explain the different lint bootstrap: MySQL invokes a pinned go-run tool, while PG requires an installed binary. Formatting and module-consistency coverage remain explicit policy asymmetries, not automatically justified by the lint difference.

Read-only reconnaissance passed actionlint v1.7.12 for both workflow sets, YAML syntax/duplicate-key checks for all twelve configuration files, and gofmt -l over each dialect's tracked Go files. This establishes the current local baseline, not successful execution on GitHub-hosted runners.

Starting heads: myparser 3a4d32a71d62189e8cdf2f08b83b9717cb7a4f35; pgparser d1172078a34b8fa45c9c80419722093599af54b0; parserkit f1f049a0d860b7899028c4ec01cd1c02a4b33f6b. Preserve PG's seven original unstaged document deletions and the two existing ignored MySQL cmd/mtrcheck Go sources.

## Approaches

1. Verify all twelve existing files, classify every cross-repository difference against connected Makefiles/modules, and deliver an evidence inventory and report without changing workflow behavior. Recommended: this continues the established preservation pass and does not manufacture differences where the files already match.
2. Unify enforcement by adding or changing formatting and module-consistency gates. This would change CI acceptance policy and require a separate approved behavioral scope; do not silently include it in preservation verification.

The recommended deliverable is four MySQL documentation/data additions: this design; docs/superpowers/plans/2026-12-02-github-directory-alignment-plan.md; docs/superpowers/reports/2026-12-02-github-directory-alignment.md; and its same-basename .json inventory. Do not add a general workflow-test framework, project dependency or redundant snapshot test. No PG/parserkit additions or original-file edits are planned. A concrete defect that invalidates preservation acceptance must be reported and resolved explicitly rather than suppressed or relabeled as a legitimate dialect difference.

## Verification

- Capture all original tracked contents/absences, Git state, relevant ignored-tool hashes, Go-package/test inventories and APIs. Inventory every .github path, hash, role, trigger, permission scope, concurrency policy, action/tool reference, guard, command and linked Makefile target. Keep the machine-readable report and prose findings consistent and account for all twelve files and every difference.
- Re-run local actionlint and YAML syntax/duplicate-key checks without new project dependencies or validator suppressions. Assess expression/argument boundaries, automation guards and privileged-workflow checkout/execution paths directly from source. Preserve existing action/tool versions, schedules, labels and permission policies.
- Verify Makefile target existence and local command wiring without executing remote automation, approval, merge, stale-item closure or CodeQL upload. Rehearsal of the fmt step or go mod tidy must use a task-owned exported copy or temporary modfile. Never run make fmt or a privileged GitHub command in the live checkouts.
- Preserve and clearly report the existing formatting limitation: MySQL's fmt target rewrites files without a subsequent tracked diff failure, while PG's matrix omits fmt. Do not call either workflow a read-only formatting gate. Preserve the PG-only module-consistency step and distinct lint bootstrap as observed differences.
- Run the established three-repository build/vet/uncached race-shuffle and independent temporary-modfile gates, generation checks after tests, sequential zero-issue lint, configuration validators and conservation checks. Original APIs, consumers, tests, grammar/generated parsers/conflicts, fixtures, module/checksum/configuration files stay unchanged.
- Complete author ponytail-review and exactly one independent read-only whole-change review. Resolve findings and all review exclusions, stage only the four explicit MySQL additions and commit locally. Run final-head uncached full suites and committed-blob/inventory/conservation/status checks, then delete only this task's scratch. Expected final state: clean MySQL/parserkit and exactly seven original unstaged PG deletions; all indexes empty.

## Boundaries and retained limits

No push, tag, publication, hosted workflow dispatch, PR approval/merge, issue closure, dependency/action upgrade or repository-setting change is authorized. Do not inspect credentials or secrets. Local validation cannot certify branch protection, repository permissions, configured secrets, hosted-runner behavior, action artifact provenance or remote service availability. Preserve these as explicit verification limits; do not claim a successful hosted CI run or security certification. Runtime and parser semantics remain unchanged.
