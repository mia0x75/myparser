# 双仓 parser/tests 对齐实施计划

> **For agentic workers:** 使用 `superpowers:executing-plans` 按阶段执行；此工作树中两个仓库的改动保持未提交，除非用户另行要求。

**Goal:** 先把两仓共享测试契约和方言专属用例分清并对齐，再用经批准的职责矩阵扩展到生产 parser 文件。

**Architecture:** 两仓仍分别拥有实现与 AST，配对测试明确共同契约，dialect 测试明确合法分歧。阶段一只整理测试；生产文件的改名、拆分或合并留待阶段一复核后的第二份批准清单。

**Tech Stack:** Go、`go test`、标准库 `go/ast` 用于临时跨仓结构核对；不增加依赖。

**Spec:** `docs/superpowers/specs/2026-11-29-parser-directory-alignment-design.md`

## Global Constraints

- 保留现有 parser 公共 API 与运行行为；不得把不同方言语法强行等同。
- 不删除任何现有测试输入、benchmark 或断言；可将非共同行为移到 dialect 专属文件。
- MySQL 与 MariaDB 的边界、PG grammar/token/fixtures 均可方言化；`.y` 与生成文件不做镜像整理。
- 不改 parserkit、不改依赖、不提交、不推送、不合并。
- 在 `/tmp/opencode/myparser-parser-alignment` 与 `/tmp/opencode/pgparser-parser-alignment` 隔离 worktree 操作；最终保留分支 `refactor/parser-directory-alignment`。

## Review Focus

- 所有被移动的方言用例保留原 SQL 与 assertion，避免只搬名称导致回归缺口。
- 共同 lifecycle 失败/空输入必须在两个 parser 上用同一输入触发，并保持各自已有参数/lexer 专属保护。
- PG `TestParseCommonSelectSemanticFixture` 移动后不能与原入口重复或遗漏。
- DDL、表达式用例名相同不保证 dialect 语义相同；例如 comma LIMIT 的 offset/count 解释必须保持方言专属。
- 新的目录分类应能从文件名辨别 shared contract 与 dialect boundary，不将 testdata 语料同步到错误目录。

---

### Task 1: 分离混合 core/dialect 测试

**Files:**
- Modify: `myparser/tests/ddl_core_alignment_test.go`
- Create: `myparser/tests/ddl_dialect_test.go`
- Modify: `pgparser/tests/ddl_core_alignment_test.go`
- Create: `pgparser/tests/ddl_dialect_test.go`
- Modify: `myparser/tests/expression_core_alignment_test.go`
- Create: `myparser/tests/expression_dialect_test.go`
- Modify: `pgparser/tests/expression_core_alignment_test.go`
- Create: `pgparser/tests/expression_dialect_test.go`

- [x] 将 My `TestCreateTablePilotMySQL` 与 PG `TestCreateAsInlineBranches`、`TestCreateTablePilotPostgreSQL` 移入各自 `ddl_dialect_test.go`；不改测试函数体和输入。
- [x] 将 My 的 `TestParseMySQLUnknownNullCompatibility`、`TestParseMySQLLikeEscapeCompatibility`、`TestParseMySQLRegexpCompatibility`、`TestParseMySQLValuesRowCompatibility`、`TestParseMySQLDefaultColumnCompatibility`，以及 PG 的 `TestParsePostgresParameterIndirection`、`TestParsePostgresUnknownTruthCompatibility`、`TestParsePostgresILikeCompatibility`、`TestParsePostgresSimilarToCompatibility`、`TestParsePostgresValuesRowCompatibility` 移入各自 `expression_dialect_test.go`；不改测试函数体和输入。
- [x] 分别运行两个新建 dialect 文件相关测试和 core-alignment 文件测试；预期所有移动前已存在的入口仍通过。

### Task 2: 把共同 SELECT fixture 放在共同查询文件

**Files:**
- Modify: `pgparser/tests/parser_test.go`
- Modify: `pgparser/tests/query_core_alignment_test.go`

- [x] 将 `TestParseCommonSelectSemanticFixture` 整个函数从 PG `parser_test.go` 移到 `query_core_alignment_test.go`，保留 SQL 输入与全部断言，不复制入口。
- [x] 运行 `go test ./tests -run '^TestParseCommonSelectSemanticFixture$' -count=1`；预期 PASS 且入口只枚举一次。

### Task 3: 统一 shared parser/lifecycle 契约

**Files:**
- Modify: `myparser/tests/parser_test.go`
- Modify: `pgparser/tests/parser_test.go`
- Modify: `myparser/tests/parser_lifecycle_test.go`
- Modify: `pgparser/tests/parser_lifecycle_test.go`
- Optional dialect-only tests in the same files where needed to preserve existing assertions.

- [x] 统一 `TestParseResultNotOverwrittenByNextCall` 对第一份 Parse 结果文本/span 的共同断言；PG 的对象身份断言单列为明确的 PG 专项用例。
- [x] 统一并发测试的 SQL 生成、调用 `Parse`、语句数量与文本/span 断言；PG 原 `ParseOneStmt` 并发检查保留为单独测试。
- [x] 将空输入/注释/分号用例合成两仓相同案例集合，并让两边都在 parser 复用一次后验证结果为空。
- [x] 将语法错误后的恢复输入统一为两边都支持的 SQL；My 批处理参数重置与 PG lexer/prefetch 错误、参数编号检查分别保留为 `parser_dialect_test.go` 中的专项用例；My 的批处理参数/statement-span 案例也保留在该文件。
- [x] 两仓定向共同用例均通过；规范化 Go AST 脚本确认共同 lifecycle 测试体、SQL 输入与断言完全相同（仅 parser 导入别名归一化）。

### Task 4: 第一阶段验收与阶段二文件职责清单

**Files:**
- Create: `myparser/docs/superpowers/reports/2026-11-29-parser-directory-alignment.md`
- No production parser changes in this task.

- [x] 执行两仓独立 `go build ./...`、`go vet ./...`、`go test -race -shuffle=on ./...`、`golangci-lint run ./...`。
- [x] 用临时 workspace 同时指向两个 worktree 与 parserkit，复跑 build/vet/race/lint。
- [x] 核对移动前后所有 test/benchmark/fuzz 入口集合无丢失；记录测试文件分类、共同契约检查及明确方言差异。
- [x] 生成 `docs/superpowers/reports/2026-11-29-parser-directory-alignment.md` 生产文件职责矩阵；阶段二待用户批准后开始。
- [x] 保持两仓源码只留在 worktree 的未提交改动，不提交、不推送。
