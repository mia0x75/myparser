## 成对入口候选

按入口名称得到 `55` 个候选；完整双方路径、声明行、签名、SQL 字面量、静态断言和逐项 disposition 见 JSON 的 `same_name_pairs`。精确匹配列只用于筛选，不能替代语义审阅。

| 入口 | myparser | pgparser | SQL 相同 | 断言相同 | disposition | 原因 |
|---|---|---|:---:|:---:|---|---|
| `BenchmarkParseUnionChain` | `tests/bench_test.go:39` | `tests/parser_bench_test.go:46` | 是 | 是 | `aligned` | Same UNION ALL workload and benchmark name; parser entry-point API differs only because the dialect packages expose different parse methods. |
| `TestJoinSharedCore` | `tests/join_test.go:95` | `tests/join_test.go:14` | 是 | 否 | `aligned-with-dialect-assertions` | Same three join inputs and shared join semantics; dialect wrapper/interface assertions differ. |
| `TestLexerRawTokenCarriesRawAndSpan` | `tests/lexer_api_alignment_test.go:10` | `tests/lexer_api_alignment_test.go:10` | 是 | 是 | `aligned` | Same SQL workload and shared externally observable contract; remaining source differences are package paths or equivalent dialect bindings. |
| `TestLimitCommaKeepsOffsetAndCountOrder` | `tests/query_core_alignment_test.go:368` | `tests/query_core_alignment_test.go:456` | 否 | 是 | `dialect-only/name-collision` | MySQL comma LIMIT and PostgreSQL OFFSET syntax have different grammar/restore contracts; same name is retained as a documented collision. |
| `TestParse` | `tests/parser_test.go:13` | `tests/parser_test.go:17` | 是 | 是 | `aligned` | Same SQL workload and shared externally observable contract; remaining source differences are package paths or equivalent dialect bindings. |
| `TestParseCommonSelectSemanticFixture` | `tests/query_core_alignment_test.go:53` | `tests/query_core_alignment_test.go:493` | 是 | 否 | `aligned-with-dialect-assertions` | Same SELECT round-trip fixture and observable clauses; dialect select wrapper/helpers differ. |
| `TestParseDialectImportCore` | `tests/utility_core_alignment_test.go:92` | `tests/utility_core_alignment_test.go:89` | 否 | 否 | `dialect-only/name-collision` | LOAD DATA and COPY are dialect-specific import statements; each side keeps its own public AST assertion. |
| `TestParseEmptyStatements` | `tests/parser_lifecycle_test.go:11` | `tests/parser_lifecycle_test.go:120` | 是 | 是 | `aligned` | Same SQL workload and shared externally observable contract; remaining source differences are package paths or equivalent dialect bindings. |
| `TestParseRecoversAfterError` | `tests/parser_lifecycle_test.go:35` | `tests/parser_lifecycle_test.go:144` | 是 | 是 | `aligned` | Same SQL workload and shared externally observable contract; remaining source differences are package paths or equivalent dialect bindings. |
| `TestParseResultNotOverwrittenByNextCall` | `tests/parser_test.go:20` | `tests/parser_test.go:24` | 是 | 是 | `aligned` | Same SQL workload and shared externally observable contract; remaining source differences are package paths or equivalent dialect bindings. |
| `TestParseSharedAlterTableAddColumnCore` | `tests/ddl_core_alignment_test.go:29` | `tests/ddl_core_alignment_test.go:29` | 是 | 是 | `aligned` | Same SQL workload and shared externally observable contract; remaining source differences are package paths or equivalent dialect bindings. |
| `TestParseSharedAssignmentCore` | `tests/query_core_alignment_test.go:287` | `tests/query_core_alignment_test.go:375` | 是 | 是 | `aligned` | Same SQL workload and shared externally observable contract; remaining source differences are package paths or equivalent dialect bindings. |
| `TestParseSharedBinaryExpressionCore` | `tests/expression_core_alignment_test.go:70` | `tests/expression_core_alignment_test.go:67` | 是 | 是 | `aligned` | Same SQL workload and shared externally observable contract; remaining source differences are package paths or equivalent dialect bindings. |
| `TestParseSharedCTEOnSetOperation` | `tests/query_core_alignment_test.go:196` | `tests/query_core_alignment_test.go:182` | 是 | 是 | `aligned` | Same SQL workload and shared externally observable contract; remaining source differences are package paths or equivalent dialect bindings. |
| `TestParseSharedCaseExpressionCore` | `tests/expression_core_alignment_test.go:333` | `tests/expression_core_alignment_test.go:334` | 是 | 是 | `aligned` | Same SQL workload and shared externally observable contract; remaining source differences are package paths or equivalent dialect bindings. |
| `TestParseSharedCastExpressionCore` | `tests/expression_core_alignment_test.go:450` | `tests/expression_core_alignment_test.go:451` | 是 | 是 | `aligned-with-dialect-assertions` | Same CAST input and shared expression behavior; type field is represented by dialect-specific fields. |
| `TestParseSharedCastTypeNameCore` | `tests/expression_core_alignment_test.go:468` | `tests/expression_core_alignment_test.go:469` | 是 | 否 | `aligned-with-dialect-assertions` | Same DECIMAL cast input; MySQL checks parserkit type modifiers while PostgreSQL checks its native type fields. |
| `TestParseSharedCollateExpressionCore` | `tests/expression_core_alignment_test.go:402` | `tests/expression_core_alignment_test.go:403` | 是 | 是 | `aligned` | Same SQL workload and shared externally observable contract; remaining source differences are package paths or equivalent dialect bindings. |
| `TestParseSharedColumnRefCore` | `tests/query_core_alignment_test.go:69` | `tests/query_core_alignment_test.go:55` | 是 | 是 | `aligned` | Same SQL workload and shared externally observable contract; remaining source differences are package paths or equivalent dialect bindings. |
| `TestParseSharedCompareSubqueryCore` | `tests/expression_core_alignment_test.go:278` | `tests/expression_core_alignment_test.go:279` | 是 | 是 | `aligned` | Same SQL workload and shared externally observable contract; remaining source differences are package paths or equivalent dialect bindings. |
| `TestParseSharedCreateDatabaseCore` | `tests/ddl_core_alignment_test.go:84` | `tests/ddl_core_alignment_test.go:72` | 是 | 是 | `aligned` | Same SQL workload and shared externally observable contract; remaining source differences are package paths or equivalent dialect bindings. |
| `TestParseSharedCreateFunctionCore` | `tests/ddl_core_alignment_test.go:108` | `tests/ddl_core_alignment_test.go:96` | 是 | 是 | `aligned` | Same SQL workload and shared externally observable contract; remaining source differences are package paths or equivalent dialect bindings. |
| `TestParseSharedCreateIndexCore` | `tests/ddl_core_alignment_test.go:73` | `tests/ddl_core_alignment_test.go:64` | 否 | 否 | `aligned-with-dialect-assertions` | Same CREATE INDEX input and core behavior; index key/name wrappers differ. |
| `TestParseSharedCreateSequenceCore` | `tests/ddl_core_alignment_test.go:100` | `tests/ddl_core_alignment_test.go:88` | 是 | 是 | `aligned` | Same SQL workload and shared externally observable contract; remaining source differences are package paths or equivalent dialect bindings. |
| `TestParseSharedCreateTableAsCore` | `tests/ddl_core_alignment_test.go:22` | `tests/ddl_core_alignment_test.go:22` | 是 | 是 | `aligned` | Same SQL workload and shared externally observable contract; remaining source differences are package paths or equivalent dialect bindings. |
| `TestParseSharedCreateTableCore` | `tests/ddl_core_alignment_test.go:9` | `tests/ddl_core_alignment_test.go:9` | 是 | 否 | `aligned-with-dialect-assertions` | Same CREATE TABLE input; column and constraint wrappers expose dialect-specific fields. |
| `TestParseSharedCreateViewCore` | `tests/ddl_core_alignment_test.go:91` | `tests/ddl_core_alignment_test.go:79` | 是 | 是 | `aligned` | Same SQL workload and shared externally observable contract; remaining source differences are package paths or equivalent dialect bindings. |
| `TestParseSharedDefaultExpressionCore` | `tests/expression_core_alignment_test.go:537` | `tests/expression_core_alignment_test.go:528` | 否 | 否 | `aligned-with-dialect-assertions` | DEFAULT assignment is shared; the MySQL DEFAULT(column) syntax rejection is local to the dialect. |
| `TestParseSharedDeleteCore` | `tests/query_core_alignment_test.go:347` | `tests/query_core_alignment_test.go:435` | 是 | 是 | `aligned` | Same SQL workload and shared externally observable contract; remaining source differences are package paths or equivalent dialect bindings. |
| `TestParseSharedExistsSubqueryCore` | `tests/expression_core_alignment_test.go:250` | `tests/expression_core_alignment_test.go:247` | 是 | 否 | `aligned-with-dialect-assertions` | Same EXISTS input; PostgreSQL represents NOT EXISTS as a unary wrapper around the shared EXISTS node. |
| `TestParseSharedFunctionCallCore` | `tests/expression_core_alignment_test.go:488` | `tests/expression_core_alignment_test.go:479` | 是 | 是 | `aligned` | Same SQL workload and shared externally observable contract; remaining source differences are package paths or equivalent dialect bindings. |
| `TestParseSharedGrantCore` | `tests/utility_core_alignment_test.go:51` | `tests/utility_core_alignment_test.go:51` | 是 | 否 | `aligned-with-dialect-assertions` | Same GRANT input; privilege/object wrapper fields differ by dialect. |
| `TestParseSharedInsertCore` | `tests/query_core_alignment_test.go:259` | `tests/query_core_alignment_test.go:347` | 是 | 是 | `aligned` | Same SQL workload and shared externally observable contract; remaining source differences are package paths or equivalent dialect bindings. |
| `TestParseSharedLikePredicateCore` | `tests/expression_core_alignment_test.go:216` | `tests/expression_core_alignment_test.go:213` | 是 | 是 | `aligned` | Same SQL workload and shared externally observable contract; remaining source differences are package paths or equivalent dialect bindings. |
| `TestParseSharedLiteralCore` | `tests/expression_core_alignment_test.go:14` | `tests/expression_core_alignment_test.go:14` | 是 | 是 | `aligned` | Same SQL workload and shared externally observable contract; remaining source differences are package paths or equivalent dialect bindings. |
| `TestParseSharedMaintenanceCore` | `tests/utility_core_alignment_test.go:62` | `tests/utility_core_alignment_test.go:63` | 否 | 否 | `aligned-with-dialect-assertions` | EXPLAIN is shared, while ANALYZE target syntax and AST representation differ. |
| `TestParseSharedParameterCore` | `tests/expression_core_alignment_test.go:50` | `tests/expression_core_alignment_test.go:50` | 否 | 否 | `dialect-only/name-collision` | MySQL ? markers and PostgreSQL $n markers differ in grammar, span text, and invalid-subscript behavior. |
| `TestParseSharedParenthesesAndScalarSubqueryCore` | `tests/expression_core_alignment_test.go:508` | `tests/expression_core_alignment_test.go:499` | 是 | 是 | `aligned` | Same SQL workload and shared externally observable contract; remaining source differences are package paths or equivalent dialect bindings. |
| `TestParseSharedPredicateExpressionCore` | `tests/expression_core_alignment_test.go:109` | `tests/expression_core_alignment_test.go:106` | 是 | 是 | `aligned` | Same SQL workload and shared externally observable contract; remaining source differences are package paths or equivalent dialect bindings. |
| `TestParseSharedPreparedStatementCore` | `tests/utility_core_alignment_test.go:12` | `tests/utility_core_alignment_test.go:12` | 否 | 是 | `dialect-only/name-collision` | PREPARE/EXECUTE syntax and AST fields differ between dialects; common name is retained only for audit traceability. |
| `TestParseSharedQueryCore` | `tests/query_core_alignment_test.go:12` | `tests/query_core_alignment_test.go:14` | 是 | 是 | `aligned` | Same SQL workload and shared externally observable contract; remaining source differences are package paths or equivalent dialect bindings. |
| `TestParseSharedQueryTailCore` | `tests/query_core_alignment_test.go:163` | `tests/query_core_alignment_test.go:149` | 是 | 是 | `aligned` | Same SQL workload and shared externally observable contract; remaining source differences are package paths or equivalent dialect bindings. |
| `TestParseSharedRecursiveCTECore` | `tests/query_core_alignment_test.go:177` | `tests/query_core_alignment_test.go:163` | 是 | 是 | `aligned` | Same SQL workload and shared externally observable contract; remaining source differences are package paths or equivalent dialect bindings. |
| `TestParseSharedReturningCore` | `tests/query_core_alignment_test.go:303` | `tests/query_core_alignment_test.go:391` | 是 | 是 | `aligned` | Same SQL workload and shared externally observable contract; remaining source differences are package paths or equivalent dialect bindings. |
| `TestParseSharedRowConstructorCore` | `tests/expression_core_alignment_test.go:302` | `tests/expression_core_alignment_test.go:303` | 是 | 是 | `aligned` | Same SQL workload and shared externally observable contract; remaining source differences are package paths or equivalent dialect bindings. |
| `TestParseSharedSetOperationCore` | `tests/query_core_alignment_test.go:107` | `tests/query_core_alignment_test.go:93` | 是 | 是 | `aligned` | Same SQL workload and shared externally observable contract; remaining source differences are package paths or equivalent dialect bindings. |
| `TestParseSharedTableConstraintCore` | `tests/ddl_core_alignment_test.go:40` | `tests/ddl_core_alignment_test.go:40` | 是 | 否 | `aligned-with-dialect-assertions` | Same table-constraint input and shared constraint kinds; constraint wrappers differ. |
| `TestParseSharedTransactionCore` | `tests/utility_core_alignment_test.go:27` | `tests/utility_core_alignment_test.go:27` | 是 | 是 | `aligned` | Same SQL workload and shared externally observable contract; remaining source differences are package paths or equivalent dialect bindings. |
| `TestParseSharedTruthPredicateCore` | `tests/expression_core_alignment_test.go:180` | `tests/expression_core_alignment_test.go:177` | 是 | 是 | `aligned` | Same SQL workload and shared externally observable contract; remaining source differences are package paths or equivalent dialect bindings. |
| `TestParseSharedUnaryExpressionCore` | `tests/expression_core_alignment_test.go:420` | `tests/expression_core_alignment_test.go:421` | 是 | 是 | `aligned` | Same SQL workload and shared externally observable contract; remaining source differences are package paths or equivalent dialect bindings. |
| `TestParseSharedUpdateCore` | `tests/query_core_alignment_test.go:323` | `tests/query_core_alignment_test.go:411` | 是 | 是 | `aligned` | Same SQL workload and shared externally observable contract; remaining source differences are package paths or equivalent dialect bindings. |
| `TestParseSharedWindowCore` | `tests/query_core_alignment_test.go:215` | `tests/query_core_alignment_test.go:201` | 是 | 否 | `aligned-with-dialect-assertions` | Same window input and shared window core; PostgreSQL retains additional native visitor/span checks. |
| `TestParseUtilityDialectBoundaries` | `tests/utility_core_alignment_test.go:77` | `tests/utility_core_alignment_test.go:74` | 否 | 否 | `dialect-only/name-collision` | The negative syntax sets intentionally reject the other dialect utility forms; this is explicitly a dialect boundary. |
| `TestParserConcurrentUse` | `tests/parser_test.go:41` | `tests/parser_test.go:60` | 是 | 是 | `aligned` | Same SQL workload and shared externally observable contract; remaining source differences are package paths or equivalent dialect bindings. |
| `TestParserTestsLiveInTestsPackage` | `tests/package_layout_test.go:10` | `tests/package_layout_test.go:10` | 是 | 是 | `aligned` | Same SQL workload and shared externally observable contract; remaining source differences are package paths or equivalent dialect bindings. |

