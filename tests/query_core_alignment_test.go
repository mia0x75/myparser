package parser_test

import (
	"testing"

	dialectast "github.com/mia0x75/myparser/ast"
	"github.com/mia0x75/myparser/mysql"
	"github.com/mia0x75/myparser/parser"
	pkast "github.com/mia0x75/parserkit/ast"
	"github.com/mia0x75/parserkit/lex"
)

func TestQueryHeadClausesAndReuse(t *testing.T) {
	for _, tc := range []struct {
		name, from string
		hasFrom    bool
	}{
		{"no from", "", false},
		{"dual", " FROM DUAL", false},
		{"table", " FROM `名`", true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := "SELECT ? + 1" + tc.from + " WHERE ? GROUP BY ? HAVING ? WINDOW `窗` AS (PARTITION BY ?)"
			p := parser.New()
			p.EnableWindowFunc(true)
			node, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			before := restoreStmt(t, node)
			if _, err := p.ParseOneStmt("SELECT ? FROM"); err == nil {
				t.Fatal("accepted incomplete FROM")
			}
			recovered, err := p.ParseOneStmt("SELECT ?")
			if err != nil {
				t.Fatal(err)
			}
			if recovered.(*dialectast.SelectStmt).Fields.Items[0].Expr.(*dialectast.ParamMarkerExpr).Index != 0 {
				t.Fatal("parameter state was not reset")
			}
			stmt := node.(*dialectast.SelectStmt)
			if (stmt.From != nil) != tc.hasFrom || stmt.Where == nil || stmt.GroupBy == nil || stmt.Having == nil || len(stmt.WindowSpecs) != 1 {
				t.Fatalf("select core=%#v", stmt)
			}
			if tc.from != "" && stmt.Fields.Items[0].Text() != "? + 1" {
				t.Fatalf("field text=%q", stmt.Fields.Items[0].Text())
			}
			if raw, err := stmt.Span().Slice(sql); err != nil || raw != sql {
				t.Fatalf("query raw=%q error=%v", raw, err)
			}
			if got := restoreStmt(t, node); got != before {
				t.Fatalf("retained query changed: %q, want %q", got, before)
			}
		})
	}
}

func TestQueryIntoConstructionAndReuse(t *testing.T) {
	for _, tc := range []struct {
		name, into string
		kind       dialectast.SelectIntoType
	}{
		{"variables", "INTO @a, v", dialectast.SelectIntoVarList},
		{"outfile", "INTO OUTFILE '文' CHARACTER SET utf8mb4 FIELDS TERMINATED BY ',' LINES TERMINATED BY '|'", dialectast.SelectIntoOutfile},
		{"dumpfile", "INTO DUMPFILE '文'", dialectast.SelectIntoDumpfile},
	} {
		for _, head := range []bool{true, false} {
			name := tc.name + " tail"
			if head {
				name = tc.name + " head"
			}
			t.Run(name, func(t *testing.T) {
				sql := "SELECT ? FROM `名` " + tc.into
				if head {
					sql = "SELECT ? " + tc.into + " FROM `名`"
				}
				p := parser.New()
				node, err := p.ParseOneStmt(sql)
				if err != nil {
					t.Fatal(err)
				}
				before := restoreStmt(t, node)
				if _, err := p.ParseOneStmt("SELECT ? INTO"); err == nil {
					t.Fatal("accepted incomplete INTO")
				}
				if _, err := p.ParseOneStmt("SELECT ?"); err != nil {
					t.Fatal(err)
				}
				into := node.(*dialectast.SelectStmt).Into
				if into.Tp != tc.kind || into.BeforeFrom != head {
					t.Fatalf("into=%#v", into)
				}
				if raw, err := into.Span().Slice(sql); err != nil || raw != tc.into {
					t.Fatalf("into raw=%q, want %q, error=%v", raw, tc.into, err)
				}
				if tc.kind == dialectast.SelectIntoVarList {
					if len(into.Targets) != 2 || into.Targets[0].Kind != dialectast.VariableTargetUser || into.Targets[1].Kind != dialectast.VariableTargetLocal {
						t.Fatalf("targets=%#v", into.Targets)
					}
				} else if into.FileName != "文" {
					t.Fatalf("filename=%q", into.FileName)
				}
				if tc.kind == dialectast.SelectIntoOutfile && (into.Charset != "utf8mb4" || into.Fields.Terminated != "," || into.Lines.Terminated != "|") {
					t.Fatalf("outfile=%#v", into)
				}
				if got := restoreStmt(t, node); got != before {
					t.Fatalf("retained INTO changed: %q, want %q", got, before)
				}
			})
		}
	}
}

