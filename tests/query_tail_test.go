package parser_test

import (
	"reflect"
	"strings"
	"testing"

	"github.com/mia0x75/myparser/ast"
	"github.com/mia0x75/myparser/format"
	"github.com/mia0x75/myparser/parser"
)

func TestJoinChainAndParenTailRoundTrip(t *testing.T) {
	sources := []string{
		// Nested ON join chains.
		"EXPLAIN EXTENDED\nSELECT /*+ JOIN_ORDER(alias11, alias8) */ 1\nFROM t4 AS alias4\n  LEFT JOIN t5 AS alias5 JOIN t6 AS alias6 ON alias5.f2 = alias6.f1\n  LEFT JOIN t7 AS alias7 JOIN t2 AS alias8 ON alias7.f1 = alias8.f1\n    ON alias5.f1 = alias8.f2 ON alias4.f2 = alias6.f1\n  JOIN t10 AS alias10 JOIN t11 AS alias11 ON alias10.f1 = alias11.f1\n    ON alias4.f2 = alias11.f2",
		"EXPLAIN EXTENDED\nSELECT /*+ JOIN_ORDER(alias11, alias10, alias8, alias7) */ 1\nFROM t4 AS alias4\n  LEFT JOIN t5 AS alias5 JOIN t6 AS alias6 ON alias5.f2 = alias6.f1\n  LEFT JOIN t7 AS alias7 JOIN t2 AS alias8 ON alias7.f1 = alias8.f1\n    ON alias5.f1 = alias8.f2 ON alias4.f2 = alias6.f1\n  JOIN t10 AS alias10 JOIN t11 AS alias11 ON alias10.f1 = alias11.f1\n    ON alias4.f2 = alias11.f2",
		"EXPLAIN EXTENDED SELECT /*+ JOIN_ORDER(alias8, alias6) */ 1\nFROM t1 AS alias1\n  LEFT JOIN t7 alias7\n    JOIN t2 AS alias2\n      LEFT JOIN t3 AS alias3 JOIN t4 AS alias4 ON alias4.f2 = alias3.f1\n      ON alias4.f1 =  alias2.f1\n    ON alias2.f2 = alias7.f1\n    JOIN t10 AS alias5\n      LEFT JOIN t6 AS alias6 JOIN t2 AS alias8 ON alias6.f1 = alias8.f2\n      ON alias6.f1 =  alias5.f1\n    ON alias5.f3 = alias7.f1\n  ON alias1.f2 = alias7.f1",
		"EXPLAIN\nSELECT /*+ JOIN_ORDER(alias11, alias8) */ 1\nFROM t4 AS alias4\n  LEFT JOIN t5 AS alias5 JOIN t6 AS alias6 ON alias5.f2 = alias6.f1\n  LEFT JOIN t7 AS alias7 JOIN t2 AS alias8 ON alias7.f1 = alias8.f1\n    ON alias5.f1 = alias8.f2 ON alias4.f2 = alias6.f1\n  JOIN t10 AS alias10 JOIN t11 AS alias11 ON alias10.f1 = alias11.f1\n    ON alias4.f2 = alias11.f2",
		"EXPLAIN\nSELECT /*+ JOIN_ORDER(alias11, alias10, alias8, alias7) */ 1\nFROM t4 AS alias4\n  LEFT JOIN t5 AS alias5 JOIN t6 AS alias6 ON alias5.f2 = alias6.f1\n  LEFT JOIN t7 AS alias7 JOIN t2 AS alias8 ON alias7.f1 = alias8.f1\n    ON alias5.f1 = alias8.f2 ON alias4.f2 = alias6.f1\n  JOIN t10 AS alias10 JOIN t11 AS alias11 ON alias10.f1 = alias11.f1\n    ON alias4.f2 = alias11.f2",
		"EXPLAIN SELECT /*+ JOIN_ORDER(alias8, alias6) */ 1\nFROM t1 AS alias1\n  LEFT JOIN t7 alias7\n    JOIN t2 AS alias2\n      LEFT JOIN t3 AS alias3 JOIN t4 AS alias4 ON alias4.f2 = alias3.f1\n      ON alias4.f1 =  alias2.f1\n    ON alias2.f2 = alias7.f1\n    JOIN t10 AS alias5\n      LEFT JOIN t6 AS alias6 JOIN t2 AS alias8 ON alias6.f1 = alias8.f2\n      ON alias6.f1 =  alias5.f1\n    ON alias5.f3 = alias7.f1\n  ON alias1.f2 = alias7.f1",
		"EXPLAIN SELECT * FROM t1 JOIN t2 JOIN t3 ON t2.b = t3.c ON t1.a = t2.b",
		"EXPLAIN SELECT * FROM t1 JOIN t2 JOIN t3 JOIN t4 ON t3.c = t4.d ON t2.b = t3.c",
		"EXPLAIN SELECT * FROM t1 JOIN t2 JOIN t3 JOIN t4 ON t3.c = t4.d ON t1.a = t2.b",
		// Parenthesized and UNION query tails.
		"(select * from t1) for update",
		"(select * from t1) union (select * from t1) for update",
		"SELECT 1 UNION SELECT 1 FROM DUAL INTO @var FOR UPDATE",
		"(SELECT 1 UNION SELECT 1 FROM DUAL INTO @var FOR UPDATE)",
		"SELECT 1 UNION SELECT 1 UNION SELECT 1 FROM DUAL INTO @var FOR UPDATE",
		"(SELECT 1 UNION SELECT 1 UNION SELECT 1 FROM DUAL INTO @var FOR UPDATE)",
		"(SELECT 1) LIMIT 1 INTO @var",
		"(SELECT 2 AS c) ORDER BY c INTO @var",
		"(SELECT 3 AS c) ORDER BY c LIMIT 1 INTO @var",
		"(SELECT 4) INTO @var",
	}
	parser := parser.New()
	for _, src := range sources {
		t.Run(src, func(t *testing.T) {
			stmt, err := parser.ParseOneStmt(src)
			if err != nil {
				t.Fatalf("parse %q: %v", src, err)
			}
			var sb strings.Builder
			if err := stmt.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &sb)); err != nil {
				t.Fatalf("restore %q: %v", src, err)
			}
			restored := sb.String()
			again, err := parser.ParseOneStmt(restored)
			if err != nil {
				t.Fatalf("reparse %q: %v", restored, err)
			}
			cleanNodeText(stmt)
			cleanNodeText(again)
			if !reflect.DeepEqual(stmt, again) {
				t.Fatalf("round trip %q -> %q changed the tree", src, restored)
			}
		})
	}
}

