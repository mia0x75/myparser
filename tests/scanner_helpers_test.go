package parser_test

import (
	"runtime"
	"runtime/debug"
	"testing"

	"github.com/mia0x75/myparser/ast"
	"github.com/mia0x75/myparser/mysql"
	parserpkg "github.com/mia0x75/myparser/parser"
)

// Type inference lets callers invoke Lex without naming its private argument type.
func nextScannerToken[T any](lex func(*T) int) int {
	var value T
	return lex(&value)
}

func scannerExpression(t *testing.T, raw string, mode mysql.SQLMode) (ast.ExprNode, string) {
	t.Helper()
	p := parserpkg.New()
	p.SetSQLMode(mode)
	source := "SELECT " + raw
	stmt, err := p.ParseOneStmt(source)
	if err != nil {
		t.Fatalf("parse %q: %v", source, err)
	}
	return stmt.(*ast.SelectStmt).Fields.Items[0].Expr, source
}

func expressionSpelling(t *testing.T, expr ast.ExprNode) string {
	t.Helper()
	switch n := expr.(type) {
	case *ast.LiteralExpr:
		return n.Value
	case *ast.ColumnRef:
		if len(n.Name.Parts) == 1 {
			return n.Name.Parts[0].Name
		}
	}
	t.Fatalf("unexpected expression %T", expr)
	return ""
}

func assertReleasesInput(t *testing.T, work func()) {
	t.Helper()
	runtime.GC()
	runtime.GC()
	previous := debug.SetGCPercent(-1)
	defer debug.SetGCPercent(previous)
	var before, after runtime.MemStats
	runtime.ReadMemStats(&before)
	work()
	// A single collection preserves the pool's victim generation for inspection.
	runtime.GC()
	runtime.ReadMemStats(&after)
	const allowance = 4 << 20
	if after.HeapAlloc > before.HeapAlloc+allowance {
		t.Fatalf("retained %d bytes after releasing large input, allowance %d", after.HeapAlloc-before.HeapAlloc, allowance)
	}
}
