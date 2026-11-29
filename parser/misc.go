package parser

import (
	"strings"
	"unicode"
	"unicode/utf8"

	"github.com/mia0x75/myparser/ast"
	"github.com/mia0x75/myparser/charset"
)

func isLetter(ch rune) bool {
	return (ch >= 'a' && ch <= 'z') || (ch >= 'A' && ch <= 'Z')
}

func isDigit(ch rune) bool {
	return ch >= '0' && ch <= '9'
}

func isIdentChar(ch rune) bool {
	return isLetter(ch) || isDigit(ch) || ch == '_' || ch == '$' || isIdentExtend(ch)
}

func isIdentExtend(ch rune) bool {
	// Non-ASCII identifier characters, including non-BMP runes such as 𩸽.
	return ch >= 0x80
}

func isUserVarChar(ch rune) bool {
	return isLetter(ch) || isDigit(ch) || ch == '_' || ch == '$' || ch == '.' || isIdentExtend(ch)
}

type trieNode struct {
	childs [256]*trieNode
	token  int
	fn     func(s *Scanner) (int, Pos, string)
}

var ruleTable trieNode

func initTokenByte(c byte, tok int) {
	if ruleTable.childs[c] == nil {
		ruleTable.childs[c] = &trieNode{}
	}
	ruleTable.childs[c].token = tok
}

func initTokenString(str string, tok int) {
	node := &ruleTable
	for _, c := range str {
		if node.childs[c] == nil {
			node.childs[c] = &trieNode{}
		}
		node = node.childs[c]
	}
	node.token = tok
}

func initTokenFunc(str string, fn func(s *Scanner) (int, Pos, string)) {
	for i := 0; i < len(str); i++ {
		c := str[i]
		if ruleTable.childs[c] == nil {
			ruleTable.childs[c] = &trieNode{}
		}
		ruleTable.childs[c].fn = fn
	}
}

func init() {
	// invalid is a special token defined in grammar.y, when parser meet
	// this token, it will throw an error.
	// set root trie node's token to invalid, so when input match nothing
	// in the trie, invalid will be the default return token.
	ruleTable.token = invalidToken
	initTokenByte('*', int('*'))
	initTokenByte('/', int('/'))
	initTokenByte('+', int('+'))
	initTokenByte('>', int('>'))
	initTokenByte('<', int('<'))
	initTokenByte('(', int('('))
	initTokenByte(')', int(')'))
	initTokenByte(';', int(';'))
	initTokenByte(',', int(','))
	initTokenByte('&', int('&'))
	initTokenByte('%', int('%'))
	initTokenByte(':', int(':'))
	initTokenByte('|', int('|'))
	initTokenByte('!', int('!'))
	initTokenByte('^', int('^'))
	initTokenByte('~', int('~'))
	initTokenByte('\\', int('\\'))
	initTokenByte('?', parameterToken)
	initTokenByte('=', equalToken)
	initTokenByte('{', int('{'))
	initTokenByte('}', int('}'))

	initTokenString("||", concatenationToken)
	initTokenString("&&", logicalAndToken)
	initTokenString("&^", bitClearToken)
	initTokenString(":=", assignmentToken)
	initTokenString("<=>", nullSafeEqualToken)
	initTokenString(">=", greaterEqualToken)
	initTokenString("<=", lessEqualToken)
	initTokenString("!=", notEqualToken)
	initTokenString("<>", notEqualAngleToken)
	initTokenString("<<", shiftLeftToken)
	initTokenString(">>", shiftRightToken)
	initTokenString("\\N", nullKeyword)

	initTokenFunc("@", startWithAt)
	initTokenFunc("/", startWithSlash)
	initTokenFunc("-", startWithDash)
	initTokenFunc("#", startWithSharp)
	initTokenFunc("Xx", startWithXx)
	initTokenFunc("Nn", startWithNn)
	initTokenFunc("Bb", startWithBb)
	initTokenFunc(".", startWithDot)
	initTokenFunc("_$ACDEFGHIJKLMOPQRSTUVWYZacdefghijklmopqrstuvwyz", scanIdentifier)
	initTokenFunc("`", scanQuotedIdent)
	initTokenFunc("0123456789", startWithNumber)
	initTokenFunc("'\"", startString)
}

// diagnosticsStatementItemName validates a GET DIAGNOSTICS statement item.
func diagnosticsStatementItemName(name string) (ast.DiagnosticsItemName, bool) {
	switch strings.ToUpper(name) {
	case "NUMBER", "ROW_COUNT":
		if strings.EqualFold(name, "NUMBER") {
			return ast.DiagnosticsItemNumber, true
		}
		return ast.DiagnosticsItemRowCount, true
	}
	return 0, false
}

