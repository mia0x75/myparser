package parser

import (
	"crypto/sha256"
	"errors"
	"fmt"
	"github.com/mia0x75/myparser/mysql"
	"github.com/mia0x75/parserkit/loc"
	"strings"
	"testing"
	"unicode"
	"unsafe"
)

func TestTokenID(t *testing.T) {
	for str, tok := range keywordTokens {
		l := NewScanner(str)
		var v yySymType
		tok1 := l.Lex(&v)
		if tok != tok1 {
			t.Errorf("got %#v, want %#v", tok, tok1)
		}
	}
}

func TestNestedExecutableComments(t *testing.T) {
	for _, tc := range []struct {
		name string
		sql  string
	}{
		{name: "mysql-8.4-012967", sql: "select 7 as expected, /*!01000 1 + /*!01000 8 + */ 2 + */ 4 as result"},
		{name: "unversioned", sql: "SELECT /*! 1 + /*! 2 + */ 3 + */ 4"},
		{name: "empty outer", sql: "SELECT /*! /*! 1 */ */"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			parser := New()
			if _, err := parser.ParseOneStmt(tc.sql); err == nil {
				t.Fatal("accepted nested executable comments")
			}
			for _, target := range []Dialect{DialectMySQL, DialectMariaDB} {
				if _, err := parser.ParseOneStmtForDialect(tc.sql, target); err == nil {
					t.Fatalf("%s accepted nested executable comments", target)
				}
			}
			if _, err := parser.ParseOneStmt("SELECT /*!01000 1 + /*!99998 8 + */ 2 + */ 4"); err != nil {
				t.Fatalf("skipped inner comment rejected after failed parse: %v", err)
			}
		})
	}
}

func TestSingleChar(t *testing.T) {
	table := []byte{'|', '&', '-', '+', '*', '/', '%', '^', '~', '(', ',', ')'}
	for _, tok := range table {
		l := NewScanner(string(tok))
		var v yySymType
		tok1 := l.Lex(&v)
		if int(tok) != tok1 {
			t.Errorf("got %#v, want %#v", int(tok), tok1)
		}
	}
}

type testCaseItem struct {
	str string
	tok int
}

func TestSingleCharOther(t *testing.T) {
	table := []testCaseItem{
		{"AT", atKeyword},
		{"?", parameterToken},
		{"PLACEHOLDER", identifierToken},
		{"=", equalToken},
		{".", int('.')},
	}
	runTest(t, table)
}

func TestAtLeadingIdentifier(t *testing.T) {
	table := []testCaseItem{
		{"@", singleAtIdentifierToken},
		{"@''", singleAtIdentifierToken},
		{"@1", singleAtIdentifierToken},
		{"@.1_", singleAtIdentifierToken},
		{"@-1.", singleAtIdentifierToken},
		{"@~", singleAtIdentifierToken},
		{"@$", singleAtIdentifierToken},
		{"@a_3cbbc", singleAtIdentifierToken},
		{"@`a_3cbbc`", singleAtIdentifierToken},
		{"@-3cbbc", singleAtIdentifierToken},
		{"@!3cbbc", singleAtIdentifierToken},
		{"@@global.test", doubleAtIdentifierToken},
		{"@@session.test", doubleAtIdentifierToken},
		{"@@local.test", doubleAtIdentifierToken},
		{"@@test", doubleAtIdentifierToken},
		{"@@global.`test`", doubleAtIdentifierToken},
		{"@@session.`test`", doubleAtIdentifierToken},
		{"@@local.`test`", doubleAtIdentifierToken},
		{"@@`test`", doubleAtIdentifierToken},
	}
	runTest(t, table)
}

