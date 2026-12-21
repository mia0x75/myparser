package parser_test

import (
	"reflect"
	"strings"
	"testing"

	dialectast "github.com/mia0x75/myparser/ast"
	"github.com/mia0x75/myparser/mysql"
	"github.com/mia0x75/myparser/opcode"
	"github.com/mia0x75/myparser/parser"
	pkast "github.com/mia0x75/parserkit/ast"
)

func TestMODSourceContract(t *testing.T) {
	type source struct{ root, left, right string }
	for _, tc := range []struct {
		name, sql, restored string
		mode                mysql.SQLMode
		roots               []source
		params              int
	}{
		{name: "simple", sql: "SELECT MOD(5,3)", restored: "SELECT 5%3", roots: []source{{"MOD(5,3)", "5", "3"}}},
		{name: "spaced", sql: "SELECT MOD (5,3)", restored: "SELECT 5%3", roots: []source{{"MOD (5,3)", "5", "3"}}},
		{name: "block comment", sql: "/*é*/ SELECT MOD /*中*/ (5,3)", restored: "SELECT 5%3", roots: []source{{"MOD /*中*/ (5,3)", "5", "3"}}},
		{name: "line comment", sql: "SELECT MOD -- source\n(5,3)", restored: "SELECT 5%3", roots: []source{{"MOD -- source\n(5,3)", "5", "3"}}},
		{name: "hash comment", sql: "SELECT MOD # source\n(5,3)", restored: "SELECT 5%3", roots: []source{{"MOD # source\n(5,3)", "5", "3"}}},
		{name: "nested", sql: "SELECT MOD(MOD(8,3),2)", restored: "SELECT 8%3%2", roots: []source{{"MOD(MOD(8,3),2)", "MOD(8,3)", "2"}, {"MOD(8,3)", "8", "3"}}},
		{name: "repeated", sql: "SELECT MOD(5,3), MOD(5,3)", restored: "SELECT 5%3,5%3", roots: []source{{"MOD(5,3)", "5", "3"}, {"MOD(5,3)", "5", "3"}}},
		{name: "enclosing addition", sql: "SELECT 1 + MOD(5,3)", restored: "SELECT 1+5%3", roots: []source{{"MOD(5,3)", "5", "3"}}},
		{name: "grouped operands", sql: "SELECT MOD((5+2),(3))", restored: "SELECT (5+2)%(3)", roots: []source{{"MOD((5+2),(3))", "(5+2)", "(3)"}}},
		{name: "parameters", sql: "SELECT MOD(?, ?)", restored: "SELECT ?%?", roots: []source{{"MOD(?, ?)", "?", "?"}}, params: 2},
		{name: "quoted mode", sql: "SELECT MOD(\"列\", ?)", restored: "SELECT `列`%?", mode: mysql.ModeANSIQuotes, roots: []source{{"MOD(\"列\", ?)", "\"列\"", "?"}}, params: 1},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parser.New()
			p.SetSQLMode(tc.mode)
			p.EnableWindowFunc(true)
			statements, warnings, err := p.ParseWithWarnings(tc.sql)
			if err != nil || len(statements) != 1 || len(warnings) != 0 {
				t.Fatalf("parse statements=%d warnings=%v error=%v", len(statements), warnings, err)
			}
			stmt := statements[0]
			var roots []*dialectast.BinaryOperationExpr
			params := 0
			if _, ok := stmt.Accept(syntaxVisitor{enter: func(node dialectast.Node) (dialectast.Node, bool) {
				if binary, ok := node.(*dialectast.BinaryOperationExpr); ok && binary.Op == pkast.Operator(opcode.Mod) {
					roots = append(roots, binary)
				}
				if parameter, ok := node.(*dialectast.ParamMarkerExpr); ok {
					if parameter.Index != params {
						t.Errorf("parameter index=%d want=%d", parameter.Index, params)
					}
					params++
				}
				return node, false
			}}); !ok || len(roots) != len(tc.roots) || params != tc.params {
				t.Fatalf("traversal ok=%v roots=%d/%d params=%d/%d", ok, len(roots), len(tc.roots), params, tc.params)
			}
			searchFrom := 0
			for i, root := range roots {
				start := strings.Index(tc.sql[searchFrom:], tc.roots[i].root) + searchFrom
				span := root.Span()
				if raw, err := span.Slice(tc.sql); err != nil || raw != tc.roots[i].root || int(span.Start) != start || int(span.End) != start+len(tc.roots[i].root) {
					t.Errorf("MOD root[%d] span=%v raw=%q want=[%d,%d) %q error=%v", i, span, raw, start, start+len(tc.roots[i].root), tc.roots[i].root, err)
				}
				searchFrom = start + 1
				for j, child := range []dialectast.ExprNode{root.Left, root.Right} {
					if child == nil {
						t.Fatal("MOD lost an operand")
					}
					if inner, ok := child.(*dialectast.BinaryOperationExpr); ok && inner.Op == pkast.Operator(opcode.Mod) {
						continue
					}
					want := []string{tc.roots[i].left, tc.roots[i].right}[j]
					if raw, err := child.Span().Slice(tc.sql); err != nil || raw != want {
						t.Fatalf("MOD[%d] child[%d]=%q want=%q error=%v", i, j, raw, want, err)
					}
				}
				left, right := root.Left, root.Right
				replacement := *root
				visited, ok := root.Accept(syntaxVisitor{enter: func(node dialectast.Node) (dialectast.Node, bool) {
					if node == root {
						return &replacement, false
					}
					return node, false
				}})
				if !ok || visited != &replacement || replacement.Left != left || replacement.Right != right {
					t.Fatal("MOD owner Visitor replacement or child identity changed")
				}
				assertVisitorControls(t, root, func(node dialectast.Node) bool { return node == left || node == right })
			}
			if got := restoreStmt(t, stmt); got != tc.restored {
				t.Fatalf("Restore=%q want=%q", got, tc.restored)
			}
			t.Logf("mod-contract restore %q => %q", tc.sql, tc.restored)
			if _, err := p.ParseOneStmt("SELECT MOD(1,"); err == nil {
				t.Fatal("accepted incomplete MOD")
			} else {
				t.Logf("mod-contract error %q", err.Error())
			}
			if _, err := p.ParseOneStmt("SELECT MOD(2,1)"); err != nil {
				t.Fatal(err)
			}
			if got := restoreStmt(t, stmt); got != tc.restored {
				t.Fatalf("parser reuse changed retained MOD: %q", got)
			}
		})
	}
}

func TestParseMySQLUnknownNullCompatibility(t *testing.T) {
	const sql = "SELECT a IS UNKNOWN, a IS NOT UNKNOWN"
	stmt := mustParseOne(t, sql).(*dialectast.SelectStmt)
	for i, not := range []bool{false, true} {
		expr, ok := stmt.Fields.Items[i].Expr.(*dialectast.IsNullExpr)
		if !ok || expr.Not != not {
			t.Fatalf("unknown predicate %d = %#v", i, stmt.Fields.Items[i].Expr)
		}
	}
}

func TestParseMySQLLikeEscapeCompatibility(t *testing.T) {
	const sql = "SELECT a LIKE 'x%' ESCAPE '!'"
	stmt := mustParseOne(t, sql).(*dialectast.SelectStmt)
	expr, ok := stmt.Fields.Items[0].Expr.(*dialectast.PatternLikeExpr)
	if !ok || expr.Not || expr.Escape != '!' || expr.EscapeExpr != nil {
		t.Fatalf("LIKE expression = %#v", stmt.Fields.Items[0].Expr)
	}
	span := expr.Span()
	if !span.Within(len(sql)) || sql[span.Start:span.End] != "a LIKE 'x%' ESCAPE '!'" {
		t.Fatalf("LIKE expression has span %v", span)
	}
}

func TestParseMySQLRegexpCompatibility(t *testing.T) {
	const regexp = "a REGEXP 'x%'"
	const notRlike = "b NOT RLIKE 'y%'"
	const sql = "SELECT " + regexp + ", " + notRlike
	stmt := mustParseOne(t, sql).(*dialectast.SelectStmt)
	for i, tc := range []struct {
		raw string
		not bool
	}{{raw: regexp}, {raw: notRlike, not: true}} {
		expr, ok := stmt.Fields.Items[i].Expr.(*dialectast.PatternRegexpExpr)
		if !ok || expr.Not != tc.not {
			t.Fatalf("%s = %#v", tc.raw, stmt.Fields.Items[i].Expr)
		}
		span := expr.Span()
		if !span.Within(len(sql)) || sql[span.Start:span.End] != tc.raw {
			t.Fatalf("%s has span %v", tc.raw, span)
		}
	}
}

func TestParseMySQLValuesRowCompatibility(t *testing.T) {
	const parenthesized = "VALUES (1, 2), (3, 4)"
	stmt := mustParseOne(t, parenthesized).(*dialectast.ValuesStmt)
	if len(stmt.Rows) != 2 {
		t.Fatalf("VALUES rows = %d, want 2", len(stmt.Rows))
	}
	for i, node := range stmt.Rows {
		row, ok := node.(*dialectast.RowExpr)
		if !ok || !row.OmitRowKeyword || len(row.Items) != 2 {
			t.Fatalf("parenthesized VALUES row %d = %#v", i, node)
		}
	}
	if got, want := restoreStmt(t, stmt), "VALUES (1,2), (3,4)"; got != want {
		t.Fatalf("VALUES restore = %q, want %q", got, want)
	}

	const explicit = "VALUES ROW(1, 2), ROW(3, 4)"
	stmt = mustParseOne(t, explicit).(*dialectast.ValuesStmt)
	for i, node := range stmt.Rows {
		row, ok := node.(*dialectast.RowExpr)
		if !ok || row.OmitRowKeyword || len(row.Items) != 2 {
			t.Fatalf("explicit VALUES row %d = %#v", i, node)
		}
	}
	if got, want := restoreStmt(t, stmt), "VALUES ROW(1,2), ROW(3,4)"; got != want {
		t.Fatalf("explicit VALUES restore = %q, want %q", got, want)
	}
	if _, _, err := parser.New().ParseWithWarnings("VALUES (1, 2), ROW(3, 4)"); err == nil {
		t.Fatal("accepted mixed ROW and parenthesized VALUES rows")
	}
}

func TestParseMySQLDefaultColumnCompatibility(t *testing.T) {
	const raw = "DEFAULT(a)"
	const sql = "SELECT " + raw
	stmt := mustParseOne(t, sql).(*dialectast.SelectStmt)
	expr, ok := stmt.Fields.Items[0].Expr.(*dialectast.DefaultExpr)
	if !ok || len(expr.Name.Parts) != 1 || expr.Name.Parts[0].Name != "a" {
		t.Fatalf("DEFAULT(column) = %#v", stmt.Fields.Items[0].Expr)
	}
	span := expr.Span()
	if !span.Within(len(sql)) || sql[span.Start:span.End] != raw {
		t.Fatalf("DEFAULT(column) span = %v", span)
	}
}

func TestBinaryOperatorConstructionAndReuse(t *testing.T) {
	for _, tc := range []struct {
		name, token string
		op          opcode.Op
	}{
		{"add", "+", opcode.Plus}, {"subtract", "-", opcode.Minus},
		{"multiply", "*", opcode.Mul}, {"divide", "/", opcode.Div},
		{"percent", "%", opcode.Mod}, {"integer divide", "DIV", opcode.IntDiv},
		{"modulo", "MOD", opcode.Mod}, {"bit or", "|", opcode.Or},
		{"bit and", "&", opcode.And}, {"left shift", "<<", opcode.LeftShift},
		{"right shift", ">>", opcode.RightShift}, {"bit xor", "^", opcode.Xor},
		{"logic or", "OR", opcode.LogicOr}, {"logic xor", "XOR", opcode.LogicXor},
		{"logic and", "AND", opcode.LogicAnd}, {"less", "<", opcode.LT},
		{"greater", ">", opcode.GT}, {"equal", "=", opcode.EQ},
		{"less equal", "<=", opcode.LE}, {"greater equal", ">=", opcode.GE},
		{"not equal", "<>", opcode.NE}, {"bang not equal", "!=", opcode.NE},
		{"null safe", "<=>", opcode.NullEQ},
	} {
		t.Run(tc.name, func(t *testing.T) {
			const name = "`列`"
			raw := name + " " + tc.token + " ?"
			sql := "/*é*/ SELECT " + raw
			p := parser.New()
			n, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			expr := n.(*dialectast.SelectStmt).Fields.Items[0].Expr.(*dialectast.BinaryOperationExpr)
			if expr.Op != pkast.Operator(tc.op) {
				t.Fatalf("operator=%v want=%v", expr.Op, tc.op)
			}
			if got, err := expr.Span().Slice(sql); err != nil || got != raw {
				t.Fatalf("binary raw=%q want=%q error=%v", got, raw, err)
			}
			left := expr.Left.(*dialectast.ColumnRef)
			right := expr.Right.(*dialectast.ParamMarkerExpr)
			if left.Name.Parts[0].Name != "列" || left.Name.Parts[0].Raw != name || right.Index != 0 {
				t.Fatal("quoted name or parameter index lost")
			}
			if got, err := left.Span().Slice(sql); err != nil || got != name {
				t.Fatalf("left raw=%q error=%v", got, err)
			}
			if got, err := right.Span().Slice(sql); err != nil || got != "?" {
				t.Fatalf("right raw=%q error=%v", got, err)
			}
			var order strings.Builder
			_, ok := expr.Accept(extensionVisitor{enter: func(node dialectast.Node) (dialectast.Node, bool) {
				if node == left {
					order.WriteByte('l')
				}
				if node == right {
					order.WriteByte('r')
				}
				return node, false
			}})
			if !ok || order.String() != "lr" {
				t.Fatalf("visitor ok=%v order=%q", ok, order.String())
			}
			before := restoreStmt(t, n)
			if _, err := p.ParseOneStmt("SELECT 1 +"); err == nil {
				t.Fatal("accepted missing right operand")
			}
			recovered, err := p.ParseOneStmt("SELECT ?")
			if err != nil {
				t.Fatal(err)
			}
			if recovered.(*dialectast.SelectStmt).Fields.Items[0].Expr.(*dialectast.ParamMarkerExpr).Index != 0 {
				t.Fatal("parameter index did not reset")
			}
			if expr.Left != left || expr.Right != right || restoreStmt(t, n) != before || left.Name.Parts[0].Raw != name {
				t.Fatal("reuse changed retained operands or restore")
			}
		})
	}
}

func TestUnaryOperatorConstructionAndReuse(t *testing.T) {
	for _, tc := range []struct {
		name, raw string
		op        opcode.Op
		high      bool
	}{
		{"positive", "+?", opcode.Plus, false},
		{"negative", "-?", opcode.Minus, false},
		{"bit negate", "~?", opcode.BitNeg, false},
		{"bang", "!?", opcode.Not, false},
		{"not", "NOT ?", opcode.Not, false},
		{"high not", "NOT ?", opcode.Not, true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parser.New()
			if tc.high {
				p.SetSQLMode(mysql.ModeHighNotPrecedence)
			}
			sql := "/*é*/ SELECT " + tc.raw
			n, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			expr := n.(*dialectast.SelectStmt).Fields.Items[0].Expr.(*dialectast.UnaryOperationExpr)
			operand := expr.Expr.(*dialectast.ParamMarkerExpr)
			if expr.Op != pkast.Operator(tc.op) || operand.Index != 0 {
				t.Fatal("unary operator or parameter index changed")
			}
			if got, err := expr.Span().Slice(sql); err != nil || got != tc.raw {
				t.Fatalf("unary raw=%q error=%v", got, err)
			}
			if got, err := operand.Span().Slice(sql); err != nil || got != "?" {
				t.Fatalf("operand raw=%q error=%v", got, err)
			}
			before := restoreStmt(t, n)
			if _, err := p.ParseOneStmt("SELECT NOT"); err == nil {
				t.Fatal("accepted missing NOT operand")
			}
			recovered, err := p.ParseOneStmt("SELECT ?")
			if err != nil {
				t.Fatal(err)
			}
			if recovered.(*dialectast.SelectStmt).Fields.Items[0].Expr.(*dialectast.ParamMarkerExpr).Index != 0 || expr.Expr != operand || restoreStmt(t, n) != before {
				t.Fatal("reuse changed unary ownership or parameter reset")
			}
		})
	}
}

