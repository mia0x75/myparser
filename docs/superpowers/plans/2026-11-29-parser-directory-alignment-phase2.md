# Parser 生产职责阶段二实施计划

> 执行方式：在现有隔离 worktree 内由当前会话连续执行；遵守原计划，不提交、不推送、不合并。

**Goal:** 审查已批准的四组共同职责文件，只有发现可证明且不改语义的收益时才整理生产代码；否则记录不改动的理由。

**Architecture:** 用两仓现有代码图定位调用关系，再以实际 worktree 源码确认共同与方言专属实现。保留 MySQL/MariaDB 与 PostgreSQL 的状态、AST、错误和语法语义；不为文件对称强行抽象。

**Tech Stack:** Go 1.27、现有测试套件、codebase-memory 图查询；不加依赖。

**Spec:** `docs/superpowers/specs/2026-11-29-parser-directory-alignment-design.md`，并按已确认的职责映射 `docs/superpowers/reports/2026-11-29-parser-directory-alignment.md` 执行。

## Global Constraints

- 仅审查 `parser/parser.go`、`parser/parse_state.go`、`parser/names.go`、`parser/query_syntax.go` 的配对职责。
- 保留公共 API、SQL 行为、AST 结果、span 和错误/warning 语义。
- 不改 `grammar.y`、生成文件、方言专属文件或 parserkit；不提交、不推送、不合并。
- 没有明确的行为无关整理收益时，生产代码保持原样，并记录判断依据。

## Review Focus

- Parser 状态复用、清理与并发安全：检查 `Parser.Parse`/`ParseOneStmt` 的状态生命周期与调用方向，不改变池化或局部状态策略。
- statement span/text 与参数处理：比较 `appendStatement` 的 span、RawStmt 和参数索引行为，保留方言差异。
- 引用标识符：比较 `syntaxIdent` 的输入 span、引号与 PG Unicode 标识符行为，不改变 name AST。
- 查询尾部和集合操作：比较 ORDER/LIMIT/locking、括号层级及 VALUES/TABLE 包装，不合并不等价转换。

---

### Task 1: 审查共同职责并记录阶段二结论

**Files:**
- Read: 两仓 `parser/parser.go`、`parser/parse_state.go`、`parser/names.go`、`parser/query_syntax.go`
- Modify: `docs/superpowers/reports/2026-11-29-parser-directory-alignment.md`
- No production changes unless a concrete, semantics-preserving improvement is supported by a failing regression test.

- [x] 核对配对函数实现、图谱调用方向及 worktree 当前源码；将确认为共同契约的函数和方言专属处理记录在报告中。
- [x] 对每个候选整理说明具体维护收益；没有收益的候选记录为不改生产代码，不做纯机械搬移。
- [x] 运行 `git diff --check`、两仓 `go build ./...`、`go vet ./...`、`go test -race -shuffle=on ./...`、`golangci-lint run ./...`；独立和共享 workspace 均验证。
- [x] 保留阶段一未提交状态，不提交、不推送、不合并。