func TestUnderscoreCS(t *testing.T) {
	var v yySymType
	scanner := NewScanner(`_utf8"string"`)
	tok := scanner.Lex(&v)
	if tok != charsetIntroducerToken {
		t.Errorf("got %#v, want %#v", tok, charsetIntroducerToken)
	}
	tok = scanner.Lex(&v)
	if tok != stringLiteralToken {
		t.Errorf("got %#v, want %#v", tok, stringLiteralToken)
	}

	scanner.reset("N'string'")
	tok = scanner.Lex(&v)
	if tok != charsetIntroducerToken {
		t.Errorf("got %#v, want %#v", tok, charsetIntroducerToken)
	}
	tok = scanner.Lex(&v)
	if tok != stringLiteralToken {
		t.Errorf("got %#v, want %#v", tok, stringLiteralToken)
	}
}

func TestLiteral(t *testing.T) {
	table := []testCaseItem{
		{`'''a'''`, stringLiteralToken},
		{`''a''`, stringLiteralToken},
		{`""a""`, stringLiteralToken},
		{`\'a\'`, int('\\')},
		{`\"a\"`, int('\\')},
		{"0.2314", decimalLiteralToken},
		{"1234567890123456789012345678901234567890", decimalLiteralToken},
		{"132.313", decimalLiteralToken},
		{"132.3e231", floatLiteralToken},
		{"132.3e-231", floatLiteralToken},
		{"001e-12", floatLiteralToken},
		{"23416", integerLiteralToken},
		{"123test", identifierToken},
		{"123" + string(unicode.ReplacementChar) + "xxx", identifierToken},
		{"0", integerLiteralToken},
		{"0x3c26", hexLiteralToken},
		{"x'13181C76734725455A'", hexLiteralToken},
		{"0b01", bitLiteralToken},
		{fmt.Sprintf("t1%c", 0), identifierToken},
		{"N'some text'", charsetIntroducerToken},
		{"n'some text'", charsetIntroducerToken},
		{"\\N", nullKeyword},
		{".*", int('.')},               // `.`, `*`
		{".1_t_1_x", int('.')},         // `.`, `1_t_1_x`
		{"9e9e", floatLiteralToken},    // 9e9e = 9e9 + e
		{".1e23", floatLiteralToken},   // `.1e23`
		{".123", decimalLiteralToken},  // `.123`
		{".1*23", decimalLiteralToken}, // `.1`, `*`, `23`
		{".1,23", decimalLiteralToken}, // `.1`, `,`, `23`
		{".1 23", decimalLiteralToken}, // `.1`, `23`
		{".1$23", int('.')},            // `.`, `1$23`
		{".1a23", int('.')},            // `.`, `1a23`
		{".1e23$23", int('.')},         // `.`, `1e23$23`
		{".1e23a23", int('.')},         // `.`, `1e23a23`
		{".1C23", int('.')},            // `.`, `1C23`
		{".1\u0081", int('.')},         // `.`, `1\u0081`
		{".1\uff34", int('.')},         // `.`, `1\uff34`
		{`b''`, bitLiteralToken},
		{`b'0101'`, bitLiteralToken},
		{`0b0101`, bitLiteralToken},
	}
	runTest(t, table)
}

func runTest(t *testing.T, table []testCaseItem) {
	var val yySymType
	for _, v := range table {
		l := NewScanner(v.str)
		tok := l.Lex(&val)
		if tok != v.tok {
			t.Errorf("%s: got %#v, want %#v", v.str, tok, v.tok)
		}
	}
}

func TestLexerSuite_Comment(t *testing.T) {

	table := []testCaseItem{
		{"-- select --\n1", integerLiteralToken},
		{"/*!40101 SET character_set_client = utf8 */;", setKeyword},
		{"/*+ BKA(t1) */", hintBeginToken},
		{"/* SET character_set_client = utf8 */;", int(';')},
		{"/* some comments */ SELECT ", selectKeyword},
		{`-- comment continues to the end of line
SELECT`, selectKeyword},
		{`# comment continues to the end of line
SELECT`, selectKeyword},
		{"#comment\n123", integerLiteralToken},
		{"--5", int('-')},
		{"--\nSELECT", selectKeyword},
		{"--\tSELECT", 0},
		{"--\r\nSELECT", selectKeyword},
		{"--", 0},
	}
	runTest(t, table)
}

