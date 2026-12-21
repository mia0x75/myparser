package parser

import (
	"unicode"

	"github.com/mia0x75/parserkit/loc"
)

// scanner is the private yacc adapter. The raw Lexer owns tokenization; the
// embedded lexer supplies the parser-facing conversion and diagnostics bridge.
type scanner struct {
	*Lexer
	parser *parseState
}

func (s *scanner) Lex(v *yySymType) int {
	tok := s.lex(v)
	s.lastTok = tok
	return tok
}

func (s *scanner) lex(v *yySymType) int {
	tok, pos, lit := s.scan()
	s.lastScanOffset = pos.Offset
	if tok == int(';') {
		s.stmtStart = true
	} else if tok != 0 {
		s.stmtStart = false
	}
	v.offset = pos.Offset
	v.text = lit
	if tok == identifierToken {
		tok = handleIdent(v)
	}
	if tok == identifierToken {
		end := s.r.p.Offset
		if tok1 := s.isTokenIdentifier(lit, pos.Offset); tok1 != 0 {
			tok = tok1
		}
		if s.r.p.Offset != end {
			s.lastScanSpan.End = loc.ByteOffset(s.r.p.Offset)
		}
	}
	v.span = s.lastScanSpan
	if s.sqlMode.HasANSIQuotesMode() && tok == stringLiteralToken && s.r.s[v.offset] == '"' {
		tok = identifierToken
	}
	if tok == concatenationToken && !s.sqlMode.HasPipesAsConcatMode() {
		return logicalOrToken
	}
	if tok == notKeyword && s.sqlMode.HasHighNotPrecedenceMode() {
		return highPrecedenceNotToken
	}
	if tok == int(';') || tok == 0 {
		s.replicationNumbers = false
		s.replicationHeartbeat = false
	}
	if s.replicationNumbers {
		switch tok {
		case masterHeartbeatPeriodKeyword, sourceHeartbeatPeriodKeyword:
			s.replicationHeartbeat = true
		case int(','):
			s.replicationHeartbeat = false
		}
		if !s.replicationHeartbeat && (tok == integerLiteralToken || tok == decimalLiteralToken || tok == floatLiteralToken) {
			return replicationUnsignedToken(v, tok, lit)
		}
	}
	switch tok {
	case integerLiteralToken:
		return toInt(s.Lexer, v, lit)
	case floatLiteralToken:
		return toFloat(s.Lexer, v, lit)
	case decimalLiteralToken:
		return toDecimal(s.Lexer, v, lit)
	case hexLiteralToken:
		return toHex(s.Lexer, v, lit)
	case bitLiteralToken:
		return toBit(s.Lexer, v, lit)
	case singleAtIdentifierToken, doubleAtIdentifierToken, castKeyword, extractKeyword:
		v.value = lit
		return tok
	case nullKeyword:
		v.value = nil
	case quotedIdentifier:
		tok = identifierToken
	}
	if tok == unicode.ReplacementChar && s.r.eof() {
		return 0
	}
	return tok
}

func (s *scanner) Error(msg string) {
	s.Lexer.Error(msg)
}

func (s *scanner) Errorf(format string, args ...interface{}) error {
	return s.Lexer.Errorf(format, args...)
}

func (s *scanner) AppendError(err error) {
	s.Lexer.AppendError(err)
}

func (s *scanner) Errors() (warns []error, errs []error) {
	return s.Lexer.Errors()
}

func (s *scanner) stmtText() string {
	return s.Lexer.stmtText()
}

func (s *scanner) reset(sql string) {
	s.parser = nil
	if s.Lexer == nil {
		s.Lexer = NewLexer(sql)
	} else {
		s.Lexer.reset(sql)
	}
	s.parserMode = true
}
