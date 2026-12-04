package parser_test

import (
	"strings"
	"testing"

	"github.com/mia0x75/myparser/ast"
	parserpkg "github.com/mia0x75/myparser/parser"
	"github.com/mia0x75/parserkit/loc"
)

func TestLimitSharedSyntax(t *testing.T) {
	for _, tc := range []struct {
		name, sql, clause, count, offset string
	}{
		{"select count", "SELECT 1 LIMIT 2", "LIMIT 2", "2", ""},
		{"select comma", "SELECT 1 LIMIT 2,3", "LIMIT 2,3", "3", "2"},
		{"select offset", "SELECT 1 LIMIT 3 OFFSET 2", "LIMIT 3 OFFSET 2", "3", "2"},
		{"set operation", "SELECT 1 UNION SELECT 2 LIMIT 2,3", "LIMIT 2,3", "3", "2"},
		{"update", "UPDATE t SET a=1 LIMIT 2", "LIMIT 2", "2", ""},
		{"delete", "DELETE FROM t WHERE a=1 LIMIT 2", "LIMIT 2", "2", ""},
		{"show errors", "SHOW ERRORS LIMIT 2,3", "LIMIT 2,3", "3", "2"},
		{"show profile", "SHOW PROFILE CPU FOR QUERY 1 LIMIT 2,3", "LIMIT 2,3", "3", "2"},
		{"handler", "HANDLER t READ FIRST LIMIT 3 OFFSET 2", "LIMIT 3 OFFSET 2", "3", "2"},
		{"aggregate", "SELECT GROUP_CONCAT(a LIMIT 3 OFFSET 2) FROM t", "LIMIT 3 OFFSET 2", "3", "2"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			t.Parallel()
			p := parserpkg.New()
			stmt, err := p.ParseOneStmt(tc.sql)
			if err != nil {
				t.Fatal(err)
			}
			var limits []*ast.Limit
			if _, ok := stmt.Accept(extensionVisitor{enter: func(n ast.Node) (ast.Node, bool) {
				if limit, ok := n.(*ast.Limit); ok {
					limits = append(limits, limit)
				}
				return n, false
			}}); !ok || len(limits) != 1 {
				t.Fatalf("LIMIT traversal: ok=%v, found=%d", ok, len(limits))
			}
			limit := limits[0]
			start := strings.Index(tc.sql, tc.clause)
			wantSpan := loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(tc.clause))}
			if limit.Span() != wantSpan {
				t.Fatalf("LIMIT span = %v, want %v", limit.Span(), wantSpan)
			}
			for _, slot := range []struct {
				name string
				expr ast.ExprNode
				want string
			}{{"count", limit.Count, tc.count}, {"offset", limit.Offset, tc.offset}} {
				if slot.want == "" {
					if slot.expr != nil {
						t.Fatalf("unexpected %s: %T", slot.name, slot.expr)
					}
					continue
				}
				literal, ok := slot.expr.(*ast.LiteralExpr)
				if !ok || literal.Value != slot.want {
					t.Fatalf("%s = %+v, want %s", slot.name, slot.expr, slot.want)
				}
			}
			restored := restoreStmt(t, stmt)
			reparsed, err := p.ParseOneStmt(restored)
			if err != nil {
				t.Fatal(err)
			}
			if got := restoreStmt(t, reparsed); got != restored {
				t.Fatalf("LIMIT restore drifted: %q -> %q", restored, got)
			}
			if _, err := p.ParseOneStmt("SELECT ? LIMIT ?"); err != nil {
				t.Fatal(err)
			}
			if limit.Span() != wantSpan || restoreStmt(t, stmt) != restored {
				t.Fatal("parser reuse changed the previous LIMIT")
			}
		})
	}
}

func TestQueryLimitParametersAndReuse(t *testing.T) {
	for _, tc := range []struct {
		name, sql, clause string
		count, offset     int
	}{
		{"select count", "SELECT ? + `名` LIMIT ?", "LIMIT ?", 1, -1},
		{"select comma", "SELECT ? + `名` LIMIT ?,?", "LIMIT ?,?", 2, 1},
		{"select offset", "SELECT ? + `名` LIMIT ? OFFSET ?", "LIMIT ? OFFSET ?", 1, 2},
		{"group count", "(SELECT ? + `名`) LIMIT ?", "LIMIT ?", 1, -1},
		{"group comma", "(SELECT ? + `名`) LIMIT ?,?", "LIMIT ?,?", 2, 1},
		{"group offset", "(SELECT ? + `名`) LIMIT ? OFFSET ?", "LIMIT ? OFFSET ?", 1, 2},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parserpkg.New()
			stmt, err := p.ParseOneStmt(tc.sql)
			if err != nil {
				t.Fatal(err)
			}
			before := restoreStmt(t, stmt)
			if _, err := p.ParseOneStmt(tc.sql + " OFFSET"); err == nil {
				t.Fatal("accepted incomplete offset")
			}
			recovered, err := p.ParseOneStmt("SELECT ?")
			if err != nil || recovered.(*ast.SelectStmt).Fields.Items[0].Expr.(*ast.ParamMarkerExpr).Index != 0 {
				t.Fatalf("parameter state after failure: %v", err)
			}
			var limits []*ast.Limit
			names := 0
			if _, ok := stmt.Accept(extensionVisitor{enter: func(n ast.Node) (ast.Node, bool) {
				switch n := n.(type) {
				case *ast.Limit:
					limits = append(limits, n)
				case *ast.ColumnRef:
					name := n.Name.Parts[0]
					raw, err := name.Span.Slice(tc.sql)
					if err != nil || raw != "`名`" || name.Raw != raw || name.Name != "名" {
						t.Fatalf("column name=%#v raw=%q error=%v", name, raw, err)
					}
					names++
				}
				return n, false
			}}); !ok || len(limits) != 1 || names != 1 {
				t.Fatalf("visitor ok=%v limits=%d names=%d", ok, len(limits), names)
			}
			limit := limits[0]
			if raw, err := limit.Span().Slice(tc.sql); err != nil || raw != tc.clause {
				t.Fatalf("limit span selects %q, want %q, error=%v", raw, tc.clause, err)
			}
			for _, slot := range []struct {
				name  string
				expr  ast.ExprNode
				index int
			}{{"count", limit.Count, tc.count}, {"offset", limit.Offset, tc.offset}} {
				if slot.index < 0 {
					if slot.expr != nil {
						t.Fatalf("unexpected %s: %T", slot.name, slot.expr)
					}
					continue
				}
				param, ok := slot.expr.(*ast.ParamMarkerExpr)
				if !ok || param.Index != slot.index {
					t.Fatalf("%s=%#v, want parameter %d", slot.name, slot.expr, slot.index)
				}
				if raw, err := param.Span().Slice(tc.sql); err != nil || raw != "?" {
					t.Fatalf("%s parameter raw=%q error=%v", slot.name, raw, err)
				}
			}
			if got := restoreStmt(t, stmt); got != before {
				t.Fatalf("retained query changed: %q, want %q", got, before)
			}
		})
	}
}
