package parser_test

import (
	"errors"
	"strings"
	"testing"

	"github.com/mia0x75/myparser/mysql"
	"github.com/mia0x75/myparser/parser"
)

func TestScannerPublicDiagnosticsAndInheritance(t *testing.T) {
	source := strings.Repeat("a", 4096)
	scanner := parser.NewLexer(source)
	scanner.SetSQLMode(mysql.ModeANSIQuotes)
	scanner.EnableWindowFunc(true)
	if scanner.NextToken().Kind != identifierToken {
		t.Fatal("large identifier did not scan")
	}
	problem := scanner.Errorf("MOCK_ERROR")
	if message := problem.Error(); !strings.Contains(message, "MOCK_ERROR") || !strings.Contains(message, "total length 4096") || strings.Contains(message, strings.Repeat("a", 2049)) {
		t.Fatalf("diagnostic truncation = %q", message)
	}
	scanner.AppendError(nil)
	scanner.AppendError(problem)
	warns, errs := scanner.Errors()
	if len(warns) != 0 || len(errs) != 1 || !errors.Is(errs[0], problem) {
		t.Fatalf("public diagnostics warnings=%v errors=%v", warns, errs)
	}
	child := scanner.InheritLexer(`"name"`)
	if child.GetSQLMode() != mysql.ModeANSIQuotes || child.NextToken().Kind != identifierToken {
		t.Fatal("inherited scanner lost ANSI identifier mode")
	}
	window := scanner.InheritLexer("ROW_NUMBER")
	if window.NextToken().Kind != windowFunctionTokens["ROW_NUMBER"] {
		t.Fatal("inherited scanner lost window-function mode")
	}
	if warnings, errors := child.Errors(); len(warnings) != 0 || len(errors) != 0 {
		t.Fatalf("inherited scanner retained parent diagnostics: %v/%v", warnings, errors)
	}
}
