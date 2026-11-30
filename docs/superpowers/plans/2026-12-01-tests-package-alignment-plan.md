# 双仓 tests 包整包对齐实施计划

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 在两个本地 `main` 上完整盘点并整理 `tests` 包，使共同 parser 契约可成对核对、方言专属覆盖与 fixtures 明确保留。

**Architecture:** 两仓继续独立维护 `parser_test`；共同契约按配对测试组织，不引入共享 harness。先生成入口/fixture/测试配对基线，再修整有证据的共同契约差异和含混分类，最后核对入口及 fixture 集合并在各自 `main` 提交。

**Tech Stack:** Go 1.27、标准库 `go/parser`/`go/ast`、`go test`、`golangci-lint`；不增加依赖。

**Spec:** `docs/superpowers/specs/2026-11-30-tests-package-alignment-design.md`

## Global Constraints

- 本轮仅整理两个仓库的 `tests/` 包及必要测试文档；不修改生产包、parserkit、CI、依赖、生成文件或 SQL 行为。
- 共同 parser 行为的成对测试尽可能使用相同测试名、SQL 输入和可观察断言；具体 AST/引用形式确有方言差异时，在各自测试中保留差异并明示。
- 方言专属测试从文件名/所在分组可以识别；不得为了文件树相似而复制 SQL 语料或添加方言分支。
- 不新增共享测试 harness、依赖或生产代码接口。
- 改动直接落在两个本地 `main`，分别提交，不推送远端。
- PG 主工作树当前保留 7 个既存文档删除；本轮不暂存、不恢复、不改动它们。
- 当前边界基线：My `tests/*.go` 71 个；PG `tests/*.go` 53 个，`tests/testdata/` 227 个（224 SQL、1 TSV、1 known-failures 清单、1 fuzz corpus seed）。

## Review Focus

- 相同测试名但不同 SQL 输入：只有确认语义共同且两边都支持时才统一 SQL；保留引号、关键字或语法差异的方言理由。Task 2 输出并审阅逐入口配对表。
- 相同 SQL 但断言落在方言 wrapper：共同断言限定在 parserkit core；外层 AST 类型和方言特有字段另行保留。Task 2 对每个配对入口记录断言差异。
- 解析/恢复生命周期在 parser 复用之后：错误后恢复、空语句处理和 statement text/span 仍应符合各自已有契约。Task 2 运行配对 lifecycle 用例。
- PG testdata 包含 SQL 之外的元数据及 fuzz seed：任何移动/重命名都不得遗漏读取路径或 corpus discovery。Task 1/3 记录每项相对路径、类型、大小和 SHA-256，Task 4 对比提交后集合。
- Go 测试入口存在重名 helper、benchmark/fuzz/example 与文件移动风险：迁移前后入口类型/名称/路径必须可追溯，PG 的 7 个既存删除不得混入提交。Task 1 建基线，Task 4 复核。

---

### Task 1: 建立完整测试与 fixture 基线

**Files:**
- Create: `docs/superpowers/reports/2026-12-01-tests-package-alignment.md`（My 仓库，跨仓摘要及差异说明）
- Create: `docs/superpowers/reports/2026-12-01-tests-package-alignment.json`（My 仓库，机器可读的两侧入口、文件、配对和 fixture 基线）
- Read: 两仓 `tests/**/*.go`、PG `tests/testdata/**/*`、前一阶段测试职责报告

**Interfaces:**
- Produces: 入口映射按 `{kind, name, path}` 记录；配对映射按共同测试名列出双方路径与 SQL/断言比较状态；fixture 记录相对路径、类型、字节数与 SHA-256。后续任务以该清单为迁移守恒基线。

- [ ] 在 My 与 PG `main` 分别记录 `git status --short`、HEAD 和当前所有测试入口；只读比较，不暂存文件。
- [ ] 使用 Go AST 对 tracked `tests/**/*.go` 提取 Test、Benchmark、Fuzz、Example 入口及其文件/签名；生成两侧完整入口集合。
- [ ] 从源码提取同名入口集合；对每项成对记录 SQL 字面量、文件位置及外部断言的初步差异，不仅按名字判为共同行为。
- [ ] 盘点 PG `tests/testdata/` 的全部 227 项（包括 SQL、TSV、known-failures 和 fuzz seed），记录相对路径、类型、字节数、SHA-256 与 Go 测试引用/发现方式；确认 My 没有对应目录。
- [ ] 输出 Markdown 摘要：文件/入口计数、成对入口、仅单侧入口的分类规则、fixture 总量与既有七项 PG 删除状态；JSON 保存完整明细，不新增常驻 checker。
- [ ] 运行 `GOWORK=off go test ./...` 于两个仓作为基线；记录通过结果。不得因基线运行而修改测试或 fixture。
- [ ] 提交 My 仓报告：`docs: record tests alignment baseline`。

### Task 2: 对齐已存在的共同契约用例

