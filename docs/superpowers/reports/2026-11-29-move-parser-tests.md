# 双仓 parser 测试迁移验收说明

## 范围与清单

myparser 原 `parser/` 下 41 个测试文件迁入 `tests/`，包括 340 个 Test 入口、8 个 Benchmark 入口和一个只有辅助类型的文件。重名 `parser_test.go` 改为 `tests/parser_regression_test.go`，其余文件沿用原名。三个同语义辅助函数复用 `tests/parser_roundtrip_helpers_test.go` 中已有实现。

pgparser 的 4 个测试文件全部迁入 `tests/`，关键词夹具迁入 `tests/testdata/keyword_contract.tsv`。夹具的 517 行（含两行注释）、515 条数据逐字节保持一致。

两仓均使用 `package parser_test`，新增目录约束测试防止 `parser/` 再次加入 `*_test.go`。My 304 个入口只调整公开符号限定，44 个入口改用公开接口或公开 AST 字段；PG 为 3 个直接迁移、1 个公开 Lexer 改写。全部 8 个迁入的 benchmark 函数体保持不变，不将单次可运行性检查解释为性能结论。

352 个旧入口的原/新路径、函数名、处置方式、说明和函数指纹保存在各仓 `.git/local-backups/move-parser-tests-20261129/migration-map.json`。没有增加用于测试的生产导出接口，没有测试桥接或私有字段反射。

## 公开接口替代与验证边界

- Scanner 的公开 `Lex` 参数类型不可命名，测试仅通过泛型类型推导直接调用该公开方法并读取返回的 token 整数，不读取私有语义值。词类期望和词表冻结在 `tests/scanner_contract_test.go`，避免期望跟随生产实现一起变化；以后有意改动词表或编号时需显式复核该契约。
- 字面量、标识符、SQLMode、注释、Span、Restore、Visitor 和复用状态改从 Parse、公开 AST 及诊断观察。原私有栈规约跨度与最终 AST 跨度不是同一契约：AST 不包括终止分号。错误/EOF 私有语义值的跨度、部分 hint 语义字段及内部 carrier 地址不再声称有逐字段验证。
- hint 每个 token 的源偏移和自定义 delimiter 的 legacy offset 仍能通过公开 `Errorf` 的 `near` 后缀观察，已经保留该精确定位保护。delimiter 测试用一个公开分号建立初始语句边界，原脚本偏移整体加一；私有 span 终点不与诊断偏移混为一谈。
- 警告转换和诊断清理改为真实失败、hint 警告及后续成功解析，验证警告归属和后续调用隔离；不再直接证明后备数组的每个槽位均为 nil。
- 大缓冲区和 normalizer 引用清理保留原 40,000 次转义及 64KiB 注释输入，增加 MiB 级输入，用单次 GC 后的堆保留和公开返回结果验证。4MiB 容差不等同于原精确 64KiB 容量限制，也不能穷尽证明小对象残留；隔离副本的受控变异确认删除两处清理都会失败，恢复后通过。

## 生产清理与覆盖率

My 仅删除无生产调用者的 `tableNameBareName`、`tableNameSchema` 和只供原包内测试使用的 `keywordAliases` 生产副本。四个别名仍保留在冻结测试契约中，公开 Lex 测试验证其 token。`tableNameStartOffset` 有生产调用，继续保留，并通过公开 Visitor 覆盖 nil 目标行为。判断结合调用图、全仓引用检索、编译和 lint，未将图中的零调用数单独视为删除依据。

显式使用 `-coverpkg=./parser` 测量生产包。My 基线为 11,325 / 12,009（94.3043%），迁移后为 11,327 / 12,000（94.3917%）；独立模块及本地 workspace 结果一致。删除无调用函数减少 9 条语句，新增公开入口测试覆盖 18 条原未覆盖语句，同时有以下 6 个私有分支、8 条语句不再通过人为构造内部输入触发，不能只以总百分比上升掩盖这点：

| 原私有分支 | 迁移后的验证及限制 |
| --- | --- |
| `stmtText` 的空输入防御 | 公开 Parse 空输入无语句，不调用该内部 statement action |
| `toDecimal` 接收非法构造字符串 | 相同字符串交给公开 `driver.NewDecimal`，另测 Parse 非法小数致命失败；Lexer 不产生原人为构造的非法字符串 |
| `syntaxOrderBy(nil)` | 公开 SQL 缺省 ORDER BY 为 nil；文法不调用这个 nil carrier 分支 |
| `syntaxGroupBy(nil)` | 公开 SQL 缺省 GROUP BY 为 nil；文法不调用这个 nil carrier 分支 |
| `syntaxPartitionBy(nil)` | 公开窗口缺省 PARTITION BY 的行为由窗口测试验证；不再直接构造 nil carrier |
| `syntaxInsertColumns(nil)` | 分别验证缺省列名 nil 与显式空列名非 nil；文法不向转换器传入 nil |

逐覆盖块的行号移动、删除、新增和失去覆盖均保存在各仓 `coverage-report.json`。PG 两种模式均保持 14,033 / 16,201（86.6181%），没有任何覆盖块增加、删除或失去覆盖。

## 验证与交付方式

两种模式为 `GOWORK=off` 和 `/opt/github/mia0x75/go.work`。完整门禁包括生成一致性、build、vet、race 加随机顺序、显式生产包覆盖率、入口枚举、benchmark 单次运行、lint，共 32 项全部通过，lint 均为零问题。My 每种模式 991 个顶层测试、PG 每种模式 464 个顶层测试全部通过，无跳过。原入口的执行结果和既有包的顶层测试结果由 `execution-report.json` 对照基线核实。

离线生成检查使用从缓存 `golang.org/x/tools v0.52.0` 构建的 goyacc，构建版本及指纹一并封存。无需改动依赖文件或放宽检查。生成器输出必须与迁移前受控源码一致。

独立整体终审发现一项 Important：hint/delimiter 的公开诊断定位断言丢失。已在原三个测试内补回，两个真实偏移变异均由修复后断言检出，恢复后通过。随后 `final-reviewed/` 完整 32 项门禁再次通过，按 ponytail-review 完成作者差量复核，零未解决意见。原始独立意见与修复证据分别保存在 `independent-review.md`、`review-resolution.md` 和 `review-fix-negative/`，没有把修复复核冒称第二次独立审查。

各仓证据目录还保存原源码归档、完整门禁输出、受控缺陷结果、独立终审、可回放补丁、候选源码指纹和 SHA-256 清单。My 完整证据镜像保存在 PG 同任务目录的 `myparser-mirror/` 中。证据目录属于本地验收记录，生产改动仍保留在 `refactor/move-parser-tests` 的未提交工作区，未提交、未合并、未推送；`parserkit` 不在修改范围内。
