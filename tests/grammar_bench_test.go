package parser_test

import (
	"strings"
	"testing"

	parserpkg "github.com/mia0x75/myparser/parser"
)

func BenchmarkGrammar(b *testing.B) {
	for _, tc := range []struct{ name, sql string }{
		{"select", "SELECT a + b * c FROM t WHERE id IN (1, 2, 3) ORDER BY a LIMIT 10"},
		{"create_table", "CREATE TABLE IF NOT EXISTS t (id BIGINT PRIMARY KEY, name VARCHAR(128) NOT NULL)"},
		{"drop_table", "DROP TABLE IF EXISTS t"},
		{"require_list", "CREATE USER 'operator' REQUIRE ISSUER 'a' AND SUBJECT 'b' AND CIPHER 'c'"},
		{"select_items_long", "SELECT " + strings.Repeat("a + 1 AS x, ", 256) + "z FROM t"},
		{"require_list_long", "CREATE USER 'operator' REQUIRE " + strings.Repeat("ISSUER 'a' AND SUBJECT 'b' AND ", 1024) + "CIPHER 'c'"},
		{"nested_expression", "SELECT " + strings.Repeat("(", 128) + "a + b * c" + strings.Repeat(")", 128) + " FROM t"},
	} {
		b.Run(tc.name, func(b *testing.B) {
			p := parserpkg.New()
			b.ReportAllocs()
			for b.Loop() {
				if _, err := p.ParseOneStmt(tc.sql); err != nil {
					b.Fatal(err)
				}
			}
		})
	}
}
