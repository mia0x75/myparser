# Parser 生产目录职责映射与阶段二候选清单

> 范围：只盘点 `/tmp/opencode/myparser-parser-alignment/parser/` 与 `/tmp/opencode/pgparser-parser-alignment/parser/` 当前文件职责。阶段一未改生产 `parser/`。下表用于确认阶段二范围，不代表生产代码已获准修改。

## 目录概况

| myparser | pgparser | 职责关系 | 阶段二建议 |
|---|---|---|---|
| `parser/parser.go` | `parser/parser.go` | 公共解析入口、单语句入口、错误处理。My 还包含 dialect 配置、warning、状态池及查询边界校验；PG 保留 PostgreSQL 诊断与错误聚合。 | 对齐公共入口的职责边界和文档组织；保留各自的执行与错误语义，不合并实现。 |
| `parser/parse_state.go` | `parser/parse_state.go` | 语法动作读取/写入当前解析状态、追加 statement。My 状态还持有源 SQL、参数索引、join 辅助信息和池化生命周期；PG 状态更轻，并负责 raw statement 及 span 处理。 | 对照共同的状态访问与 statement 追加契约；池化、参数和 span 差异保留。 |
| `parser/lexer.go` | `parser/lexer.go`、`parser/lexer_adapter.go` | My 的 `Scanner` 直接实现词法器及 MySQL/MariaDB 注释、delimiter 等行为；PG 以 scanner 适配 PostgreSQL lexer，处理 PG token/错误行为。 | 只统一可读的职责分区和命名说明；保留各自 scanner 架构，不做机械拆并。 |
| `parser/names.go` | `parser/names.go` | 从 token/span 生成标识符、名称节点，并保留输入中的引用信息。PG 另处理 Unicode 引号标识符及 auth 名称。 | 可比对共同的 span/quote 契约；PG 专属输入形式继续独立。 |
| `parser/query_syntax.go` | `parser/query_syntax.go` | 集合运算、SELECT/query tail、ORDER/LIMIT 等查询结构的语义辅助。PG 还将 VALUES/TABLE 与查询尾部包装，并处理锁；My 处理分页集合操作与括号查询尾部。 | 对齐共同查询构造职责的分组和 helper 命名；不统一 LIMIT、锁及括号语义。 |
| `parser/type_syntax.go` | `parser/type_syntax.go` | 语法类型信息转为 AST/类型表示。My 使用 MySQL 类型码和语法类型节点；PG 使用 `FieldType`、PG 类型名及格式化信息。 | 只统一文件职责说明；类型映射和数据模型保持方言专属。 |
| `parser/keywords.go` | `parser/keywords.go`、`parser/token_compat.go` | 关键词到 token 的查找。My 有 keyword/builtin/window 函数 token 表；PG 有分类后的 PostgreSQL keyword 表及公开 legacy token 别名。 | 保持关键词语料、token 编号和兼容 API 各自独立；不尝试同步表内容。 |
| `parser/grammar.y`、`parser/parser_generated.go` | `parser/grammar.y`、`parser/parser_generated.go` | 语法定义及生成解析器，是两个 parser 的核心，但规则、AST 动作、token 与生成方式均按方言演进。 | 明确列为排除项；不做目录镜像、规则同步或生成文件手工编辑。 |

## 无直接文件对应的职责

| 仓库 | 文件 | 职责 | 建议 |
|---|---|---|---|
| My | `dialect.go` | MySQL/MariaDB dialect、问题码与兼容行为。 | 保持 My 专属。 |
| My | `function_syntax.go`、`literal_syntax.go`、`order_syntax.go`、`syntax_helpers.go` | 函数、字面量、排序及语法动作的辅助构造；PG 将部分相近逻辑放在 grammar 或 `expression_syntax.go`。 | 不为文件名对称而拆分/搬移；仅在后续具体重复逻辑出现时评估。 |
| My | `digester.go` | SQL digest。 | 保持 My 专属。 |
| My | `replication.go`、`sequence_syntax.go`、`variable_syntax.go` | My replication、sequence、变量语法辅助。 | 保持 My 专属。 |
| My | `misc.go` | My scanner/token 辅助与字符分类。 | 不与 PG 同名 `misc.go` 对齐；职责不同。 |
| PG | `ast_builder_util.go`、`expression_syntax.go` | PG AST/表达式构造辅助；一部分构造动作仍在 grammar。 | 保持 PG 专属，除非阶段二另有明确重复点。 |
| PG | `constraint_syntax.go`、`role_syntax.go`、`table_function_syntax.go` | PostgreSQL constraint、role、table function 语法辅助。 | 保持 PG 专属。 |
| PG | `misc.go` | PostgreSQL 类型名到内部类型码等辅助。 | 不与 My 同名文件对齐；职责不同。 |