func TestQueryHeadOptionsTableAndAnalyse(t *testing.T) {
	t.Run("options", func(t *testing.T) {
		stmt := mustParseOne(t, "SELECT /*+ MAX_EXECUTION_TIME(7) */ HIGH_PRIORITY SQL_NO_CACHE SQL_SMALL_RESULT DISTINCT ? FROM `名`").(*dialectast.SelectStmt)
		if !stmt.Distinct || stmt.Priority != mysql.HighPriority || stmt.SQLCache || !stmt.SQLSmallResult || len(stmt.TableHints) != 1 {
			t.Fatalf("select options=%#v", stmt)
		}
		if hint := stmt.TableHints[0]; hint.Kind != dialectast.OptimizerHintMaxExecutionTime || hint.MaxExecutionTime != 7 {
			t.Fatalf("hint=%#v", hint)
		}
	})
	t.Run("table", func(t *testing.T) {
		const sql = "TABLE `名`"
		stmt := mustParseOne(t, sql).(*dialectast.TableStmt)
		if stmt.Table.TableRefCore().Name.Parts[0].Name != "名" {
			t.Fatalf("table=%#v", stmt.Table)
		}
		if raw, err := stmt.Span().Slice(sql); err != nil || raw != sql {
			t.Fatalf("table raw=%q error=%v", raw, err)
		}
	})
	t.Run("analyse", func(t *testing.T) {
		const sql = "SELECT ? FROM `名` PROCEDURE ANALYSE(?, ?)"
		stmt := mustParseOne(t, sql).(*dialectast.SelectStmt)
		if len(stmt.ProcedureAnalyse.Args) != 2 || stmt.ProcedureAnalyse.Args[0].(*dialectast.ParamMarkerExpr).Index != 1 || stmt.ProcedureAnalyse.Args[1].(*dialectast.ParamMarkerExpr).Index != 2 {
			t.Fatalf("analyse=%#v", stmt.ProcedureAnalyse)
		}
		if raw, err := stmt.ProcedureAnalyse.Span().Slice(sql); err != nil || raw != "PROCEDURE ANALYSE(?, ?)" {
			t.Fatalf("analyse raw=%q error=%v", raw, err)
		}
	})
}

func TestParseSharedQueryCore(t *testing.T) {
	const query = `WITH q AS (SELECT id FROM source) SELECT t.id, q.id FROM target AS t JOIN q ON t.id = q.id WHERE t.id > 0 GROUP BY t.id, q.id HAVING COUNT(*) > 0 ORDER BY t.id LIMIT 3`
	node := mustParseOne(t, query)
	stmt, ok := node.(*dialectast.SelectStmt)
	if !ok {
		t.Fatalf("statement type = %T, want *dialectast.SelectStmt", node)
	}
	if stmt.Fields == nil || len(stmt.Fields.Items) != 2 || stmt.From == nil || stmt.Where == nil || stmt.GroupBy == nil || stmt.Having == nil || stmt.OrderBy == nil || stmt.Limit == nil {
		t.Fatalf("shared select core is incomplete: %#v", stmt.BaseSelectStmt)
	}
	groupBy := stmt.GroupBy.GroupByClauseCore()
	if groupBy == nil || len(groupBy.Items) != 2 {
		t.Fatalf("shared GROUP BY core = %#v", groupBy)
	}

	from := stmt.From.FromClauseCore()
	if from == nil {
		t.Fatal("shared FROM core is nil")
	}
	join, ok := from.Table.(pkast.JoinExprNode)
	if !ok || join.JoinExprCore() == nil {
		t.Fatalf("FROM relation = %T, want shared JoinExprNode", from.Table)
	}
	joinCore := join.JoinExprCore()
	if joinCore.Type != pkast.JoinTypeInner || joinCore.On == nil {
		t.Fatalf("shared JOIN core = %#v", joinCore)
	}

	if stmt.With == nil {
		t.Fatalf("shared WITH core = %#v", stmt.With)
	}
	with := stmt.With.WithClauseCore()
	if with == nil || len(with.CTEs) != 1 {
		t.Fatalf("shared WITH core = %#v", with)
	}
	cte := with.CTEs[0].CTECore()
	if cte == nil || cte.Name.Name != "q" || cte.Query == nil {
		t.Fatalf("shared CTE core = %#v", cte)
	}
}

