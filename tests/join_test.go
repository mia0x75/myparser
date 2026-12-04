package parser_test

import (
	"strings"
	"testing"

	"github.com/mia0x75/myparser/ast"
	"github.com/mia0x75/myparser/parser"
	pkast "github.com/mia0x75/parserkit/ast"
	"github.com/mia0x75/parserkit/lex"
	"github.com/mia0x75/parserkit/loc"
)

func TestJoinConstructionAndReuse(t *testing.T) {
	for _, tc := range []struct {
		name, from string
		kind       pkast.JoinType
		on, using  bool
		natural    bool
		straight   bool
	}{
		{name: "single", from: "`表`", kind: pkast.JoinTypeUnknown},
		{name: "comma", from: "`表`,b", kind: pkast.JoinTypeInner},
		{name: "cross", from: "`表` CROSS JOIN b", kind: pkast.JoinTypeInner},
		{name: "inner on", from: "`表` JOIN b ON ?=?", kind: pkast.JoinTypeInner, on: true},
		{name: "inner using", from: "`表` JOIN b USING (`列.点`)", kind: pkast.JoinTypeInner, using: true},
		{name: "left on", from: "`表` LEFT OUTER JOIN b ON ?=?", kind: pkast.JoinTypeLeft, on: true},
		{name: "right using", from: "`表` RIGHT JOIN b USING (`列.点`)", kind: pkast.JoinTypeRight, using: true},
		{name: "natural", from: "`表` NATURAL JOIN b", kind: pkast.JoinTypeInner, natural: true},
		{name: "natural inner", from: "`表` NATURAL INNER JOIN b", kind: pkast.JoinTypeInner, natural: true},
		{name: "natural left", from: "`表` NATURAL LEFT JOIN b", kind: pkast.JoinTypeLeft, natural: true},
		{name: "straight", from: "`表` STRAIGHT_JOIN b", kind: pkast.JoinTypeInner, straight: true},
		{name: "straight on", from: "`表` STRAIGHT_JOIN b ON ?=?", kind: pkast.JoinTypeInner, on: true, straight: true},
		{name: "straight using", from: "`表` STRAIGHT_JOIN b USING (`列.点`)", kind: pkast.JoinTypeInner, using: true, straight: true},
		{name: "grouped right", from: "`表` JOIN (b LEFT JOIN c ON ?=?)", kind: pkast.JoinTypeInner},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := "SELECT ? FROM " + tc.from + " WHERE ?"
			p := parser.New()
			node, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			before := restoreStmt(t, node)
			if _, err := p.ParseOneStmt("SELECT ? FROM t JOIN"); err == nil {
				t.Fatal("accepted join without right operand")
			}
			recovered, err := p.ParseOneStmt("SELECT ?")
			if err != nil {
				t.Fatal(err)
			}
			if recovered.(*ast.SelectStmt).Fields.Items[0].Expr.(*ast.ParamMarkerExpr).Index != 0 {
				t.Fatal("parameter state was not reset")
			}
			join := node.(*ast.SelectStmt).From.FromClauseCore().Table.(*ast.JoinExpr)
			if join.Type != tc.kind || join.Natural != tc.natural || join.StraightJoin != tc.straight || (join.On != nil) != tc.on {
				t.Fatalf("join=%#v", join)
			}
			if raw, err := join.Span().Slice(sql); err != nil || raw != tc.from {
				t.Fatalf("join raw=%q, want %q, error=%v", raw, tc.from, err)
			}
			if (join.Right == nil) != (tc.name == "single") || (len(join.Using) == 1) != tc.using {
				t.Fatalf("join operands/USING=%#v", join)
			}
			if tc.using {
				id := join.Using[0].Parts[0]
				if len(join.Using[0].Parts) != 1 || id.Name != "列.点" || id.Raw != "`列.点`" || id.Quote != lex.QuoteBacktick {
					t.Fatalf("using identifier=%#v", id)
				}
				if raw, err := id.Span.Slice(sql); err != nil || raw != "`列.点`" {
					t.Fatalf("using raw=%q error=%v", raw, err)
				}
			}
			if tc.on {
				on := join.On.(*ast.BinaryOperationExpr)
				if on.Left.(*ast.ParamMarkerExpr).Index != 1 || on.Right.(*ast.ParamMarkerExpr).Index != 2 {
					t.Fatal("lost ON parameter order")
				}
			}
			if got := restoreStmt(t, node); got != before {
				t.Fatalf("retained join changed: %q, want %q", got, before)
			}
		})
	}
}