## 建议批准的阶段二边界

1. 仅整理上述共同职责文件的文件内组织、注释和确实重复的 helper；保留 public API、SQL 语义、错误类型和 AST 结果。
2. 第一批候选限定为 `parser.go`、`parse_state.go`、`names.go`、`query_syntax.go` 的共同职责审视；每项改动先以具体 diff 和回归用例证明收益，不预设必须改动。
3. `lexer.go`/`lexer_adapter.go`、`type_syntax.go`、`keywords.go` 仅保留映射与差异说明，暂不做结构性统一。
4. 排除 `grammar.y`、生成文件、方言专属文件、parserkit、公共 API 变更和 SQL 行为变更。若审视发现需要扩大范围，先提交新的文件与行为清单再继续。

## 阶段一验收记录

- 两仓独立以及共享 workspace 模式下，`go build ./...`、`go vet ./...`、`go test -race -shuffle=on ./...`、`golangci-lint run ./...` 均通过；lint 输出 `0 issues`。
- `git diff --check` 在两仓均通过。
- 测试入口清点：My 保留全部 483 个原 test/benchmark/fuzz 入口，新增 1 个共同错误恢复测试；PG 保留全部 309 个原入口（空输入与 dialect 恢复测试重命名已归一化），新增 3 个明确专项/共同入口。
- 共同生命周期用例体经 Go AST 比较确认一致；My 参数重置、PG lexer/prefetch/参数编号、PG `ParseOneStmt` 并发及对象身份保护继续单列。
- 所有生产 parser 文件职责以实际 worktree 文件为准。图索引基于相同基线提交；parser 源文件未改，已对引用路径检查覆盖。索引仅提供辅助定位，语义判断以当前 worktree 源码为准。

## 阶段二审查结论

已按批准范围审查两个 worktree 的 `parser/parser.go`、`parser/parse_state.go`、`parser/names.go`、`parser/query_syntax.go`，并结合调用图检查相关 helper 的调用方向。当前生产 parser 文件与各自基线一致，图索引路径覆盖未报告缺口；调用关系结论以当前源码复核。

| 配对职责/函数 | 共同点 | 必须保留的差异 | 决定 |
|---|---|---|---|
| `Parser.Parse` | 同为解析入口，结果为语句切片与错误。 | My 使用 pool、警告收集、query boundary 校验及 dialect；PG 使用局部状态、PG diagnostic 与多错误聚合。 | 不抽取运行时共用层；状态和错误处理不是等价实现。 |
| `appendStatement` | 都把语法归约结果追加为 statement 并附上 statement text。 | My 保留动作已经设置的 dialect span，并在语句边界重置问号参数编号；PG 设置 grammar span，解包 `RawStmt`，使用 `$n` 编号语义。 | 不统一 helper；改变 span 或状态重置会影响外部 AST/参数契约。 |
| `syntaxName` | 两边均从 `lex.Ident` 生成 qualified name，并用 `loc.Cover` 累积 span；实现同构。 | 周边 AST helpers 不同；PG 还有 Unicode quoted identifier、role/table/name-list 转换。 | 保留各仓本地实现；单独搬移同构的短 helper 不减少维护复杂度，也不能跨仓共享。 |
| `syntaxIdent` / `columnRef` | 都把 lexer 名称与 span 转换为 AST 侧节点。 | PG 从 adapter lexer 获取源码并识别 U& 引号；My 使用自己的 scanner/source。`columnRef` 分别产生 `ColumnNameExpr` 与 `ColumnRef`。 | 不合并；词法输入和 AST 节点并不兼容。 |
| 查询结构 helper | 两边都有集合查询、SELECT/query tail 的构造逻辑。 | My 处理集合运算优先级、分页搬移及括号尾部；PG 处理 SELECT options、锁、VALUES/TABLE 的 query-tail 包装和 PG index/group/window AST 转换。 | 不迁移或重命名；文件同属 query 但 helper 不构成可安全抽取的同一算法。 |

**阶段二结果：无生产代码改动。** 候选文件的共同契约已明确，但检查未发现值得承担回归风险的跨仓整理；不为追求镜像而移动语法 helper。后续若出现具体的行为重复或维护问题，可按独立变更补充失败回归测试后再调整。

阶段二审查完成时，阶段一和阶段二相关文件仍留在 worktree，尚未提交、推送或合并；后续本地合并状态以合并计划和 git 历史为准。