func TestScanQuotedIdent(t *testing.T) {
	l := NewScanner("`fk`")
	l.r.peek()
	tok, pos, lit := scanQuotedIdent(l)
	if pos.Offset != 0 {
		t.Fatalf("got %#v, want %#v", pos.Offset, 0)
	}
	if tok != quotedIdentifier {
		t.Fatalf("got %#v, want %#v", tok, quotedIdentifier)
	}
	if lit != "fk" {
		t.Fatalf("got %#v, want %#v", lit, "fk")
	}
}

func TestScanString(t *testing.T) {
	table := []struct {
		raw    string
		expect string
	}{
		{`' \n\tTest String'`, " \n\tTest String"},
		{`'\x\B'`, "xB"},
		{`'\0\'\"\b\n\r\t\\'`, "\000'\"\b\n\r\t\\"},
		{`'\Z'`, "\x1a"},
		{`'\%\_'`, `\%\_`},
		{`'hello'`, "hello"},
		{`'"hello"'`, `"hello"`},
		{`'""hello""'`, `""hello""`},
		{`'hel''lo'`, "hel'lo"},
		{`'\'hello'`, "'hello"},
		{`"hello"`, "hello"},
		{`"'hello'"`, "'hello'"},
		{`"''hello''"`, "''hello''"},
		{`"hel""lo"`, `hel"lo`},
		{`"\"hello"`, `"hello`},
		{`'disappearing\ backslash'`, "disappearing backslash"},
		{"'한국의中文UTF8およびテキストトラック'", "한국의中文UTF8およびテキストトラック"},
		{"'\\a\x90'", "a\x90"},
		//nolint:staticcheck // ST1018: intentional test of raw control characters in string literals
		{`"\aèàø»"`, `aèàø»`},
	}

	for _, v := range table {
		l := NewScanner(v.raw)
		tok, pos, lit := l.scan()
		if tok != stringLiteralToken {
			t.Fatalf("got %#v, want %#v", tok, stringLiteralToken)
		}
		if pos.Offset != 0 {
			t.Fatalf("got %#v, want %#v", pos.Offset, 0)
		}
		if lit != v.expect {
			t.Fatalf("got %#v, want %#v", lit, v.expect)
		}
	}
}

func TestLexerSuite_Identifier(t *testing.T) {
	replacementString := string(unicode.ReplacementChar) + "xxx"
	table := [][2]string{
		{`哈哈`, "哈哈"},
		{"`numeric`", "numeric"},
		{"\r\n \r \n \tthere\t \n", "there"},
		{`5number`, `5number`},
		{"1_x", "1_x"},
		{"0_x", "0_x"},
		{replacementString, replacementString},
		{"9e", "9e"},
		{"0b", "0b"},
		{"0b123", "0b123"},
		{"0b1ab", "0b1ab"},
		{"0B01", "0B01"},
		{"0x", "0x"},
		{"0x7fz3", "0x7fz3"},
		{"023a4", "023a4"},
		{"9eTSs", "9eTSs"},
		{fmt.Sprintf("t1%cxxx", 0), "t1"},
	}
	l := &Scanner{}
	for _, item := range table {
		l.reset(item[0])
		var v yySymType
		tok := l.Lex(&v)
		if tok != identifierToken {
			t.Fatalf("got %#v, want %#v", tok, identifierToken)
		}
		if v.text != item[1] {
			t.Fatalf("got %#v, want %#v", v.text, item[1])
		}
	}
}

