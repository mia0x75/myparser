package parser_test

import (
	"fmt"
	"strconv"
	"strings"
	"testing"
	"unicode"
	"unsafe"

	"github.com/mia0x75/myparser/ast"
	"github.com/mia0x75/myparser/mysql"
	parserpkg "github.com/mia0x75/myparser/parser"

	pkast "github.com/mia0x75/parserkit/ast"
	"github.com/mia0x75/parserkit/lex"
	"github.com/mia0x75/parserkit/loc"
)

func TestTokenID(t *testing.T) {
	for str, tok := range keywordTokens {
		l := parserpkg.NewScanner(str)
		tok1 := nextScannerToken(l.Lex)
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
			parser := parserpkg.New()
			if _, err := parser.ParseOneStmt(tc.sql); err == nil {
				t.Fatal("accepted nested executable comments")
			}
			for _, target := range []parserpkg.Dialect{parserpkg.DialectMySQL, parserpkg.DialectMariaDB} {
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
		l := parserpkg.NewScanner(string(tok))
		tok1 := nextScannerToken(l.Lex)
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
	scanner := parserpkg.NewScanner(`_utf8"string"`)
	tok := nextScannerToken(scanner.Lex)
	if tok != charsetIntroducerToken {
		t.Errorf("got %#v, want %#v", tok, charsetIntroducerToken)
	}
	tok = nextScannerToken(scanner.Lex)
	if tok != stringLiteralToken {
		t.Errorf("got %#v, want %#v", tok, stringLiteralToken)
	}

	scanner = parserpkg.NewScanner("N'string'")
	tok = nextScannerToken(scanner.Lex)
	if tok != charsetIntroducerToken {
		t.Errorf("got %#v, want %#v", tok, charsetIntroducerToken)
	}
	tok = nextScannerToken(scanner.Lex)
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
	for _, v := range table {
		l := parserpkg.NewScanner(v.str)
		tok := nextScannerToken(l.Lex)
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
	expr, source := scannerExpression(t, "`fk`", 0)
	ref := expr.(*ast.ColumnRef)
	if len(ref.Name.Parts) != 1 || ref.Name.Parts[0].Name != "fk" || ref.Name.Parts[0].Raw != "`fk`" || ref.Name.Parts[0].Quote != lex.QuoteBacktick {
		t.Fatalf("quoted identifier = %+v", ref.Name)
	}
	if raw, err := ref.Span().Slice(source); err != nil || raw != "`fk`" || ref.Span().Start != 7 {
		t.Fatalf("identifier span = %v, raw=%q, error=%v", ref.Span(), raw, err)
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
		t.Run(v.raw, func(t *testing.T) {
			expr, source := scannerExpression(t, v.raw, 0)
			literal, ok := expr.(*ast.LiteralExpr)
			if !ok || literal.Kind != pkast.LiteralString || literal.Value != v.expect {
				t.Fatalf("decoded string = %#v, want %q", expr, v.expect)
			}
			if got, err := literal.Span().Slice(source); err != nil || got != v.raw || literal.Raw != v.raw {
				t.Fatalf("literal spelling = %q/%q, error=%v, want %q", got, literal.Raw, err, v.raw)
			}
		})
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
	for _, item := range table {
		t.Run(item[0], func(t *testing.T) {
			scanner := parserpkg.NewScanner(item[0])
			if got := nextScannerToken(scanner.Lex); got != identifierToken {
				t.Fatalf("token = %d, want identifier", got)
			}
			raw := item[0]
			if before, _, invalid := strings.Cut(raw, "\x00"); invalid {
				if _, err := parserpkg.New().ParseOneStmt("SELECT " + raw); err == nil {
					t.Fatal("accepted invalid byte after identifier")
				}
				raw = before
			}
			expr, source := scannerExpression(t, raw, 0)
			ref, ok := expr.(*ast.ColumnRef)
			if !ok || len(ref.Name.Parts) != 1 || ref.Name.Parts[0].Name != item[1] {
				t.Fatalf("identifier = %#v, want %q", expr, item[1])
			}
			if got, err := ref.Span().Slice(source); err != nil || got != strings.TrimSpace(raw) {
				t.Fatalf("identifier spelling = %q, error=%v", got, err)
			}
		})
	}
}

func TestSpecialComment(t *testing.T) {
	const sql = "/*!40101 select\n5*/"
	stmt := mustParseOne(t, sql).(*ast.SelectStmt)
	literal := stmt.Fields.Items[0].Expr.(*ast.LiteralExpr)
	if literal.Value != "5" || literal.Span() != (loc.Span{Start: 16, End: 17}) || stmt.Span().Start != 9 {
		t.Fatalf("comment statement=%v literal=%+v span=%v", stmt.Span(), literal, literal.Span())
	}
	if raw, err := literal.Span().Slice(sql); err != nil || raw != "5" {
		t.Fatalf("literal raw=%q error=%v", raw, err)
	}
}

func TestScannerResetTokenContext(t *testing.T) {
	p := parserpkg.New()
	p.EnableWindowFunc(true)
	if _, err := p.ParseOneStmt(")"); err == nil {
		t.Fatal("accepted unmatched closing parenthesis")
	}
	stmt, err := p.ParseOneStmt("SELECT RESPECT NULLS")
	if err != nil {
		t.Fatalf("NULL treatment context leaked across parse: %v", err)
	}
	ref := stmt.(*ast.SelectStmt).Fields.Items[0].Expr.(*ast.ColumnRef)
	if ref.Name.Parts[0].Name != "RESPECT" {
		t.Fatalf("identifier=%+v", ref.Name)
	}
}

func TestOptimizerHint(t *testing.T) {
	const sql = "  /*+ BKA(t1) */"
	s := parserpkg.NewScanner(sql)
	for i, want := range []struct{ token, offset int }{
		{hintBeginToken, 2}, {identifierToken, 6}, {'(', 9}, {identifierToken, 10}, {')', 12}, {hintEndToken, 14}, {0, 0},
	} {
		if got := nextScannerToken(s.Lex); got != want.token {
			t.Fatalf("hint token %d=%d, want %d", i, got, want.token)
		}
		if want.token != 0 {
			if got := s.Errorf("MOCK_SCAN_LOCATION").Error(); !strings.Contains(got, "near \""+sql[want.offset:]+"\"") {
				t.Fatalf("hint token %d location=%q, want offset %d", i, got, want.offset)
			}
		}
	}
	stmts, warns, err := parserpkg.New().ParseWithWarnings("SELECT" + sql + " 1")
	if err != nil || len(stmts) != 1 || len(warns) != 1 || restoreStmt(t, stmts[0]) != "SELECT 1" {
		t.Fatalf("hint parse statements=%v warnings=%v error=%v", stmts, warns, err)
	}
}

func TestInt(t *testing.T) {
	for _, tt := range []struct {
		input  string
		expect uint64
	}{
		{"01000001783", 1000001783}, {"00001783", 1783}, {"0", 0}, {"0000", 0}, {"01", 1}, {"10", 10},
	} {
		t.Run(tt.input, func(t *testing.T) {
			expr, _ := scannerExpression(t, tt.input, 0)
			literal := expr.(*ast.LiteralExpr)
			got, err := strconv.ParseUint(literal.Value, 10, 64)
			if literal.Kind != pkast.LiteralInteger || err != nil || got != tt.expect || literal.Raw != tt.input {
				t.Fatalf("integer=%+v parsed=%d error=%v, want %d", literal, got, err, tt.expect)
			}
		})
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
	for _, tt := range tests {
		t.Run(tt.input, func(t *testing.T) {
			scanner := parserpkg.NewScanner(tt.input)
			scanner.SetSQLMode(mysql.ModeANSIQuotes)
			if got := nextScannerToken(scanner.Lex); got != tt.tok {
				t.Fatalf("token = %d, want %d", got, tt.tok)
			}
			expr, _ := scannerExpression(t, tt.input, mysql.ModeANSIQuotes)
			if got := expressionSpelling(t, expr); got != tt.ident {
				t.Fatalf("spelling = %q, want %q", got, tt.ident)
			}
		})
	}
	scanner := parserpkg.NewScanner(`'string' 'string'`)
	scanner.SetSQLMode(mysql.ModeANSIQuotes)
	for range 2 {
		if got := nextScannerToken(scanner.Lex); got != stringLiteralToken {
			t.Fatalf("token = %d, want string", got)
		}
	}
	expr, _ := scannerExpression(t, `'string' 'string'`, mysql.ModeANSIQuotes)
	if got := expressionSpelling(t, expr); got != "stringstring" {
		t.Fatalf("adjacent strings = %q", got)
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
	stmts, warns, err := parserpkg.New().ParseWithWarnings("")
	if err != nil || len(stmts) != 0 || len(warns) != 0 {
		t.Fatalf("empty parse=%v warnings=%v error=%v", stmts, warns, err)
	}
}

func TestScannerResetReleasesDiagnostics(t *testing.T) {
	p := parserpkg.New()
	for range 3 {
		if stmts, _, err := p.ParseWithWarnings("SELECT '"); err == nil || stmts != nil {
			t.Fatal("unterminated string did not fail")
		}
		stmts, warns, err := p.ParseWithWarnings("SELECT /*+ BKA(t1) */ 1")
		if err != nil || len(stmts) != 1 || len(warns) != 1 {
			t.Fatalf("warning parse=%v warnings=%v error=%v", stmts, warns, err)
		}
		message := warns[0].Error()
		stmts, clean, err := p.ParseWithWarnings("SELECT 2")
		if err != nil || len(stmts) != 1 || len(clean) != 0 || warns[0].Error() != message || restoreStmt(t, stmts[0]) != "SELECT 2" {
			t.Fatalf("diagnostics leaked or previous warnings changed: warnings=%v clean=%v error=%v", warns, clean, err)
		}
	}
}

func TestScannerResetDropsLargeBuffer(t *testing.T) {
	p := parserpkg.New()
	for _, size := range []int{40000, 8 << 20} {
		assertReleasesInput(t, func() {
			stmt, err := p.ParseOneStmt("SELECT '" + strings.Repeat("a\\n", size) + "'")
			if err != nil {
				t.Fatal(err)
			}
			literal := stmt.(*ast.SelectStmt).Fields.Items[0].Expr.(*ast.LiteralExpr)
			if len(literal.Value) != 2*size {
				t.Fatalf("decoded length=%d, want %d", len(literal.Value), 2*size)
			}
		})
	}
	if stmt, err := p.ParseOneStmt("SELECT 2"); err != nil || restoreStmt(t, stmt) != "SELECT 2" {
		t.Fatalf("reuse after large literal: %v", err)
	}
}

func TestNormalizeClearsTokenReferences(t *testing.T) {
	for _, size := range []int{1 << 16, 16 << 20} {
		assertReleasesInput(t, func() {
			suffix := "SELECT 1"
			if size > 1<<16 {
				// Lowercase tokens keep input substrings when normalization needs no copy.
				suffix = "select 1"
			}
			if got := parserpkg.Normalize("/*" + strings.Repeat("x", size) + "*/ " + suffix); got != "select ?" {
				t.Fatalf("normalized=%q", got)
			}
		})
	}
	if normalized, digest := parserpkg.NormalizeDigest("SELECT 2"); normalized != "select ?" || digest != parserpkg.DigestHash("SELECT 1") {
		t.Fatalf("normalizer state leaked: %q/%q", normalized, digest)
	}
}

func TestUnterminatedTokensRejected(t *testing.T) {
	for _, sql := range []string{
		"SELECT 1 `unterminated",
		"SELECT 1 X'AB",
		"SELECT 1 B'01",
	} {
		t.Run(sql, func(t *testing.T) {
			if _, err := parserpkg.New().ParseOneStmt(sql); err == nil {
				t.Fatalf("accepted truncated input %q", sql)
			}
		})
	}
}

func TestLastErrorAsWarnReleasesErrorSlot(t *testing.T) {
	p := parserpkg.New()
	stmts, warns, err := p.ParseWithWarnings("SELECT /*+ BKA(t1) */ 1")
	if err != nil || len(stmts) != 1 || len(warns) != 1 || restoreStmt(t, stmts[0]) != "SELECT 1" {
		t.Fatalf("promotion: statements=%v warnings=%v error=%v", stmts, warns, err)
	}
	previous := warns[0].Error()
	stmts, clean, err := p.ParseWithWarnings("SELECT 2")
	if err != nil || len(stmts) != 1 || len(clean) != 0 || warns[0].Error() != previous {
		t.Fatalf("warning ownership: previous=%v clean=%v error=%v", warns, clean, err)
	}
}

func TestSpanLexicalSpelling(t *testing.T) {
	for _, tc := range []struct {
		name, sql, lit, raw string
		tok, skip           int
		mode                mysql.SQLMode
		target              parserpkg.Dialect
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
		{name: "MySQL comment", sql: "/*!50000 `a``b` */", tok: identifierToken, lit: "a`b", raw: "`a``b`", target: parserpkg.DialectMySQL},
		{name: "nested ordinary comment", sql: "/*! /* skipped */ `a``b` */", tok: identifierToken, lit: "a`b", raw: "`a``b`"},
		{name: "MariaDB comment", sql: "/*M! `a``b` */", tok: identifierToken, lit: "a`b", raw: "`a``b`", target: parserpkg.DialectMariaDB},
		{name: "skipped MariaDB comment", sql: "/*M! `a``b` */ x", tok: identifierToken, lit: "x", raw: "x", target: parserpkg.DialectMySQL},
		{name: "respect nulls", sql: "LAST_VALUE(x) RESPECT NULLS", skip: 4, tok: respectNullsToken, lit: "RESPECT", raw: "RESPECT NULLS"},
		{name: "ignore nulls", sql: "LAST_VALUE(x) IGNORE\t\nNULLS", skip: 4, tok: ignoreNullsToken, lit: "IGNORE", raw: "IGNORE\t\nNULLS"},
		{name: "nulls without follow", sql: "RESPECT NULLS", tok: respectKeyword, lit: "RESPECT", raw: "RESPECT"},
		{name: "nulls Unicode boundary", sql: "LAST_VALUE(x) IGNORE NULLS名", skip: 4, tok: ignoreKeyword, lit: "IGNORE", raw: "IGNORE"},
		// The old boundary check merges an ASCII suffix; this batch must not fix it.
		{name: "nulls ASCII suffix", sql: "LAST_VALUE(x) IGNORE NULLSxyz", skip: 5, tok: identifierToken, lit: "xyz", raw: "xyz"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			s := parserpkg.NewScanner(tc.sql)
			s.SetSQLMode(tc.mode)
			s.EnableWindowFunc(true)
			if tc.name != "skipped MariaDB comment" {
				for range tc.skip {
					nextScannerToken(s.Lex)
				}
				if got := nextScannerToken(s.Lex); got != tc.tok {
					t.Fatalf("token = %d, want %d", got, tc.tok)
				}
				start := strings.Index(tc.sql, tc.raw)
				if got := s.Errorf("MOCK_SCAN_LOCATION").Error(); !strings.Contains(got, "near \""+tc.sql[start:]+"\"") {
					t.Fatalf("scanner location = %q, want suffix %q", got, tc.sql[start:])
				}
			}
			switch tc.tok {
			case identifierToken, stringLiteralToken, hexLiteralToken, bitLiteralToken, decimalLiteralToken, parameterToken:
				if tc.skip != 0 {
					if _, err := parserpkg.New().ParseOneStmt("SELECT " + tc.sql + " OVER ()"); err == nil {
						t.Fatal("accepted NULL treatment followed by an ASCII suffix")
					}
					return
				}
				p := parserpkg.New()
				p.SetSQLMode(tc.mode)
				source := "SELECT " + tc.sql
				stmt, err := p.ParseOneStmtForDialect(source, tc.target)
				if err != nil {
					t.Fatal(err)
				}
				expr := stmt.(*ast.SelectStmt).Fields.Items[0].Expr
				start := strings.Index(source, tc.raw)
				want := loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(tc.raw))}
				if expr.Span() != want {
					t.Fatalf("span = %v, want %v", expr.Span(), want)
				}
				if raw, err := expr.Span().Slice(source); err != nil || raw != tc.raw {
					t.Fatalf("raw = %q, error=%v", raw, err)
				}
				if tc.tok == identifierToken || tc.tok == stringLiteralToken || tc.tok == decimalLiteralToken {
					if got := expressionSpelling(t, expr); got != tc.lit {
						t.Fatalf("spelling = %q, want %q", got, tc.lit)
					}
				}
			}
		})
	}
}

func TestSpanHintMarkersAndBody(t *testing.T) {
	for _, sql := range []string{"/*+ a(1) */ x", "/*+ \x00 a(1) */ x"} {
		t.Run(sql, func(t *testing.T) {
			s := parserpkg.NewScanner(sql)
			type hintToken struct {
				token int
				raw   string
			}
			want := []hintToken{{hintBeginToken, "/*+"}}
			if strings.ContainsRune(sql, 0) {
				want = append(want, hintToken{invalidToken, "\x00"})
			}
			want = append(want, []hintToken{
				{identifierToken, "a"}, {'(', "("}, {integerLiteralToken, "1"}, {')', ")"}, {hintEndToken, "*/"}, {identifierToken, "x"}, {0, ""},
			}...)
			for i, token := range want {
				if got := nextScannerToken(s.Lex); got != token.token {
					t.Fatalf("hint token %d=%d, want %d", i, got, token.token)
				}
				if token.token != 0 {
					offset := strings.Index(sql, token.raw)
					if got := s.Errorf("MOCK_SCAN_LOCATION").Error(); !strings.Contains(got, "near \""+sql[offset:]+"\"") {
						t.Fatalf("hint token %d location=%q, want offset %d", i, got, offset)
					}
				}
			}
			input := "SELECT " + sql
			stmts, warns, err := parserpkg.New().ParseWithWarnings(input)
			if err != nil || len(stmts) != 1 || len(warns) != 1 {
				t.Fatalf("hint recovery warnings=%v error=%v", warns, err)
			}
			ref := stmts[0].(*ast.SelectStmt).Fields.Items[0].Expr.(*ast.ColumnRef)
			if raw, e := ref.Span().Slice(input); e != nil || raw != "x" {
				t.Fatalf("hint tail=%q error=%v", raw, e)
			}
		})
	}
}

func TestSpanDelimiterKeepsLegacyOffset(t *testing.T) {
	const input = ";DELIMITER $$\n1$$\nDELIMITER ;\n2;"
	s := parserpkg.NewScanner(input)
	if got := nextScannerToken(s.Lex); got != ';' {
		t.Fatalf("statement boundary = %d, want semicolon", got)
	}
	// The initial statement boundary shifts the original offsets by one byte.
	for i, want := range []struct{ token, offset int }{
		{integerLiteralToken, 14}, {';', 17}, {integerLiteralToken, 30}, {';', 31}, {0, 0},
	} {
		if got := nextScannerToken(s.Lex); got != want.token {
			t.Fatalf("delimiter token %d=%d, want %d", i, got, want.token)
		}
		if want.token != 0 {
			if got := s.Errorf("MOCK_SCAN_LOCATION").Error(); !strings.Contains(got, "near \""+input[want.offset:]+"\"") {
				t.Fatalf("delimiter token %d location=%q, want offset %d", i, got, want.offset)
			}
		}
	}
	const sql = "DELIMITER $$\nSELECT 1$$\nDELIMITER ;\nSELECT 2;"
	stmts, err := parserpkg.New().Parse(sql)
	if err != nil || len(stmts) != 2 {
		t.Fatalf("delimiter statements=%v error=%v", stmts, err)
	}
	for i, want := range []string{"SELECT 1", "SELECT 2"} {
		if raw, err := stmts[i].Span().Slice(sql); err != nil || raw != want {
			t.Fatalf("statement %d raw=%q error=%v", i, raw, err)
		}
	}
}

func TestSpanErrorsAndEOF(t *testing.T) {
	for _, tc := range []struct {
		name, sql string
		tok, errs int
	}{
		{"empty", "", 0, 0}, {"whitespace", " \n\t", 0, 0}, {"unterminated backtick", "`abc", 0, 1},
		{"unterminated string", "'abc", 0, 1}, {"unterminated comment", "/* abc", 0, 1}, {"unconsumed invalid", "\x00", invalidToken, 0},
	} {
		t.Run(tc.name, func(t *testing.T) {
			s := parserpkg.NewScanner(tc.sql)
			got := nextScannerToken(s.Lex)
			warns, errs := s.Errors()
			if got != tc.tok || len(errs) != tc.errs || len(warns) != 0 {
				t.Fatalf("token=%d errors=%v warnings=%v", got, errs, warns)
			}
			stmts, err := parserpkg.New().Parse(tc.sql)
			if tc.errs != 0 || tc.tok == invalidToken {
				if err == nil || stmts != nil {
					t.Fatal("invalid input produced a statement")
				}
			} else if err != nil || len(stmts) != 0 {
				t.Fatalf("empty parse=%v error=%v", stmts, err)
			}
		})
	}
}

func TestSpanScannerReuseAndSubstringLifetime(t *testing.T) {
	p := parserpkg.New()
	for _, tc := range []struct{ sql, want string }{
		{"abc", "abc"}, {"'abc'", "abc"}, {"`a``b`", "a`b"}, {`'a\nb'`, "a\nb"},
	} {
		t.Run(tc.sql, func(t *testing.T) {
			source := "SELECT " + tc.sql
			stmt, err := p.ParseOneStmt(source)
			if err != nil {
				t.Fatal(err)
			}
			saved := stmt.(*ast.SelectStmt).Fields.Items[0].Expr
			if tc.sql == "abc" || tc.sql == "'abc'" {
				start := 7
				if tc.sql[0] == '\'' {
					start++
				}
				if unsafe.StringData(expressionSpelling(t, saved)) != unsafe.StringData(source[start:]) {
					t.Fatal("undecoded value no longer borrows input")
				}
			}
			if _, err := p.ParseOneStmt("SELECT 'other\\ntext'"); err != nil {
				t.Fatal(err)
			}
			if got := expressionSpelling(t, saved); got != tc.want {
				t.Fatalf("saved spelling=%q, want %q", got, tc.want)
			}
			if raw, err := saved.Span().Slice(source); err != nil || raw != tc.sql {
				t.Fatalf("saved span=%v raw=%q error=%v", saved.Span(), raw, err)
			}
		})
	}
}
