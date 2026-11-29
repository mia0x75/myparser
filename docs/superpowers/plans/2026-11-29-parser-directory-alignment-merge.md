# 双仓 parser 对齐改动合并计划

> **For agentic workers:** 使用 `superpowers:executing-plans` 按任务执行。用户已选择本地合并方案，并明确不推送。

**Goal:** 将已验证的 parser 测试职责整理及相关文档分别纳入两个本地 `main`。

**Architecture:** 在现有 `refactor/parser-directory-alignment` 分支中分别提交两仓改动，然后对干净且仍位于基线的本地 `main` 执行 fast-forward。生产 parser 和远端分支不变。

**Tech Stack:** Git、Go 1.27、现有项目门禁。

**Spec:** `docs/superpowers/specs/2026-11-29-parser-directory-alignment-merge-design.md`

## Global Constraints

- 不修改生产 `parser/`。
- 不推送或改动 `origin/main`。
- 仅提交本次对齐相关的测试和文档，不包含其他文件。
- 若本地 main 不可快进或发现无关工作，停止，不覆盖、不重置。

## Review Focus

- 方言回归测试是否仍保留原输入和断言：提交前逐文件审阅，并由全量测试验证。
- 空输入、错误恢复、span 和并发的共同契约是否一致：两仓 race/shuffle 全量测试验证。
- 合并是否只快进到当前 feature commit：合并前核对父提交关系，合并后比较 `main` 与 feature SHA。
- 是否意外改动生产代码或远端：检查提交文件清单与最终 refs。

---

### Task 1: 复核、验证并提交两个 worktree

**Files:**
- My: `tests/ddl_core_alignment_test.go`, `tests/ddl_dialect_test.go`, `tests/expression_core_alignment_test.go`, `tests/expression_dialect_test.go`, `tests/parser_lifecycle_test.go`, `tests/parser_test.go`, `tests/parser_dialect_test.go`
- My docs: `docs/superpowers/plans/2026-11-29-parser-directory-alignment.md`, `docs/superpowers/plans/2026-11-29-parser-directory-alignment-phase2.md`, this plan, `docs/superpowers/reports/2026-11-29-parser-directory-alignment.md`, and both `docs/superpowers/specs/2026-11-29-parser-directory-alignment-*.md`
- PG: `tests/ddl_core_alignment_test.go`, `tests/ddl_dialect_test.go`, `tests/expression_core_alignment_test.go`, `tests/expression_dialect_test.go`, `tests/parser_lifecycle_test.go`, `tests/parser_test.go`, `tests/parser_dialect_test.go`, `tests/query_core_alignment_test.go`

- [ ] 复核两个 worktree 的完整 tracked/untracked 差异，确认只含本次对齐文件且 `parser/` 无变更。
- [ ] 分别在两个 worktree 的独立模式和共享 workspace 模式运行 `go build ./...`、`go vet ./...`、`go test -race -shuffle=on ./...`、`golangci-lint run ./...` 与 `git diff --check`。Expected: 所有命令退出码为 0，lint 输出 `0 issues`。
- [ ] 两仓分别按审阅过的文件清单提交到 `refactor/parser-directory-alignment`，不改写既有提交。

### Task 2: 快进合并到本地 main

**Files:**
- Modify Git refs only: My local `main` and PG local `main`

- [ ] 在对应的干净 main worktree 中确认 `main` 是 feature 分支提交的祖先；否则停止并报告。
- [ ] 两仓分别使用 `git merge --ff-only refactor/parser-directory-alignment`，不创建冲突解决或强制更新。
- [ ] 核对 main 与 feature 分支 SHA 相同、工作树干净、生产 parser 无差异；不推送。
