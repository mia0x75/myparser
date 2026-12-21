package parser

import (
	"github.com/mia0x75/myparser/ast"
	pkast "github.com/mia0x75/parserkit/ast"
	"github.com/mia0x75/parserkit/lex"
	"github.com/mia0x75/parserkit/loc"
)

func syntaxIdent(l yyLexer, name string, span loc.Span) lex.Ident {
	ident := lex.Ident{Name: name, Span: loc.InvalidSpan()}
	src := yyGetParser(l).src
	if !span.Within(len(src)) || span.Empty() {
		return ident
	}
	ident.Span = span
	ident.Raw = src[span.Start:span.End]
	switch ident.Raw[0] {
	case '`':
		ident.Quote = lex.QuoteBacktick
	case '"':
		ident.Quote = lex.QuoteDouble
	case '\'':
		ident.Quote = lex.QuoteSingle
	}
	if ident.Quote != lex.QuoteUnquoted && len(ident.Raw) >= 2 {
		body := ident.Raw[1 : len(ident.Raw)-1]
		if body == name && ident.Raw[len(ident.Raw)-1] == ident.Raw[0] {
			// The scanner may allocate even when no unescaping was needed.
			ident.Name = body
		}
	}
	return ident
}

func functionName(l yyLexer, name string, span loc.Span) ast.QualifiedName {
	return syntaxName(syntaxIdent(l, name, span))
}

func syntaxName(parts ...lex.Ident) ast.QualifiedName {
	name := ast.QualifiedName{Parts: parts, Span: loc.InvalidSpan()}
	for _, part := range parts {
		name.Span = loc.Cover(name.Span, part.Span)
	}
	return name
}

func columnRef(name ast.QualifiedName, span loc.Span) *ast.ColumnRef {
	ref := &ast.ColumnRef{BaseColumnRef: pkast.BaseColumnRef{Name: name}}
	ref.SetSpan(span)
	return ref
}

func namePointer(name ast.QualifiedName) *ast.QualifiedName { return &name }

func syntaxIdentParts(l yyLexer, name string, span loc.Span) (string, loc.Span) {
	ident := syntaxIdent(l, name, span)
	return ident.Name, ident.Span
}

func syntaxIdentFromParts(l yyLexer, name string, span loc.Span) lex.Ident {
	if !span.Valid() || span.Empty() {
		return lex.Ident{Name: name, Span: span}
	}
	return syntaxIdent(l, name, span)
}