func TestSignedDefaultUnaryConstruction(t *testing.T) {
	for _, tc := range []struct {
		raw string
		op  opcode.Op
	}{{"+1", opcode.Plus}, {"-1", opcode.Minus}} {
		t.Run(tc.raw, func(t *testing.T) {
			sql := "CREATE TABLE t (a INT DEFAULT " + tc.raw + ")"
			p := parser.New()
			n, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			var found []*dialectast.UnaryOperationExpr
			_, ok := n.Accept(extensionVisitor{enter: func(node dialectast.Node) (dialectast.Node, bool) {
				if unary, ok := node.(*dialectast.UnaryOperationExpr); ok {
					found = append(found, unary)
				}
				return node, false
			}})
			if !ok || len(found) != 1 || found[0].Op != pkast.Operator(tc.op) {
				t.Fatalf("signed default unary nodes=%#v", found)
			}
			expr := found[0]
			if got, err := expr.Span().Slice(sql); err != nil || got != tc.raw {
				t.Fatalf("signed default raw=%q error=%v", got, err)
			}
			if got, err := expr.Expr.Span().Slice(sql); err != nil || got != "1" {
				t.Fatalf("numeric child raw=%q error=%v", got, err)
			}
			before := restoreStmt(t, n)
			if _, err := p.ParseOneStmt("SELECT 0"); err != nil {
				t.Fatal(err)
			}
			if restoreStmt(t, n) != before {
				t.Fatal("reuse changed signed default")
			}
		})
	}
}

func TestNotPrecedenceAndExistsReuse(t *testing.T) {
	for _, tc := range []struct {
		name, raw string
		high      bool
		depth     int
		exists    bool
	}{
		{"exists", "NOT EXISTS (SELECT ?)", false, 0, true},
		{"double exists", "NOT NOT EXISTS (SELECT ?)", false, 0, true},
		{"high exists", "NOT EXISTS (SELECT ?)", true, 1, true},
		{"high double exists", "NOT NOT EXISTS (SELECT ?)", true, 2, true},
		{"equality", "NOT ? = ?", false, 1, false},
		{"high equality", "NOT ? = ?", true, 1, false},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parser.New()
			if tc.high {
				p.SetSQLMode(mysql.ModeHighNotPrecedence)
			}
			sql := "SELECT " + tc.raw
			n, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			root := n.(*dialectast.SelectStmt).Fields.Items[0].Expr
			if got, err := root.Span().Slice(sql); err != nil || got != tc.raw {
				t.Fatalf("NOT raw=%q error=%v", got, err)
			}
			operand := root
			if !tc.exists && tc.high {
				binary := operand.(*dialectast.BinaryOperationExpr)
				if binary.Op != pkast.OperatorEQ {
					t.Fatal("high NOT no longer binds before equality")
				}
				operand = binary.Left
			}
			for range tc.depth {
				unary := operand.(*dialectast.UnaryOperationExpr)
				if unary.Op != pkast.OperatorNot {
					t.Fatal("NOT wrapper changed")
				}
				operand = unary.Expr
			}
			if tc.exists {
				if exists := operand.(*dialectast.ExistsSubqueryExpr); exists.Not == tc.high {
					t.Fatal("NOT/EXISTS mutation crossed SQL modes")
				}
			} else if !tc.high && operand.(*dialectast.BinaryOperationExpr).Op != pkast.OperatorEQ {
				t.Fatal("ordinary NOT no longer encloses equality")
			}
			before := restoreStmt(t, n)
			if _, err := p.ParseOneStmt("SELECT NOT"); err == nil {
				t.Fatal("accepted incomplete NOT")
			}
			if _, err := p.ParseOneStmt("SELECT ?"); err != nil {
				t.Fatal(err)
			}
			if restoreStmt(t, n) != before {
				t.Fatal("reuse changed NOT binding or EXISTS flag")
			}
		})
	}
	t.Run("deep not", func(t *testing.T) {
		const depth = 64
		p := parser.New()
		raw := strings.Repeat("NOT ", depth) + "?"
		n, err := p.ParseOneStmt("SELECT " + raw)
		if err != nil {
			t.Fatal(err)
		}
		operand := n.(*dialectast.SelectStmt).Fields.Items[0].Expr
		for range depth {
			unary := operand.(*dialectast.UnaryOperationExpr)
			if unary.Op != pkast.OperatorNot {
				t.Fatal("deep NOT operator changed")
			}
			operand = unary.Expr
		}
		if operand.(*dialectast.ParamMarkerExpr).Index != 0 {
			t.Fatal("deep NOT parameter changed")
		}
		before := restoreStmt(t, n)
		if _, err := p.ParseOneStmt("SELECT NOT"); err == nil {
			t.Fatal("accepted incomplete deep-chain suffix")
		}
		if _, err := p.ParseOneStmt("SELECT ?"); err != nil {
			t.Fatal(err)
		}
		if restoreStmt(t, n) != before {
			t.Fatal("reuse changed deep NOT chain")
		}
	})
}

func TestCorePredicateConstructionAndReuse(t *testing.T) {
	for _, tc := range []struct {
		name, raw, kind string
		not, all        bool
		truth           int64
	}{
		{name: "true", raw: "? IS TRUE", kind: "truth", truth: 1},
		{name: "not true", raw: "? IS NOT TRUE", kind: "truth", not: true, truth: 1},
		{name: "false", raw: "? IS FALSE", kind: "truth"},
		{name: "not false", raw: "? IS NOT FALSE", kind: "truth", not: true},
		{name: "null", raw: "? IS NULL", kind: "null"},
		{name: "not null", raw: "? IS NOT NULL", kind: "null", not: true},
		{name: "unknown", raw: "? IS UNKNOWN", kind: "null"},
		{name: "not unknown", raw: "? IS NOT UNKNOWN", kind: "null", not: true},
		{name: "between", raw: "? BETWEEN ? AND ?", kind: "between"},
		{name: "not between", raw: "? NOT BETWEEN ? AND ?", kind: "between", not: true},
		{name: "in list", raw: "? IN (?,?)", kind: "list"},
		{name: "not in list", raw: "? NOT IN (?,?)", kind: "list", not: true},
		{name: "in query", raw: "? IN (SELECT ?)", kind: "query"},
		{name: "not in query", raw: "? NOT IN (SELECT ?)", kind: "query", not: true},
		{name: "any query", raw: "? = ANY (SELECT ?)", kind: "quant query"},
		{name: "all query", raw: "? = ALL (SELECT ?)", kind: "quant query", all: true},
		{name: "some query", raw: "? = SOME (SELECT ?)", kind: "quant query"},
		{name: "any values", raw: "? = ANY (VALUES ROW(?))", kind: "quant values"},
		{name: "all values", raw: "? = ALL (VALUES ROW(?))", kind: "quant values", all: true},
		{name: "some values", raw: "? = SOME (VALUES ROW(?))", kind: "quant values"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parser.New()
			sql := "/*é*/ SELECT " + tc.raw
			n, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			expr := n.(*dialectast.SelectStmt).Fields.Items[0].Expr
			if got, err := expr.Span().Slice(sql); err != nil || got != tc.raw {
				t.Fatalf("predicate raw=%q want=%q error=%v", got, tc.raw, err)
			}
			switch tc.kind {
			case "truth":
				truth := expr.(*dialectast.IsTruthExpr)
				if truth.Not != tc.not || truth.True != tc.truth {
					t.Fatalf("truth fields=%#v", truth)
				}
			case "null":
				if expr.(*dialectast.IsNullExpr).Not != tc.not {
					t.Fatal("NULL/UNKNOWN negation changed")
				}
			case "between":
				between := expr.(*dialectast.BetweenExpr)
				if between.Not != tc.not || between.Expr == nil || between.Left == nil || between.Right == nil {
					t.Fatalf("BETWEEN fields=%#v", between)
				}
			case "list", "query":
				in := expr.(*dialectast.PatternInExpr)
				if in.Not != tc.not || (in.Sel != nil) != (tc.kind == "query") {
					t.Fatalf("IN fields=%#v", in)
				}
				if tc.kind == "list" && len(in.List) != 2 || tc.kind == "query" && in.List != nil {
					t.Fatal("IN list/query slots crossed")
				}
			case "quant query", "quant values":
				compare := expr.(*dialectast.CompareSubqueryExpr)
				if compare.Op != opcode.EQ || compare.All != tc.all {
					t.Fatalf("quantified fields=%#v", compare)
				}
				subquery := compare.R.(*dialectast.SubqueryExpr)
				want := "(SELECT ?)"
				if tc.kind == "quant values" {
					want = "(VALUES ROW(?))"
					if len(subquery.Query.(*dialectast.ValuesStmt).Rows) != 1 {
						t.Fatal("VALUES comparison rows changed")
					}
				}
				if got, err := subquery.Span().Slice(sql); err != nil || got != want {
					t.Fatalf("comparison subquery raw=%q want=%q error=%v", got, want, err)
				}
			}
			var params []*dialectast.ParamMarkerExpr
			_, ok := expr.Accept(extensionVisitor{enter: func(node dialectast.Node) (dialectast.Node, bool) {
				if param, ok := node.(*dialectast.ParamMarkerExpr); ok {
					params = append(params, param)
				}
				return node, false
			}})
			if !ok || len(params) != strings.Count(tc.raw, "?") {
				t.Fatal("predicate visitor lost parameters")
			}
			for i, param := range params {
				if got, err := param.Span().Slice(sql); err != nil || got != "?" || param.Index != i {
					t.Fatalf("parameter %d index=%d raw=%q error=%v", i, param.Index, got, err)
				}
			}
			before := restoreStmt(t, n)
			if _, err := p.ParseOneStmt("SELECT ? IN ("); err == nil {
				t.Fatal("accepted incomplete predicate")
			}
			if _, err := p.ParseOneStmt("SELECT ?"); err != nil {
				t.Fatal(err)
			}
			if restoreStmt(t, n) != before {
				t.Fatal("reuse changed retained predicate")
			}
		})
	}
}

func TestPatternConstructionAndReuse(t *testing.T) {
	for _, tc := range []struct {
		name, raw, kind, escapeRaw string
		not                        bool
		escape                     byte
	}{
		{name: "like", raw: "? LIKE ?", kind: "like", escape: '\\'},
		{name: "not like", raw: "? NOT LIKE ?", kind: "like", not: true, escape: '\\'},
		{name: "single escape", raw: "? LIKE ? ESCAPE '!'", kind: "like", escape: '!'},
		{name: "empty escape", raw: "? LIKE ? ESCAPE ''", kind: "like", escape: '\\'},
		{name: "long escape", raw: "? LIKE ? ESCAPE 'ab'", kind: "like", escape: '\\', escapeRaw: "'ab'"},
		{name: "unicode escape", raw: "? LIKE ? ESCAPE 'é'", kind: "like", escape: '\\', escapeRaw: "'é'"},
		{name: "parameter escape", raw: "? NOT LIKE ? ESCAPE ?", kind: "like", not: true, escape: '\\', escapeRaw: "?"},
		{name: "null escape", raw: "? LIKE ? ESCAPE NULL", kind: "like", escape: '\\', escapeRaw: "NULL"},
		{name: "numeric escape", raw: "? LIKE ? ESCAPE 33", kind: "like", escape: '\\', escapeRaw: "33"},
		{name: "regexp", raw: "? REGEXP ?", kind: "regexp"},
		{name: "not regexp", raw: "? NOT REGEXP ?", kind: "regexp", not: true},
		{name: "rlike", raw: "? RLIKE ?", kind: "regexp"},
		{name: "not rlike", raw: "? NOT RLIKE ?", kind: "regexp", not: true},
		{name: "member", raw: "? MEMBER OF (?)", kind: "member"},
		{name: "sounds", raw: "? SOUNDS LIKE ?", kind: "sounds"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parser.New()
			sql := "/*é*/ SELECT " + tc.raw
			n, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			expr := n.(*dialectast.SelectStmt).Fields.Items[0].Expr
			if got, err := expr.Span().Slice(sql); err != nil || got != tc.raw {
				t.Fatalf("pattern raw=%q want=%q error=%v", got, tc.raw, err)
			}
			var left, right dialectast.ExprNode
			switch tc.kind {
			case "like":
				like := expr.(*dialectast.PatternLikeExpr)
				if like.Not != tc.not || like.Escape != tc.escape {
					t.Fatalf("LIKE fields=%#v", like)
				}
				if tc.escapeRaw == "" {
					if like.EscapeExpr != nil {
						t.Fatal("folded escape retained an expression")
					}
				} else {
					if like.EscapeExpr == nil {
						t.Fatal("escape expression was folded away")
					}
					if got, err := like.EscapeExpr.Span().Slice(sql); err != nil || got != tc.escapeRaw {
						t.Fatalf("escape raw=%q want=%q error=%v", got, tc.escapeRaw, err)
					}
				}
				left, right = like.Expr, like.Pattern
			case "regexp":
				regexp := expr.(*dialectast.PatternRegexpExpr)
				if regexp.Not != tc.not {
					t.Fatal("REGEXP/RLIKE negation changed")
				}
				left, right = regexp.Expr, regexp.Pattern
			case "member":
				member := expr.(*dialectast.MemberOfExpr)
				left, right = member.Value, member.Array
			case "sounds":
				sounds := expr.(*dialectast.SoundsLikeExpr)
				left, right = sounds.Expr, sounds.Pattern
			}
			if left.(*dialectast.ParamMarkerExpr).Index != 0 || right.(*dialectast.ParamMarkerExpr).Index != 1 {
				t.Fatal("pattern operand order changed")
			}
			var params []*dialectast.ParamMarkerExpr
			_, ok := expr.Accept(extensionVisitor{enter: func(node dialectast.Node) (dialectast.Node, bool) {
				if param, ok := node.(*dialectast.ParamMarkerExpr); ok {
					params = append(params, param)
				}
				return node, false
			}})
			if !ok || len(params) != strings.Count(tc.raw, "?") {
				t.Fatal("pattern visitor lost parameters")
			}
			for i, param := range params {
				if got, err := param.Span().Slice(sql); err != nil || got != "?" || param.Index != i {
					t.Fatalf("parameter %d index=%d raw=%q error=%v", i, param.Index, got, err)
				}
			}
			before := restoreStmt(t, n)
			if _, err := p.ParseOneStmt("SELECT ? LIKE ? ESCAPE"); err == nil {
				t.Fatal("accepted missing escape expression")
			}
			if _, err := p.ParseOneStmt("SELECT ?"); err != nil {
				t.Fatal(err)
			}
			if restoreStmt(t, n) != before || left.(*dialectast.ParamMarkerExpr).Index != 0 || right.(*dialectast.ParamMarkerExpr).Index != 1 {
				t.Fatal("reuse changed retained pattern")
			}
		})
	}
}

