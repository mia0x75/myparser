# 双仓 parser 包架构对齐实施计划

> **执行方式：**由当前会话顺序实施；每个结构阶段单独验证并提交到两个 feature 分支。阶段间提供可审查结果，不并行修改重叠 parser/grammar 文件。

**Goal:** 最大程度统一 myparser 与 pgparser 的 parser API、lexer 分层、builder/helper 文件职责和同义命名，同时保留数据库方言语义。

**Architecture:** 两仓各自实现 raw `Lexer` 与内部 yacc `scanner` adapter。PG 纯 AST 字段组装 helper 逐项审查后内联到 `grammar.y` action；转换、算法、span/原始拼写、诊断和恢复职责保留在两侧同名或同职责 Go 文件。grammar 的 rule/RHS/token/优先级/语义槽保持不变。

**Tech Stack:** Go 1.27.3、parserkit `lex.Token`/`loc.Span`/`ast`、仓库既有 goyacc 生成流程、Go AST 静态扫描。

**Spec:** `docs/superpowers/specs/2026-11-30-parser-package-architecture-alignment-design.md`

## Global Constraints

- 只重构两个仓库的 `parser` 包；完成并复核后暂停，不进入 `tests` 或其他包。
- 无下游兼容要求；删除 My `NewScanner` API，不保留 alias/wrapper；两侧 raw lexer 公开构造统一为 `NewLexer`。
- 不统一 MySQL/MariaDB 与 PostgreSQL token 规则、AST 表示、诊断或错误语义。
- `grammar.y` 允许纯结构性 action 调整；grammar rule、顺序、RHS、token、优先级、结合性、语义槽均不得变化。
- 不手改生成文件；grammar action 变更后运行仓库生成链并审阅生成 diff。
- 不改两仓主工作树；不推送、不合并。
- PG 主仓库已有 7 个文档删除，保留原状，不纳入任何提交。

## Review Focus

- My adapter 拆分是否改变 keyword lookup、SQL mode、warning/error 累积、delimiter 与特殊注释行为；现有 parser/lexer 全量测试和定向 scanner contract 测试验证。
- lexer 分层后 token Raw/Span、statement text、prefetched token 和 EOF 边界是否一致；lexer fidelity/span/lifecycle 测试验证。
- 纯 builder 内联是否改变 nil/空切片、列表顺序、指针身份、默认值或表达式求值顺序；逐 helper AST 清单、前后行为快照和相关解析测试验证。
- grammar action 是否只改表达方式；结构检查器对比规则、RHS、动作位置、优先级、结合性、token 与语义槽，并要求生成器检查通过。
- 重命名是否漏改仓库内调用点；全量 AST references/搜索、build、vet、tests 和 lint 验证。

---

### Task 1: 盘点 parser 架构与建立基线

**Files:**
- Read: 两仓全部 tracked `parser/*.go`、`parser/grammar.y`、相关 `tests/*lexer*` 与 `tests/*parser*`
- Create under `/tmp/opencode`: 全量 Go AST/API/grammar-call inventory 脚本、JSON 清单、行为/结构基线
- No repository code changes

- [ ] 用 `git ls-files` 限定 tracked 文件，AST 扫描两侧 parser 声明、方法、导出 API、builder 定义及 grammar 调用点。
- [ ] 将 PG `ast_builder_util.go` 函数按纯字段映射、List 适配、方言转换、递归算法、诊断/恢复分类；My 侧逐一记录对应实现或确认单侧。
- [ ] 记录两仓 grammar 结构签名、生成文件哈希、完整 API 和当前完整测试结果。
- [ ] 输出一份逐函数迁移表，标明每项目标文件、调用点、测试与风险；不修改仓库源码。

### Task 2: 对齐 raw Lexer 与 parser adapter

**Files:**
- My: `parser/lexer.go`, 新 `parser/lexer_adapter.go`, `parser/parser.go`, `parser/parse_state.go`, My lexer/parser tests
- PG: `parser/lexer.go`, `parser/lexer_adapter.go`, `parser/parser.go`, `parser/parse_state.go`, PG lexer/parser tests