**Files:**
- Modify only when report confirms a meaningful drift:
  - Both: `tests/ddl_core_alignment_test.go`
  - Both: `tests/expression_core_alignment_test.go`
  - Both: `tests/query_core_alignment_test.go`
  - Both: `tests/utility_core_alignment_test.go`
  - Both: `tests/parser_lifecycle_test.go`
  - Both: `tests/parser_test.go`
  - Both: `tests/join_test.go`
  - Both: `tests/lexer_api_alignment_test.go`
  - Both: `tests/package_layout_test.go`
  - My `tests/bench_test.go`; PG `tests/parser_bench_test.go`
- Modify: `docs/superpowers/reports/2026-12-01-tests-package-alignment.md` and `.json`

**Interfaces:**
- Consumes: Task 1's exact list of same-name candidates and baseline SQL/assertion comparison.
- Produces: For every candidate, a disposition `aligned`, `aligned-with-dialect-assertions`, or `dialect-only/name-collision`, with reason. No candidate is renamed or deleted without recording the mapping.

- [ ] Review each same-name candidate from Task 1 in the nine paired test-file groups and benchmark pair; compare function bodies, SQL literals, public parserkit assertions and dialect-wrapper assertions.
- [ ] For each genuine common contract drift, first add/adjust the paired assertion so it states externally observable shared behavior without importing production internals; run its exact test in both modules before any follow-up edit.
- [ ] Align SQL and assertions only where both grammars support the same construct and semantics; leave dialect quote syntax, errors, AST wrappers, feature flags, parameters and performance workload differences local and document them.
- [ ] Preserve every test/benchmark name and all existing inputs/assertions unless the report records a specific, justified rename or relocation.
- [ ] Run all affected paired tests in both repos and verify each paired test has a report disposition.
- [ ] Run `golangci-lint run ./...` in both repos; resolve findings without adding unauthorized `//nolint` directives.
- [ ] Review the diff with the repository's code-review skill before commit; if it reports an issue, fix it and rerun the full checks for this task.
- [ ] Commit only the paired test/report changes in each main: `test: align shared parser contracts`.

### Task 3: Classify remaining tests, helpers and PostgreSQL fixtures

**Files:**
- Modify only if Task 1 identifies a genuinely unclear responsibility:
  - Remaining tracked `tests/*.go` in My and PG, excluding Task 2 paired files unless a direct follow-up is required.
  - Existing dialect-specific test files such as `tests/ddl_dialect_test.go` and `tests/expression_dialect_test.go`.
  - Tests referencing PG `tests/testdata/` and any cited documentation.
- Modify: Task 1 Markdown/JSON reports.

**Interfaces:**
- Consumes: Task 1 entry/fixture inventory and Task 2 paired-test dispositions.
- Produces: Every one-sided test entry, helper family and fixture has a recorded shared/dialect-specific/legacy-corpus classification; any move has an old-path → new-path mapping.

- [ ] Compare remaining one-sided tests by behavior and helper dependencies; classify each as dialect-specific, legacy/regression corpus, parserkit/AST boundary, or unexplained candidate.
- [ ] Move or rename only cases with a concrete responsibility ambiguity; preserve function bodies, names, inputs, assertions, subtest names and fixture bytes. If no ambiguity is found, record the audit result without moving files.
- [ ] Inspect each non-SQL PG fixture and its reader/discovery path; retain all 227 files and record any necessary path-reference updates.
- [ ] Re-scan all test/benchmark/fuzz/example entries and shared helper names; prove the post-change set equals the baseline modulo explicit old-path → new-path mappings.
- [ ] Run affected focused tests and full `GOWORK=off go test ./...` in both repos; run `golangci-lint run ./...` in both.
- [ ] Review the diff with the repository's code-review skill before commit; if it reports an issue, fix it and rerun the full checks for this task.
- [ ] Commit test classification and report updates separately in each main using `test: clarify dialect test ownership` (omit a repo commit if that repo has no changes for this task).

### Task 4: Final dual-main verification and delivery

**Files:**
- Read: all changed test files and the Task 1 mapping/report.
- Modify: reports only for final verification outcomes.
- Do not stage PG's seven existing document deletions.

**Interfaces:**
- Consumes: Task 1 baseline plus Task 2/3 commits.
- Produces: Final report with exact commits, test gates, entry-set/fixture-hash preservation, and reviewed residual dialect differences.

- [ ] Run on both `/opt/github/mia0x75/myparser` and `/opt/github/mia0x75/pgparser`: `GOWORK=off go build ./...`, `GOWORK=off go vet ./...`, `GOWORK=off go test -race -shuffle=on ./...`, `golangci-lint run ./...`, `git diff --check`.
- [ ] Recompute test entry sets and all PG fixture hashes; compare against Task 1 baseline, allowing only documented path moves and no content changes.
- [ ] Inspect `git status --short` in both mains; ensure only this task's intended files are staged/committed and PG's seven document deletions remain unstaged and unchanged.
- [ ] Run the final `ponytail-review` for the complete cross-repo test diff; address any findings and rerun all final gates before committing fixes.
- [ ] Commit any final report correction separately in the My main branch; verify both main branches and statuses, and do not push.
- [ ] Stop after `tests/` delivery; do not proceed to another package without user direction.