func TestSpecialComment(t *testing.T) {
	l := NewScanner("/*!40101 select\n5*/")
	tok, pos, lit := l.scan()
	if tok != identifierToken {
		t.Fatalf("got %#v, want %#v", tok, identifierToken)
	}
	if lit != "select" {
		t.Fatalf("got %#v, want %#v", lit, "select")
	}
	if pos != (Pos{0, 0, 9}) {
		t.Fatalf("got %#v, want %#v", pos, Pos{0, 0, 9})
	}

	tok, pos, lit = l.scan()
	if tok != integerLiteralToken {
		t.Fatalf("got %#v, want %#v", tok, integerLiteralToken)
	}
	if lit != "5" {
		t.Fatalf("got %#v, want %#v", lit, "5")
	}
	if pos != (Pos{1, 1, 16}) {
		t.Fatalf("got %#v, want %#v", pos, Pos{1, 1, 16})
	}
}

func TestScannerResetTokenContext(t *testing.T) {
	l := NewScanner(")")
	l.EnableWindowFunc(true)
	var value yySymType
	if tok := l.Lex(&value); tok != ')' {
		t.Fatal(tok)
	}
	l.reset("RESPECT NULLS")
	if tok := l.Lex(&value); tok == respectNullsToken {
		t.Fatal("NULL treatment context leaked across reset")
	}
}

func TestOptimizerHint(t *testing.T) {
	l := NewScanner("  /*+ BKA(t1) */")
	tokens := []struct {
		tok int
		lit string
		pos int
	}{
		{hintBeginToken, "", 2},
		{identifierToken, "BKA", 6},
		{int('('), "(", 9},
		{identifierToken, "t1", 10},
		{int(')'), ")", 12},
		{hintEndToken, "", 14},
	}
	for i := 0; ; i++ {
		tok, pos, lit := l.scan()
		if tok == 0 {
			return
		}
		if tok != tokens[i].tok {
			t.Fatalf("%s: got %#v, want %#v", fmt.Sprintf("%d", i), tok, tokens[i].tok)
		}
		if lit != tokens[i].lit {
			t.Fatalf("%s: got %#v, want %#v", fmt.Sprintf("%d", i), lit, tokens[i].lit)
		}
		if pos.Offset != tokens[i].pos {
			t.Fatalf("%s: got %#v, want %#v", fmt.Sprintf("%d", i), pos.Offset, tokens[i].pos)
		}
	}
}

func TestInt(t *testing.T) {
	tests := []struct {
		input  string
		expect uint64
	}{
		{"01000001783", 1000001783},
		{"00001783", 1783},
		{"0", 0},
		{"0000", 0},
		{"01", 1},
		{"10", 10},
	}
	scanner := NewScanner("")
	for _, tt := range tests {
		var v yySymType
		scanner.reset(tt.input)
		tok := scanner.Lex(&v)
		if tok != integerLiteralToken {
			t.Fatalf("got %#v, want %#v", tok, integerLiteralToken)
		}
		switch i := v.value.(type) {
		case int64:
			if uint64(i) != tt.expect {
				t.Fatalf("got %#v, want %#v", uint64(i), tt.expect)
			}
		case uint64:
			if i != tt.expect {
				t.Fatalf("got %#v, want %#v", i, tt.expect)
			}
		default:
			t.Fail()
		}
	}
}

func TestLexerSuite_SQLModeANSIQuotes(t *testing.T) {
	tests := []struct {
		input string
		tok   int
		ident string
	}{
		{`"identifier"`, identifierToken, "identifier"},
		{"`identifier`", identifierToken, "identifier"},
		{`"identifier""and"`, identifierToken, `identifier"and`},
		{`'string''string'`, stringLiteralToken, "string'string"},
		{`"identifier"'and'`, identifierToken, "identifier"},
		{`'string'"identifier"`, stringLiteralToken, "string"},
	}
	scanner := NewScanner("")
	scanner.SetSQLMode(mysql.ModeANSIQuotes)
	for _, tt := range tests {
		var v yySymType
		scanner.reset(tt.input)
		tok := scanner.Lex(&v)
		if tok != tt.tok {
			t.Fatalf("got %#v, want %#v", tok, tt.tok)
		}
		if v.text != tt.ident {
			t.Fatalf("got %#v, want %#v", v.text, tt.ident)
		}
	}
	scanner.reset(`'string' 'string'`)
	var v yySymType
	tok := scanner.Lex(&v)
	if tok != stringLiteralToken {
		t.Fatalf("got %#v, want %#v", tok, stringLiteralToken)
	}
	if v.text != "string" {
		t.Fatalf("got %#v, want %#v", v.text, "string")
	}
	tok = scanner.Lex(&v)
	if tok != stringLiteralToken {
		t.Fatalf("got %#v, want %#v", tok, stringLiteralToken)
	}
	if v.text != "string" {
		t.Fatalf("got %#v, want %#v", v.text, "string")
	}
}

