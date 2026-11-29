# 双仓 parser/tests 对齐设计

## 目标

让 myparser（MySQL/MariaDB）与 pgparser 中表达共同解析契约的文件和测试更容易并排阅读，尽早显露意外漂移；方言语法、AST形状和回归语料继续由各仓负责。

## 当前情况

- 两仓 `parser/` 有 9 个同名生产文件，但大部分实现职责边界不同或行数相差很大。生成 parser、lexer、names 和 grammar helpers 不应只为文件同名而复制或重排。
- 两仓 `tests/` 有 11 个同名测试文件；表达式、查询及 utility core-alignment 文件已有相同的契约用例名和部分相同 SQL，但其中混入若干方言专属用例。
- 同名 `ddl_test.go`、`parser_test.go` 的完整覆盖范围并不相同；不得把文件名相同当作内容相同的证明。

## Approaches

1. **按共同契约对齐（选择）**：保留两仓独立实现；共同行为使用配对测试文件、相同测试名和相同输入，方言行为移到明确的 dialect 测试文件。这样不添加运行时抽象，也能在 diff 中直接看见漂移。
2. **抽取可执行的跨仓共享测试库**：通过 adapters 将两种 AST 映射到一套测试；这会添加测试框架/桥接，并遮蔽方言 AST 的真实差别，超出本阶段需要。
3. **强制相同文件内容或生产目录镜像**：容易把有意的 grammar/AST 差异伪装成不一致，或诱发危险的生产代码移动，因此不采用。

## 第一阶段范围

- 从两仓 `ddl_core_alignment_test.go` 分离已存在的 MySQL/MariaDB 与 PostgreSQL 专属 DDL 用例，保留全部输入和断言；共享 DDL core 用例仍同名配对。
- 从两仓 `expression_core_alignment_test.go` 分离已存在的方言运算符、truth-value、escape 等兼容性用例，保留全部输入和断言；shared expression 用例保持配对。
- 将 PG 的 `TestParseCommonSelectSemanticFixture` 放入 `query_core_alignment_test.go`，与 My parser 的对应测试同处一文件。
- 对齐已有 parser/lifecycle 共同行为测试名、输入及外部可观察断言；PG 私有于其实现的对象身份、lexer/prefetch 回收检查，以及 My 参数编号检查保留在方言专属测试中。
- 不删除测试、不改 parser 生产逻辑、公开 API 或依赖。文件拆分不改变测试输入；新增共同输入必须已由两仓基线分别验证可解析。

## 第二阶段边界

第一阶段通过后，再基于生产文件/符号职责矩阵决定哪些 `parser/` 文件需要拆分或更名，以及哪些测试文件应继续对齐。生成 grammar、token 表、MySQL/MariaDB 双 dialect、PostgreSQL 专有语法和各自 SQL 语料显式允许差异；第二阶段开始前另行审阅具体清单，不在本阶段预先搬动生产文件。

## 验收

- 所有旧测试入口仍存在且有执行记录；拆分仅改变文件归属，合并只覆盖经确认相同的外部契约。
- 两仓独立模块及由两个 worktree 构成的 workspace 模式下 `go test ./...`、build、vet、race、lint 通过。
- 对指定的共同 lifecycle 与 semantic fixture，跨仓结构检查确认同名、共同 SQL 输入及相同的共享断言；方言专属输入只出现在明确的 dialect 测试文件。
- 变更保持在两个隔离 worktree，不自动提交或推送。