func TestRowCaseConstructionAndReuse(t *testing.T) {
	for _, tc := range []struct {
		name, raw string
		rowItems  int
		value     bool
		otherwise bool
		whens     []string
	}{
		{name: "implicit row", raw: "(?,?)", rowItems: 2},
		{name: "explicit row", raw: "ROW(?,?)", rowItems: 2},
		{name: "long row", raw: "ROW(" + strings.Repeat("?,", 63) + "?)", rowItems: 64},
		{name: "searched", raw: "CASE WHEN ? THEN ? END", whens: []string{"WHEN ? THEN ?"}},
		{name: "searched else", raw: "CASE WHEN ? THEN ? ELSE ? END", otherwise: true, whens: []string{"WHEN ? THEN ?"}},
		{name: "simple", raw: "CASE ? WHEN ? THEN ? END", value: true, whens: []string{"WHEN ? THEN ?"}},
		{name: "simple else", raw: "CASE ? WHEN ? THEN ? WHEN ? THEN ? ELSE ? END", value: true, otherwise: true, whens: []string{"WHEN ? THEN ?", "WHEN ? THEN ?"}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parser.New()
			sql := "/*é*/ SELECT " + tc.raw
			n, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			expr := n.(*dialectast.SelectStmt).Fields.Items[0].Expr
			if got, err := expr.Span().Slice(sql); err != nil || got != tc.raw {
				t.Fatalf("row/CASE raw=%q want=%q error=%v", got, tc.raw, err)
			}
			if tc.rowItems > 0 {
				row := expr.(*dialectast.RowExpr)
				if len(row.Items) != tc.rowItems || row.OmitRowKeyword {
					t.Fatalf("expression row fields=%#v", row)
				}
			} else {
				caseExpr := expr.(*dialectast.CaseExpr)
				if (caseExpr.Value != nil) != tc.value || (caseExpr.ElseClause != nil) != tc.otherwise || len(caseExpr.WhenClauses) != len(tc.whens) {
					t.Fatalf("CASE fields=%#v", caseExpr)
				}
				for i, when := range caseExpr.WhenClauses {
					if got, err := when.Span().Slice(sql); err != nil || got != tc.whens[i] {
						t.Fatalf("WHEN %d raw=%q error=%v", i, got, err)
					}
				}
			}
			var params []*dialectast.ParamMarkerExpr
			_, ok := expr.Accept(extensionVisitor{enter: func(node dialectast.Node) (dialectast.Node, bool) {
				if param, ok := node.(*dialectast.ParamMarkerExpr); ok {
					params = append(params, param)
				}
				return node, false
			}})
			if !ok || len(params) != strings.Count(tc.raw, "?") {
				t.Fatal("row/CASE visitor lost parameters")
			}
			for i, param := range params {
				if got, err := param.Span().Slice(sql); err != nil || got != "?" || param.Index != i {
					t.Fatalf("parameter %d index=%d raw=%q error=%v", i, param.Index, got, err)
				}
			}
			before := restoreStmt(t, n)
			if _, err := p.ParseOneStmt("SELECT CASE WHEN ? THEN"); err == nil {
				t.Fatal("accepted incomplete CASE")
			}
			if _, err := p.ParseOneStmt("SELECT ?"); err != nil {
				t.Fatal(err)
			}
			if restoreStmt(t, n) != before || params[len(params)-1].Index != len(params)-1 {
				t.Fatal("reuse changed retained row/CASE")
			}
		})
	}
}

func TestJSONPredicateConstructionAndReuse(t *testing.T) {
	for _, tc := range []struct {
		name, raw, kind, unique string
		not                     bool
	}{
		{name: "json", raw: "? IS JSON"},
		{name: "not json", raw: "? IS NOT JSON", not: true},
		{name: "value unique", raw: "? IS JSON VALUE WITH UNIQUE", kind: "VALUE", unique: "WITH UNIQUE KEYS"},
		{name: "not value without unique", raw: "? IS NOT JSON VALUE WITHOUT UNIQUE", kind: "VALUE", unique: "WITHOUT UNIQUE KEYS", not: true},
		{name: "array unique keys", raw: "? IS JSON ARRAY WITH UNIQUE KEYS", kind: "ARRAY", unique: "WITH UNIQUE KEYS"},
		{name: "not array without unique keys", raw: "? IS NOT JSON ARRAY WITHOUT UNIQUE KEYS", kind: "ARRAY", unique: "WITHOUT UNIQUE KEYS", not: true},
		{name: "object", raw: "? IS JSON OBJECT", kind: "OBJECT"},
		{name: "not object unique", raw: "? IS NOT JSON OBJECT WITH UNIQUE", kind: "OBJECT", unique: "WITH UNIQUE KEYS", not: true},
		{name: "scalar without unique", raw: "? IS JSON SCALAR WITHOUT UNIQUE", kind: "SCALAR", unique: "WITHOUT UNIQUE KEYS"},
		{name: "not scalar unique keys", raw: "? IS NOT JSON SCALAR WITH UNIQUE KEYS", kind: "SCALAR", unique: "WITH UNIQUE KEYS", not: true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parser.New()
			sql := "/*é*/ SELECT " + tc.raw
			n, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			expr := n.(*dialectast.SelectStmt).Fields.Items[0].Expr.(*dialectast.IsJSONExpr)
			if got, err := expr.Span().Slice(sql); err != nil || got != tc.raw {
				t.Fatalf("JSON raw=%q want=%q error=%v", got, tc.raw, err)
			}
			if expr.Not != tc.not || expr.Type != tc.kind || expr.UniqueKeys != tc.unique {
				t.Fatalf("JSON fields=%#v", expr)
			}
			param := expr.Expr.(*dialectast.ParamMarkerExpr)
			if got, err := param.Span().Slice(sql); err != nil || got != "?" || param.Index != 0 {
				t.Fatalf("JSON operand raw=%q index=%d error=%v", got, param.Index, err)
			}
			visited := 0
			_, ok := expr.Accept(extensionVisitor{enter: func(node dialectast.Node) (dialectast.Node, bool) {
				if node == param {
					visited++
				}
				return node, false
			}})
			if !ok || visited != 1 {
				t.Fatal("JSON visitor lost or duplicated operand")
			}
			before := restoreStmt(t, n)
			if _, err := p.ParseOneStmt("SELECT ? IS JSON WITH"); err == nil {
				t.Fatal("accepted incomplete JSON uniqueness clause")
			}
			if _, err := p.ParseOneStmt("SELECT ?"); err != nil {
				t.Fatal(err)
			}
			if restoreStmt(t, n) != before || expr.Expr != param || param.Index != 0 {
				t.Fatal("reuse changed retained JSON predicate")
			}
		})
	}
}

func TestNamesVariablesConstructionAndReuse(t *testing.T) {
	for _, tc := range []struct {
		name, raw, target, decoded, nameRaw string
		parts, rawParts                     []string
		scope                               dialectast.VariableScope
		system, assignment, comparison      bool
	}{
		{name: "column", raw: "c", parts: []string{"c"}, rawParts: []string{"c"}},
		{name: "window", raw: "window", parts: []string{"window"}, rawParts: []string{"window"}},
		{name: "rank", raw: "rank", parts: []string{"rank"}, rawParts: []string{"rank"}},
		{name: "table column", raw: "t.c", parts: []string{"t", "c"}, rawParts: []string{"t", "c"}},
		{name: "leading dot", raw: ".t.c", parts: []string{"t", "c"}, rawParts: []string{"t", "c"}},
		{name: "database table column", raw: "d.t.c", parts: []string{"d", "t", "c"}, rawParts: []string{"d", "t", "c"}},
		{name: "escaped column", raw: "`a``b`", parts: []string{"a`b"}, rawParts: []string{"`a``b`"}},
		{name: "quoted qualified", raw: "`d`.`t`.`c`", parts: []string{"d", "t", "c"}, rawParts: []string{"`d`", "`t`", "`c`"}},
		{name: "user", raw: "@v", target: "@v", decoded: "v", nameRaw: "v"},
		{name: "backtick user", raw: "@`a``b`", target: "@`a``b`", decoded: "a`b", nameRaw: "`a``b`"},
		{name: "single quote user", raw: "@'a''b'", target: "@'a''b'", decoded: "a'b", nameRaw: "'a''b'"},
		{name: "double quote user", raw: "@\"a\"\"b\"", target: "@\"a\"\"b\"", decoded: "a\"b", nameRaw: "\"a\"\"b\""},
		{name: "implicit system", raw: "@@Version", target: "@@Version", decoded: "version", nameRaw: "Version", system: true},
		{name: "global system", raw: "@@GLOBAL.Version", target: "@@GLOBAL.Version", decoded: "version", nameRaw: "Version", system: true, scope: dialectast.VariableScopeGlobal},
		{name: "session system", raw: "@@SESSION.Version", target: "@@SESSION.Version", decoded: "version", nameRaw: "Version", system: true, scope: dialectast.VariableScopeSession},
		{name: "local system", raw: "@@LOCAL.Version", target: "@@LOCAL.Version", decoded: "version", nameRaw: "Version", system: true, scope: dialectast.VariableScopeLocal},
		{name: "persist system", raw: "@@PERSIST.Version", target: "@@PERSIST.Version", decoded: "version", nameRaw: "Version", system: true, scope: dialectast.VariableScopePersist},
		{name: "persist only system", raw: "@@PERSIST_ONLY.Version", target: "@@PERSIST_ONLY.Version", decoded: "version", nameRaw: "Version", system: true, scope: dialectast.VariableScopePersistOnly},
		{name: "assignment", raw: "@v:=?", target: "@v", decoded: "v", nameRaw: "v", assignment: true},
		{name: "comparison assignment", raw: "? = @v:=?", target: "@v", decoded: "v", nameRaw: "v", assignment: true, comparison: true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parser.New()
			sql := "/*é*/ SELECT " + tc.raw
			n, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			root := n.(*dialectast.SelectStmt).Fields.Items[0].Expr
			if got, err := root.Span().Slice(sql); err != nil || got != tc.raw {
				t.Fatalf("name/variable raw=%q want=%q error=%v", got, tc.raw, err)
			}
			if tc.parts != nil {
				column := root.(*dialectast.ColumnRef)
				if len(column.Name.Parts) != len(tc.parts) {
					t.Fatalf("column parts=%#v", column.Name.Parts)
				}
				for i, part := range column.Name.Parts {
					if got, err := part.Span.Slice(sql); err != nil || got != tc.rawParts[i] || part.Raw != tc.rawParts[i] || part.Name != tc.parts[i] {
						t.Fatalf("column part %d=%#v raw=%q error=%v", i, part, got, err)
					}
				}
			} else {
				expr := root
				if tc.comparison {
					binary := root.(*dialectast.BinaryOperationExpr)
					if binary.Op != pkast.Operator(opcode.EQ) || binary.Left.(*dialectast.ParamMarkerExpr).Index != 0 {
						t.Fatalf("comparison assignment=%#v", binary)
					}
					expr = binary.Right
					if got, err := expr.Span().Slice(sql); err != nil || got != "@v:=?" {
						t.Fatalf("assignment child raw=%q error=%v", got, err)
					}
				}
				variable := expr.(*dialectast.VariableExpr)
				target := variable.Target
				wantKind, wantPrefix := dialectast.VariableTargetUser, dialectast.VariablePrefixAt
				if tc.system {
					wantKind, wantPrefix = dialectast.VariableTargetSystem, dialectast.VariablePrefixDoubleAt
				}
				if target.Kind != wantKind || target.Prefix != wantPrefix || target.Scope != tc.scope || target.ScopeExplicit != (tc.scope != dialectast.VariableScopeImplicit) || (variable.Value != nil) != tc.assignment {
					t.Fatalf("variable fields=%#v target=%#v", variable, target)
				}
				if got, err := target.Span().Slice(sql); err != nil || got != tc.target {
					t.Fatalf("variable target raw=%q error=%v", got, err)
				}
				if len(target.Name.Parts) != 1 {
					t.Fatalf("variable name=%#v", target.Name)
				}
				part := target.Name.Parts[0]
				if got, err := part.Span.Slice(sql); err != nil || got != tc.nameRaw || part.Raw != tc.nameRaw || part.Name != tc.decoded {
					t.Fatalf("variable name=%#v raw=%q error=%v", part, got, err)
				}
			}
			var params []*dialectast.ParamMarkerExpr
			_, ok := root.Accept(extensionVisitor{enter: func(node dialectast.Node) (dialectast.Node, bool) {
				if param, ok := node.(*dialectast.ParamMarkerExpr); ok {
					params = append(params, param)
				}
				return node, false
			}})
			if !ok || len(params) != strings.Count(tc.raw, "?") {
				t.Fatal("name/variable visitor lost parameters")
			}
			for i, param := range params {
				if got, err := param.Span().Slice(sql); err != nil || got != "?" || param.Index != i {
					t.Fatalf("parameter %d index=%d raw=%q error=%v", i, param.Index, got, err)
				}
			}
			before := restoreStmt(t, n)
			if _, err := p.ParseOneStmt("SELECT @v:="); err == nil {
				t.Fatal("accepted incomplete variable assignment")
			}
			if _, err := p.ParseOneStmt("SELECT ?"); err != nil {
				t.Fatal(err)
			}
			if restoreStmt(t, n) != before {
				t.Fatal("reuse changed retained names/variables")
			}
		})
	}
}

func TestParenthesizedDefaultSpanAndReuse(t *testing.T) {
	for _, tc := range []struct {
		name, raw, child string
		end              int
	}{
		{name: "arithmetic", raw: "(1 + 2)", child: "1 + 2", end: 37},
		{name: "nested", raw: "((1 + 2))", child: "(1 + 2)", end: 39},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parser.New()
			sql := "CREATE TABLE t (a INT DEFAULT " + tc.raw + ")"
			n, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			column := n.(*dialectast.CreateTableStmt).Columns[0].(*dialectast.ColumnDef)
			if len(column.Options) != 1 || column.Options[0].Tp != dialectast.ColumnOptionDefaultValue {
				t.Fatalf("column options = %#v", column.Options)
			}
			expr, ok := column.Options[0].Expr.(*dialectast.ParenthesesExpr)
			if !ok || expr.Expr == nil {
				t.Fatalf("default expression = %#v", column.Options[0].Expr)
			}
			if !expr.Span().Valid() || expr.Span().Start != 30 || int(expr.Span().End) != tc.end {
				t.Fatalf("parenthesized default span = %v, want [30,%d)", expr.Span(), tc.end)
			}
			if got, err := expr.Span().Slice(sql); err != nil || got != tc.raw {
				t.Fatalf("default raw=%q want=%q error=%v", got, tc.raw, err)
			}
			if got, err := expr.Expr.Span().Slice(sql); err != nil || got != tc.child {
				t.Fatalf("default child raw=%q want=%q error=%v", got, tc.child, err)
			}
			before, beforeSpan, childText := restoreStmt(t, n), expr.Span(), expr.Expr.Text()
			if _, err := p.ParseOneStmt("CREATE TABLE broken (a INT DEFAULT (1 +))"); err == nil {
				t.Fatal("accepted an incomplete parenthesized default")
			}
			if _, err := p.ParseOneStmt("SELECT (3 + 4)"); err != nil {
				t.Fatal(err)
			}
			if restoreStmt(t, n) != before || expr.Span() != beforeSpan || expr.Expr.Text() != childText {
				t.Fatal("parser reuse changed retained parenthesized default")
			}
		})
	}
}

