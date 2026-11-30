# 双仓 parser 包架构对齐设计

## 意图

以 `/opt/github/mia0x75/parserkit` 为共享底层，在不抹平 MySQL/MariaDB 与 PostgreSQL 真实方言差异的前提下，最大程度统一 `myparser/parser` 与 `pgparser/parser` 的 API、内部架构、文件职责、符号和测试命名。项目没有下游 API 兼容要求；两份 grammar 曾经对齐过，因此本轮优先保持稳定，但如果 builder/adapter 分裂确由 grammar action 的组织造成，允许对 action 做结构性重排。

本设计只覆盖推荐顺序中的第一个包 `parser`。完成并单独复核后，再进入 `tests` 和后续包。

## 现状依据

- 两仓 parser package name、`Parser`、`New`、`Parse`、`ParseOneStmt`、`ParseErrorWith` 均已对齐。
- My 的 `lexer.go` 同时实现底层扫描、token 语义处理和 yacc `yyLexer` adapter；提供 `NewScanner`。
- PG 的 `lexer.go` 实现 PostgreSQL raw lexer，`lexer_adapter.go` 将其包成 yacc `Scanner`；提供 `NewLexer`。
- PG `ast_builder_util.go` 既包含 AST 列表转换和节点构造，也包含注释恢复、对象名称转换等辅助职责；My 侧相邻功能分散在 `syntax_helpers.go`、`literal_syntax.go`、`names.go`、`query_syntax.go` 等文件，且 grammar 中已有直接 AST 字段赋值。
- My 的 `dialect.go`、`digester.go`、PG 的 `token_compat.go`、诊断类型及各自语法 helper 是单侧能力，不能仅因镜像缺失而删除或造空壳。

## 目标

1. 两侧都有相同的 lexer 分层：raw `Lexer` 负责方言 tokenization；内部 yacc adapter `Scanner` 负责 `yyLexer`、lookahead/错误与 parse-state 桥接。
2. 两侧 raw lexer 都以 `NewLexer(input string) *Lexer` 创建；My 的 `NewScanner` 移除，PG 与 My 的 adapter 命名统一为非导出内部实现。没有 compatibility alias/wrapper。
3. 两仓 parser helper 按职责分类；PG 的宽泛 builder 文件拆分，并把仅用于包一层 AST 字段组装/简单列表适配的 grammar helper 尽可能内联到对应产生式 action，使 PG grammar 的构造表达与 My 已内联的风格接近。仍有职责的转换、算法、原始拼写/Span 和恢复逻辑归入两仓同职责文件。
4. 同义、语义相同的私有类型/函数/方法在两侧采用相同命名；仅存在方言概念的名称按同一 Go 命名规则处理。
5. `grammar.y` 优先保持产生式规则、顺序、RHS、token、优先级和语义槽稳定。允许仅重写 action 中纯 AST 字段映射/机械 builder 调用；改动须维持原求值顺序、nil/空切片区别、指针身份、span 和返回结果。任何 action 调整均需生成器复验、AST/行为基线对比和完整测试。
6. My 与 PG 继续独立编译、独立维护，不引入共享运行时 AST builder 或跨仓代码生成。

## 不在范围

- `ast`、`types`、`format` 等后续包的本轮修改。
- 合并 MySQL/MariaDB 与 PostgreSQL token ID、literal 规则、错误/diagnostic 模型或 AST 表示。
- 大幅改动 grammar 的规则、RHS、token、优先级、结合性或语义槽以追求表面相似。
- 删除 PG token compatibility 常量或 My 方言兼容、SQL digest 能力；这些单侧 API 的保留/清理需在对应包审查时单独决定。
- 语义优化、性能优化或 SQL 行为修复；本轮是纯结构对齐。

## 方案与取舍

### 方案 A：仅改文件名

改动最小，但 My lexer 仍把 raw scan 与 yacc adapter 混在同一类型/文件，无法消除 `NewScanner` / `NewLexer` 的架构分裂，也不能理顺 PG builder 大文件。

### 方案 B：对齐 lexer/API，并适度内联 grammar builder（推荐）