func TestQueryTailPreservation(t *testing.T) {
	cases := []struct{ src, restored string }{
		{"((SELECT 1) FOR UPDATE) LIMIT 1", "((SELECT 1) FOR UPDATE) LIMIT 1"},
		{"((SELECT * FROM t) FOR UPDATE OF t NOWAIT) LIMIT 1", "((SELECT * FROM `t`) FOR UPDATE OF `t` NOWAIT) LIMIT 1"},
		{"(SELECT 1) ORDER BY 1 LIMIT 2 FOR UPDATE INTO @a", "(SELECT 1) ORDER BY 1 LIMIT 2 FOR UPDATE INTO @`a`"},
		{"(SELECT 1) ORDER BY 1 LIMIT 2 INTO @a FOR UPDATE", "(SELECT 1) ORDER BY 1 LIMIT 2 FOR UPDATE INTO @`a`"},
		{"(SELECT 1) UNION (SELECT 2) ORDER BY 1 LIMIT 1 FOR UPDATE INTO @a", "(SELECT 1) UNION (SELECT 2) ORDER BY 1 LIMIT 1 FOR UPDATE INTO @`a`"},
		{"((SELECT 1) INTO @a)", "((SELECT 1) INTO @`a`)"},
		{"(SELECT 1 INTO @a) LIMIT 1", "(SELECT 1 INTO @`a`) LIMIT 1"},
	}
	for _, tc := range cases {
		t.Run(tc.src, func(t *testing.T) {
			runRestoreTest(t, tc.src, tc.restored, true)
		})
	}
	assertParseErrors(t, []string{
		"((SELECT 1) INTO @a) LIMIT 1",
		"((SELECT 1) INTO @a) INTO @b",
		"SELECT ((SELECT 1) INTO @a)",
		"SELECT * FROM ((SELECT 1) INTO @a) d",
		"WITH d AS ((SELECT 1) INTO @a) SELECT * FROM d",
		"SELECT 1 UNION ((SELECT 1) INTO @a)",
		"((SELECT 1) INTO @a) UNION SELECT 1",
	})
}