func TestDefaultCastConstructionAndReuse(t *testing.T) {
	for _, tc := range []struct {
		name, raw, value, typeName, typeRaw string
		modifiers                           []string
		end                                 int
	}{
		{name: "mariadb-12.3-032443", raw: "CAST(0.671437 AS FLOAT)", value: "0.671437", typeName: "FLOAT", typeRaw: "FLOAT", end: 56},
		{name: "spaced cast", raw: "CAST (0.671437 AS FLOAT)", value: "0.671437", typeName: "FLOAT", typeRaw: "FLOAT", end: 57},
		{name: "signed", raw: "CAST(1 AS SIGNED)", value: "1", typeName: "SIGNED", typeRaw: "SIGNED", end: 50},
		{name: "decimal modifiers", raw: "CAST(1 AS DECIMAL(10, 2))", value: "1", typeName: "DECIMAL", typeRaw: "DECIMAL(10, 2)", modifiers: []string{"10", "2"}, end: 58},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parser.New()
			sql := "CREATE TABLE t1 (a FLOAT DEFAULT " + tc.raw + ")"
			n, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			column := n.(*dialectast.CreateTableStmt).Columns[0].(*dialectast.ColumnDef)
			if len(column.Options) != 1 || column.Options[0].Tp != dialectast.ColumnOptionDefaultValue {
				t.Fatalf("column options = %#v", column.Options)
			}
			cast, ok := column.Options[0].Expr.(*dialectast.FuncCastExpr)
			if !ok || cast.FunctionType != dialectast.CastFunction || cast.Expr == nil || cast.Type == nil {
				t.Fatalf("default cast = %#v", column.Options[0].Expr)
			}
			if !cast.Span().Valid() || cast.Span().Start != 33 || int(cast.Span().End) != tc.end {
				t.Fatalf("default cast span = %v, want [33,%d)", cast.Span(), tc.end)
			}
			if got, err := cast.Span().Slice(sql); err != nil || got != tc.raw {
				t.Fatalf("default cast raw=%q want=%q error=%v", got, tc.raw, err)
			}
			if got, err := cast.Expr.Span().Slice(sql); err != nil || got != tc.value {
				t.Fatalf("cast operand raw=%q want=%q error=%v", got, tc.value, err)
			}
			typ := cast.Type.TypeCore()
			if typ == nil || len(typ.Keywords) != 1 || typ.Keywords[0] != tc.typeName {
				t.Fatalf("cast type = %#v", cast.Type)
			}
			if got, err := cast.Type.Span().Slice(sql); err != nil || got != tc.typeRaw {
				t.Fatalf("cast type span raw=%q want=%q error=%v", got, tc.typeRaw, err)
			}
			if len(typ.Modifiers) != len(tc.modifiers) {
				t.Fatalf("cast type modifiers = %#v, want %v", typ.Modifiers, tc.modifiers)
			}
			for i, want := range tc.modifiers {
				modifier, ok := typ.Modifiers[i].(*dialectast.LiteralExpr)
				if !ok || modifier.Value != want {
					t.Fatalf("cast type modifier %d = %#v, want %q", i, typ.Modifiers[i], want)
				}
			}
			before := restoreStmt(t, n)
			beforeSpan := cast.Span()
			if _, err := p.ParseOneStmt("CREATE TABLE broken (c FLOAT DEFAULT CAST(1 AS))"); err == nil {
				t.Fatal("accepted an incomplete default CAST")
			}
			if _, err := p.ParseOneStmt("CREATE TABLE next_table (c FLOAT DEFAULT CAST(2 AS FLOAT))"); err != nil {
				t.Fatal(err)
			}
			if restoreStmt(t, n) != before {
				t.Fatal("parser reuse changed the retained default cast")
			}
			if cast.Span() != beforeSpan {
				t.Fatal("parser reuse changed the retained default cast span")
			}
		})
	}
}

func TestCurrentTimeFunctionConstructionAndReuse(t *testing.T) {
	for _, tc := range []struct {
		name, sql, token, production, argument string
		optionType                             dialectast.ColumnOptionType
	}{
		{
			name:  "bare default",
			sql:   "CREATE TABLE t (c TIMESTAMP DEFAULT CURRENT_TIMESTAMP)",
			token: "CURRENT_TIMESTAMP", production: "CURRENT_TIMESTAMP",
			optionType: dialectast.ColumnOptionDefaultValue,
		},
		{
			name:  "empty parentheses",
			sql:   "CREATE TABLE t (c TIMESTAMP DEFAULT CURRENT_TIMESTAMP())",
			token: "CURRENT_TIMESTAMP", production: "CURRENT_TIMESTAMP()",
			optionType: dialectast.ColumnOptionDefaultValue,
		},
		{
			name:  "NOW alias with parentheses",
			sql:   "CREATE TABLE t (c TIMESTAMP DEFAULT NOW())",
			token: "NOW", production: "NOW()",
			optionType: dialectast.ColumnOptionDefaultValue,
		},
		{
			name:  "bare LOCALTIME alias",
			sql:   "CREATE TABLE t (c TIMESTAMP DEFAULT LOCALTIME)",
			token: "LOCALTIME", production: "LOCALTIME",
			optionType: dialectast.ColumnOptionDefaultValue,
		},
		{
			name:  "bare LOCALTIMESTAMP alias",
			sql:   "CREATE TABLE t (c TIMESTAMP DEFAULT LOCALTIMESTAMP)",
			token: "LOCALTIMESTAMP", production: "LOCALTIMESTAMP",
			optionType: dialectast.ColumnOptionDefaultValue,
		},
		{
			name:  "fractional default",
			sql:   "CREATE TABLE t (c TIMESTAMP DEFAULT CURRENT_TIMESTAMP(3))",
			token: "CURRENT_TIMESTAMP", production: "CURRENT_TIMESTAMP(3)", argument: "3",
			optionType: dialectast.ColumnOptionDefaultValue,
		},
		{
			name:  "fractional on update",
			sql:   "CREATE TABLE t (c TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP(6))",
			token: "CURRENT_TIMESTAMP", production: "CURRENT_TIMESTAMP(6)", argument: "6",
			optionType: dialectast.ColumnOptionOnUpdate,
		},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parser.New()
			n, err := p.ParseOneStmt(tc.sql)
			if err != nil {
				t.Fatal(err)
			}
			column := n.(*dialectast.CreateTableStmt).Columns[0].(*dialectast.ColumnDef)
			var option *dialectast.ColumnOption
			for _, candidate := range column.Options {
				if candidate.Tp == tc.optionType {
					option = candidate
					break
				}
			}
			if option == nil {
				t.Fatalf("column option %d missing: %#v", tc.optionType, column.Options)
			}
			call, ok := option.Expr.(*dialectast.FuncCallExpr)
			if !ok || len(call.Name.Parts) != 1 || call.Name.Parts[0].Name != "CURRENT_TIMESTAMP" {
				t.Fatalf("current-time call = %#v", option.Expr)
			}
			if got, err := call.Name.Parts[0].Span.Slice(tc.sql); err != nil || got != tc.token {
				t.Fatalf("function-name span raw=%q want=%q error=%v", got, tc.token, err)
			}
			if got, err := call.Span().Slice(tc.sql); err != nil || got != tc.production {
				t.Fatalf("function span raw=%q want=%q error=%v", got, tc.production, err)
			}
			if tc.argument == "" {
				if call.Args != nil {
					t.Fatalf("current-time arguments = %#v, want nil", call.Args)
				}
			} else {
				if len(call.Args) != 1 {
					t.Fatalf("current-time arguments = %#v", call.Args)
				}
				arg, ok := call.Args[0].(*dialectast.LiteralExpr)
				if !ok || arg.Value != tc.argument {
					t.Fatalf("fractional precision argument = %#v, want %q", call.Args[0], tc.argument)
				}
				if got, err := arg.Span().Slice(tc.sql); err != nil || got != tc.argument {
					t.Fatalf("precision span raw=%q want=%q error=%v", got, tc.argument, err)
				}
			}
			before := restoreStmt(t, n)
			if _, err := p.ParseOneStmt("CREATE TABLE broken (c TIMESTAMP DEFAULT CURRENT_TIMESTAMP("); err == nil {
				t.Fatal("accepted an incomplete current-time precision")
			}
			if _, err := p.ParseOneStmt("SELECT CURRENT_TIMESTAMP"); err != nil {
				t.Fatal(err)
			}
			if restoreStmt(t, n) != before {
				t.Fatal("parser reuse changed the retained current-time expression")
			}
		})
	}
}

func TestDefaultSpatialFunctionConstructionAndReuse(t *testing.T) {
	const sql = "CREATE TABLE t (c POINT DEFAULT POINT(1,2))"
	p := parser.New()
	n, err := p.ParseOneStmt(sql)
	if err != nil {
		t.Fatal(err)
	}
	column := n.(*dialectast.CreateTableStmt).Columns[0].(*dialectast.ColumnDef)
	var option *dialectast.ColumnOption
	for _, candidate := range column.Options {
		if candidate.Tp == dialectast.ColumnOptionDefaultValue {
			option = candidate
			break
		}
	}
	if option == nil {
		t.Fatalf("default option missing: %#v", column.Options)
	}
	call, ok := option.Expr.(*dialectast.FuncCallExpr)
	if !ok || len(call.Name.Parts) != 1 || call.Name.Parts[0].Name != "POINT" {
		t.Fatalf("spatial default call = %#v", option.Expr)
	}
	if got, err := call.Name.Parts[0].Span.Slice(sql); err != nil || got != "POINT" {
		t.Fatalf("function-name span raw=%q error=%v", got, err)
	}
	if got, err := call.Span().Slice(sql); err != nil || got != "POINT(1,2)" {
		t.Fatalf("function span raw=%q error=%v", got, err)
	}
	for i, want := range []string{"1", "2"} {
		if i >= len(call.Args) {
			t.Fatalf("spatial default arguments = %#v", call.Args)
		}
		arg, ok := call.Args[i].(*dialectast.LiteralExpr)
		if !ok || arg.Value != want {
			t.Fatalf("spatial default argument %d = %#v, want %q", i, call.Args[i], want)
		}
		if got, err := arg.Span().Slice(sql); err != nil || got != want {
			t.Fatalf("argument %d span raw=%q want=%q error=%v", i, got, want, err)
		}
	}
	if len(call.Args) != 2 {
		t.Fatalf("spatial default arguments = %#v, want two", call.Args)
	}
	before := restoreStmt(t, n)
	if _, err := p.ParseOneStmt("CREATE TABLE broken (c POINT DEFAULT POINT("); err == nil {
		t.Fatal("accepted an incomplete spatial default call")
	}
	if _, err := p.ParseOneStmt("SELECT POINT(3,4)"); err != nil {
		t.Fatal(err)
	}
	if restoreStmt(t, n) != before {
		t.Fatal("parser reuse changed the retained spatial default")
	}
}

func TestDateIntervalExpressionConstructionAndReuse(t *testing.T) {
	for _, tc := range []struct {
		name, sql, function, expression, unit, unitSpan, restored string
		intervalFirst                                             bool
	}{
		{
			name:     "date plus interval",
			sql:      "SELECT '2020-01-02' + INTERVAL 3 DAY",
			function: "DATE_ADD", expression: "'2020-01-02' + INTERVAL 3 DAY", unit: "DAY", unitSpan: "DAY",
			restored: "SELECT DATE_ADD('2020-01-02', INTERVAL 3 DAY)",
		},
		{
			name:     "date minus interval",
			sql:      "SELECT '2020-01-02' - INTERVAL 2 HOUR",
			function: "DATE_SUB", expression: "'2020-01-02' - INTERVAL 2 HOUR", unit: "HOUR", unitSpan: "HOUR",
			restored: "SELECT DATE_SUB('2020-01-02', INTERVAL 2 HOUR)",
		},
		{
			name:     "interval first addition",
			sql:      "SELECT INTERVAL 3 DAY + '2020-01-02'",
			function: "DATE_ADD", expression: "INTERVAL 3 DAY + '2020-01-02'", unit: "DAY", unitSpan: "DAY",
			restored:      "SELECT INTERVAL 3 DAY + '2020-01-02'",
			intervalFirst: true,
		},
		{
			name:     "interval first with multibyte comments",
			sql:      "SELECT /*前*/ INTERVAL 3 /*中*/ DAY + '2020-01-02'",
			function: "DATE_ADD", expression: "INTERVAL 3 /*中*/ DAY + '2020-01-02'", unit: "DAY", unitSpan: "DAY",
			restored:      "SELECT INTERVAL 3 DAY + '2020-01-02'",
			intervalFirst: true,
		},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parser.New()
			n, err := p.ParseOneStmt(tc.sql)
			if err != nil {
				t.Fatal(err)
			}
			expr := n.(*dialectast.SelectStmt).Fields.Items[0].Expr
			call, ok := expr.(*dialectast.FuncCallExpr)
			if !ok || len(call.Name.Parts) != 1 || call.Name.Parts[0].Name != tc.function {
				t.Fatalf("date/interval expression = %#v", expr)
			}
			if call.Name.Parts[0].Span.Valid() {
				t.Fatalf("synthetic function name unexpectedly has source span %v", call.Name.Parts[0].Span)
			}
			if call.IntervalFirst != tc.intervalFirst {
				t.Fatalf("IntervalFirst = %t, want %t", call.IntervalFirst, tc.intervalFirst)
			}
			if len(call.Args) != 2 {
				t.Fatalf("date/interval arguments = %#v, want two", call.Args)
			}
			date, ok := call.Args[0].(*dialectast.LiteralExpr)
			if !ok || date.Value != "2020-01-02" {
				t.Fatalf("date argument = %#v", call.Args[0])
			}
			amount, ok := call.Args[1].(*dialectast.LiteralExpr)
			wantAmount := "3"
			if tc.unit == "HOUR" {
				wantAmount = "2"
			}
			if !ok || amount.Value != wantAmount {
				t.Fatalf("interval amount = %#v, want %q", call.Args[1], wantAmount)
			}
			for _, item := range []struct {
				node pkast.Node
				want string
			}{{date, "'2020-01-02'"}, {amount, wantAmount}} {
				if got, err := item.node.Span().Slice(tc.sql); err != nil || got != item.want {
					t.Fatalf("argument span raw=%q want=%q error=%v", got, item.want, err)
				}
			}
			if got, err := call.Unit.Span.Slice(tc.sql); err != nil || got != tc.unitSpan {
				t.Fatalf("unit span raw=%q want=%q error=%v", got, tc.unitSpan, err)
			}
			if got, err := call.Span().Slice(tc.sql); err != nil || got != tc.expression {
				t.Fatalf("expression span raw=%q want=%q error=%v", got, tc.expression, err)
			}
			before := restoreStmt(t, n)
			if before != tc.restored {
				t.Fatalf("Restore() = %q, want %q", before, tc.restored)
			}
			broken := "SELECT '2020-01-02' + INTERVAL"
			if _, err := p.ParseOneStmt(broken); err == nil {
				t.Fatalf("accepted incomplete date interval %q", broken)
			}
			if _, err := p.ParseOneStmt("SELECT '2021-01-01' - INTERVAL 1 DAY"); err != nil {
				t.Fatal(err)
			}
			if restoreStmt(t, n) != before {
				t.Fatal("parser reuse changed the retained date/interval expression")
			}
		})
	}
}

func TestWeightStringExplicitPlusSpan(t *testing.T) {
	for _, tc := range []struct {
		name, sql, restored string
		plus                bool
	}{
		{name: "explicit plus", sql: "SELECT WEIGHT_STRING('a', +1, 2, 0)", restored: "SELECT WEIGHT_STRING('a',+1,2,0)", plus: true},
		{name: "unsigned control", sql: "SELECT WEIGHT_STRING('a', 1, 2, 0)", restored: "SELECT WEIGHT_STRING('a',1,2,0)"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			stmt := mustParseOne(t, tc.sql)
			call := stmt.(*dialectast.SelectStmt).Fields.Items[0].Expr.(*dialectast.WeightStringExpr)
			if len(call.Params) != 3 {
				t.Fatalf("WeightString params=%d, want 3", len(call.Params))
			}
			if tc.plus {
				unary, ok := call.Params[0].(*dialectast.UnaryOperationExpr)
				if !ok || unary.Op != pkast.Operator(opcode.Plus) {
					t.Fatalf("explicit plus parameter=%#v", call.Params[0])
				}
				start := strings.Index(tc.sql, "+1")
				span := unary.Span()
				if raw, err := span.Slice(tc.sql); err != nil || raw != "+1" || int(span.Start) != start || int(span.End) != start+len("+1") {
					t.Fatalf("explicit plus span=%v raw=%q want=[%d,%d) %q error=%v", span, raw, start, start+2, "+1", err)
				}
				if raw, err := unary.Expr.Span().Slice(tc.sql); err != nil || raw != "1" {
					t.Fatalf("plus operand span=%q want 1, error=%v", raw, err)
				}
			} else {
				if _, ok := call.Params[0].(*dialectast.UnaryOperationExpr); ok {
					t.Fatalf("unsigned parameter unexpectedly has unary wrapper: %#v", call.Params[0])
				}
				if raw, err := call.Params[0].Span().Slice(tc.sql); err != nil || raw != "1" {
					t.Fatalf("unsigned parameter span=%q want 1, error=%v", raw, err)
				}
			}
			if got := restoreStmt(t, stmt); got != tc.restored {
				t.Fatalf("Restore=%q want=%q", got, tc.restored)
			}
		})
	}
}

