package parser_test

import (
	"testing"

	"github.com/mia0x75/myparser/parser"
	"github.com/mia0x75/parserkit/loc"
)

func TestLexerRawTokenCarriesRawAndSpan(t *testing.T) {
	lexer := parser.NewLexer("SELECT 1")
	first := lexer.NextToken()
	if first.Raw != "SELECT" || first.Span != (loc.Span{Start: 0, End: 6}) {
		t.Fatalf("first token = %+v", first)
	}
	second := lexer.NextToken()
	if second.Raw != "1" || second.Span != (loc.Span{Start: 7, End: 8}) {
		t.Fatalf("second token = %+v", second)
	}
	eof := lexer.NextToken()
	if eof.Raw != "" || eof.Span != (loc.Span{Start: 8, End: 8}) {
		t.Fatalf("EOF token = %+v", eof)
	}
}
