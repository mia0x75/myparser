package parser

import (
	"strings"
	"testing"

	"github.com/mia0x75/myparser/mysql"
)

func TestBuiltinFunctionKeywords(t *testing.T) {
	t.Parallel()
	for spelling, expected := range builtinFunctionTokens {
		t.Run(strings.ToLower(spelling), func(t *testing.T) {
			for _, tc := range []struct {
				name string
				sql  string
				mode mysql.SQLMode
				want int
			}{
				{name: "adjacent parenthesis", sql: strings.ToLower(spelling) + "(", want: expected},
				{name: "ignore space", sql: spelling + " (", mode: mysql.ModeIgnoreSpace, want: expected},
			} {
				t.Run(tc.name, func(t *testing.T) {
					scanner := NewScanner(tc.sql)
					scanner.SetSQLMode(tc.mode)
					var value yySymType
					if got := scanner.Lex(&value); got != tc.want {
						t.Fatalf("Lex(%q) = %d, want %d", tc.sql, got, tc.want)
					}
				})
			}
		})
	}
}

func TestWindowFunctionKeywords(t *testing.T) {
	t.Parallel()
	for spelling, windowToken := range windowFunctionTokens {
		t.Run(strings.ToLower(spelling), func(t *testing.T) {
			for _, enabled := range []bool{false, true} {
				want := keywordTokens[spelling]
				if want == 0 && enabled {
					want = windowToken
				}
				if want == 0 {
					want = identifierToken
				}
				scanner := NewScanner(strings.ToLower(spelling))
				scanner.EnableWindowFunc(enabled)
				var value yySymType
				if got := scanner.Lex(&value); got != want {
					t.Fatalf("Lex(%q), window=%t: got %d, want %d", spelling, enabled, got, want)
				}
			}
		})
	}
}