func TestRankingWindowFunctionConstructionAndReuse(t *testing.T) {
	for _, tc := range []struct {
		name, sql, function, restored string
	}{
		{name: "row number", sql: "SELECT ROW_NUMBER() OVER ()", function: "ROW_NUMBER", restored: "SELECT ROW_NUMBER() OVER ()"},
		{name: "rank", sql: "SELECT RANK() OVER ()", function: "RANK", restored: "SELECT RANK() OVER ()"},
		{name: "dense rank", sql: "SELECT DENSE_RANK() OVER ()", function: "DENSE_RANK", restored: "SELECT DENSE_RANK() OVER ()"},
		{name: "cume dist", sql: "SELECT CUME_DIST() OVER ()", function: "CUME_DIST", restored: "SELECT CUME_DIST() OVER ()"},
		{name: "percent rank", sql: "SELECT PERCENT_RANK() OVER ()", function: "PERCENT_RANK", restored: "SELECT PERCENT_RANK() OVER ()"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parser.New()
			p.EnableWindowFunc(true)
			n, err := p.ParseOneStmt(tc.sql)
			if err != nil {
				t.Fatal(err)
			}
			call, ok := n.(*dialectast.SelectStmt).Fields.Items[0].Expr.(*dialectast.WindowFuncExpr)
			if !ok || len(call.Name.Parts) != 1 || call.Name.Parts[0].Name != tc.function {
				t.Fatalf("ranking window function = %#v", n.(*dialectast.SelectStmt).Fields.Items[0].Expr)
			}
			if call.Args != nil {
				t.Fatalf("ranking window args = %#v, want nil", call.Args)
			}
			if got, err := call.Name.Parts[0].Span.Slice(tc.sql); err != nil || got != tc.function {
				t.Fatalf("function-name span raw=%q want=%q error=%v", got, tc.function, err)
			}
			if got, err := call.Spec.Span().Slice(tc.sql); err != nil || got != "OVER ()" {
				t.Fatalf("window-spec span raw=%q want=OVER () error=%v", got, err)
			}
			if got, err := call.Span().Slice(tc.sql); err != nil || got != tc.sql[len("SELECT "):] {
				t.Fatalf("window-call span raw=%q want=%q error=%v", got, tc.sql[len("SELECT "):], err)
			}
			before := restoreStmt(t, n)
			if before != tc.restored {
				t.Fatalf("Restore() = %q, want %q", before, tc.restored)
			}
			if _, err := p.ParseOneStmt("SELECT ROW_NUMBER() OVER ("); err == nil {
				t.Fatal("accepted incomplete window specification")
			}
			if _, err := p.ParseOneStmt("SELECT RANK() OVER ()"); err != nil {
				t.Fatal(err)
			}
			if restoreStmt(t, n) != before {
				t.Fatal("parser reuse changed the retained ranking window function")
			}
		})
	}
}

func TestLeadLagWindowFunctionConstructionAndReuse(t *testing.T) {
	for _, tc := range []struct {
		name, sql, function, restored string
		argCount                      int
		ignoreNull                    bool
	}{
		{name: "lead value", sql: "SELECT LEAD(?) OVER ()", function: "LEAD", restored: "SELECT LEAD(?) OVER ()", argCount: 1},
		{name: "lead offset", sql: "SELECT LEAD(?,?) OVER ()", function: "LEAD", restored: "SELECT LEAD(?, ?) OVER ()", argCount: 2},
		{name: "lead default ignore nulls", sql: "SELECT LEAD(?,?,?) IGNORE NULLS OVER ()", function: "LEAD", restored: "SELECT LEAD(?, ?, ?) IGNORE NULLS OVER ()", argCount: 3, ignoreNull: true},
		{name: "lag value", sql: "SELECT LAG(?) OVER ()", function: "LAG", restored: "SELECT LAG(?) OVER ()", argCount: 1},
		{name: "lag default respect nulls", sql: "SELECT LAG(?,?,?) RESPECT NULLS OVER ()", function: "LAG", restored: "SELECT LAG(?, ?, ?) OVER ()", argCount: 3},
		{name: "lag default ignore nulls", sql: "SELECT LAG(?,?,?) IGNORE NULLS OVER ()", function: "LAG", restored: "SELECT LAG(?, ?, ?) IGNORE NULLS OVER ()", argCount: 3, ignoreNull: true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parser.New()
			p.EnableWindowFunc(true)
			n, err := p.ParseOneStmt(tc.sql)
			if err != nil {
				t.Fatal(err)
			}
			call, ok := n.(*dialectast.SelectStmt).Fields.Items[0].Expr.(*dialectast.WindowFuncExpr)
			if !ok || len(call.Name.Parts) != 1 || call.Name.Parts[0].Name != tc.function {
				t.Fatalf("lead/lag window function = %#v", n.(*dialectast.SelectStmt).Fields.Items[0].Expr)
			}
			if len(call.Args) != tc.argCount || call.IgnoreNull != tc.ignoreNull {
				t.Fatalf("args=%#v IgnoreNull=%t", call.Args, call.IgnoreNull)
			}
			for i, arg := range call.Args {
				param, ok := arg.(*dialectast.ParamMarkerExpr)
				if !ok || param.Index != i {
					t.Fatalf("argument %d = %#v, want parameter index %d", i, arg, i)
				}
				if got, err := param.Span().Slice(tc.sql); err != nil || got != "?" {
					t.Fatalf("argument %d span raw=%q error=%v", i, got, err)
				}
			}
			if got, err := call.Name.Parts[0].Span.Slice(tc.sql); err != nil || got != tc.function {
				t.Fatalf("function-name span raw=%q want=%q error=%v", got, tc.function, err)
			}
			if got, err := call.Spec.Span().Slice(tc.sql); err != nil || got != "OVER ()" {
				t.Fatalf("window-spec span raw=%q want=OVER () error=%v", got, err)
			}
			if got, err := call.Span().Slice(tc.sql); err != nil || got != tc.sql[len("SELECT "):] {
				t.Fatalf("window-call span raw=%q want=%q error=%v", got, tc.sql[len("SELECT "):], err)
			}
			before := restoreStmt(t, n)
			if before != tc.restored {
				t.Fatalf("Restore() = %q, want %q", before, tc.restored)
			}
			if _, err := p.ParseOneStmt("SELECT LEAD(?,?,?) IGNORE NULLS OVER ("); err == nil {
				t.Fatal("accepted incomplete LEAD window specification")
			}
			if _, err := p.ParseOneStmt("SELECT LAG(?) OVER ()"); err != nil {
				t.Fatal(err)
			}
			if restoreStmt(t, n) != before {
				t.Fatal("parser reuse changed the retained lead/lag window function")
			}
		})
	}
}

func TestWindowValueFunctionConstructionAndReuse(t *testing.T) {
	for _, tc := range []struct {
		name, sql, function, restored string
		argCount                      int
		window, ignoreNull, fromLast  bool
	}{
		{name: "ntile", sql: "SELECT NTILE(?) OVER ()", function: "NTILE", restored: "SELECT NTILE(?) OVER ()", argCount: 1, window: true},
		{name: "first value ignore nulls", sql: "SELECT FIRST_VALUE(?) IGNORE NULLS OVER ()", function: "FIRST_VALUE", restored: "SELECT FIRST_VALUE(?) IGNORE NULLS OVER ()", argCount: 1, window: true, ignoreNull: true},
		{name: "last value window", sql: "SELECT LAST_VALUE(?) OVER ()", function: "LAST_VALUE", restored: "SELECT LAST_VALUE(?) OVER ()", argCount: 1, window: true},
		{name: "last value window ignore nulls", sql: "SELECT LAST_VALUE(?) IGNORE NULLS OVER ()", function: "LAST_VALUE", restored: "SELECT LAST_VALUE(?) IGNORE NULLS OVER ()", argCount: 1, window: true, ignoreNull: true},
		{name: "last value scalar", sql: "SELECT LAST_VALUE(?)", function: "LAST_VALUE", restored: "SELECT LAST_VALUE(?)", argCount: 1},
		{name: "last value scalar multiple args", sql: "SELECT LAST_VALUE(?,?)", function: "LAST_VALUE", restored: "SELECT LAST_VALUE(?, ?)", argCount: 2},
		{name: "nth value from first", sql: "SELECT NTH_VALUE(?,?) FROM FIRST OVER ()", function: "NTH_VALUE", restored: "SELECT NTH_VALUE(?, ?) OVER ()", argCount: 2, window: true},
		{name: "nth value from last ignore nulls", sql: "SELECT NTH_VALUE(?,?) FROM LAST IGNORE NULLS OVER ()", function: "NTH_VALUE", restored: "SELECT NTH_VALUE(?, ?) FROM LAST IGNORE NULLS OVER ()", argCount: 2, window: true, ignoreNull: true, fromLast: true},
		{name: "lead offset", sql: "SELECT LEAD(?,?) OVER ()", function: "LEAD", restored: "SELECT LEAD(?, ?) OVER ()", argCount: 2, window: true},
		{name: "lead offset and default", sql: "SELECT LEAD(?,?,?) OVER ()", function: "LEAD", restored: "SELECT LEAD(?, ?, ?) OVER ()", argCount: 3, window: true},
		{name: "lag offset and default", sql: "SELECT LAG(?,?,?) OVER ()", function: "LAG", restored: "SELECT LAG(?, ?, ?) OVER ()", argCount: 3, window: true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parser.New()
			p.EnableWindowFunc(true)
			n, err := p.ParseOneStmt(tc.sql)
			if err != nil {
				t.Fatal(err)
			}
			root := n.(*dialectast.SelectStmt).Fields.Items[0].Expr
			var name dialectast.QualifiedName
			var args []dialectast.ExprNode
			var spec *dialectast.WindowSpec
			var ignoreNull, fromLast bool
			switch call := root.(type) {
			case *dialectast.WindowFuncExpr:
				name, args, spec = call.Name, call.Args, &call.Spec
				ignoreNull, fromLast = call.IgnoreNull, call.FromLast
			case *dialectast.FuncCallExpr:
				name, args = call.Name, call.Args
			default:
				t.Fatalf("call type = %T, want window=%t", root, tc.window)
			}
			if _, isWindow := root.(*dialectast.WindowFuncExpr); isWindow != tc.window {
				t.Fatalf("call type = %T, want window=%t", root, tc.window)
			}
			if len(name.Parts) != 1 || name.Parts[0].Name != tc.function {
				t.Fatalf("function name = %#v, want %s", name, tc.function)
			}
			if len(args) != tc.argCount || ignoreNull != tc.ignoreNull || fromLast != tc.fromLast {
				t.Fatalf("args=%#v IgnoreNull=%t FromLast=%t", args, ignoreNull, fromLast)
			}
			for i, arg := range args {
				param, ok := arg.(*dialectast.ParamMarkerExpr)
				if !ok || param.Index != i {
					t.Fatalf("argument %d = %#v, want parameter index %d", i, arg, i)
				}
				if got, err := param.Span().Slice(tc.sql); err != nil || got != "?" {
					t.Fatalf("argument %d span raw=%q error=%v", i, got, err)
				}
			}
			if got, err := name.Parts[0].Span.Slice(tc.sql); err != nil || got != tc.function {
				t.Fatalf("function-name span raw=%q want=%q error=%v", got, tc.function, err)
			}
			if tc.window {
				if got, err := spec.Span().Slice(tc.sql); err != nil || got != "OVER ()" {
					t.Fatalf("window-spec span raw=%q want=OVER () error=%v", got, err)
				}
			}
			wantRoot := tc.sql[len("SELECT "):]
			if got, err := root.Span().Slice(tc.sql); err != nil || got != wantRoot {
				t.Fatalf("call span raw=%q want=%q error=%v", got, wantRoot, err)
			}
			before := restoreStmt(t, n)
			if before != tc.restored {
				t.Fatalf("Restore() = %q, want %q", before, tc.restored)
			}
			if _, err := p.ParseOneStmt("SELECT NTH_VALUE(?,?) FROM LAST IGNORE NULLS OVER ("); err == nil {
				t.Fatal("accepted incomplete NTH_VALUE window specification")
			}
			if _, err := p.ParseOneStmt("SELECT LAST_VALUE(?)"); err != nil {
				t.Fatal(err)
			}
			if restoreStmt(t, n) != before {
				t.Fatal("parser reuse changed the retained window value function")
			}
		})
	}
}