汇总：`aligned` 38 项；`aligned-with-dialect-assertions` 12 项；`dialect-only/name-collision` 5 项。逐函数体审阅未发现需要统一 SQL 或新增/修改共同断言的真实漂移，因此 Task 2 不修改测试源码；所有测试名、输入、断言和 benchmark workload 均保留。

审阅结论：共同契约继续由 parserkit core/公开行为成对核对；方言 wrapper、引号/参数、维护语法、导入语法和性能 API 差异留在各仓，并以 disposition 记录。
## Task 3：单侧测试、helper 与 fixture 分类

Task 3 对基线中的 689 个单侧入口、测试 helper family 和 227 个 PG fixture 做了职责审计。完整逐入口/逐 helper/逐 fixture 分类在 JSON 的 `task3_classification` 中；以下为摘要。

| 对象 | myparser | pgparser |
|---|---:|---:|
| 单侧入口 / `dialect-specific` | 122 | 97 |
| 单侧入口 / `legacy/regression corpus` | 105 | 32 |
| 单侧入口 / `parserkit/AST boundary` | 204 | 129 |
| 单侧入口 / `unexplained candidate` | 0 | 0 |
| helper family / `dialect-specific` | 7 | 3 |
| helper family / `legacy/regression corpus` | 1 | 2 |
| helper family / `parserkit/AST boundary` | 19 | 4 |
| helper family / `unexplained candidate` | 0 | 0 |
| fixture / `dialect-specific` | — | 1 |
| fixture / `legacy/regression corpus` | — | 226 |

