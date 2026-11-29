package parser_test

import (
	"testing"

	"github.com/mia0x75/parserkit/loc"

	"github.com/mia0x75/myparser/parser"
)

func TestParseEmptyStatements(t *testing.T) {
	for _, tc := range []struct {
		name string
		sql  string
	}{
		{name: "empty"},
		{name: "comments", sql: "/* lead */ -- trailing\n"},
		{name: "semicolons", sql: ";;;"},
		{name: "comments and semicolons", sql: "; /* gap */ ; -- trailing\n;"},
		{name: "comments and separators", sql: ";; /* empty */ ;"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			shared := parser.New()
			if _, err := shared.Parse("SELECT 1"); err != nil {
				t.Fatal(err)
			}
			stmts, err := shared.Parse(tc.sql)
			if err != nil || stmts != nil {
				t.Fatalf("Parse(%q) = %v, %v, want nil, nil", tc.sql, stmts, err)
			}
		})
	}
}

func TestParseRecoversAfterError(t *testing.T) {
	shared := parser.New()
	if stmts, err := shared.Parse("SELECT 1; SELECT FROM;"); err == nil || stmts != nil {
		t.Fatalf("failed Parse = %v, %v, want no statements and an error", stmts, err)
	}
	const sql = "SELECT 2"
	stmts, err := shared.Parse(sql)
	if err != nil || len(stmts) != 1 {
		t.Fatalf("recovered Parse returned %d statements, error %v", len(stmts), err)
	}
	if got := stmts[0].Text(); got != sql {
		t.Fatalf("recovered statement text = %q, want %q", got, sql)
	}
	if got, want := stmts[0].Span(), (loc.Span{Start: 0, End: loc.ByteOffset(len(sql))}); got != want {
		t.Fatalf("recovered statement span = %v, want %v", got, want)
	}
}
