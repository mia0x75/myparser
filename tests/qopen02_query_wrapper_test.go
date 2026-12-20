package parser_test

import (
	"strings"
	"testing"

	"github.com/mia0x75/myparser/ast"
	"github.com/mia0x75/parserkit/loc"
)

func TestQOpen02BareParenthesizedQueryUsesOccurrenceWrapper(t *testing.T) {
	for _, tc := range []struct {
		name, sql, queryText, restored string
		nested                         bool
	}{
		{name: "select", sql: "(SELECT 1)", queryText: "SELECT 1", restored: "(SELECT 1)"},
		{name: "set operation", sql: "(SELECT 1 UNION SELECT 2)", queryText: "SELECT 1 UNION SELECT 2", restored: "(SELECT 1 UNION SELECT 2)"},
		{name: "comments and whitespace", sql: "( /*lead*/ SELECT 1 /*tail*/ )", queryText: "SELECT 1", restored: "(SELECT 1)"},
		{name: "nested parentheses", sql: "((SELECT 1))", queryText: "SELECT 1", restored: "((SELECT 1))", nested: true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			stmt := mustParseOne(t, tc.sql)
			wrapper, ok := stmt.(*ast.QueryTailStmt)
			if !ok || !wrapper.Parenthesized {
				t.Fatalf("root = %T (%#v), want parenthesized QueryTailStmt", stmt, stmt)
			}
			if raw, err := wrapper.Span().Slice(tc.sql); err != nil || raw != tc.sql {
				t.Fatalf("wrapper source = %q, error=%v; want %q", raw, err, tc.sql)
			}
			inner := wrapper.Query
			if tc.nested {
				innerWrapper, ok := inner.(*ast.QueryTailStmt)
				if !ok || !innerWrapper.Parenthesized {
					t.Fatalf("inner = %T, want nested parenthesized wrapper", inner)
				}
				inner = innerWrapper.Query
			}
			if raw, err := inner.Span().Slice(tc.sql); err != nil || raw != tc.queryText {
				t.Fatalf("inner query source = %q, error=%v; want %q", raw, err, tc.queryText)
			}
			if got, want := restoreStmt(t, stmt), tc.restored; got != want {
				t.Fatalf("Restore = %q, want %q", got, want)
			}
		})
	}
}

func TestQOpen02ParenthesizedTailKeepsDistinctWrapperLevels(t *testing.T) {
	for _, tc := range []struct {
		name, sql, restored string
	}{
		{name: "tail inside parentheses", sql: "(SELECT 1 ORDER BY 1 LIMIT 2)", restored: "(SELECT 1 ORDER BY 1 LIMIT 2)"},
		{name: "tail after parentheses", sql: "(SELECT 1) ORDER BY 1 LIMIT 2", restored: "(SELECT 1) ORDER BY 1 LIMIT 2"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			stmt := mustParseOne(t, tc.sql)
			outer, ok := stmt.(*ast.QueryTailStmt)
			if !ok {
				t.Fatalf("root = %T, want QueryTailStmt", stmt)
			}
			if raw, err := outer.Span().Slice(tc.sql); err != nil || raw != tc.sql {
				t.Fatalf("outer source = %q, error=%v; want %q", raw, err, tc.sql)
			}
			if strings.Contains(tc.sql, ") ORDER BY") {
				if outer.Parenthesized || outer.Tail.OrderBy == nil || outer.Tail.Limit == nil {
					t.Fatalf("outer = %#v, want non-parenthesized tail carrier", outer)
				}
				inner, ok := outer.Query.(*ast.QueryTailStmt)
				if !ok || !inner.Parenthesized {
					t.Fatalf("inner = %T, want explicit parenthesized occurrence", outer.Query)
				}
				if raw, err := inner.Span().Slice(tc.sql); err != nil || raw != "(SELECT 1)" {
					t.Fatalf("inner source = %q, error=%v", raw, err)
				}
			} else {
				if !outer.Parenthesized {
					t.Fatalf("outer = %#v, want full parenthesized query wrapper", outer)
				}
				if inner, ok := outer.Query.(*ast.SelectStmt); !ok || inner.OrderBy == nil || inner.Limit == nil {
					t.Fatalf("inner query = %#v, want SELECT with ORDER BY/LIMIT", outer.Query)
				}
			}
			if got := restoreStmt(t, stmt); got != tc.restored {
				t.Fatalf("Restore = %q", got)
			}
		})
	}
}