func TestSubquerySourceTextAndReuse(t *testing.T) {
	for _, tc := range []struct {
		name, expression, queryText, fieldText string
		parameters                             int
	}{
		{"select", "(SELECT ? + `列`   )", "SELECT ? + `列`   ", "? + `列`", 1},
		{"set operation", "(SELECT ? UNION SELECT ?)", "SELECT ? UNION SELECT ?", "", 2},
		{"with", "(WITH `名` AS (SELECT ?) SELECT * FROM `名`)", "WITH `名` AS (SELECT ?) SELECT * FROM `名`", "", 1},
		{"nested tail", "((SELECT ?) LIMIT ?)", "(SELECT ?) LIMIT ?", "", 2},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := "SELECT " + tc.expression
			p := parser.New()
			node, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			before := restoreStmt(t, node)
			if _, err := p.ParseOneStmt("SELECT ((SELECT ?) LIMIT"); err == nil {
				t.Fatal("accepted incomplete nested tail")
			}
			recovered, err := p.ParseOneStmt("SELECT ?")
			if err != nil {
				t.Fatal(err)
			}
			if recovered.(*ast.SelectStmt).Fields.Items[0].Expr.(*ast.ParamMarkerExpr).Index != 0 {
				t.Fatal("parameter state was not reset")
			}
			sub := node.(*ast.SelectStmt).Fields.Items[0].Expr.(*ast.SubqueryExpr)
			if raw, err := sub.Span().Slice(sql); err != nil || raw != tc.expression {
				t.Fatalf("subquery raw=%q, want %q, error=%v", raw, tc.expression, err)
			}
			if sub.Query.Text() != tc.queryText {
				t.Fatalf("query text=%q, want %q", sub.Query.Text(), tc.queryText)
			}
			if tc.fieldText != "" {
				field := sub.Query.(*ast.SelectStmt).Fields.Items[0]
				if field.Text() != tc.fieldText {
					t.Fatalf("field text=%q, want %q", field.Text(), tc.fieldText)
				}
			}
			markers := map[int]bool{}
			if _, ok := sub.Accept(syntaxVisitor{enter: func(n ast.Node) (ast.Node, bool) {
				if param, ok := n.(*ast.ParamMarkerExpr); ok {
					if raw, err := param.Span().Slice(sql); err != nil || raw != "?" || markers[param.Index] {
						t.Fatalf("parameter=%#v raw=%q error=%v", param, raw, err)
					}
					markers[param.Index] = true
				}
				return n, false
			}}); !ok || len(markers) != tc.parameters {
				t.Fatalf("visitor ok=%v parameters=%v, want %d", ok, markers, tc.parameters)
			}
			for i := range tc.parameters {
				if !markers[i] {
					t.Fatalf("missing parameter %d", i)
				}
			}
			if got := restoreStmt(t, node); got != before {
				t.Fatalf("retained subquery changed: %q, want %q", got, before)
			}
		})
	}
}