func TestAggregateFunctionConstructionAndReuse(t *testing.T) {
	for _, tc := range []struct {
		name, sql, nameRaw, restored string
		argCount                     int
		distinct, star, window       bool
		groupConcat                  bool
	}{
		{name: "avg distinct", sql: "SELECT AVG(DISTINCT ?)", nameRaw: "AVG", restored: "SELECT AVG(DISTINCT ?)", argCount: 1, distinct: true},
		{name: "avg window", sql: "SELECT AVG(?) OVER ()", nameRaw: "AVG", restored: "SELECT AVG(?) OVER ()", argCount: 1, window: true},
		{name: "bit and", sql: "SELECT BIT_AND(?)", nameRaw: "BIT_AND", restored: "SELECT BIT_AND(?)", argCount: 1},
		{name: "bit and all", sql: "SELECT BIT_AND(ALL ?)", nameRaw: "BIT_AND", restored: "SELECT BIT_AND(?)", argCount: 1},
		{name: "bit or", sql: "SELECT BIT_OR(?)", nameRaw: "BIT_OR", restored: "SELECT BIT_OR(?)", argCount: 1},
		{name: "bit or all", sql: "SELECT BIT_OR(ALL ?)", nameRaw: "BIT_OR", restored: "SELECT BIT_OR(?)", argCount: 1},
		{name: "bit xor", sql: "SELECT BIT_XOR(?)", nameRaw: "BIT_XOR", restored: "SELECT BIT_XOR(?)", argCount: 1},
		{name: "bit xor all", sql: "SELECT BIT_XOR(ALL ?)", nameRaw: "BIT_XOR", restored: "SELECT BIT_XOR(?)", argCount: 1},
		{name: "count distinct list", sql: "SELECT COUNT(DISTINCT ?,?)", nameRaw: "COUNT", restored: "SELECT COUNT(DISTINCT ?, ?)", argCount: 2, distinct: true},
		{name: "count all", sql: "SELECT COUNT(ALL ?)", nameRaw: "COUNT", restored: "SELECT COUNT(?)", argCount: 1},
		{name: "count value", sql: "SELECT COUNT(?)", nameRaw: "COUNT", restored: "SELECT COUNT(?)", argCount: 1},
		{name: "count star", sql: "SELECT COUNT(*)", nameRaw: "COUNT", restored: "SELECT COUNT(*)", star: true},
		{name: "group concat tails", sql: "SELECT GROUP_CONCAT(DISTINCT ?,? ORDER BY ? DESC SEPARATOR '|' LIMIT 2)", nameRaw: "GROUP_CONCAT", restored: "SELECT GROUP_CONCAT(DISTINCT ?, ? ORDER BY ? DESC SEPARATOR '|' LIMIT 2)", argCount: 2, distinct: true, groupConcat: true},
		{name: "group concat window", sql: "SELECT GROUP_CONCAT(?,?) OVER ()", nameRaw: "GROUP_CONCAT", restored: "SELECT GROUP_CONCAT(?, ?) OVER ()", argCount: 2, window: true},
		{name: "max distinct", sql: "SELECT MAX(DISTINCT ?)", nameRaw: "MAX", restored: "SELECT MAX(DISTINCT ?)", argCount: 1, distinct: true},
		{name: "min value", sql: "SELECT MIN(?)", nameRaw: "MIN", restored: "SELECT MIN(?)", argCount: 1},
		{name: "sum distinct", sql: "SELECT SUM(DISTINCT ?)", nameRaw: "SUM", restored: "SELECT SUM(DISTINCT ?)", argCount: 1, distinct: true},
		{name: "population standard deviation", sql: "SELECT STDDEV_POP(?)", nameRaw: "STDDEV_POP", restored: "SELECT STDDEV_POP(?)", argCount: 1},
		{name: "sample standard deviation distinct", sql: "SELECT STDDEV_SAMP(DISTINCT ?)", nameRaw: "STDDEV_SAMP", restored: "SELECT STDDEV_SAMP(DISTINCT ?)", argCount: 1, distinct: true},
		{name: "variance normalizes to var pop", sql: "SELECT VARIANCE(?)", nameRaw: "VARIANCE", restored: "SELECT VAR_POP(?)", argCount: 1},
		{name: "sample variance", sql: "SELECT VAR_SAMP(?)", nameRaw: "VAR_SAMP", restored: "SELECT VAR_SAMP(?)", argCount: 1},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parser.New()
			p.EnableWindowFunc(true)
			n, err := p.ParseOneStmt(tc.sql)
			if err != nil {
				t.Fatal(err)
			}
			root := n.(*dialectast.SelectStmt).Fields.Items[0].Expr
			var name dialectast.QualifiedName
			var args []dialectast.ExprNode
			var distinct, star bool
			var spec *dialectast.WindowSpec
			var orderBy *dialectast.OrderByClause
			var separator dialectast.ExprNode
			var limit *dialectast.Limit
			switch call := root.(type) {
			case *dialectast.AggregateFuncExpr:
				name, args = call.Name, call.Args
				distinct, star = call.Distinct, call.Star
				orderBy, separator, limit = call.OrderBy, call.Separator, call.Limit
			case *dialectast.WindowFuncExpr:
				name, args, spec = call.Name, call.Args, &call.Spec
				distinct, star = call.Distinct, call.Star
				orderBy, separator, limit = call.OrderBy, call.Separator, call.Limit
			default:
				t.Fatalf("aggregate call type = %T", root)
			}
			if _, isWindow := root.(*dialectast.WindowFuncExpr); isWindow != tc.window {
				t.Fatalf("aggregate call type = %T, want window=%t", root, tc.window)
			}
			if len(name.Parts) != 1 {
				t.Fatalf("aggregate name = %#v", name)
			}
			if got, err := name.Parts[0].Span.Slice(tc.sql); err != nil || got != tc.nameRaw {
				t.Fatalf("function-name span raw=%q want=%q error=%v", got, tc.nameRaw, err)
			}
			if len(args) != tc.argCount || distinct != tc.distinct || star != tc.star {
				t.Fatalf("args=%#v distinct=%t star=%t", args, distinct, star)
			}
			for i, arg := range args {
				param, ok := arg.(*dialectast.ParamMarkerExpr)
				if !ok || param.Index != i {
					t.Fatalf("argument %d = %#v, want parameter index %d", i, arg, i)
				}
				if got, err := param.Span().Slice(tc.sql); err != nil || got != "?" {
					t.Fatalf("argument %d span raw=%q error=%v", i, got, err)
				}
			}
			if tc.window {
				if got, err := spec.Span().Slice(tc.sql); err != nil || got != "OVER ()" {
					t.Fatalf("window-spec span raw=%q want=OVER () error=%v", got, err)
				}
			}
			if tc.groupConcat {
				if orderBy == nil || len(orderBy.Items) != 1 || separator == nil || limit == nil {
					t.Fatalf("GROUP_CONCAT tails order=%#v separator=%#v limit=%#v", orderBy, separator, limit)
				}
				orderParam := orderBy.Items[0].OrderItemCore().Expr.(*dialectast.ParamMarkerExpr)
				if orderParam.Index != tc.argCount {
					t.Fatalf("ORDER BY parameter index=%d, want %d", orderParam.Index, tc.argCount)
				}
				if got, err := separator.Span().Slice(tc.sql); err != nil || got != "'|'" {
					t.Fatalf("SEPARATOR span raw=%q error=%v", got, err)
				}
				count, ok := limit.Count.(*dialectast.LiteralExpr)
				if !ok || count.Value != "2" {
					t.Fatalf("GROUP_CONCAT limit count=%#v", limit.Count)
				}
			}
			wantRoot := tc.sql[len("SELECT "):]
			if got, err := root.Span().Slice(tc.sql); err != nil || got != wantRoot {
				t.Fatalf("aggregate span raw=%q want=%q error=%v", got, wantRoot, err)
			}
			before := restoreStmt(t, n)
			if before != tc.restored {
				t.Fatalf("Restore() = %q, want %q", before, tc.restored)
			}
			if _, err := p.ParseOneStmt("SELECT COUNT(DISTINCT *)"); err == nil {
				t.Fatal("accepted COUNT(DISTINCT *)")
			}
			if _, err := p.ParseOneStmt("SELECT SUM(?)"); err != nil {
				t.Fatal(err)
			}
			if restoreStmt(t, n) != before {
				t.Fatal("parser reuse changed the retained aggregate")
			}
		})
	}
}

func TestTemporalFunctionConstructionAndReuse(t *testing.T) {
	for _, tc := range []struct {
		name, sql, function, nameRaw, restored, unit, unitRaw string
		args                                                  []string
		unitInvalid                                           bool
		argsNil                                               bool
	}{
		{name: "current date", sql: "SELECT CURRENT_DATE()", function: "CURRENT_DATE", nameRaw: "CURRENT_DATE", restored: "SELECT CURRENT_DATE()", argsNil: true},
		{name: "curdate alias", sql: "SELECT CURDATE()", function: "CURDATE", nameRaw: "CURDATE", restored: "SELECT CURDATE()", argsNil: true},
		{name: "current time precision", sql: "SELECT CURRENT_TIME(3)", function: "CURRENT_TIME", nameRaw: "CURRENT_TIME", restored: "SELECT CURRENT_TIME(3)", args: []string{"3"}},
		{name: "curtime precision", sql: "SELECT CURTIME(2)", function: "CURTIME", nameRaw: "CURTIME", restored: "SELECT CURTIME(2)", args: []string{"2"}},
		{name: "sysdate precision", sql: "SELECT SYSDATE(6)", function: "SYSDATE", nameRaw: "SYSDATE", restored: "SELECT SYSDATE(6)", args: []string{"6"}},
		{name: "current timestamp precision", sql: "SELECT CURRENT_TIMESTAMP(4)", function: "CURRENT_TIMESTAMP", nameRaw: "CURRENT_TIMESTAMP", restored: "SELECT CURRENT_TIMESTAMP(4)", args: []string{"4"}},
		{name: "current timestamp without precision", sql: "SELECT CURRENT_TIMESTAMP", function: "CURRENT_TIMESTAMP", nameRaw: "CURRENT_TIMESTAMP", restored: "SELECT CURRENT_TIMESTAMP()"},
		{name: "utc timestamp precision", sql: "SELECT UTC_TIMESTAMP(1)", function: "UTC_TIMESTAMP", nameRaw: "UTC_TIMESTAMP", restored: "SELECT UTC_TIMESTAMP(1)", args: []string{"1"}},
		{name: "date typed literal", sql: "SELECT DATE '2026-01-01'", function: "dateliteral", nameRaw: "DATE", restored: "SELECT DATELITERAL('2026-01-01')", args: []string{"'2026-01-01'"}},
		{name: "time typed literal", sql: "SELECT TIME '12:00:00'", function: "timeliteral", nameRaw: "TIME", restored: "SELECT TIMELITERAL('12:00:00')", args: []string{"'12:00:00'"}},
		{name: "timestamp typed literal", sql: "SELECT TIMESTAMP '2026-01-01 12:00:00'", function: "timestampliteral", nameRaw: "TIMESTAMP", restored: "SELECT TIMESTAMPLITERAL('2026-01-01 12:00:00')", args: []string{"'2026-01-01 12:00:00'"}},
		{name: "timestamp add", sql: "SELECT TIMESTAMPADD(DAY, ?, ?)", function: "TIMESTAMPADD", nameRaw: "TIMESTAMPADD", restored: "SELECT TIMESTAMPADD(DAY, ?, ?)", args: []string{"?", "?"}, unit: "DAY", unitRaw: "DAY"},
		{name: "timestamp diff", sql: "SELECT TIMESTAMPDIFF(MONTH, ?, ?)", function: "TIMESTAMPDIFF", nameRaw: "TIMESTAMPDIFF", restored: "SELECT TIMESTAMPDIFF(MONTH, ?, ?)", args: []string{"?", "?"}, unit: "MONTH", unitRaw: "MONTH"},
		{name: "adddate days", sql: "SELECT ADDDATE(?, ?)", function: "ADDDATE", nameRaw: "ADDDATE", restored: "SELECT ADDDATE(?, INTERVAL ? DAY)", args: []string{"?", "?"}, unit: "DAY", unitInvalid: true},
		{name: "subdate days", sql: "SELECT SUBDATE(?, ?)", function: "SUBDATE", nameRaw: "SUBDATE", restored: "SELECT SUBDATE(?, INTERVAL ? DAY)", args: []string{"?", "?"}, unit: "DAY", unitInvalid: true},
		{name: "adddate interval", sql: "SELECT ADDDATE(?, INTERVAL ? HOUR)", function: "ADDDATE", nameRaw: "ADDDATE", restored: "SELECT ADDDATE(?, INTERVAL ? HOUR)", args: []string{"?", "?"}, unit: "HOUR", unitRaw: "HOUR"},
		{name: "subdate interval", sql: "SELECT SUBDATE(?, INTERVAL ? MONTH)", function: "SUBDATE", nameRaw: "SUBDATE", restored: "SELECT SUBDATE(?, INTERVAL ? MONTH)", args: []string{"?", "?"}, unit: "MONTH", unitRaw: "MONTH"},
		{name: "date add interval", sql: "SELECT DATE_ADD(?, INTERVAL ? DAY)", function: "DATE_ADD", nameRaw: "DATE_ADD", restored: "SELECT DATE_ADD(?, INTERVAL ? DAY)", args: []string{"?", "?"}, unit: "DAY", unitRaw: "DAY"},
		{name: "date sub interval", sql: "SELECT DATE_SUB(?, INTERVAL ? YEAR)", function: "DATE_SUB", nameRaw: "DATE_SUB", restored: "SELECT DATE_SUB(?, INTERVAL ? YEAR)", args: []string{"?", "?"}, unit: "YEAR", unitRaw: "YEAR"},
		{name: "extract", sql: "SELECT EXTRACT(DAY FROM ?)", function: "EXTRACT", nameRaw: "EXTRACT", restored: "SELECT EXTRACT(DAY FROM ?)", args: []string{"?"}, unit: "DAY", unitRaw: "DAY"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parser.New()
			n, err := p.ParseOneStmt(tc.sql)
			if err != nil {
				t.Fatal(err)
			}
			root := n.(*dialectast.SelectStmt).Fields.Items[0].Expr
			call, ok := root.(*dialectast.FuncCallExpr)
			if !ok || len(call.Name.Parts) != 1 || call.Name.Parts[0].Name != tc.function {
				t.Fatalf("temporal call = %#v, want %s", root, tc.function)
			}
			if got, err := call.Name.Parts[0].Span.Slice(tc.sql); err != nil || got != tc.nameRaw {
				t.Fatalf("function-name span raw=%q want=%q error=%v", got, tc.nameRaw, err)
			}
			if len(call.Args) != len(tc.args) {
				t.Fatalf("arguments = %#v, want %d", call.Args, len(tc.args))
			}
			if (call.Args == nil) != tc.argsNil {
				t.Fatalf("arguments nil = %t, want %t", call.Args == nil, tc.argsNil)
			}
			for i, want := range tc.args {
				if got, err := call.Args[i].Span().Slice(tc.sql); err != nil || got != want {
					t.Fatalf("argument %d span raw=%q want=%q error=%v", i, got, want, err)
				}
				if want == "?" {
					param, ok := call.Args[i].(*dialectast.ParamMarkerExpr)
					if !ok || param.Index != i {
						t.Fatalf("argument %d = %#v, want parameter index %d", i, call.Args[i], i)
					}
				}
			}
			if call.Unit.Name != tc.unit {
				t.Fatalf("unit = %#v, want %q", call.Unit, tc.unit)
			}
			if tc.unitInvalid {
				if call.Unit.Span.Start >= 0 || call.Unit.Span.End >= 0 {
					t.Fatalf("synthetic unit span = %v, want invalid", call.Unit.Span)
				}
			} else if got, err := call.Unit.Span.Slice(tc.sql); err != nil || got != tc.unitRaw {
				t.Fatalf("unit span raw=%q want=%q error=%v", got, tc.unitRaw, err)
			}
			wantRoot := tc.sql[len("SELECT "):]
			if got, err := root.Span().Slice(tc.sql); err != nil || got != wantRoot {
				t.Fatalf("temporal call span raw=%q want=%q error=%v", got, wantRoot, err)
			}
			before := restoreStmt(t, n)
			if before != tc.restored {
				t.Fatalf("Restore() = %q, want %q", before, tc.restored)
			}
			if _, err := p.ParseOneStmt("SELECT TIMESTAMPADD(DAY, ?,"); err == nil {
				t.Fatal("accepted incomplete temporal function")
			}
			if _, err := p.ParseOneStmt("SELECT CURRENT_DATE()"); err != nil {
				t.Fatal(err)
			}
			if restoreStmt(t, n) != before {
				t.Fatal("parser reuse changed the retained temporal call")
			}
		})
	}
}