// diagnosticsConditionItemName validates a MySQL or MariaDB condition item.
func diagnosticsConditionItemName(name string) (ast.DiagnosticsItemName, bool) {
	switch strings.ToUpper(name) {
	case "CLASS_ORIGIN", "SUBCLASS_ORIGIN", "RETURNED_SQLSTATE",
		"MESSAGE_TEXT", "MYSQL_ERRNO", "CONSTRAINT_CATALOG",
		"CONSTRAINT_SCHEMA", "CONSTRAINT_NAME", "CATALOG_NAME",
		"SCHEMA_NAME", "TABLE_NAME", "COLUMN_NAME", "CURSOR_NAME", "ROW_NUMBER":
		return map[string]ast.DiagnosticsItemName{
			"CLASS_ORIGIN":       ast.DiagnosticsItemClassOrigin,
			"SUBCLASS_ORIGIN":    ast.DiagnosticsItemSubclassOrigin,
			"RETURNED_SQLSTATE":  ast.DiagnosticsItemReturnedSQLState,
			"MESSAGE_TEXT":       ast.DiagnosticsItemMessageText,
			"MYSQL_ERRNO":        ast.DiagnosticsItemMySQLErrno,
			"CONSTRAINT_CATALOG": ast.DiagnosticsItemConstraintCatalog,
			"CONSTRAINT_SCHEMA":  ast.DiagnosticsItemConstraintSchema,
			"CONSTRAINT_NAME":    ast.DiagnosticsItemConstraintName,
			"CATALOG_NAME":       ast.DiagnosticsItemCatalogName,
			"SCHEMA_NAME":        ast.DiagnosticsItemSchemaName,
			"TABLE_NAME":         ast.DiagnosticsItemTableName,
			"COLUMN_NAME":        ast.DiagnosticsItemColumnName,
			"CURSOR_NAME":        ast.DiagnosticsItemCursorName,
			"ROW_NUMBER":         ast.DiagnosticsItemRowNumber,
		}[strings.ToUpper(name)], true
	}
	return 0, false
}

func (s *Scanner) isTokenIdentifier(lit string, offset int) int {
	// An identifier before or after '.' means it is part of a qualified identifier.
	// We do not parse it as keyword.
	next := offset + len(lit)
	if next < len(s.r.s) && s.r.s[next] == '.' {
		return 0
	}
	if offset > 0 && s.r.s[offset-1] == '.' {
		return 0
	}
	buf := &s.buf
	buf.Reset()
	buf.Grow(len(lit))
	data := buf.Bytes()[:len(lit)]
	for i := 0; i < len(lit); i++ {
		if lit[i] >= 'a' && lit[i] <= 'z' {
			data[i] = lit[i] + 'A' - 'a'
		} else {
			data[i] = lit[i]
		}
	}

	checkBtFuncToken := false
	if s.sqlMode.HasIgnoreSpaceMode() {
		for next < len(s.r.s) && unicode.IsSpace(rune(s.r.s[next])) {
			next++
		}
	}
	if next < len(s.r.s) && s.r.s[next] == '(' {
		checkBtFuncToken = true
	}
	if checkBtFuncToken {
		if tok := builtinFunctionTokens[string(data)]; tok != 0 {
			return tok
		}
	}
	tok, ok := keywordTokens[string(data)]
	if !ok && s.supportWindowFunc {
		tok = windowFunctionTokens[string(data)]
	}
	if tok == respectKeyword || tok == ignoreKeyword {
		if s.nullTreatmentFollows() && s.consumeNullsWord() {
			if tok == respectKeyword {
				return respectNullsToken
			}
			return ignoreNullsToken
		}
	}
	return tok
}

// nullTreatmentFollows reports whether a NULL treatment keyword can follow the
// previous token. The treatment follows the closing parenthesis of a function
// call or the FROM FIRST/FROM LAST clause of NTH_VALUE.
func (s *Scanner) nullTreatmentFollows() bool {
	switch s.lastTok {
	case ')', firstKeyword, lastKeyword:
		return true
	}
	return false
}

// consumeNullsWord consumes a NULLS keyword that follows the current word.
// RESPECT NULLS and IGNORE NULLS are the only two-word keywords of the
// grammar and they always follow the closing parenthesis of a function call.
// Merging them keeps the grammar free of the shift/reduce conflict between
// the scalar LAST_VALUE call and the window function null treatment.
func (s *Scanner) consumeNullsWord() bool {
	rest := s.r.s[s.r.p.Offset:]
	i := 0
	for i < len(rest) && (rest[i] == ' ' || rest[i] == '\t' || rest[i] == '\r' || rest[i] == '\n') {
		i++
	}
	if len(rest)-i < len("nulls") || !strings.EqualFold(rest[i:i+len("nulls")], "nulls") {
		return false
	}
	if j := i + len("nulls"); j < len(rest) {
		if r, _ := utf8.DecodeRuneInString(rest[j:]); isIdentExtend(r) {
			return false
		}
	}
	for k := 0; k < i+len("nulls"); k++ {
		s.r.peek()
		s.r.inc()
	}
	return true
}

func handleIdent(lval *yySymType) int {
	s := lval.text
	if strings.EqualFold(s, "_filename") {
		lval.text = "filename"
		return charsetIntroducerToken
	}
	// A character string literal may have an optional character set introducer and COLLATE clause:
	// [_charset_name]'string' [COLLATE collation_name]
	// See https://dev.mysql.com/doc/refman/5.7/en/charset-literal.html
	if !strings.HasPrefix(s, "_") {
		return identifierToken
	}
	cs, _, err := charset.GetCharsetInfo(s[1:])
	if err != nil {
		return identifierToken
	}
	lval.text = cs
	return charsetIntroducerToken
}