func TestParseCommonSelectSemanticFixture(t *testing.T) {
	node := mustParseOne(t, "SELECT a FROM t WHERE a = 1 ORDER BY a LIMIT 2")
	stmt, ok := node.(*dialectast.SelectStmt)
	if !ok {
		t.Fatalf("statement type = %T, want *dialectast.SelectStmt", node)
	}
	if stmt.Fields == nil || len(stmt.Fields.Items) != 1 || stmt.From == nil || stmt.Where == nil || stmt.OrderBy == nil || stmt.Limit == nil {
		t.Fatalf("common SELECT clauses were not preserved: %#v", stmt.BaseSelectStmt)
	}
	restored := restoreStmt(t, stmt)
	reparsed, ok := mustParseOne(t, restored).(*dialectast.SelectStmt)
	if !ok || reparsed.Fields == nil || len(reparsed.Fields.Items) != 1 || reparsed.Where == nil || reparsed.OrderBy == nil || reparsed.Limit == nil {
		t.Fatalf("common SELECT semantics changed after Restore: %q (%T)", restored, reparsed)
	}
}

func TestParseSharedColumnRefCore(t *testing.T) {
	for _, tc := range []struct {
		name string
		ref  string
		want []string
	}{
		{name: "single", ref: "`Simple`", want: []string{"Simple"}},
		{name: "qualified", ref: "`db.dot`.`T`.`C`", want: []string{"db.dot", "T", "C"}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := "SELECT " + tc.ref + " FROM t"
			stmt := mustParseOne(t, sql).(*dialectast.SelectStmt)
			expr := stmt.Fields.Items[0].Expr
			ref, ok := expr.(pkast.ColumnRefNode)
			if !ok {
				t.Fatalf("column expression = %T, want shared ColumnRefNode", expr)
			}
			name := ref.ColumnRefCore().Name
			if !name.Span.Within(len(sql)) || sql[name.Span.Start:name.Span.End] != tc.ref || expr.Span() != name.Span {
				t.Fatalf("column span = %#v, name span = %#v, want extent of %s", expr.Span(), name.Span, tc.ref)
			}
			if len(name.Parts) != len(tc.want) {
				t.Fatalf("name parts = %#v, want %v", name.Parts, tc.want)
			}
			for i, part := range name.Parts {
				raw := "`" + tc.want[i] + "`"
				if part.Name != tc.want[i] || part.Raw != raw || part.Quote != lex.QuoteBacktick ||
					!part.Span.Within(len(sql)) || sql[part.Span.Start:part.Span.End] != raw {
					t.Fatalf("name part %d = %#v, want %s at its original span", i, part, raw)
				}
			}
		})
	}
	if _, err := parser.New().ParseOneStmt("SELECT t."); err == nil {
		t.Fatal("accepted a dangling column qualifier")
	}
}

func TestParseSharedSetOperationCore(t *testing.T) {
	for _, tc := range []struct {
		name               string
		sql                string
		operator           pkast.SetOperationType
		rightOperator      pkast.SetOperationType
		rightParenthesized bool
	}{
		{
			name:          "intersect precedence",
			sql:           "SELECT 1 UNION SELECT 2 INTERSECT SELECT 3",
			operator:      pkast.SetOperationUnion,
			rightOperator: pkast.SetOperationIntersect,
		},
		{
			name:               "parenthesized right operand",
			sql:                "SELECT 1 UNION (SELECT 2 INTERSECT SELECT 3)",
			operator:           pkast.SetOperationUnion,
			rightOperator:      pkast.SetOperationIntersect,
			rightParenthesized: true,
		},
		{
			name:     "values operands",
			sql:      "VALUES (1) UNION VALUES (2)",
			operator: pkast.SetOperationUnion,
		},
	} {
		t.Run(tc.name, func(t *testing.T) {
			node := mustParseOne(t, tc.sql)
			setOperation, ok := node.(pkast.SetOperationNode)
			if !ok || setOperation.SetOperationCore() == nil {
				t.Fatalf("query = %T, want shared SetOperationNode", node)
			}
			core := setOperation.SetOperationCore()
			if core.Operator != tc.operator || core.Left == nil || core.Right == nil {
				t.Fatalf("shared set-operation core = %#v", core)
			}
			if tc.rightOperator == pkast.SetOperationUnknown {
				return
			}
			right := core.Right
			if tc.rightParenthesized {
				wrapper, ok := right.(pkast.QueryTailNode)
				if !ok || wrapper.QueryTailStmtCore() == nil || !wrapper.QueryTailStmtCore().Parenthesized {
					t.Fatalf("right operand = %T, want shared parenthesized query wrapper", right)
				}
				right = wrapper.QueryTailStmtCore().Query
			}
			nested, ok := right.(pkast.SetOperationNode)
			if !ok || nested.SetOperationCore() == nil || nested.SetOperationCore().Operator != tc.rightOperator {
				t.Fatalf("right operand = %T, want nested %s", right, tc.rightOperator)
			}
		})
	}
}