func TestIllegal(t *testing.T) {
	table := []testCaseItem{
		{"'", 0},
		{"'fu", 0},
		{"'\\n", 0},
		{"'\\", 0},
		{fmt.Sprintf("%c", 0), invalidToken},
		{"`", 0},
		{`"`, 0},
		{"@`", 0},
		{"@'", 0},
		{`@"`, 0},
		{"@@`", 0},
		{"@@global.`", 0},
	}
	runTest(t, table)
}

func TestScannerEmptyStatementText(t *testing.T) {
	var scanner Scanner
	scanner.reset("")
	if got := scanner.stmtText(); got != "" {
		t.Fatalf("empty scanner text: %q", got)
	}
}

func TestScannerResetReleasesDiagnostics(t *testing.T) {
	scanner := NewScanner("SELECT 1")
	scanner.errs = append(scanner.errs, errors.New("MOCK_ERROR"))
	scanner.warns = append(scanner.warns, errors.New("MOCK_WARNING"))
	errorsBacking, warningsBacking := scanner.errs, scanner.warns
	scanner.reset("SELECT 2")
	if len(scanner.errs) != 0 || len(scanner.warns) != 0 {
		t.Fatal("reset kept diagnostics")
	}
	if errorsBacking[0] != nil || warningsBacking[0] != nil {
		t.Fatal("reset retained diagnostic references in backing arrays")
	}
}

func TestScannerResetDropsLargeBuffer(t *testing.T) {
	scanner := NewScanner("'" + strings.Repeat("a\\n", 40000) + "'")
	var v yySymType
	scanner.Lex(&v)
	if scanner.buf.Cap() <= maxRetainedScanBuffer {
		t.Fatal("test input did not grow the decode buffer")
	}
	scanner.reset("")
	if scanner.buf.Cap() > maxRetainedScanBuffer {
		t.Fatalf("reset kept a %d byte decode buffer", scanner.buf.Cap())
	}
}

func TestNormalizeClearsTokenReferences(t *testing.T) {
	d := &sqlDigester{lexer: NewScanner(""), hasher: sha256.New()}
	d.doNormalize("/*" + strings.Repeat("x", 1<<16) + "*/ SELECT 1")
	for i, token := range d.tokens[:cap(d.tokens)] {
		if token.lit != "" || token.tok != 0 {
			t.Fatalf("slot %d kept token %#v", i, token)
		}
	}
}

func TestUnterminatedTokensRejected(t *testing.T) {
	for _, sql := range []string{
		"SELECT 1 `unterminated",
		"SELECT 1 X'AB",
		"SELECT 1 B'01",
	} {
		t.Run(sql, func(t *testing.T) {
			if _, err := New().ParseOneStmt(sql); err == nil {
				t.Fatalf("accepted truncated input %q", sql)
			}
		})
	}
}

func TestLastErrorAsWarnReleasesErrorSlot(t *testing.T) {
	st := &parseState{}
	err := errors.New("MOCK_ERROR")
	st.lexer.errs = append(st.lexer.errs, err)
	backing := st.lexer.errs
	st.lastErrorAsWarn()
	if len(st.lexer.errs) != 0 || len(st.lexer.warns) != 1 || st.lexer.warns[0] != err {
		t.Fatal("diagnostic promotion lost the warning")
	}
	if backing[0] != nil {
		t.Fatal("promotion retained a duplicate error reference")
	}
}

