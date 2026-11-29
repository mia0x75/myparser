# 双仓parser测试迁移 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 两仓parser目录零测试文件，全部测试经公开契约在tests运行。
**Architecture:** 类型信息驱动限定公开符号，保持原测试体；私有测试逐项改SQL入口。映射清单负责防丢失，统一coverpkg负责覆盖比较。
**Tech Stack:** Go模块最低版本1.27.3（实际工具版本见environment.json）、go/types、go/packages、testing、goyacc、golangci-lint。
**Spec:** docs/superpowers/specs/2026-11-29-move-parser-tests-design.md

## Global Constraints

双仓全量迁出；不新增导出接口、桥接、私有反射或测试豁免；保留输入断言意图和全部benchmark；parserkit只读；不提交合并推送；历史证据不删除；以公开包覆盖率和用例映射验收。

## Review Focus

- Scanner转Parse后的非法字面值、SQLMode、注释和EOF输入仍有真实错误/值/Span断言。
- 状态池错误转警告、失败后复用和大输入后的结果独立性；内部布局验证边界披露。
- 私有构造器经SQL生成相同AST角色、引号、规范名与Visitor替换。
- 合并包后的辅助函数/测试名冲突不能悄然删掉输入或替换不同语义。
- 关键词冻结夹具及benchmark路径正确，覆盖率下降逐块核查且新增公开测试可捕获真实回归。

### Task 1: 基线与迁移检查
**Files:** .git/local-backups/move-parser-tests-20261129/下baseline-state.json、baseline-inventory.json、baseline.tar、checks.py。
**Interfaces:** 产生原入口清单、两模式race与coverpkg结果，后续映射逐项消费。
- [x] 运行python3 checks.py baseline；Expected: 两仓两模式race/coverage/list全部退出0。
- [x] 增加目录零测试检查并运行；Expected: 明确报告My41、PG4（RED），迁完同一检查GREEN。
- [x] 冻结parserkit HEAD及源码指纹，记录图覆盖与fallback。

### Task 2: PG公开入口迁移
**Files:** parser/{keywords,keyword_contract,token_contract,token_compat}_test.go到tests同名；parser/testdata/keyword_contract.tsv到tests/testdata。
**Interfaces:** 公开parser.LookupKeyword/Keywords/NewLexer/Token，515条冻结数值。
- [x] 机械搬迁并限定导出符号，私有lookupLowercaseKeyword改NextToken，断言Token.Type、Str、Loc、EOF。
- [x] GOWORK=off go test ./tests -run 'Test(Keyword|Legacy|Token)' -count=1；Expected: PASS。

### Task 3: My公开行为改写
**Files:** parser全部41个*_test.go到tests；重名parser_test.go改parser_regression_test.go。
**Interfaces:** parser.New/Parse/ParseOneStmt/ParseWithWarnings/Normalize/NormalizeDigest/DigestHash/Scanner公开方法及返回AST。
- [x] 类型信息驱动限定导出符号，逐项列出剩余私有引用；保持可直接迁移测试及benchmark函数体。
- [x] 逐文件改写lexer/keywords/parser_span/private constructor用例，保留输入并断言公开AST、诊断、Span、Restore、Visitor及复用；内部状态差异写映射。
- [x] GOWORK=off go test ./tests -count=1；Expected: PASS。

### Task 4: 死代码及入口文档
**Files:** My parser/dialect.go的tableNameSchema/tableNameBareName及parser/keywords.go的测试专用keywordAliases；双仓Makefile、README.md、PG CONTRIBUTING.md与parser/keywords.go。
**Interfaces:** 读取Task 2/3最终路径与Task 1覆盖基线。
- [x] 图trace和全仓rg验证无生产调用后独立记录删除tableNameSchema/tableNameBareName及测试专用keywordAliases；保留tableNameStartOffset。
- [x] 增加显式coverpkg coverage目标，同步测试目录约定和PG夹具引用。
- [x] 完成352个旧入口逐项映射，同一目录检查变GREEN，无未解释缺失入口。

### Task 5: 完整门禁及封存
**Files:** checks.py final输出、migration-map.json、independent-review.md、EVIDENCE.sha256及镜像。
**Interfaces:** 完整消费两仓候选和所有Task基线结果。
- [x] python3 checks.py final final-clean；Expected: 两仓两模式全部generate/build/vet/race/coverage/list/benchmark/lint退出0，lint零问题。
- [x] 比较覆盖块与测试名，下降逐项定位，记录真实精度变化；Expected: 无静默丢失。
- [x] ponytail-review及一次独立双仓整体终审，修复实质问题再跑门禁；Expected: 零未解决问题。独立Important1公开定位断言丢失已以两组变异RED→GREEN修复，final-reviewed全32项通过，作者最终复核零未解决意见。
- [x] 补丁回放、候选指纹、parserkit不变、所有证据清单和镜像全量校验；Expected: PASS。最终验收以任务目录seal-results.json、EVIDENCE.sha256及progress.md的Task5完成记录为准。

Self-review: 覆盖全部批准范围；只读图与源码交叉证明；不采用额外导出测试接口；所有路径与接口一致。每次读写以进度记录为准，授权已经给出，连续执行。
