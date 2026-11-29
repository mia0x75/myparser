# 双仓parser测试包外迁移

已批准目标：myparser和pgparser的parser目录不保留任何*_test.go；全部测试与benchmark移入tests，包名parser_test。公开方法直接导入调用；私有实现经公开入口覆盖。无生产调用者可删除。

保持原SQL输入及AST、Span、Restore、诊断等断言意图，逐旧测试入口记录原样迁移、公开入口改写、合并或删除。禁止新增生产导出接口、测试桥接、反射/unsafe穿透私有状态、跳过或弱化断言来通过门禁。已存在的公开零拷贝断言继续保留。

My的parser_test.go迁移为tests/parser_regression_test.go，三个重名辅助函数按既有tests实现去重或局部改名。无法经返回值精确观察的内部栈槽、切片容量和引用清理，改对应公开结果/复用/资源回归并在映射中披露精度变化。生产逻辑保持不变；死代码删除独立封存。

PG关键词私有查找由公开NewLexer().NextToken()替代，515行关键词契约夹具移至tests/testdata，所有注释文档引用同步。显式以-coverpkg=./parser覆盖生产包，迁移前后用同一口径比较覆盖块；任何下降需定位并补充可达公开测试，不能只比较默认tests覆盖率。

全量双仓双模式（GOWORK=off及本地go.work）的generate-check/build/vet/race/lint，lint零问题；全部benchmark做单轮可运行性验证，不作性能结论。保留旧用例清单、完整结果和补丁，独立整体只读终审，双仓证据及My镜像全量校验。parserkit不变，不自动提交合并推送。