func TestParseSharedQueryTailCore(t *testing.T) {
	stmt, ok := mustParseOne(t, "SELECT 1 ORDER BY 1 DESC LIMIT 3 OFFSET 2").(*dialectast.SelectStmt)
	if !ok {
		t.Fatal("expected *dialectast.SelectStmt")
	}
	assertSharedQueryTailCore(t, stmt.OrderBy, stmt.Limit)

	setOperation, ok := mustParseOne(t, "SELECT 1 UNION SELECT 2 ORDER BY 1 DESC LIMIT 3 OFFSET 2").(*dialectast.SetOprStmt)
	if !ok {
		t.Fatal("expected *dialectast.SetOprStmt")
	}
	assertSharedQueryTailCore(t, setOperation.Tail.OrderBy, setOperation.Tail.Limit)
}

func TestParseSharedRecursiveCTECore(t *testing.T) {
	node := mustParseOne(t, "WITH RECURSIVE c(n) AS (SELECT 1 UNION ALL SELECT n FROM c) SELECT n FROM c")
	stmt, ok := node.(*dialectast.SelectStmt)
	if !ok || stmt.With == nil {
		t.Fatalf("statement = %T, want SELECT with WITH clause", node)
	}
	with := stmt.With.WithClauseCore()
	if with == nil || !with.IsRecursive || len(with.CTEs) != 1 {
		t.Fatalf("shared WITH core = %#v", with)
	}
	cte := with.CTEs[0].CTECore()
	if cte == nil || cte.Name.Name != "c" || len(cte.Columns) != 1 || cte.Columns[0].Name != "n" {
		t.Fatalf("shared CTE core = %#v", cte)
	}
	if _, ok := cte.Query.(pkast.SetOperationNode); !ok {
		t.Fatalf("recursive CTE query = %T, want shared set operation", cte.Query)
	}
}

func TestParseSharedCTEOnSetOperation(t *testing.T) {
	node := mustParseOne(t, "WITH c AS (SELECT 1) SELECT 1 UNION SELECT 2")
	stmt, ok := node.(*dialectast.SetOprStmt)
	if !ok || stmt.With == nil {
		t.Fatalf("statement = %T, want set operation with WITH clause", node)
	}
	with := stmt.With.WithClauseCore()
	if with == nil || len(with.CTEs) != 1 || with.CTEs[0].CTECore() == nil {
		t.Fatalf("shared WITH core = %#v", with)
	}
	branch, ok := stmt.Left.(*dialectast.SelectStmt)
	if !ok {
		t.Fatalf("first set-operation branch = %T, want SELECT", stmt.Left)
	}
	if branch.With != nil {
		t.Fatal("WITH should belong to the set operation, not its first branch")
	}
}

