# tests 包对齐基线

> 捕获时间：`2026-11-30T16:27:40Z`。这是 Task 1 的只读基线；Task 2/3 以配对映射和 fixture 哈希为守恒依据。

## 基线状态

| 项目 | myparser | pgparser |
|---|---:|---:|
| HEAD | `0f964fbe7499458aca5e9e774323907361245737` | `9563f89876b77c622f2356feadd46fc9f125d350` |
| tracked `tests/**/*.go` 文件 | 71 | 53 |
| Test 入口 | 477 | 305 |
| Benchmark 入口 | 8 | 7 |
| Fuzz 入口 | 0 | 1 |
| Example 入口 | 1 | 0 |
| 入口总数 | 486 | 313 |
| tests/testdata 文件 | 0 | 227 |

### 工作树状态

```text
## main...origin/main [ahead 6]
?? docs/superpowers/plans/2026-12-01-tests-package-alignment-plan.md
?? docs/superpowers/specs/2026-11-30-tests-package-alignment-design.md
```

```text
## main
 D CHANGELOG.md
 D CODE_OF_CONDUCT.md
 D CONTRIBUTING.md
 D GRAMMAR_ALIGNMENT_BATCHES.md
 D GRAMMAR_RULE_MAPPING.md
 D PARSER_ALIGNMENT_TODO.md
 D SECURITY.md
```

PG 的以下七项删除在基线中已存在，本轮保持不暂存、不恢复、不改动：`CHANGELOG.md`、`CODE_OF_CONDUCT.md`、`CONTRIBUTING.md`、`GRAMMAR_ALIGNMENT_BATCHES.md`、`GRAMMAR_RULE_MAPPING.md`、`PARSER_ALIGNMENT_TODO.md`、`SECURITY.md`。

## 成对入口候选

按入口名称得到 `55` 个候选；完整双方路径、声明行、签名、SQL 字面量和静态断言清单见 JSON 的 `same_name_pairs`。精确匹配列只用于筛选，不能替代 Task 2 的语义审阅。