My 拆出 raw `Lexer` 与 yacc adapter，PG 同步采用相同的 raw lexer / adapter 命名与 parserkit 词法 token 基础；无下游兼容要求，删除旧分裂 API，不增加 alias/wrapper。PG grammar 中纯机械 AST builder 调用改成与 My 相同的直接字段构造风格；真正承载方言转换、递归算法、诊断或源码恢复的 helper 保留并按同职责命名/文件归类。改动较大，但直接解决用户指出的同源差异。

### 方案 C：统一 token/AST 语义并大幅重写 grammar

把两方言 token ID、AST 结构和所有 action/helper 算法强行做成同一套实现。它会抹平真实 SQL 差异并扩大语义风险，不采用。

## 关键设计

### Lexer 与 yacc adapter

- raw lexer 的公开入口统一为 `NewLexer(input string) *Lexer`；两侧 adapter `scanner` 均为内部类型。
- My 将现有 `Scanner` 的原始扫描状态和扫描方法迁入 `Lexer`；adapter 只保留 yacc `Lex`、`Error`、parse-state 访问、statement text 与 grammar 所需的错误/警告桥接。
- PG 保留其 PostgreSQL token category、lookahead 及专属词法规则；统一 raw token API 的承载类型和边界。优先复用 parserkit `lex.Token`（Kind/Raw/Span）；若数值/解码语义需要额外内部数据，放在不导出的扫描结果类型中，不复制第二套公开 token 类型。
- My numeric conversion/warning 与 PG literal decoding 留在方言实现中；分层统一不要求转换策略一致。

### AST builder 与 syntax helper 文件

先以 AST/grammar 扫描列出每个 builder helper 的定义与全部调用点，并分类为纯 AST 字段映射/机械 List 包装、方言值转换、递归/算法、源码元数据/恢复。第一类尽可能内联到 action；其余按实际职责拆分。可考虑的共同文件族：

```text
lexer.go
lexer_adapter.go
builder_ddl.go
builder_expression.go
builder_query.go
builder_utility.go
names.go
query_syntax.go
type_syntax.go
```

最终文件族和可内联项由逐函数审查决定。不得把格式化/恢复、递归/校验、诊断或方言转换误当成纯构造器。grammar action 只作结构表达调整，不改规则/RHS/token/优先级/语义槽。无法安全内联的同义 helper 保留在两仓同名、同职责文件，不造兼容包装层。

### 命名

- 同义 lexer/adapter 类型、构造函数、方法和私有 helper 命名一致。
- 方言专属 API 保留语义前缀或术语，不给无关一侧添加空实现。
- PG `token_compat.go` 与历史 yacc 导出常量在本轮只盘点和保留；避免误删实际 parser token 定义或测试契约。

## 约束与验收

- 代码变更在新建隔离 worktree/feature branch 中实施，不直接在两仓主工作树操作；原 worktree 已因 `/tmp` 清理而不可用，需从当前两个 main HEAD 重建。
- 开始前保存两仓 tracked 文件清单、parser 公开 API、完整测试结果及 `grammar.y`/生成文件哈希。
- 每个结构步骤独立提交；不兼容旧 API 的 rename 与 grammar action 内联分步进行，避免混合验证。
- 自动核对 grammar：允许 action body 的结构 diff；规则数、规则顺序、RHS、token、优先级、结合性和语义槽必须保持一致。
- 改 grammar action 后按仓库生成流程重新生成 parser，并审阅生成 diff；不得直接手编辑生成文件。
- 两仓分别及共享 workspace 下运行 `go build ./...`、`go vet ./...`、`go test -race -shuffle=on ./...`、`golangci-lint run ./...`、`git diff --check`。
- 针对 raw lexer token 契约、statement boundaries、token spans、错误/warning 与 parser reuse 增补/保留测试；My `NewScanner` 旧使用点全部改到 `NewLexer` 或内部 adapter 构造。
- 每次完成 `parser` 包后只交付该包结果并等待用户复核，再进入 `tests` 包。
- 不自动合并或推送；后续由用户确认。
