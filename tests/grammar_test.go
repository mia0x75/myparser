package parser_test

import (
	"strings"
	"testing"

	"github.com/mia0x75/myparser/ast"
	parserpkg "github.com/mia0x75/myparser/parser"
)

func TestGrammarOptionalIfExists(t *testing.T) {
	for _, tc := range []struct{ name, prefix, suffix string }{
		{"table", "DROP TABLE ", "t"},
		{"view", "DROP VIEW ", "v"},
		{"user", "DROP USER ", "'operator'"},
		{"role", "DROP ROLE ", "'analyst'"},
		{"reset", "RESET PERSIST ", "max_connections"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			for _, flag := range []bool{false, true} {
				option := ""
				if flag {
					option = "IF EXISTS "
				}
				sql := tc.prefix + option + tc.suffix
				stmt := mustParseOne(t, sql)
				var got bool
				switch n := stmt.(type) {
				case *ast.DropTableStmt:
					got = n.IfExists
				case *ast.DropUserStmt:
					got = n.IfExists
				case *ast.ResetStmt:
					got = n.IfExists
				default:
					t.Fatalf("unexpected statement type %T", stmt)
				}
				if got != flag {
					t.Fatalf("%s: IfExists = %v, want %v", sql, got, flag)
				}
				if span := stmt.Span(); int(span.Start) != 0 || int(span.End) != len(sql) {
					t.Fatalf("%s: statement span = %v", sql, span)
				}
				if restored := restoreStmt(t, stmt); strings.Contains(restored, "IF EXISTS") != flag {
					t.Fatalf("%s: Restore() = %q", sql, restored)
				}
			}
		})
	}
	for _, sql := range []string{"DROP TABLE IF t", "DROP VIEW IF NOT EXISTS v", "RESET PERSIST IF max_connections"} {
		t.Run(sql, func(t *testing.T) {
			if _, err := parserpkg.New().ParseOneStmt(sql); err == nil {
				t.Fatalf("invalid optional clause accepted: %s", sql)
			}
		})
	}
}

func TestGrammarSelectItemSlots(t *testing.T) {
	const sql = "SELECT *, t.*, db.t.*, a AS c"
	stmt := mustParseOne(t, sql).(*ast.SelectStmt)
	if len(stmt.Fields.Items) != 4 {
		t.Fatalf("select item count = %d", len(stmt.Fields.Items))
	}
	for i, raw := range []string{"*", "t.*", "db.t.*", "a AS c"} {
		item := stmt.Fields.Items[i]
		span := item.Span()
		if !span.Within(len(sql)) || sql[span.Start:span.End] != raw {
			t.Fatalf("select item %d span = %v, want %q", i, span, raw)
		}
		if i < 3 {
			wildcard, ok := item.Expr.(*ast.WildcardExpr)
			if !ok || len(wildcard.Qualifier.Parts) != i {
				t.Fatalf("select item %d wildcard = %#v", i, item.Expr)
			}
		} else if item.Alias.Name != "c" {
			t.Fatalf("expression alias = %+v", item.Alias)
		}
	}
	if got := restoreStmt(t, stmt); got != "SELECT *,`t`.*,`db`.`t`.*,`a` AS `c`" {
		t.Fatalf("Restore() = %q", got)
	}
}
