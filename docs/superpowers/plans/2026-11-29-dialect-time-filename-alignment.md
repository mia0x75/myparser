# 方言时间文件名对齐实施计划

> **For agentic workers:** 使用 `superpowers:executing-plans` 按任务执行。只在现有 feature worktree 工作；不自动合并或推送。

**Goal:** 将 MySQL 与 PostgreSQL 方言时间实现及测试文件统一命名为 `dialect_time*.go`，不改变任何 Go 行为或 API。

**Architecture:** 使用 Git rename 仅改变四个文件路径；两个仓库继续保留独立实现、类型名和公共 `types/time.go`。验证重点是内容不变、引用不受影响以及完整门禁通过。

**Tech Stack:** Git、Go 1.27、现有项目测试和 lint 门禁。

**Spec:** `docs/superpowers/specs/2026-11-29-dialect-time-filename-alignment-design.md`

## Global Constraints

- 不修改 `MysqlTime`、`PgTime`、函数名、导入、测试输入或实现。
- 不改公共 `types/time.go`、`types/time_test.go`、PG `types/time_internal_test.go`。
- 不新增依赖，不改生产行为，不提交到 `main`，不推送远端。
- 在 `/tmp/opencode/myparser-parser-alignment` 与 `/tmp/opencode/pgparser-parser-alignment` 的 feature 分支中操作。

## Review Focus

- Git 是否识别为纯 rename：内容哈希和工作树差异不能出现实现改动。
- 公共时间文件是否被误命名或覆盖：`time.go`、`time_test.go` 必须保持不变。
- 方言时间边界行为是否保持：两仓完整 race/shuffle 测试和 lint 验证。
- 两仓分支提交是否只包含本次四个文件及 My 侧设计/计划文档。

---

### Task 1: 重命名方言时间文件

**Files:**
- My: `types/mytime.go` → `types/dialect_time.go`; `types/mytime_test.go` → `types/dialect_time_test.go`
- PG: `types/pgtime.go` → `types/dialect_time.go`; `types/pgtime_test.go` → `types/dialect_time_test.go`
- My docs: this plan and `docs/superpowers/specs/2026-11-29-dialect-time-filename-alignment-design.md`

- [x] 在两个 feature worktree 中使用 `git mv` 完成四个路径重命名，不编辑文件内容。
- [x] 检查 `git diff --summary`、文件哈希和 diff，确认只发生路径变化；确认公共时间文件仍存在。
- [x] 运行两仓定向及全量测试；Expected: PASS。

### Task 2: 全量验证并提交 feature 分支

- [x] 分别运行两仓独立模式和共享 workspace 模式的 `go build ./...`、`go vet ./...`、`go test -race -shuffle=on ./...`、`golangci-lint run ./...` 与 `git diff --check`，Expected: 全部退出码为 0，lint 输出 `0 issues`。
- [x] 复核提交文件清单和 rename summary，确认没有 `parser/`、公共时间文件或其他目录变更。
- [ ] 分别提交到 `refactor/parser-directory-alignment`，不合并、不推送。
