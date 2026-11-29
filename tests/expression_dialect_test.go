package parser_test

import (
	"testing"

	dialectast "github.com/mia0x75/myparser/ast"
	"github.com/mia0x75/myparser/parser"
)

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
