# 方言时间文件名对齐设计

## 目标

让两个仓库中承担同一组方言时间类型与日期算法的文件使用同一文件名，同时保留 `MysqlTime`、`PgTime` 及所有现有 API 和行为。

## 范围

- My：`types/mytime.go`、`types/mytime_test.go` 重命名为 `types/dialect_time.go`、`types/dialect_time_test.go`。
- PG：`types/pgtime.go`、`types/pgtime_test.go` 重命名为同名目标文件。
- 只做 Git 文件重命名；不编辑 Go 声明、导入、测试输入、符号名或实现。
- 不处理已有公共 `types/time.go`、`types/time_test.go` 和 PG `time_internal_test.go`。

## 方案

采用中性 `dialect_time` 文件名，而不是 `time.go`：两个仓库已有公共时间文件，且 `MysqlTime`/`PgTime` 的类型名必须保留。相比强行共享实现或改符号名，纯重命名能改善并排阅读而不引入运行时风险。

## 验收

- 重命名后 `git diff --summary` 能识别四个文件为 rename，文件内容除路径外不变。
- 两仓独立及共享 workspace 下 build、vet、race/shuffle、lint 全部通过。
- 只在 feature worktree 提交，不自动合并或推送。