func TestStringFunctionAndWeightStringConstruction(t *testing.T) {
	tests := []struct {
		name, sql, restored string
		args                []string
		nameRaw             string
		formatRaw           string
		trim                dialectast.TrimDirectionType
		nullArg             int
		syntheticNull       bool
	}{
		{name: "char synthetic null", sql: "SELECT CHAR(65)", restored: "SELECT CHAR_FUNC(65, NULL)", args: []string{"65"}, nameRaw: "CHAR", nullArg: 1, syntheticNull: true},
		{name: "char charset", sql: "SELECT CHAR(65 USING utf8mb4)", restored: "SELECT CHAR_FUNC(65, 'utf8mb4')", args: []string{"65", "utf8mb4"}, nameRaw: "CHAR"},
		{name: "substring comma without length", sql: "SELECT SUBSTRING('abcd', 2)", restored: "SELECT SUBSTRING('abcd', 2)", args: []string{"'abcd'", "2"}, nameRaw: "SUBSTRING"},
		{name: "substring from without length", sql: "SELECT SUBSTRING('abcd' FROM 2)", restored: "SELECT SUBSTRING('abcd', 2)", args: []string{"'abcd'", "2"}, nameRaw: "SUBSTRING"},
		{name: "substring comma", sql: "SELECT SUBSTRING('abcd', 2, 1)", restored: "SELECT SUBSTRING('abcd', 2, 1)", args: []string{"'abcd'", "2", "1"}, nameRaw: "SUBSTRING"},
		{name: "substr from for", sql: "SELECT SUBSTR('abcd' FROM 2 FOR 1)", restored: "SELECT SUBSTR('abcd', 2, 1)", args: []string{"'abcd'", "2", "1"}, nameRaw: "SUBSTR"},
		{name: "trim source only", sql: "SELECT TRIM(' x ')", restored: "SELECT TRIM(' x ')", args: []string{"' x '"}, nameRaw: "TRIM"},
		{name: "trim from", sql: "SELECT TRIM('x' FROM 'xxx')", restored: "SELECT TRIM('x' FROM 'xxx')", args: []string{"'xxx'", "'x'"}, nameRaw: "TRIM"},
		{name: "trim leading synthetic null", sql: "SELECT TRIM(LEADING FROM 'xxx')", restored: "SELECT TRIM(LEADING FROM 'xxx')", args: []string{"'xxx'"}, nameRaw: "TRIM", trim: dialectast.TrimLeading, nullArg: 1, syntheticNull: true},
		{name: "trim trailing", sql: "SELECT TRIM(TRAILING 'x' FROM 'xxx')", restored: "SELECT TRIM(TRAILING 'x' FROM 'xxx')", args: []string{"'xxx'", "'x'"}, nameRaw: "TRIM", trim: dialectast.TrimTrailing},
		{name: "get format selector", sql: "SELECT GET_FORMAT(DATE, 'USA')", restored: "SELECT GET_FORMAT(DATE, 'USA')", args: []string{"'USA'"}, nameRaw: "GET_FORMAT", formatRaw: "DATE"},
		{name: "position", sql: "SELECT POSITION('a' IN 'banana')", restored: "SELECT POSITION('a' IN 'banana')", args: []string{"'a'", "'banana'"}, nameRaw: "POSITION"},
	}
	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			p := parser.New()
			stmt, err := p.ParseOneStmt(tc.sql)
			if err != nil {
				t.Fatal(err)
			}
			root := stmt.(*dialectast.SelectStmt).Fields.Items[0].Expr
			call, ok := root.(*dialectast.FuncCallExpr)
			if !ok || len(call.Name.Parts) != 1 {
				t.Fatalf("function call = %#v", root)
			}
			if got, err := call.Name.Parts[0].Span.Slice(tc.sql); err != nil || got != tc.nameRaw {
				t.Fatalf("function name span = %q, want %q (error %v)", got, tc.nameRaw, err)
			}
			wantArgs := len(tc.args)
			if tc.syntheticNull {
				wantArgs++
			}
			if len(call.Args) != wantArgs {
				t.Fatalf("args = %#v, want %d entries", call.Args, wantArgs)
			}
			for i, want := range tc.args {
				if got, err := call.Args[i].Span().Slice(tc.sql); err != nil || got != want {
					t.Fatalf("argument %d span = %q, want %q (error %v)", i, got, want, err)
				}
			}
			if tc.syntheticNull {
				null, ok := call.Args[tc.nullArg].(*dialectast.LiteralExpr)
				if !ok || null.Kind != pkast.LiteralNull || null.Span().Start >= 0 || null.Span().End >= 0 {
					t.Fatalf("synthetic NULL argument = %#v", call.Args[tc.nullArg])
				}
			}
			if call.TrimDirection != tc.trim {
				t.Fatalf("trim direction = %v, want %v", call.TrimDirection, tc.trim)
			}
			if tc.formatRaw != "" {
				if call.FormatSelector.Name != tc.formatRaw {
					t.Fatalf("format selector = %#v, want %q", call.FormatSelector, tc.formatRaw)
				}
				if got, err := call.FormatSelector.Span.Slice(tc.sql); err != nil || got != tc.formatRaw {
					t.Fatalf("format selector span = %q, want %q (error %v)", got, tc.formatRaw, err)
				}
			}
			if got, err := root.Span().Slice(tc.sql); err != nil || got != tc.sql[len("SELECT "):] {
				t.Fatalf("function span = %q, want %q (error %v)", got, tc.sql[len("SELECT "):], err)
			}
			if got := restoreStmt(t, stmt); got != tc.restored {
				t.Fatalf("Restore() = %q, want %q", got, tc.restored)
			}
		})
	}

	weightSQL := "SELECT WEIGHT_STRING('a' AS CHAR(3) LEVEL 0 DESC REVERSE, 2 ASC), WEIGHT_STRING('b' AS BINARY(4)), WEIGHT_STRING('c' LEVEL 9-0), WEIGHT_STRING('d', +1, 2.5, 0)"
	p := parser.New()
	stmt, err := p.ParseOneStmt(weightSQL)
	if err != nil {
		t.Fatal(err)
	}
	fields := stmt.(*dialectast.SelectStmt).Fields.Items
	charWeight := fields[0].Expr.(*dialectast.WeightStringExpr)
	wantLevels := []dialectast.WeightStringLevel{
		{Number: 0, Order: dialectast.WeightStringLevelOrderDesc, Reverse: true},
		{Number: 2, Order: dialectast.WeightStringLevelOrderAsc},
	}
	binaryWeight := fields[1].Expr.(*dialectast.WeightStringExpr)
	rangedWeight := fields[2].Expr.(*dialectast.WeightStringExpr)
	paramWeight := fields[3].Expr.(*dialectast.WeightStringExpr)
	t.Run("weight char levels", func(t *testing.T) {
		if charWeight.CastType != dialectast.WeightStringCastChar || charWeight.Length != 3 || !charWeight.HasLevel || len(charWeight.Levels) != 2 || charWeight.Levels[0] != wantLevels[0] || charWeight.Levels[1] != wantLevels[1] {
			t.Fatalf("CHAR cast/levels = %#v", charWeight)
		}
		if got, err := charWeight.Span().Slice(weightSQL); err != nil || got != "WEIGHT_STRING('a' AS CHAR(3) LEVEL 0 DESC REVERSE, 2 ASC)" {
			t.Fatalf("CHAR weight span = %q (error %v)", got, err)
		}
	})
	t.Run("weight binary cast", func(t *testing.T) {
		if binaryWeight.CastType != dialectast.WeightStringCastBinary || binaryWeight.Length != 4 || binaryWeight.HasLevel {
			t.Fatalf("BINARY cast = %#v", binaryWeight)
		}
	})
	t.Run("weight level range", func(t *testing.T) {
		if rangedWeight.LevelRange == nil || *rangedWeight.LevelRange != (dialectast.WeightStringLevelRange{Start: 9, End: 0}) || rangedWeight.Level != 9 {
			t.Fatalf("LEVEL range = %#v", rangedWeight)
		}
	})
	t.Run("weight signed parameter", func(t *testing.T) {
		if got, err := paramWeight.Span().Slice(weightSQL); err != nil || got != "WEIGHT_STRING('d', +1, 2.5, 0)" {
			t.Fatalf("parameterized WEIGHT_STRING span = %q (error %v)", got, err)
		}
		plus, ok := paramWeight.Params[0].(*dialectast.UnaryOperationExpr)
		if !ok || plus == nil {
			t.Fatalf("signed WEIGHT_STRING parameter = %#v", paramWeight.Params[0])
		}
		plusSpan, plusSpanErr := plus.Expr.Span().Slice(weightSQL)
		if plus.Op != pkast.Operator(opcode.Plus) || plusSpanErr != nil || plusSpan != "1" || len(paramWeight.Params) != 3 {
			t.Fatalf("signed WEIGHT_STRING parameter = %#v, inner span %q (%v)", paramWeight.Params[0], plusSpan, plusSpanErr)
		}
		if got, err := plus.Span().Slice(weightSQL); err != nil || got != "+1" {
			t.Fatalf("signed WEIGHT_STRING wrapper span = %q (error %v), want %q", got, err, "+1")
		}
		for i, want := range []string{"2.5", "0"} {
			got, err := paramWeight.Params[i+1].Span().Slice(weightSQL)
			if err != nil || got != want {
				t.Fatalf("parameter %d span = %q, want %q (error %v)", i+1, got, want, err)
			}
		}
	})
	if got := restoreStmt(t, stmt); got != "SELECT WEIGHT_STRING('a' AS CHAR(3) LEVEL 0 DESC REVERSE,2 ASC),WEIGHT_STRING('b' AS BINARY(4)),WEIGHT_STRING('c' LEVEL 9-0),WEIGHT_STRING('d',+1,2.5,0)" {
		t.Fatalf("WEIGHT_STRING Restore() = %q", got)
	}
	before := restoreStmt(t, stmt)
	t.Run("parser recovery and reuse", func(t *testing.T) {
		if _, err := p.ParseOneStmt("SELECT TRIM("); err == nil {
			t.Fatal("accepted incomplete string function")
		}
		if _, err := p.ParseOneStmt("SELECT CHAR(66)"); err != nil {
			t.Fatal(err)
		}
		if got := restoreStmt(t, stmt); got != before {
			t.Fatalf("parser reuse changed retained string/weight expressions: %q != %q", got, before)
		}
	})
}

func TestOtherKeywordAndGenericFunctionConstruction(t *testing.T) {
	for _, tc := range []struct {
		name, sql, restored, function, nameRaw string
		args                                   []string
		argsNil                                bool
	}{
		{
			name: "interval keyword", sql: "SELECT INTERVAL(1,0,1,2)",
			restored: "SELECT INTERVAL(1, 0, 1, 2)", function: "INTERVAL", nameRaw: "INTERVAL",
			args: []string{"1", "0", "1", "2"},
		},
		{
			name: "spatial function", sql: "SELECT POINT(1,2)",
			restored: "SELECT POINT(1, 2)", function: "POINT", nameRaw: "POINT",
			args: []string{"1", "2"},
		},
		{
			name: "user function", sql: "SELECT CURRENT_USER()",
			restored: "SELECT CURRENT_USER()", function: "CURRENT_USER", nameRaw: "CURRENT_USER", argsNil: true,
		},
		{
			name: "bare optional parens", sql: "SELECT CURRENT_DATE",
			restored: "SELECT CURRENT_DATE()", function: "CURRENT_DATE", nameRaw: "CURRENT_DATE", argsNil: true,
		},
		{
			name: "empty optional parens", sql: "SELECT DATABASE()",
			restored: "SELECT DATABASE()", function: "DATABASE", nameRaw: "DATABASE", argsNil: false,
		},
		{
			name: "insert keyword", sql: "SELECT INSERT('Quadratic',3,4,'What')",
			restored: "SELECT INSERT_FUNC('Quadratic', 3, 4, 'What')", function: "insert_func", nameRaw: "INSERT",
			args: []string{"'Quadratic'", "3", "4", "'What'"},
		},
		{
			name: "password keyword", sql: "SELECT PASSWORD('secret')",
			restored: "SELECT PASSWORD_FUNC('secret')", function: "password_func", nameRaw: "PASSWORD",
			args: []string{"'secret'"},
		},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parser.New()
			stmt, err := p.ParseOneStmt(tc.sql)
			if err != nil {
				t.Fatal(err)
			}
			root := stmt.(*dialectast.SelectStmt).Fields.Items[0].Expr
			call, ok := root.(*dialectast.FuncCallExpr)
			if !ok || len(call.Name.Parts) != 1 || call.Name.Parts[0].Name != tc.function {
				t.Fatalf("call = %#v, want %s function", root, tc.function)
			}
			if got, err := call.Name.Parts[0].Span.Slice(tc.sql); err != nil || got != tc.nameRaw {
				t.Fatalf("function-name span = %q, want %q (error %v)", got, tc.nameRaw, err)
			}
			if (call.Args == nil) != tc.argsNil || len(call.Args) != len(tc.args) {
				t.Fatalf("arguments = %#v, want nil=%t and %d entries", call.Args, tc.argsNil, len(tc.args))
			}
			for i, want := range tc.args {
				if got, err := call.Args[i].Span().Slice(tc.sql); err != nil || got != want {
					t.Fatalf("argument %d span = %q, want %q (error %v)", i, got, want, err)
				}
			}
			if got, err := root.Span().Slice(tc.sql); err != nil || got != tc.sql[len("SELECT "):] {
				t.Fatalf("call span = %q, want %q (error %v)", got, tc.sql[len("SELECT "):], err)
			}
			before := restoreStmt(t, stmt)
			if before != tc.restored {
				t.Fatalf("Restore() = %q, want %q", before, tc.restored)
			}
			if _, err := p.ParseOneStmt("SELECT INSERT('broken',"); err == nil {
				t.Fatal("accepted an incomplete keyword function")
			}
			if _, err := p.ParseOneStmt("SELECT DATABASE()"); err != nil {
				t.Fatal(err)
			}
			if got := restoreStmt(t, stmt); got != before {
				t.Fatalf("parser reuse changed retained function: %q != %q", got, before)
			}
		})
	}

	t.Run("mod remains binary operation", func(t *testing.T) {
		const sql = "SELECT MOD(5,3)"
		p := parser.New()
		stmt, err := p.ParseOneStmt(sql)
		if err != nil {
			t.Fatal(err)
		}
		root := stmt.(*dialectast.SelectStmt).Fields.Items[0].Expr
		mod, ok := root.(*dialectast.BinaryOperationExpr)
		if !ok || mod.Op != pkast.Operator(opcode.Mod) {
			t.Fatalf("MOD expression = %#v, want modulo binary node", root)
		}
		if raw, err := root.Span().Slice(sql); err != nil || raw != "MOD(5,3)" {
			t.Fatalf("MOD root span=%q want MOD(5,3), error=%v", raw, err)
		}
		for i, want := range []string{"5", "3"} {
			var expr dialectast.ExprNode
			if i == 0 {
				expr = mod.Left
			} else {
				expr = mod.Right
			}
			if got, err := expr.Span().Slice(sql); err != nil || got != want {
				t.Fatalf("MOD operand %d span = %q, want %q (error %v)", i, got, want, err)
			}
		}
		if got := restoreStmt(t, stmt); got != "SELECT 5%3" {
			t.Fatalf("MOD Restore() = %q", got)
		}
		before := restoreStmt(t, stmt)
		if _, err := p.ParseOneStmt("SELECT MOD(1,"); err == nil {
			t.Fatal("accepted incomplete MOD call")
		}
		if _, err := p.ParseOneStmt("SELECT MOD(2,1)"); err != nil {
			t.Fatal(err)
		}
		if got := restoreStmt(t, stmt); got != before {
			t.Fatalf("parser reuse changed retained MOD: %q != %q", got, before)
		}
	})

	for _, tc := range []struct {
		name, sql, restored string
		withinGroup         bool
	}{
		{
			name: "generic over", sql: "SELECT MY_WINDOW_FN(?) OVER ()",
			restored: "SELECT MY_WINDOW_FN(?) OVER ()",
		},
		{
			name:        "generic within group over",
			sql:         "SELECT PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY score) OVER ()",
			restored:    "SELECT PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY `score`) OVER ()",
			withinGroup: true,
		},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parser.New()
			p.EnableWindowFunc(true)
			stmt, err := p.ParseOneStmt(tc.sql)
			if err != nil {
				t.Fatal(err)
			}
			root := stmt.(*dialectast.SelectStmt).Fields.Items[0].Expr
			window, ok := root.(*dialectast.WindowFuncExpr)
			if !ok || len(window.Name.Parts) != 1 {
				t.Fatalf("generic window call = %#v", root)
			}
			if (window.WithinGroup != nil) != tc.withinGroup {
				t.Fatalf("WITHIN GROUP = %#v, want present=%t", window.WithinGroup, tc.withinGroup)
			}
			if tc.withinGroup {
				if window.Name.Parts[0].Name != "PERCENTILE_CONT" || len(window.Args) != 1 || len(window.WithinGroup.Items) != 1 {
					t.Fatalf("ordered-set window fields = %#v", window)
				}
				if got, err := window.WithinGroup.Items[0].OrderItemCore().Expr.Span().Slice(tc.sql); err != nil || got != "score" {
					t.Fatalf("WITHIN GROUP order expression span = %q (error %v)", got, err)
				}
			} else {
				if window.Name.Parts[0].Name != "MY_WINDOW_FN" || len(window.Args) != 1 {
					t.Fatalf("generic window fields = %#v", window)
				}
				param, ok := window.Args[0].(*dialectast.ParamMarkerExpr)
				if !ok || param.Index != 0 {
					t.Fatalf("generic window argument = %#v", window.Args[0])
				}
			}
			if got, err := window.Spec.Span().Slice(tc.sql); err != nil || got != "OVER ()" {
				t.Fatalf("window spec span = %q (error %v)", got, err)
			}
			if got, err := root.Span().Slice(tc.sql); err != nil || got != tc.sql[len("SELECT "):] {
				t.Fatalf("window call span = %q (error %v)", got, err)
			}
			before := restoreStmt(t, stmt)
			if before != tc.restored {
				t.Fatalf("Restore() = %q, want %q", before, tc.restored)
			}
			if _, err := p.ParseOneStmt("SELECT MY_WINDOW_FN(?) OVER ("); err == nil {
				t.Fatal("accepted an incomplete generic window call")
			}
			if _, err := p.ParseOneStmt("SELECT MY_WINDOW_FN(?) OVER ()"); err != nil {
				t.Fatal(err)
			}
			if got := restoreStmt(t, stmt); got != before {
				t.Fatalf("parser reuse changed retained generic window call: %q != %q", got, before)
			}
		})
	}
}

