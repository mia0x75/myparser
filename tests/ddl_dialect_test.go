package parser_test

import (
	"testing"

	"github.com/mia0x75/parserkit/loc"

	"github.com/mia0x75/myparser/ast"
	"github.com/mia0x75/myparser/parser"
)

func TestCreateTablePilotMySQL(t *testing.T) {
	p := parser.New()
	t.Run("MariaDB like modifiers", func(t *testing.T) {
		const sql = "CREATE OR REPLACE TEMPORARY TABLE IF NOT EXISTS t (LIKE src)"
		if _, err := p.ParseOneStmtForDialect(sql, parser.DialectMySQL); err == nil {
			t.Fatal("strict MySQL accepted OR REPLACE")
		}

		n, err := p.ParseOneStmtForDialect(sql, parser.DialectMariaDB)
		if err != nil {
			t.Fatal(err)
		}

		stmt := n.(*ast.CreateTableStmt)
		if !stmt.OrReplace || !stmt.Temporary || !stmt.IfNotExists || stmt.Query != nil ||
			stmt.ReferTable == nil || len(stmt.ReferTable.Name.Parts) != 1 || stmt.ReferTable.Name.Parts[0].Name != "src" {
			t.Fatalf("unexpected LIKE statement: %#v", stmt)
		}
	})
	t.Run("MariaDB period elements", func(t *testing.T) {
		const sql = "CREATE TABLE t (a DATE, b DATE, PERIOD FOR p (a, b))"
		if _, err := p.ParseOneStmtForDialect(sql, parser.DialectMySQL); err == nil {
			t.Fatal("strict MySQL accepted PERIOD FOR")
		}
		n, err := p.ParseOneStmtForDialect(sql, parser.DialectMariaDB)
		if err != nil {
			t.Fatal(err)
		}
		stmt := n.(*ast.CreateTableStmt)
		if len(stmt.Columns) != 2 || len(stmt.Periods) != 1 {
			t.Fatalf("unexpected period statement: %#v", stmt)
		}
	})
	t.Run("empty and parenthesized queries", func(t *testing.T) {
		for _, sql := range []string{"CREATE TABLE t", "CREATE TABLE t AS"} {
			if stmt := mustParseOne(t, sql).(*ast.CreateTableStmt); stmt.Query != nil {
				t.Fatalf("%q: unexpected query %T", sql, stmt.Query)
			}
		}
		stmt := mustParseOne(t, "CREATE TABLE t AS (SELECT 1 UNION SELECT 2)").(*ast.CreateTableStmt)
		query, ok := stmt.Query.(*ast.QueryTailStmt)
		if !ok || !query.Parenthesized {
			t.Fatalf("query = %#v, want a parenthesized query", stmt.Query)
		}
		if _, ok := query.Query.(*ast.SetOprStmt); !ok {
			t.Fatalf("parenthesized query body = %T, want a set operation", query.Query)
		}
	})
	t.Run("LIKE rejects a query tail", func(t *testing.T) {
		for _, sql := range []string{"CREATE TABLE t LIKE src AS SELECT 1", "CREATE TABLE t (LIKE src) AS SELECT 1"} {
			if _, err := p.ParseOneStmt(sql); err == nil {
				t.Fatalf("accepted %q", sql)
			}
		}
	})
	t.Run("qualified name span and parameter indexes", func(t *testing.T) {
		const sql = "CREATE TABLE s.表 (id INT)"
		stmt := mustParseOne(t, sql).(*ast.CreateTableStmt)
		if got, want := stmt.Span(), (loc.Span{Start: 0, End: loc.ByteOffset(len(sql))}); got != want {
			t.Fatalf("statement span = %v, want %v", got, want)
		}
		if got, want := stmt.Table.(*ast.TableName).Name.Span, (loc.Span{Start: 13, End: 18}); got != want {
			t.Fatalf("qualified table span = %v, want %v", got, want)
		}
		ctas := mustParseOne(t, "CREATE TABLE `表` AS SELECT ?, ?").(*ast.CreateTableStmt)
		fields := ctas.Query.(*ast.SelectStmt).Fields.Items
		if len(fields) != 2 {
			t.Fatalf("CTAS selected %d fields, want 2", len(fields))
		}
		for i, field := range fields {
			if param, ok := field.Expr.(*ast.ParamMarkerExpr); !ok || param.Index != i {
				t.Errorf("field %d = %#v, want parameter index %d", i, field.Expr, i)
			}
		}
	})
	t.Run("definition and query tail", func(t *testing.T) {
		const sql = "CREATE TABLE t (id INT) ENGINE = InnoDB REPLACE AS SELECT 1"
		stmt := mustParseOne(t, sql).(*ast.CreateTableStmt)
		if len(stmt.Columns) != 1 || len(stmt.Options) != 1 || stmt.Options[0].Tp != ast.TableOptionEngine ||
			stmt.OnDuplicate != ast.OnDuplicateKeyHandlingReplace || stmt.Query == nil {
			t.Fatalf("unexpected CTAS: %#v", stmt)
		}

		reparsed := mustParseOne(t, restoreStmt(t, stmt)).(*ast.CreateTableStmt)
		if len(reparsed.Columns) != 1 || reparsed.Query == nil || reparsed.OnDuplicate != stmt.OnDuplicate {
			t.Fatalf("CTAS changed after Restore: %#v", reparsed)
		}
	})
	for _, tc := range []struct{ name, ddl, diagnostic string }{
		{name: "bad column list", ddl: "CREATE TABLE t (id INT,)", diagnostic: `line 1 column 34 near "); SELECT 2" `},
		{name: "bad period", ddl: "CREATE TABLE t (a DATE, b DATE, PERIOD FOR p (t.a, b))",
			diagnostic: `line 1 column 63 near ")); SELECT 2"PERIOD FOR requires two unqualified column names `},
	} {
		t.Run(tc.name, func(t *testing.T) {
			stmts, warns, err := p.ParseWithWarnings("SELECT 1; " + tc.ddl + "; SELECT 2")
			if stmts != nil || len(warns) != 0 || err == nil || err.Error() != tc.diagnostic {
				t.Fatalf("invalid batch = %v, %v, %q; want nil statements, no warnings and %q", stmts, warns, err, tc.diagnostic)
			}
			if _, err := p.ParseOneStmt("SELECT 1"); err != nil {
				t.Fatal(err)
			}
		})
	}
}