| 入口 | myparser | pgparser | SQL 字面量完全相同 | 断言调用完全相同 |
|---|---|---|:---:|:---:|
| `BenchmarkParseUnionChain` | `tests/bench_test.go:39` | `tests/parser_bench_test.go:46` | 是 | 是 |
| `TestJoinSharedCore` | `tests/join_test.go:95` | `tests/join_test.go:14` | 是 | 否 |
| `TestLexerRawTokenCarriesRawAndSpan` | `tests/lexer_api_alignment_test.go:10` | `tests/lexer_api_alignment_test.go:10` | 是 | 是 |
| `TestLimitCommaKeepsOffsetAndCountOrder` | `tests/query_core_alignment_test.go:368` | `tests/query_core_alignment_test.go:456` | 否 | 是 |
| `TestParse` | `tests/parser_test.go:13` | `tests/parser_test.go:17` | 是 | 是 |
| `TestParseCommonSelectSemanticFixture` | `tests/query_core_alignment_test.go:53` | `tests/query_core_alignment_test.go:493` | 是 | 否 |
| `TestParseDialectImportCore` | `tests/utility_core_alignment_test.go:92` | `tests/utility_core_alignment_test.go:89` | 否 | 否 |
| `TestParseEmptyStatements` | `tests/parser_lifecycle_test.go:11` | `tests/parser_lifecycle_test.go:120` | 是 | 是 |
| `TestParseRecoversAfterError` | `tests/parser_lifecycle_test.go:35` | `tests/parser_lifecycle_test.go:144` | 是 | 是 |
| `TestParseResultNotOverwrittenByNextCall` | `tests/parser_test.go:20` | `tests/parser_test.go:24` | 是 | 是 |
| `TestParseSharedAlterTableAddColumnCore` | `tests/ddl_core_alignment_test.go:29` | `tests/ddl_core_alignment_test.go:29` | 是 | 是 |
| `TestParseSharedAssignmentCore` | `tests/query_core_alignment_test.go:287` | `tests/query_core_alignment_test.go:375` | 是 | 是 |
| `TestParseSharedBinaryExpressionCore` | `tests/expression_core_alignment_test.go:70` | `tests/expression_core_alignment_test.go:67` | 是 | 是 |
| `TestParseSharedCTEOnSetOperation` | `tests/query_core_alignment_test.go:196` | `tests/query_core_alignment_test.go:182` | 是 | 是 |
| `TestParseSharedCaseExpressionCore` | `tests/expression_core_alignment_test.go:333` | `tests/expression_core_alignment_test.go:334` | 是 | 是 |
| `TestParseSharedCastExpressionCore` | `tests/expression_core_alignment_test.go:450` | `tests/expression_core_alignment_test.go:451` | 是 | 是 |
| `TestParseSharedCastTypeNameCore` | `tests/expression_core_alignment_test.go:468` | `tests/expression_core_alignment_test.go:469` | 是 | 否 |
| `TestParseSharedCollateExpressionCore` | `tests/expression_core_alignment_test.go:402` | `tests/expression_core_alignment_test.go:403` | 是 | 是 |
| `TestParseSharedColumnRefCore` | `tests/query_core_alignment_test.go:69` | `tests/query_core_alignment_test.go:55` | 是 | 是 |
| `TestParseSharedCompareSubqueryCore` | `tests/expression_core_alignment_test.go:278` | `tests/expression_core_alignment_test.go:279` | 是 | 是 |
| `TestParseSharedCreateDatabaseCore` | `tests/ddl_core_alignment_test.go:84` | `tests/ddl_core_alignment_test.go:72` | 是 | 是 |
| `TestParseSharedCreateFunctionCore` | `tests/ddl_core_alignment_test.go:108` | `tests/ddl_core_alignment_test.go:96` | 是 | 是 |
| `TestParseSharedCreateIndexCore` | `tests/ddl_core_alignment_test.go:73` | `tests/ddl_core_alignment_test.go:64` | 否 | 否 |
| `TestParseSharedCreateSequenceCore` | `tests/ddl_core_alignment_test.go:100` | `tests/ddl_core_alignment_test.go:88` | 是 | 是 |
| `TestParseSharedCreateTableAsCore` | `tests/ddl_core_alignment_test.go:22` | `tests/ddl_core_alignment_test.go:22` | 是 | 是 |
| `TestParseSharedCreateTableCore` | `tests/ddl_core_alignment_test.go:9` | `tests/ddl_core_alignment_test.go:9` | 是 | 否 |
| `TestParseSharedCreateViewCore` | `tests/ddl_core_alignment_test.go:91` | `tests/ddl_core_alignment_test.go:79` | 是 | 是 |
| `TestParseSharedDefaultExpressionCore` | `tests/expression_core_alignment_test.go:537` | `tests/expression_core_alignment_test.go:528` | 否 | 否 |
| `TestParseSharedDeleteCore` | `tests/query_core_alignment_test.go:347` | `tests/query_core_alignment_test.go:435` | 是 | 是 |
| `TestParseSharedExistsSubqueryCore` | `tests/expression_core_alignment_test.go:250` | `tests/expression_core_alignment_test.go:247` | 是 | 否 |
| `TestParseSharedFunctionCallCore` | `tests/expression_core_alignment_test.go:488` | `tests/expression_core_alignment_test.go:479` | 是 | 是 |
| `TestParseSharedGrantCore` | `tests/utility_core_alignment_test.go:51` | `tests/utility_core_alignment_test.go:51` | 是 | 否 |
| `TestParseSharedInsertCore` | `tests/query_core_alignment_test.go:259` | `tests/query_core_alignment_test.go:347` | 是 | 是 |
| `TestParseSharedLikePredicateCore` | `tests/expression_core_alignment_test.go:216` | `tests/expression_core_alignment_test.go:213` | 是 | 是 |
| `TestParseSharedLiteralCore` | `tests/expression_core_alignment_test.go:14` | `tests/expression_core_alignment_test.go:14` | 是 | 是 |
| `TestParseSharedMaintenanceCore` | `tests/utility_core_alignment_test.go:62` | `tests/utility_core_alignment_test.go:63` | 否 | 否 |
| `TestParseSharedParameterCore` | `tests/expression_core_alignment_test.go:50` | `tests/expression_core_alignment_test.go:50` | 否 | 否 |
| `TestParseSharedParenthesesAndScalarSubqueryCore` | `tests/expression_core_alignment_test.go:508` | `tests/expression_core_alignment_test.go:499` | 是 | 是 |
| `TestParseSharedPredicateExpressionCore` | `tests/expression_core_alignment_test.go:109` | `tests/expression_core_alignment_test.go:106` | 是 | 是 |
| `TestParseSharedPreparedStatementCore` | `tests/utility_core_alignment_test.go:12` | `tests/utility_core_alignment_test.go:12` | 否 | 是 |
| `TestParseSharedQueryCore` | `tests/query_core_alignment_test.go:12` | `tests/query_core_alignment_test.go:14` | 是 | 是 |
| `TestParseSharedQueryTailCore` | `tests/query_core_alignment_test.go:163` | `tests/query_core_alignment_test.go:149` | 是 | 是 |
| `TestParseSharedRecursiveCTECore` | `tests/query_core_alignment_test.go:177` | `tests/query_core_alignment_test.go:163` | 是 | 是 |
| `TestParseSharedReturningCore` | `tests/query_core_alignment_test.go:303` | `tests/query_core_alignment_test.go:391` | 是 | 是 |
| `TestParseSharedRowConstructorCore` | `tests/expression_core_alignment_test.go:302` | `tests/expression_core_alignment_test.go:303` | 是 | 是 |
| `TestParseSharedSetOperationCore` | `tests/query_core_alignment_test.go:107` | `tests/query_core_alignment_test.go:93` | 是 | 是 |
| `TestParseSharedTableConstraintCore` | `tests/ddl_core_alignment_test.go:40` | `tests/ddl_core_alignment_test.go:40` | 是 | 否 |
| `TestParseSharedTransactionCore` | `tests/utility_core_alignment_test.go:27` | `tests/utility_core_alignment_test.go:27` | 是 | 是 |
| `TestParseSharedTruthPredicateCore` | `tests/expression_core_alignment_test.go:180` | `tests/expression_core_alignment_test.go:177` | 是 | 是 |
| `TestParseSharedUnaryExpressionCore` | `tests/expression_core_alignment_test.go:420` | `tests/expression_core_alignment_test.go:421` | 是 | 是 |
| `TestParseSharedUpdateCore` | `tests/query_core_alignment_test.go:323` | `tests/query_core_alignment_test.go:411` | 是 | 是 |
| `TestParseSharedWindowCore` | `tests/query_core_alignment_test.go:215` | `tests/query_core_alignment_test.go:201` | 是 | 否 |
| `TestParseUtilityDialectBoundaries` | `tests/utility_core_alignment_test.go:77` | `tests/utility_core_alignment_test.go:74` | 否 | 否 |
| `TestParserConcurrentUse` | `tests/parser_test.go:41` | `tests/parser_test.go:60` | 是 | 是 |
| `TestParserTestsLiveInTestsPackage` | `tests/package_layout_test.go:10` | `tests/package_layout_test.go:10` | 是 | 是 |