func TestParseSharedWindowCore(t *testing.T) {
	p := parser.New()
	p.EnableWindowFunc(true)
	node, err := p.ParseOneStmt("SELECT 1 FROM t WINDOW w AS (PARTITION BY b ORDER BY c DESC ROWS BETWEEN 2 PRECEDING AND CURRENT ROW)")
	if err != nil {
		t.Fatalf("parse window query: %v", err)
	}
	stmt, ok := node.(*dialectast.SelectStmt)
	if !ok {
		t.Fatal("expected *dialectast.SelectStmt")
	}
	if len(stmt.WindowSpecs) != 1 || stmt.WindowSpecs[0].WindowSpecCore() == nil {
		t.Fatalf("window specs = %#v, want one shared window spec", stmt.WindowSpecs)
	}
	core := stmt.WindowSpecs[0].WindowSpecCore()
	if core.Name.Name != "w" || core.PartitionBy == nil || core.OrderBy == nil || core.Frame == nil {
		t.Fatalf("shared window spec core = %#v", core)
	}
	partition := core.PartitionBy.WindowPartitionClauseCore()
	if partition == nil || len(partition.Items) != 1 || partition.Items[0] == nil {
		t.Fatalf("shared window partition core = %#v", partition)
	}
	partitionItem := partition.Items[0].WindowPartitionItemCore()
	if partitionItem == nil || partitionItem.Expr == nil {
		t.Fatalf("shared window partition item = %#v", partitionItem)
	}
	order := core.OrderBy.OrderByClauseCore()
	if order == nil || len(order.Items) != 1 || order.Items[0] == nil {
		t.Fatalf("shared window order core = %#v", order)
	}
	orderItem := order.Items[0].OrderItemCore()
	if orderItem == nil || !orderItem.Desc {
		t.Fatalf("shared window order item = %#v", orderItem)
	}
	frame := core.Frame.WindowFrameClauseCore()
	if frame == nil || frame.Type != pkast.WindowFrameRows || frame.Extent.Start == nil || frame.Extent.End == nil {
		t.Fatalf("shared window frame core = %#v", frame)
	}
	start, end := frame.Extent.Start.WindowFrameBoundCore(), frame.Extent.End.WindowFrameBoundCore()
	if start == nil || end == nil || start.Type != pkast.WindowFramePreceding || start.Expr == nil || end.Type != pkast.WindowFrameCurrentRow {
		t.Fatalf("shared window frame core = %#v", frame)
	}
}

func TestParseSharedInsertCore(t *testing.T) {
	stmt, ok := mustParseOne(t, "INSERT INTO t (a, b) VALUES (1, 2), (3, 4)").(*dialectast.InsertStmt)
	if !ok {
		t.Fatal("expected *dialectast.InsertStmt")
	}
	if stmt.Table == nil || stmt.Table.TableRefCore() == nil || len(stmt.Columns) != 2 || len(stmt.Values) != 2 || stmt.Query != nil {
		t.Fatalf("shared INSERT values core = %#v", stmt.BaseInsertStmt)
	}
	for i, column := range stmt.Columns {
		if column == nil {
			t.Fatalf("shared INSERT column %d is nil", i)
		}
	}
	for i, row := range stmt.Values {
		if len(row) != 2 || row[0] == nil || row[1] == nil {
			t.Fatalf("shared INSERT values row %d = %#v", i, row)
		}
	}

	query, ok := mustParseOne(t, "INSERT INTO t (a) SELECT 1").(*dialectast.InsertStmt)
	if !ok || query.Table == nil || query.Table.TableRefCore() == nil || len(query.Columns) != 1 || query.Values != nil || query.Query == nil {
		t.Fatalf("shared INSERT query core = %#v", query)
	}
	if _, ok := query.Query.(*dialectast.SelectStmt); !ok || query.Columns[0] == nil {
		t.Fatalf("shared INSERT query source/column = %T / %#v", query.Query, query.Columns)
	}
}

func TestParseSharedAssignmentCore(t *testing.T) {
	stmt, ok := mustParseOne(t, "UPDATE t SET a = 1, b = a + 1").(*dialectast.UpdateStmt)
	if !ok {
		t.Fatal("expected *dialectast.UpdateStmt")
	}
	if len(stmt.Assignments) != 2 {
		t.Fatalf("statement = %T, assignments = %d, want UPDATE with two assignments", stmt, len(stmt.Assignments))
	}
	for i, assignment := range stmt.Assignments {
		shared := assignment
		if shared == nil || shared.Target == nil || shared.Expr == nil {
			t.Fatalf("shared assignment %d = %#v", i, shared)
		}
	}
}

func TestParseSharedReturningCore(t *testing.T) {
	insert, ok := mustParseOne(t, "INSERT INTO t (a, b) VALUES (1, 2) RETURNING a, b").(*dialectast.InsertStmt)
	if !ok {
		t.Fatal("expected *dialectast.InsertStmt")
	}
	assertSharedReturningCore(t, insert.Returning)

	update, ok := mustParseOne(t, "UPDATE t SET a = 1 WHERE b = 2 RETURNING a, b").(*dialectast.UpdateStmt)
	if !ok {
		t.Fatal("expected *dialectast.UpdateStmt")
	}
	assertSharedReturningCore(t, update.Returning)

	deleteStmt, ok := mustParseOne(t, "DELETE FROM t WHERE a = 1 RETURNING a, b").(*dialectast.DeleteStmt)
	if !ok {
		t.Fatal("expected *dialectast.DeleteStmt")
	}
	assertSharedReturningCore(t, deleteStmt.Returning)
}