func TestJoinSyntaxSpans(t *testing.T) {
	t.Parallel()
	for _, tc := range []struct {
		name, from, left, right string
		kind                    pkast.JoinType
	}{
		{"single", "`表`", "", "", pkast.JoinTypeUnknown},
		{"comma", "`表`,b", "`表`", "", pkast.JoinTypeInner},
		{"insert at left leaf", "`表` JOIN b LEFT JOIN c ON ?=?", "`表` JOIN b", "", pkast.JoinTypeLeft},
		{"explicit parentheses", "`表` JOIN ((b LEFT JOIN c ON ?=?))", "", "((b LEFT JOIN c ON ?=?))", pkast.JoinTypeInner},
		{"natural", "`表` NATURAL JOIN b", "", "", pkast.JoinTypeInner},
		{"straight", "`表` STRAIGHT_JOIN b ON ?=?", "", "", pkast.JoinTypeInner},
	} {
		t.Run(tc.name, func(t *testing.T) {
			const prefix = "SELECT * FROM "
			sql := prefix + tc.from + " WHERE 1"
			stmt, err := parser.New().ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			n := stmt.(*ast.SelectStmt).From.FromClauseCore().Table.(*ast.JoinExpr)
			if n.Type != tc.kind || n.Span() != joinSpan(len(prefix), len(tc.from)) {
				t.Fatalf("root type/span = %d %v, want %d over %q", n.Type, n.Span(), tc.kind, tc.from)
			}
			for _, child := range []struct {
				n    ast.ResultSetNode
				text string
			}{{n.Left, tc.left}, {n.Right, tc.right}} {
				if child.text == "" {
					continue
				}
				joined, ok := child.n.(*ast.JoinExpr)
				start := strings.Index(sql, child.text)
				if !ok || joined.Span() != joinSpan(start, len(child.text)) {
					t.Fatalf("child %T does not cover %q", child.n, child.text)
				}
			}
		})
	}
}

func TestJoinSyntaxNamesAndOnLifetime(t *testing.T) {
	t.Parallel()
	const sql = "SELECT * FROM (`库.点`.`表` AS `别` JOIN b USING (`列.点`)) LEFT JOIN c ON ?=?"
	p := parser.New()
	stmt, err := p.ParseOneStmt(sql)
	if err != nil {
		t.Fatal(err)
	}
	root := stmt.(*ast.SelectStmt).From.FromClauseCore().Table.(*ast.JoinExpr)
	inner := root.Left.(*ast.JoinExpr)
	table := inner.Left.(*ast.TableSource)
	check := func() {
		t.Helper()
		if table.Alias.Raw != "`别`" || len(table.Source.(*ast.TableName).Name.Parts) != 2 || len(inner.Using) != 1 || len(inner.Using[0].Parts) != 1 {
			t.Fatal("lost alias or name segments")
		}
		id := inner.Using[0].Parts[0]
		start := strings.Index(sql, "`列.点`")
		if id.Name != "列.点" || id.Raw != "`列.点`" || id.Quote != lex.QuoteBacktick || id.Span != joinSpan(start, len(id.Raw)) {
			t.Fatalf("using identifier = %+v", id)
		}
		on := root.On.(*ast.BinaryOperationExpr)
		for i, p := range []*ast.ParamMarkerExpr{on.Left.(*ast.ParamMarkerExpr), on.Right.(*ast.ParamMarkerExpr)} {
			start := strings.Index(sql, "?") + 2*i
			if p.Index != i || p.Span() != joinSpan(start, 1) {
				t.Fatalf("ON parameter %d = index %d span %v", i, p.Index, p.Span())
			}
		}
	}
	check()
	if _, err := p.ParseOneStmt("SELECT ? FROM x JOIN (y JOIN z ON ?=?)"); err != nil {
		t.Fatal(err)
	}
	check()
}

func joinSpan(start, length int) loc.Span {
	return loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + length)}
}

func TestJoinSharedCore(t *testing.T) {
	for _, tc := range []struct {
		name       string
		sql        string
		joinType   pkast.JoinType
		on         bool
		using      int
		natural    bool
		leftAlias  string
		rightAlias string
	}{
		{name: "right on", sql: `SELECT * FROM t AS l RIGHT JOIN u AS r ON l.id = r.id`, joinType: pkast.JoinTypeRight, on: true, leftAlias: "l", rightAlias: "r"},
		{name: "left using", sql: `SELECT * FROM t AS l LEFT JOIN u AS r USING (id)`, joinType: pkast.JoinTypeLeft, using: 1, leftAlias: "l", rightAlias: "r"},
		{name: "natural", sql: `SELECT * FROM t NATURAL JOIN u`, joinType: pkast.JoinTypeInner, natural: true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			node := mustParseOne(t, tc.sql)
			stmt, ok := node.(*ast.SelectStmt)
			if !ok {
				t.Fatalf("statement type = %T, want *ast.SelectStmt", node)
			}
			if stmt.From == nil {
				t.Fatal("shared FROM clause is nil")
			}
			from := stmt.From.FromClauseCore()
			if from == nil {
				t.Fatal("shared FROM core is nil")
			}
			join, ok := from.Table.(pkast.JoinExprNode)
			if !ok || join.JoinExprCore() == nil {
				t.Fatalf("FROM = %T, want shared JoinExprNode", from.Table)
			}
			core := join.JoinExprCore()
			if core.Type != tc.joinType || core.Natural != tc.natural || (core.On != nil) != tc.on || len(core.Using) != tc.using {
				t.Fatalf("shared JOIN core = %#v", core)
			}
			for _, side := range []struct {
				name, alias string
				node        pkast.ResultSetNode
			}{{"left", tc.leftAlias, core.Left}, {"right", tc.rightAlias, core.Right}} {
				source, ok := side.node.(pkast.TableSourceNode)
				if !ok || source.TableSourceCore() == nil {
					t.Fatalf("%s source = %T, want shared TableSourceNode", side.name, side.node)
				}
				if got := source.TableSourceCore().Alias.Name; got != side.alias {
					t.Fatalf("%s alias = %q, want %q", side.name, got, side.alias)
				}
			}
		})
	}
}