func TestParenthesizedTailPartsAndReuse(t *testing.T) {
	for _, tc := range []struct {
		name, suffix string
		order, limit bool
		parameters   int
	}{
		{"order lock into", "ORDER BY ? LIMIT ? FOR UPDATE OF `名` NOWAIT INTO @a", true, true, 3},
		{"order into lock", "ORDER BY ? LIMIT ? INTO @a FOR UPDATE OF `名` NOWAIT", true, true, 3},
		{"limit lock into", "LIMIT ? FOR UPDATE OF `名` NOWAIT INTO @a", false, true, 2},
		{"limit into lock", "LIMIT ? INTO @a FOR UPDATE OF `名` NOWAIT", false, true, 2},
		{"lock into", "FOR UPDATE OF `名` NOWAIT INTO @a", false, false, 1},
		{"into lock", "INTO @a FOR UPDATE OF `名` NOWAIT", false, false, 1},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := "(SELECT ? FROM `名`) " + tc.suffix
			p := parser.New()
			node, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			before := restoreStmt(t, node)
			if _, err := p.ParseOneStmt("(SELECT ?) LIMIT"); err == nil {
				t.Fatal("accepted incomplete tail")
			}
			if _, err := p.ParseOneStmt("SELECT ?"); err != nil {
				t.Fatal(err)
			}
			tail := node.(*ast.QueryTailStmt)
			inner, ok := tail.Query.(*ast.QueryTailStmt)
			if tail.Parenthesized || !ok || !inner.Parenthesized || (tail.Tail.OrderBy != nil) != tc.order || (tail.Tail.Limit != nil) != tc.limit || tail.Into == nil {
				t.Fatalf("tail=%#v", tail)
			}
			if tail.LockTp != ast.SelectLockForUpdate || tail.LockWaitPolicy != ast.SelectLockWaitNoWait || len(tail.LockedTables) != 1 {
				t.Fatalf("lock type=%v wait=%v tables=%v", tail.LockTp, tail.LockWaitPolicy, tail.LockedTables)
			}
			name := tail.LockedTables[0].Name.Parts[0]
			if raw, err := name.Span.Slice(sql); err != nil || raw != "`名`" || name.Name != "名" || name.Raw != raw {
				t.Fatalf("lock name=%#v raw=%q error=%v", name, raw, err)
			}
			if raw, err := tail.Span().Slice(sql); err != nil || raw != sql {
				t.Fatalf("tail raw=%q error=%v", raw, err)
			}
			markers := map[int]bool{}
			targets := 0
			if _, ok := tail.Accept(syntaxVisitor{enter: func(n ast.Node) (ast.Node, bool) {
				switch n := n.(type) {
				case *ast.ParamMarkerExpr:
					if raw, err := n.Span().Slice(sql); err != nil || raw != "?" || markers[n.Index] {
						t.Fatalf("parameter=%#v raw=%q error=%v", n, raw, err)
					}
					markers[n.Index] = true
				case *ast.VariableTarget:
					targets++
				}
				return n, false
			}}); !ok || len(markers) != tc.parameters || targets != 1 {
				t.Fatalf("visitor ok=%v parameters=%v targets=%d", ok, markers, targets)
			}
			if got := restoreStmt(t, node); got != before {
				t.Fatalf("retained tail changed: %q, want %q", got, before)
			}
		})
	}
}

func TestQueryTailVisitors(t *testing.T) {
	cases := []struct {
		src     string
		isChild func(ast.Node) bool
	}{
		{"(SELECT 1) INTO @a", func(n ast.Node) bool { _, ok := n.(*ast.VariableTarget); return ok }},
		{"((SELECT 1 FROM t) FOR UPDATE OF t NOWAIT) LIMIT 1", func(n ast.Node) bool { _, ok := n.(*ast.TableName); return ok }},
	}
	for _, tc := range cases {
		t.Run(tc.src, func(t *testing.T) {
			stmt := mustParseOne(t, tc.src)
			assertVisitorControls(t, stmt, tc.isChild)
			visited := 0
			stmt.Accept(syntaxVisitor{enter: func(n ast.Node) (ast.Node, bool) {
				if tc.isChild(n) {
					visited++
				}
				return n, false
			}})
			want := 1
			if strings.Contains(tc.src, " OF ") {
				want = 2
			}
			if visited != want {
				t.Fatalf("visited %d tail children, want %d", visited, want)
			}
		})
	}
}