func TestParseSharedUpdateCore(t *testing.T) {
	stmt, ok := mustParseOne(t, "WITH q AS (SELECT 1 AS id) UPDATE t SET a = (SELECT id FROM q) WHERE b = 2").(*dialectast.UpdateStmt)
	if !ok {
		t.Fatal("expected *dialectast.UpdateStmt")
	}
	if stmt.Table == nil || stmt.Where == nil || len(stmt.Assignments) != 1 {
		t.Fatalf("shared UPDATE core = %#v", stmt.BaseUpdateStmt)
	}
	table, ok := stmt.Table.(pkast.TableSourceNode)
	if !ok || table.TableSourceCore() == nil || table.TableSourceCore().Source == nil {
		t.Fatalf("shared UPDATE target = %T, want populated TableSourceNode", stmt.Table)
	}
	if assignment := stmt.Assignments[0]; assignment == nil || assignment.Target == nil || assignment.Expr == nil {
		t.Fatalf("shared UPDATE assignment = %#v", stmt.Assignments[0])
	}
	if stmt.With == nil {
		t.Fatal("shared UPDATE WITH clause is nil")
	}
	with := stmt.With.WithClauseCore()
	if with == nil || len(with.CTEs) != 1 || with.CTEs[0].CTECore() == nil || with.CTEs[0].CTECore().Query == nil {
		t.Fatalf("shared UPDATE WITH core = %#v", with)
	}
}

func TestParseSharedDeleteCore(t *testing.T) {
	stmt, ok := mustParseOne(t, "WITH q AS (SELECT 1 AS id) DELETE FROM t WHERE id IN (SELECT id FROM q)").(*dialectast.DeleteStmt)
	if !ok {
		t.Fatal("expected *dialectast.DeleteStmt")
	}
	if stmt.Table == nil || stmt.Where == nil || stmt.Using != nil {
		t.Fatalf("shared DELETE core = %#v", stmt.BaseDeleteStmt)
	}
	table, ok := stmt.Table.(pkast.TableSourceNode)
	if !ok || table.TableSourceCore() == nil || table.TableSourceCore().Source == nil {
		t.Fatalf("shared DELETE target = %T, want populated TableSourceNode", stmt.Table)
	}
	if stmt.With == nil {
		t.Fatal("shared DELETE WITH clause is nil")
	}
	with := stmt.With.WithClauseCore()
	if with == nil || len(with.CTEs) != 1 || with.CTEs[0].CTECore() == nil || with.CTEs[0].CTECore().Query == nil {
		t.Fatalf("shared DELETE WITH core = %#v", with)
	}
}

func TestLimitCommaKeepsOffsetAndCountOrder(t *testing.T) {
	stmt := mustParseOne(t, "SELECT 1 LIMIT 2, 3")
	if got, want := restoreStmt(t, stmt), "SELECT 1 LIMIT 2,3"; got != want {
		t.Fatalf("restored LIMIT = %q, want %q", got, want)
	}
}

func assertSharedReturningCore(t *testing.T, fields *pkast.FieldList) {
	t.Helper()
	if fields == nil || len(fields.Items) != 2 {
		t.Fatalf("shared RETURNING fields = %#v, want two items", fields)
	}
	for i, item := range fields.Items {
		if item == nil || item.Expr == nil {
			t.Fatalf("shared RETURNING item %d = %#v", i, item)
		}
	}
}

func assertSharedQueryTailCore(t *testing.T, orderBy pkast.OrderByClauseNode, limit pkast.LimitNode) {
	t.Helper()
	if orderBy == nil || orderBy.OrderByClauseCore() == nil {
		t.Fatal("shared ORDER BY core is nil")
	}
	items := orderBy.OrderByClauseCore().Items
	if len(items) != 1 {
		t.Fatalf("shared ORDER BY item count = %d, want 1", len(items))
	}
	item := items[0].OrderItemCore()
	if item == nil || !item.Desc {
		t.Fatalf("shared ORDER BY item core = %#v", item)
	}
	if limit == nil || limit.LimitCore() == nil || limit.LimitCore().Count == nil || limit.LimitCore().Offset == nil {
		t.Fatalf("shared LIMIT core = %#v", limit)
	}
}