func TestQOpen02CTEAndWithDoNotDriftInnerSpan(t *testing.T) {
	const cteSQL = "WITH q AS ((SELECT 1)) SELECT * FROM q"
	cte := mustParseOne(t, cteSQL).(*ast.SelectStmt)
	cteQuery := cte.With.WithClauseCore().CTEs[0].CTECore().Query
	cteWrapper, ok := cteQuery.(*ast.QueryTailStmt)
	if !ok || !cteWrapper.Parenthesized {
		t.Fatalf("CTE query = %T, want inner occurrence wrapper", cteQuery)
	}
	if raw, err := cteWrapper.Span().Slice(cteSQL); err != nil || raw != "(SELECT 1)" {
		t.Fatalf("CTE inner wrapper source = %q, error=%v", raw, err)
	}
	if raw, err := cteWrapper.Query.Span().Slice(cteSQL); err != nil || raw != "SELECT 1" {
		t.Fatalf("CTE inner query source = %q, error=%v", raw, err)
	}
	if got := restoreStmt(t, cte); got != "WITH `q` AS ((SELECT 1)) SELECT * FROM `q`" {
		t.Fatalf("CTE Restore = %q", got)
	}

	const withSQL = "WITH q AS (SELECT 1) (SELECT 2)"
	with := mustParseOne(t, withSQL)
	outer, ok := with.(*ast.QueryTailStmt)
	if !ok || outer.Parenthesized || outer.With == nil {
		t.Fatalf("WITH root = %#v, want non-parenthesized WITH carrier", with)
	}
	inner, ok := outer.Query.(*ast.QueryTailStmt)
	if !ok || !inner.Parenthesized {
		t.Fatalf("WITH child = %T, want parenthesized query wrapper", outer.Query)
	}
	if raw, err := outer.Span().Slice(withSQL); err != nil || raw != withSQL {
		t.Fatalf("WITH root source = %q, error=%v", raw, err)
	}
	if raw, err := inner.Span().Slice(withSQL); err != nil || raw != "(SELECT 2)" {
		t.Fatalf("WITH child span drifted to %q, error=%v", raw, err)
	}
	if got := restoreStmt(t, with); got != "WITH `q` AS (SELECT 1) (SELECT 2)" {
		t.Fatalf("WITH Restore = %q", got)
	}
}

func TestQOpen02ProcedureAnalyseUsesOuterCarrier(t *testing.T) {
	const sql = "(SELECT 1) PROCEDURE ANALYSE(1)"
	stmt := mustParseOne(t, sql)
	outer, ok := stmt.(*ast.QueryTailStmt)
	if !ok || outer.Parenthesized || outer.ProcedureAnalyse == nil {
		t.Fatalf("root = %#v, want non-parenthesized procedure carrier", stmt)
	}
	inner, ok := outer.Query.(*ast.QueryTailStmt)
	if !ok || !inner.Parenthesized {
		t.Fatalf("procedure child = %T, want parenthesized wrapper", outer.Query)
	}
	if got, err := inner.Span().Slice(sql); err != nil || got != "(SELECT 1)" {
		t.Fatalf("inner occurrence span = %q, error=%v", got, err)
	}
	if got, err := outer.Span().Slice(sql); err != nil || got != sql {
		t.Fatalf("outer occurrence span = %q, error=%v", got, err)
	}
	if got := restoreStmt(t, stmt); got != "(SELECT 1) PROCEDURE ANALYSE(1)" {
		t.Fatalf("Restore = %q", got)
	}
}

func TestQOpen02VisitorRestoreAndReadOnlyConsumers(t *testing.T) {
	const sql = "( /*lead*/ SELECT 1 /*tail*/ )"
	stmt := mustParseOne(t, sql)
	wrapper, ok := stmt.(*ast.QueryTailStmt)
	if !ok {
		t.Fatalf("root = %T, want QueryTailStmt", stmt)
	}
	wrappers, selects, literals := 0, 0, 0
	if _, ok := stmt.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) {
		switch node.(type) {
		case *ast.QueryTailStmt:
			wrappers++
		case *ast.SelectStmt:
			selects++
		case *ast.LiteralExpr:
			literals++
		}
		return node, false
	}}); !ok || wrappers != 1 || selects != 1 || literals != 1 {
		t.Fatalf("visitor ok=%v wrappers/selects/literals=%d/%d/%d", ok, wrappers, selects, literals)
	}
	if got := restoreStmt(t, stmt); got != "(SELECT 1)" {
		t.Fatalf("Restore = %q", got)
	}
	if !ast.IsReadOnly(wrapper) {
		t.Fatal("parenthesized read-only SELECT was classified as writable")
	}
	if ast.IsReadOnly(mustParseOne(t, "(SELECT 1 FOR UPDATE)")) {
		t.Fatal("parenthesized locking SELECT was classified as read-only")
	}
	if ast.IsReadOnly(mustParseOne(t, "(SELECT 1 INTO @out)")) {
		t.Fatal("parenthesized SELECT INTO was classified as read-only")
	}
	if got, err := wrapper.Span().Slice(sql); err != nil || got != sql {
		t.Fatalf("wrapper source = %q, error=%v", got, err)
	}
	if want := (loc.Span{Start: 0, End: loc.ByteOffset(len(sql))}); wrapper.Span() != want {
		t.Fatalf("wrapper span = %v, want %v", wrapper.Span(), want)
	}
}