- [ ] 先新增/确认 raw lexer API、token Raw/Span、EOF、错误/warning、parser reuse 与 statement text characterization tests。
- [ ] My 将 raw scan state/methods 从当前 `Scanner` 移至 `Lexer`；adapter 创建私有 `scanner` 并实现现有 `yyLexer`、parse-state 和 statement-text bridge。
- [ ] PG 将 `Scanner` 及其 adapter API 统一为私有 `scanner`；raw PostgreSQL lexer 保持 `Lexer`。
- [ ] 两仓 raw lexer 使用 `NewLexer(string) *Lexer`；移除 My `NewScanner` 和所有旧调用点，不加兼容包装。
- [ ] 对 parserkit token 承载采用 `lex.Token` 的 Kind/Raw/Span；必要的数值解析暂存类型保持私有且只存在于实际需要它的一侧。
- [ ] 每仓独立运行 lexer/parser 定向测试、build、vet；核对 grammar 与生成文件尚无差异。

### Task 3: 分类并重排 AST builder/helper 文件

**Files:**
- PG: 将 `parser/ast_builder_util.go` 按 Task 1 逐函数分类结果移动/拆分至两仓对应的职责文件；必要时新增 My 同名职责文件
- Both: `parser/names.go`, `parser/query_syntax.go`, `parser/type_syntax.go` 及相应 helper 文件

- [ ] 逐项复核所有 helper 的 grammar 和 Go 调用者；确认文件目标和函数命名，不按 `build*` 名称猜职责。
- [ ] 先纯移动函数，不改函数体；使用 AST/语义引用更新后确认 diff 为纯移动并跑 parser tests。
- [ ] 统一同义私有 helper 名、receiver 和类型名；同时更新全部 AST 引用，不保留旧名 wrappers。
- [ ] 将仍承担算法、诊断、恢复、Span/原始文本或方言转换的函数保留为具名 helper，并在两侧归入同名/同职责文件。
- [ ] 对只存在单侧的 helper，确认其为方言能力后保留，不新增另一侧空壳。

### Task 4: 内联 PG 纯 builder actions 并保持 grammar 结构

**Files:**
- PG: `parser/grammar.y`、仓库生成流程产生的 `parser/parser_generated.go`
- Both: 对应 AST 行为/结构回归测试

- [ ] 以 Task 1 分类为准，逐项内联纯 AST 字段赋值和机械包装函数；不改真实转换、算法、校验、诊断或源码恢复。
- [ ] 保持原表达式求值顺序、nil 与空切片区别、指针关系、节点默认值、Span 和语法动作位置。
- [ ] 运行 grammar 结构比较，确认 rule 名/顺序/RHS/token/优先级/结合性/%union/%type/语义槽一致，仅 action body 允许改变。
- [ ] 运行 goyacc 生成流程；仅接受预期的生成 parser 机械差异，并复核 diff 不含 token/rule table 变化。
- [ ] 对所有内联 helper 做定义/引用复扫；仅删除确认无任何 Go/grammar/test 引用的私有纯 builder。

### Task 5: 双仓完整验证、审阅并分别提交

**Files:**
- 两仓本计划范围内的 `parser/` 与直接相关测试
- My 保存本设计/计划及 AST/grammar 比对脚本到 `docs/superpowers/`；PG 保存其自身可复验结构脚本/报告

- [ ] 两仓独立和共享 workspace 下运行 `go build ./...`、`go vet ./...`、`go test -race -shuffle=on ./...`、`golangci-lint run ./...` 与 `git diff --check`。
- [ ] 对比两仓 API、parser 文件名、lexer 类型/构造函数、共同 helper 与测试名，确认同义项最大程度一致；列出保留的方言差异。
- [ ] 确认 PG 原 7 个文档删除仍是唯一既存未提交变更，避免暂存或提交。
- [ ] 分别提交到本次新建的 parser architecture feature branch；不合并、不推送。
- [ ] 完成本包独立审阅后暂停，等用户确认再开始 `tests` 包。