func TestSpanLexicalSpelling(t *testing.T) {
	for _, tc := range []struct {
		name, sql, lit, raw string
		tok, skip           int
		mode                mysql.SQLMode
		target              Dialect
	}{
		{name: "identifier", sql: "abc", tok: identifierToken, lit: "abc", raw: "abc"},
		{name: "keyword", sql: "SELECT", tok: selectKeyword, lit: "SELECT", raw: "SELECT"},
		{name: "insert keyword", sql: "INSERT", tok: insertKeyword, lit: "INSERT", raw: "INSERT"},
		{name: "update keyword", sql: "UPDATE", tok: updateKeyword, lit: "UPDATE", raw: "UPDATE"},
		{name: "delete keyword", sql: "DELETE", tok: deleteKeyword, lit: "DELETE", raw: "DELETE"},
		{name: "replace keyword", sql: "REPLACE", tok: replaceKeyword, lit: "REPLACE", raw: "REPLACE"},
		{name: "backtick", sql: "`a``b`", tok: identifierToken, lit: "a`b", raw: "`a``b`"},
		{name: "empty backtick", sql: "``", tok: identifierToken, raw: "``"},
		{name: "string", sql: "'abc'", tok: stringLiteralToken, lit: "abc", raw: "'abc'"},
		{name: "double quote", sql: `"abc"`, tok: stringLiteralToken, lit: "abc", raw: `"abc"`},
		{name: "empty string", sql: "''", tok: stringLiteralToken, raw: "''"},
		{name: "doubled quote", sql: "'a''b'", tok: stringLiteralToken, lit: "a'b", raw: "'a''b'"},
		{name: "doubled double quote", sql: `"a""b"`, tok: stringLiteralToken, lit: `a"b`, raw: `"a""b"`},
		{name: "escape", sql: `'a\nb'`, tok: stringLiteralToken, lit: "a\nb", raw: `'a\nb'`},
		{name: "no escape mode", sql: `'a\nb'`, tok: stringLiteralToken, lit: `a\nb`, raw: `'a\nb'`, mode: mysql.ModeNoBackslashEscapes},
		{name: "ANSI quote", sql: `"a""b"`, tok: identifierToken, lit: `a"b`, raw: `"a""b"`, mode: mysql.ModeANSIQuotes},
		{name: "empty ANSI quote", sql: `""`, tok: identifierToken, raw: `""`, mode: mysql.ModeANSIQuotes},
		{name: "ANSI backslash", sql: `"a\nb"`, tok: identifierToken, lit: `a\nb`, raw: `"a\nb"`, mode: mysql.ModeANSIQuotes},
		{name: "ANSI backslash doubled", sql: `"a\\b"`, tok: identifierToken, lit: `a\\b`, raw: `"a\\b"`, mode: mysql.ModeANSIQuotes},
		{name: "double quote string escape", sql: `"a\nb"`, tok: stringLiteralToken, lit: "a\nb", raw: `"a\nb"`},
		{name: "UTF8 identifier", sql: " 名字", tok: identifierToken, lit: "名字", raw: "名字"},
		{name: "UTF8 string", sql: "'名字'", tok: stringLiteralToken, lit: "名字", raw: "'名字'"},
		{name: "hex", sql: "X'12'", tok: hexLiteralToken, lit: "X'12'", raw: "X'12'"},
		{name: "bit", sql: "B'01'", tok: bitLiteralToken, lit: "B'01'", raw: "B'01'"},
		{name: "decimal", sql: "1.20", tok: decimalLiteralToken, lit: "1.20", raw: "1.20"},
		{name: "parameter", sql: "?", tok: parameterToken, raw: "?", lit: "?"},
		{name: "line comment", sql: "-- comment\nSELECT", tok: selectKeyword, lit: "SELECT", raw: "SELECT"},
		{name: "hash comment", sql: "# comment\nSELECT", tok: selectKeyword, lit: "SELECT", raw: "SELECT"},
		{name: "block comment", sql: "/* skipped */ SELECT", tok: selectKeyword, lit: "SELECT", raw: "SELECT"},
		{name: "MySQL comment", sql: "/*!50000 `a``b` */", tok: identifierToken, lit: "a`b", raw: "`a``b`", target: DialectMySQL},
		{name: "nested ordinary comment", sql: "/*! /* skipped */ `a``b` */", tok: identifierToken, lit: "a`b", raw: "`a``b`"},
		{name: "MariaDB comment", sql: "/*M! `a``b` */", tok: identifierToken, lit: "a`b", raw: "`a``b`", target: DialectMariaDB},
		{name: "skipped MariaDB comment", sql: "/*M! `a``b` */ x", tok: identifierToken, lit: "x", raw: "x", target: DialectMySQL},
		{name: "respect nulls", sql: "LAST_VALUE(x) RESPECT NULLS", skip: 4, tok: respectNullsToken, lit: "RESPECT", raw: "RESPECT NULLS"},
		{name: "ignore nulls", sql: "LAST_VALUE(x) IGNORE\t\nNULLS", skip: 4, tok: ignoreNullsToken, lit: "IGNORE", raw: "IGNORE\t\nNULLS"},
		{name: "nulls without follow", sql: "RESPECT NULLS", tok: respectKeyword, lit: "RESPECT", raw: "RESPECT"},
		{name: "nulls Unicode boundary", sql: "LAST_VALUE(x) IGNORE NULLS名", skip: 4, tok: ignoreKeyword, lit: "IGNORE", raw: "IGNORE"},
		// The old boundary check merges an ASCII suffix; this batch must not fix it.
		{name: "nulls ASCII suffix", sql: "LAST_VALUE(x) IGNORE NULLSxyz", skip: 5, tok: identifierToken, lit: "xyz", raw: "xyz"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			s := NewScanner(tc.sql)
			s.sqlMode, s.target, s.supportWindowFunc = tc.mode, tc.target, true
			var v yySymType
			for range tc.skip {
				s.Lex(&v)
			}
			tok := s.Lex(&v)
			start := strings.Index(tc.sql, tc.raw)
			want := loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(tc.raw))}
			if tok != tc.tok || v.text != tc.lit || v.offset != start || v.span != want {
				t.Fatalf("got token=%d lit=%q offset=%d span=%v, want %d %q %d %v", tok, v.text, v.offset, v.span, tc.tok, tc.lit, start, want)
			}
			raw, err := v.span.Slice(tc.sql)
			if err != nil || raw != tc.raw {
				t.Fatalf("raw = %q, %v; want %q", raw, err, tc.raw)
			}
		})
	}
}