func TestRemainingSimpleExprForms(t *testing.T) {
	for _, tc := range []struct {
		name, sql, raw, restored string
		mode                     mysql.SQLMode
		check                    func(*testing.T, dialectast.ExprNode, string)
	}{
		{
			name: "cube", sql: "SELECT CUBE(1,2)", raw: "CUBE(1,2)", restored: "SELECT CUBE(1, 2)",
			check: func(t *testing.T, root dialectast.ExprNode, sql string) {
				call, ok := root.(*dialectast.FuncCallExpr)
				if !ok || len(call.Name.Parts) != 1 || call.Name.Parts[0].Name != "CUBE" || len(call.Args) != 2 {
					t.Fatalf("CUBE = %#v", root)
				}
				for i, want := range []string{"1", "2"} {
					if got, err := call.Args[i].Span().Slice(sql); err != nil || got != want {
						t.Fatalf("CUBE argument %d = %q, want %q (error %v)", i, got, want, err)
					}
				}
			},
		},
		{
			name: "rollup", sql: "SELECT ROLLUP(1,2)", raw: "ROLLUP(1,2)", restored: "SELECT ROLLUP(1, 2)",
			check: func(t *testing.T, root dialectast.ExprNode, sql string) {
				call, ok := root.(*dialectast.FuncCallExpr)
				if !ok || len(call.Name.Parts) != 1 || call.Name.Parts[0].Name != "ROLLUP" || len(call.Args) != 2 {
					t.Fatalf("ROLLUP = %#v", root)
				}
			},
		},
		{
			name: "collate", sql: "SELECT 'a' COLLATE utf8mb4_bin", raw: "'a' COLLATE utf8mb4_bin", restored: "SELECT 'a' COLLATE utf8mb4_bin",
			check: func(t *testing.T, root dialectast.ExprNode, sql string) {
				collate, ok := root.(*dialectast.CollateExpr)
				if !ok || collate.Collation != "utf8mb4_bin" {
					t.Fatalf("COLLATE = %#v", root)
				}
				if got, err := collate.Expr.Span().Slice(sql); err != nil || got != "'a'" {
					t.Fatalf("collated expression = %q (error %v)", got, err)
				}
			},
		},
		{
			name: "match natural language", sql: "SELECT MATCH(a) AGAINST('x' IN NATURAL LANGUAGE MODE)", raw: "MATCH(a) AGAINST('x' IN NATURAL LANGUAGE MODE)",
			restored: "SELECT MATCH (`a`) AGAINST ('x')",
			check: func(t *testing.T, root dialectast.ExprNode, sql string) {
				match, ok := root.(*dialectast.MatchAgainst)
				if !ok || match.Modifier != dialectast.MatchAgainstNaturalLanguage || match.QueryExpansion || len(match.Columns) != 1 {
					t.Fatalf("natural MATCH = %#v", root)
				}
				if got, err := match.Expr.Span().Slice(sql); err != nil || got != "'x'" {
					t.Fatalf("MATCH search expression = %q (error %v)", got, err)
				}
			},
		},
		{
			name: "match boolean", sql: "SELECT MATCH(a) AGAINST('x' IN BOOLEAN MODE)", raw: "MATCH(a) AGAINST('x' IN BOOLEAN MODE)",
			restored: "SELECT MATCH (`a`) AGAINST ('x' IN BOOLEAN MODE)",
			check: func(t *testing.T, root dialectast.ExprNode, _ string) {
				match, ok := root.(*dialectast.MatchAgainst)
				if !ok || match.Modifier != dialectast.MatchAgainstBoolean || match.QueryExpansion {
					t.Fatalf("boolean MATCH = %#v", root)
				}
			},
		},
		{
			name: "match query expansion", sql: "SELECT MATCH(a) AGAINST('x' WITH QUERY EXPANSION)", raw: "MATCH(a) AGAINST('x' WITH QUERY EXPANSION)",
			restored: "SELECT MATCH (`a`) AGAINST ('x' WITH QUERY EXPANSION)",
			check: func(t *testing.T, root dialectast.ExprNode, _ string) {
				match, ok := root.(*dialectast.MatchAgainst)
				if !ok || match.Modifier != dialectast.MatchAgainstNaturalLanguage || !match.QueryExpansion {
					t.Fatalf("query-expansion MATCH = %#v", root)
				}
			},
		},
		{
			name: "concatenation", sql: "SELECT 'a' || 'b'", raw: "'a' || 'b'", restored: "SELECT CONCAT('a', 'b')", mode: mysql.ModePipesAsConcat,
			check: func(t *testing.T, root dialectast.ExprNode, sql string) {
				call, ok := root.(*dialectast.FuncCallExpr)
				if !ok || len(call.Name.Parts) != 1 || call.Name.Parts[0].Name != "concat" || call.Name.Parts[0].Span.Valid() || len(call.Args) != 2 {
					t.Fatalf("concatenation = %#v", root)
				}
				for i, want := range []string{"'a'", "'b'"} {
					if got, err := call.Args[i].Span().Slice(sql); err != nil || got != want {
						t.Fatalf("concatenation argument %d = %q, want %q (error %v)", i, got, want, err)
					}
				}
			},
		},
		{
			name: "parentheses source text", sql: "SELECT (1 + 2)", raw: "(1 + 2)", restored: "SELECT (1+2)",
			check: func(t *testing.T, root dialectast.ExprNode, sql string) {
				paren, ok := root.(*dialectast.ParenthesesExpr)
				if !ok || paren.Expr.Text() != "1 + 2" {
					t.Fatalf("parenthesized expression = %#v, inner text=%q", root, paren.Expr.Text())
				}
				if got, err := paren.Expr.Span().Slice(sql); err != nil || got != "1 + 2" {
					t.Fatalf("inner expression span = %q (error %v)", got, err)
				}
			},
		},
		{
			name: "exists", sql: "SELECT EXISTS (SELECT 1)", raw: "EXISTS (SELECT 1)", restored: "SELECT EXISTS (SELECT 1)",
			check: func(t *testing.T, root dialectast.ExprNode, _ string) {
				exists, ok := root.(*dialectast.ExistsSubqueryExpr)
				if !ok || exists.Not {
					t.Fatalf("EXISTS = %#v", root)
				}
				if _, ok := exists.Sel.(*dialectast.SubqueryExpr); !ok {
					t.Fatalf("EXISTS subquery = %T", exists.Sel)
				}
			},
		},
		{
			name: "binary cast", sql: "SELECT BINARY 'x'", raw: "BINARY 'x'", restored: "SELECT BINARY 'x'",
			check: func(t *testing.T, root dialectast.ExprNode, sql string) {
				cast, ok := root.(*dialectast.FuncCastExpr)
				if !ok || cast.FunctionType != dialectast.CastBinaryOperator || cast.Type == nil || cast.Type.Keyword() != "BINARY" {
					t.Fatalf("BINARY cast = %#v", root)
				}
				if got, err := cast.Type.Span().Slice(sql); err != nil || got != "BINARY" {
					t.Fatalf("BINARY type span = %q (error %v)", got, err)
				}
				if got, err := cast.Expr.Span().Slice(sql); err != nil || got != "'x'" {
					t.Fatalf("BINARY operand = %q (error %v)", got, err)
				}
			},
		},
		{
			name: "cast function", sql: "SELECT CAST(1 AS SIGNED)", raw: "CAST(1 AS SIGNED)", restored: "SELECT CAST(1 AS SIGNED)",
			check: func(t *testing.T, root dialectast.ExprNode, sql string) {
				cast, ok := root.(*dialectast.FuncCastExpr)
				if !ok || cast.FunctionType != dialectast.CastFunction || cast.Type == nil || cast.Type.Keyword() != "SIGNED" || cast.TimeZone != nil {
					t.Fatalf("CAST = %#v", root)
				}
				if got, err := cast.Type.Span().Slice(sql); err != nil || got != "SIGNED" {
					t.Fatalf("CAST type span = %q (error %v)", got, err)
				}
			},
		},
		{
			name: "cast time zone", sql: "SELECT CAST(TIMESTAMP'2019-01-01' AT TIME ZONE 'UTC' AS DATETIME(6))",
			raw:      "CAST(TIMESTAMP'2019-01-01' AT TIME ZONE 'UTC' AS DATETIME(6))",
			restored: "SELECT CAST(TIMESTAMPLITERAL('2019-01-01') AT TIME ZONE 'UTC' AS DATETIME(6))",
			check: func(t *testing.T, root dialectast.ExprNode, sql string) {
				cast, ok := root.(*dialectast.FuncCastExpr)
				if !ok || cast.FunctionType != dialectast.CastFunction || cast.TimeZone == nil || cast.TimeZone.Local || cast.TimeZone.Interval {
					t.Fatalf("zoned CAST = %#v", root)
				}
				if got, err := cast.TimeZone.Expr.Span().Slice(sql); err != nil || got != "'UTC'" {
					t.Fatalf("time zone span = %q (error %v)", got, err)
				}
				if got, err := cast.Type.Span().Slice(sql); err != nil || got != "DATETIME(6)" {
					t.Fatalf("zoned CAST type span = %q (error %v)", got, err)
				}
			},
		},
		{
			name: "convert type", sql: "SELECT CONVERT('111', SIGNED)", raw: "CONVERT('111', SIGNED)", restored: "SELECT CONVERT('111', SIGNED)",
			check: func(t *testing.T, root dialectast.ExprNode, _ string) {
				cast, ok := root.(*dialectast.FuncCastExpr)
				if !ok || cast.FunctionType != dialectast.CastConvertFunction || cast.Type == nil || cast.Type.Keyword() != "SIGNED" {
					t.Fatalf("CONVERT type = %#v", root)
				}
			},
		},
		{
			name: "convert using charset", sql: "SELECT CONVERT('x' USING UTF8MB4)", raw: "CONVERT('x' USING UTF8MB4)", restored: "SELECT CONVERT('x' USING UTF8MB4)",
			check: func(t *testing.T, root dialectast.ExprNode, sql string) {
				call, ok := root.(*dialectast.FuncCallExpr)
				if !ok || len(call.Args) != 1 || call.Charset.Name != "utf8mb4" {
					t.Fatalf("CONVERT USING = %#v", root)
				}
				if got, err := call.Charset.Span.Slice(sql); err != nil || got != "UTF8MB4" {
					t.Fatalf("charset span = %q (error %v)", got, err)
				}
			},
		},
		{
			name: "default column", sql: "SELECT DEFAULT(a)", raw: "DEFAULT(a)", restored: "SELECT DEFAULT(`a`)",
			check: func(t *testing.T, root dialectast.ExprNode, _ string) {
				expr, ok := root.(*dialectast.DefaultExpr)
				if !ok || len(expr.Name.Parts) != 1 || expr.Name.Parts[0].Name != "a" {
					t.Fatalf("DEFAULT(column) = %#v", root)
				}
			},
		},
		{
			name: "values column", sql: "SELECT VALUES(a)", raw: "VALUES(a)", restored: "SELECT VALUES(`a`)",
			check: func(t *testing.T, root dialectast.ExprNode, _ string) {
				values, ok := root.(*dialectast.ValuesExpr)
				if !ok || values.Singular || values.Column.Name.Parts[0].Name != "a" {
					t.Fatalf("VALUES(column) = %#v", root)
				}
			},
		},
		{
			name: "value column", sql: "SELECT VALUE(a)", raw: "VALUE(a)", restored: "SELECT VALUE(`a`)",
			check: func(t *testing.T, root dialectast.ExprNode, _ string) {
				values, ok := root.(*dialectast.ValuesExpr)
				if !ok || !values.Singular || values.Column.Name.Parts[0].Name != "a" {
					t.Fatalf("VALUE(column) = %#v", root)
				}
			},
		},
		{
			name: "json extract operator", sql: "SELECT a->'$.x'", raw: "a->'$.x'", restored: "SELECT JSON_EXTRACT(`a`, '$.x')",
			check: func(t *testing.T, root dialectast.ExprNode, sql string) {
				call, ok := root.(*dialectast.FuncCallExpr)
				if !ok || len(call.Name.Parts) != 1 || call.Name.Parts[0].Name != dialectast.JSONExtract || len(call.Args) != 2 {
					t.Fatalf("JSON extract operator = %#v", root)
				}
				for i, want := range []string{"a", "'$.x'"} {
					if got, err := call.Args[i].Span().Slice(sql); err != nil || got != want {
						t.Fatalf("JSON extract argument %d = %q, want %q (error %v)", i, got, want, err)
					}
				}
			},
		},
		{
			name: "json unquote operator", sql: "SELECT a->>'$.x'", raw: "a->>'$.x'", restored: "SELECT JSON_UNQUOTE(JSON_EXTRACT(`a`, '$.x'))",
			check: func(t *testing.T, root dialectast.ExprNode, _ string) {
				call, ok := root.(*dialectast.FuncCallExpr)
				if !ok || len(call.Name.Parts) != 1 || call.Name.Parts[0].Name != dialectast.JSONUnquote || len(call.Args) != 1 {
					t.Fatalf("JSON unquote operator = %#v", root)
				}
				extract, ok := call.Args[0].(*dialectast.FuncCallExpr)
				if !ok || len(extract.Name.Parts) != 1 || extract.Name.Parts[0].Name != dialectast.JSONExtract || extract.Span().Valid() {
					t.Fatalf("synthetic JSON extraction = %#v", call.Args[0])
				}
				wantExtract := &dialectast.FuncCallExpr{
					BaseCallExpr: pkast.BaseCallExpr{Name: extract.Name, Args: extract.Args},
				}
				if !reflect.DeepEqual(extract, wantExtract) {
					t.Fatalf("synthetic JSON extraction base fields = %#v, want %#v", extract, wantExtract)
				}
			},
		},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parser.New()
			if tc.mode != 0 {
				p.SetSQLMode(tc.mode)
			}
			stmt, err := p.ParseOneStmt(tc.sql)
			if err != nil {
				t.Fatal(err)
			}
			root := stmt.(*dialectast.SelectStmt).Fields.Items[0].Expr
			if got, err := root.Span().Slice(tc.sql); err != nil || got != tc.raw {
				t.Fatalf("root span = %q, want %q (error %v)", got, tc.raw, err)
			}
			tc.check(t, root, tc.sql)
			before := restoreStmt(t, stmt)
			if before != tc.restored {
				t.Fatalf("Restore() = %q, want %q", before, tc.restored)
			}
			if _, err := p.ParseOneStmt("SELECT CAST(1 AS)"); err == nil {
				t.Fatal("accepted malformed CAST")
			}
			if _, err := p.ParseOneStmt("SELECT VALUE(next_column)"); err != nil {
				t.Fatal(err)
			}
			if got := restoreStmt(t, stmt); got != before {
				t.Fatalf("parser reuse changed retained expression: %q != %q", got, before)
			}
		})
	}
}