分类规则：方言语法/关键字/AST wrapper/API 归 `dialect-specific`；历史回归、known-failures 和 fuzz/corpus 归 `legacy/regression corpus`；公共 parserkit 适配、AST/restore/span/visitor/lifecycle 边界归 `parserkit/AST boundary`；只有无法判断职责的才归 `unexplained candidate`。本次 `unexplained candidate` 为 0。

非 SQL fixture 已逐项检查：`keyword_contract.tsv` 保持 PostgreSQL 方言分类；`known_failures.txt` 和 fuzz seed 保持 corpus 分类；没有路径引用更新，227 项路径/字节/哈希均保留。未发现应移动或改名的条目，因此 `moves` 为空。

入口集合重扫结果：没有测试源码、fixture 或 helper 路径改动；基线入口集合与当前集合完全相同，且 PG fixture SHA-256/字节数完全相同。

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

## Task 4：最终双仓验证

最终门禁所针对的代码提交：My `189201a3f17144ae1a544c4070ddbca2492b0b68`，PG `9563f89876b77c622f2356feadd46fc9f125d350`。之后仅提交了最终验证报告修正；未推送远端。

| 门禁 | myparser | pgparser |
|---|---|---|
| `GOWORK=off go build ./...` | 通过 | 通过 |
| `GOWORK=off go vet ./...` | 通过 | 通过 |
| `GOWORK=off go test -race -shuffle=on ./...` | 通过 | 通过 |
| `golangci-lint run ./...` | 0 issues | 0 issues |
| `git diff --check` | 通过 | 通过 |

最终重扫与 Task 1 基线一致：My 71 个测试文件/486 个入口，PG 53 个测试文件/313 个入口；PG 全部 227 个 fixture 的路径、类型、字节数和 SHA-256 均未变化。测试代码没有被移动或修改。My 工作树干净；PG 仍只有原先七项未暂存文档删除。

最终审阅为作者自审（非独立审阅者）：检查了报告一致性、入口/fixture 守恒、双仓 test diff 和状态；本阶段没有测试源码或 fixture diff，未发现需修复项。完整验证明细见 JSON 的 `task4_final_verification`。