func TestSpanHintMarkersAndBody(t *testing.T) {
	for _, sql := range []string{"/*+ a(1) */ x", "/*+ \x00 a(1) */ x"} {
		t.Run(sql, func(t *testing.T) {
			s := NewScanner(sql)
			var v yySymType
			type hintToken struct {
				tok      int
				lit, raw string
			}
			want := []hintToken{{hintBeginToken, "", "/*+"}}
			if strings.ContainsRune(sql, 0) {
				want = append(want, hintToken{invalidToken, "", "\x00"})
			}
			want = append(want, []hintToken{
				{identifierToken, "a", "a"}, {'(', "(", "("}, {integerLiteralToken, "1", "1"},
				{')', ")", ")"}, {hintEndToken, "", "*/"}, {identifierToken, "x", "x"},
			}...)
			for _, w := range want {
				tok := s.Lex(&v)
				start := strings.Index(sql, w.raw)
				span := loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(w.raw))}
				if tok != w.tok || v.text != w.lit || v.offset != start || v.span != span {
					t.Fatalf("got token=%d lit=%q offset=%d span=%v, want %d %q %d %v", tok, v.text, v.offset, v.span, w.tok, w.lit, start, span)
				}
			}
			if tok := s.Lex(&v); tok != 0 || v.span != loc.InvalidSpan() {
				t.Fatalf("EOF = %d, %v", tok, v.span)
			}
		})
	}
}

