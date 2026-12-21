package parser_test

import (
	"strings"
	"testing"

	"github.com/mia0x75/myparser/ast"
	"github.com/mia0x75/myparser/parser"
	"github.com/mia0x75/parserkit/loc"
)

func TestQuerySourceProcedureAnalyseExtendsQueryRootSpan(t *testing.T) {
	for _, sql := range []string{
		"SELECT 1 PROCEDURE ANALYSE(1) FOR UPDATE",
		"SELECT 1 UNION SELECT 2 PROCEDURE ANALYSE(1) FOR UPDATE",
	} {
		t.Run(sql, func(t *testing.T) {
			stmt := mustParseOne(t, sql)
			if got, err := stmt.Span().Slice(sql); err != nil || got != sql {
				t.Fatalf("query root span = %q/%v, want %q", got, err, sql)
			}
			var clause *ast.ProcedureAnalyseClause
			switch n := stmt.(type) {
			case *ast.SelectStmt:
				clause = n.ProcedureAnalyse
			case *ast.SetOprStmt:
				clause = n.ProcedureAnalyse
			default:
				t.Fatalf("query type = %T", stmt)
			}
			if clause == nil {
				t.Fatal("PROCEDURE ANALYSE clause missing")
			}
			start := strings.Index(sql, "PROCEDURE ANALYSE")
			want := loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(len(sql) - len(" FOR UPDATE"))}
			if clause.Span() != want {
				t.Fatalf("clause span = %v, want %v", clause.Span(), want)
			}
		})
	}
}

func TestQuerySourceRowFieldIntoUsesIdentifierTokenSpan(t *testing.T) {
	const sql = "SELECT 1 INTO rec . fld"
	stmt := mustParseOne(t, sql).(*ast.SelectStmt)
	if stmt.Into == nil || len(stmt.Into.Targets) != 1 {
		t.Fatalf("INTO target = %#v", stmt.Into)
	}
	target := stmt.Into.Targets[0]
	if target.Kind != ast.VariableTargetRowField || len(target.Name.Parts) != 2 {
		t.Fatalf("row-field target = %#v", target)
	}
	for i, raw := range []string{"rec", "fld"} {
		part := target.Name.Parts[i]
		start := strings.Index(sql, raw)
		want := loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(raw))}
		if part.Raw != raw || part.Span != want {
			t.Fatalf("name part %d = %#v, want Raw %q Span %v", i, part, raw, want)
		}
	}
}

func TestQuerySourceExplainRowFieldTargetsShareCorrectProducer(t *testing.T) {
	const sql = "EXPLAIN INTO rec . fld SELECT 1"
	stmt := mustParseOne(t, sql).(*ast.ExplainStmt)
	if stmt.Into == nil || len(stmt.Into.Targets) != 1 || stmt.Into.Targets[0].Kind != ast.VariableTargetRowField {
		t.Fatalf("EXPLAIN target = %#v", stmt)
	}
	target := stmt.Into.Targets[0]
	part := target.Name.Parts[0]
	start := strings.Index(sql, "rec")
	want := loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len("rec"))}
	if part.Raw != "rec" || part.Span != want {
		t.Fatalf("EXPLAIN row-field name = %#v, want Raw rec Span %v", part, want)
	}
}

func TestQuerySourceProcedureAnalyseSharedParserReuse(t *testing.T) {
	p := parser.New()
	const sql = "SELECT 1 PROCEDURE ANALYSE(1)"
	stmt, err := p.ParseOneStmt(sql)
	if err != nil {
		t.Fatal(err)
	}
	if _, err := p.ParseOneStmt("SELECT 2"); err != nil {
		t.Fatal(err)
	}
	if got, err := stmt.Span().Slice(sql); err != nil || got != sql {
		t.Fatalf("retained query span = %q/%v", got, err)
	}
}