静态比较结果：SQL 字面量完全相同 47 项；断言调用完全相同 41 项；两者均相同 39 项；仅 SQL 相同 8 项；仅断言相同 2 项；两者均不同 6 项。相同测试名不自动视为共同契约，尤其要审阅 SQL 语义、方言 wrapper 和错误/生命周期断言。

## 单侧入口的分类规则

Task 1 只记录集合，不做迁移。Task 3 对 JSON 中的 `myparser_only_entries` 和 `pgparser_only_entries` 逐项按以下规则分类：

1. **dialect-specific**：输入语法、关键字、AST wrapper、错误诊断或方言 API 只属于一侧。
2. **legacy/regression corpus**：只侧保留的历史回归样本、稳定性或已知失败验证，迁移会改变语料语义。
3. **parserkit/AST boundary**：测试公共 parserkit 接口或某侧 AST/restore 边界，但另一侧没有等价公开契约。
4. **unexplained candidate**：行为看起来可能共同但目前没有足够证据；只有此类才需要在 Task 3 进一步判断是否移动或配对。

单侧入口数量：My `431`，PG `258`。入口名称、类型、路径和签名均完整保存在 JSON；本任务不改名、不删除、不移动。

## PostgreSQL fixture 基线

| 类型 | 数量 | 字节数 |
|---|---:|---:|
| `sql` | 224 | 4,115,802 |
| `tsv` | 1 | 19,942 |
| `known-failures` | 1 | 11,947 |
| `fuzz-corpus-seed` | 1 | 45 |
| **合计** | **227** | **4,147,736** |

每个 fixture 的相对路径、类型、字节数和 SHA-256 均在 JSON 的 `repos.pgparser.fixtures` 中；当前 227 项全部有发现路径记录。

发现方式摘要：`filepath.Glob("testdata/*.sql")` 命中 224 个 SQL；`os.ReadFile` 显式读取 TSV/known-failures 及 corpus regression 引用；Go fuzz corpus 目录按 `FuzzParseRestore` 约定发现 1 个 seed。静态源码引用命中 17 个 fixture，动态/循环读取以 glob/reader 记录。

## 基线测试

- myparser：`GOWORK=off go test ./...` → **通过**。
- pgparser：`GOWORK=off go test ./...` → **通过**。
- 基线运行没有修改测试或 fixture。

## 方法与限制

- SQL and assertion match fields are static triage signals, not a semantic equivalence judgment; Task 2 must inspect each candidate.
- Dynamic fixture references may not resolve to one file statically; the corpus-wide glob and Go fuzz corpus convention are recorded as discovery paths.
- The PostgreSQL code graph has incomplete testdata coverage; this inventory comes from tracked source and filesystem reads, not graph completeness.

机器可读完整清单：`docs/superpowers/reports/2026-12-01-tests-package-alignment.json`。本轮不新增常驻 parity checker。