func TestSpanDelimiterKeepsLegacyOffset(t *testing.T) {
	sql := "DELIMITER $$\n1$$\nDELIMITER ;\n2;"
	var s Scanner
	s.reset(sql)
	var v yySymType
	for _, w := range []struct {
		tok        int
		lit, raw   string
		start, end int
		offset     int
	}{
		{integerLiteralToken, "1", "1", 13, 14, 13}, {';', "", "$$", 14, 16, 16},
		{integerLiteralToken, "2", "2", 29, 30, 29}, {';', ";", ";", 30, 31, 30},
	} {
		tok := s.Lex(&v)
		span := loc.Span{Start: loc.ByteOffset(w.start), End: loc.ByteOffset(w.end)}
		if tok != w.tok || v.text != w.lit || v.offset != w.offset || v.span != span {
			t.Fatalf("got token=%d lit=%q offset=%d span=%v, want %d %q %d %v", tok, v.text, v.offset, v.span, w.tok, w.lit, w.offset, span)
		}
		raw, err := v.span.Slice(sql)
		if err != nil || raw != w.raw {
			t.Fatalf("delimiter raw = %q, %v", raw, err)
		}
	}
}

func TestSpanErrorsAndEOF(t *testing.T) {
	for _, tc := range []struct {
		name, sql string
		tok, errs int
		span      loc.Span
	}{
		{"empty", "", 0, 0, loc.InvalidSpan()},
		{"whitespace", " \n\t", 0, 0, loc.InvalidSpan()},
		{"unterminated backtick", "`abc", 0, 1, loc.Span{Start: 0, End: 4}},
		{"unterminated string", "'abc", 0, 1, loc.Span{Start: 0, End: 4}},
		{"unterminated comment", "/* abc", 0, 1, loc.Span{Start: 0, End: 6}},
		{"unconsumed invalid", "\x00", invalidToken, 0, loc.Span{Start: 0, End: 0}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			s := NewScanner(tc.sql)
			v := yySymType{span: loc.Span{Start: 50, End: 60}}
			tok := s.Lex(&v)
			if tok != tc.tok || v.span != tc.span || len(s.errs) != tc.errs {
				t.Fatalf("got token=%d span=%v errors=%v, want %d %v %d errors", tok, v.span, s.errs, tc.tok, tc.span, tc.errs)
			}
		})
	}
}

func TestSpanScannerReuseAndSubstringLifetime(t *testing.T) {
	for _, tc := range []struct{ sql, want string }{
		{"abc", "abc"}, {"'abc'", "abc"}, {"`a``b`", "a`b"}, {`'a\nb'`, "a\nb"},
	} {
		t.Run(tc.sql, func(t *testing.T) {
			sql := tc.sql
			s := NewScanner(sql)
			var v yySymType
			s.Lex(&v)
			saved := v
			if sql == "abc" || sql == "'abc'" {
				start := 0
				if sql[0] == '\'' {
					start = 1
				}
				if unsafe.StringData(v.text) != unsafe.StringData(sql[start:]) {
					t.Fatal("undecoded token no longer reuses the input substring")
				}
			}
			if tok := s.Lex(&v); tok != 0 || v.span != loc.InvalidSpan() {
				t.Fatalf("reused lval EOF = %d, %v", tok, v.span)
			}
			s.reset("'other\\ntext'")
			if s.lastScanSpan != loc.InvalidSpan() {
				t.Fatal("reset retained a previous token range")
			}
			s.Lex(&v)
			if saved.text == "" || saved.span != (loc.Span{Start: 0, End: loc.ByteOffset(len(sql))}) {
				t.Fatal("saved semantic value lost its spelling or range")
			}
			if saved.text != tc.want {
				t.Fatalf("saved spelling changed after reset: %q, want %q", saved.text, tc.want)
			}
		})
	}
}
