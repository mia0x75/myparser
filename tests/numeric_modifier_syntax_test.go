package parser_test

import (
	"testing"

	"github.com/mia0x75/myparser/parser"
)

func TestNumericTypeModifierSyntaxRejectsInvalidCombinations(t *testing.T) {
	for _, sql := range []string{
		"CREATE TABLE t (a INT SIGNED ZEROFILL)",
		"CREATE TABLE t (a INT SIGNED UNSIGNED)",
		"CREATE TABLE t (a INT UNSIGNED SIGNED)",
		"CREATE TABLE t (a INT SIGNED SIGNED)",
		"CREATE TABLE t (a INT UNSIGNED UNSIGNED)",
		"CREATE TABLE t (a INT ZEROFILL UNSIGNED ZEROFILL)",
		"CREATE SEQUENCE s AS INT SIGNED UNSIGNED",
	} {
		t.Run(sql, func(t *testing.T) {
			for _, target := range []parser.Dialect{parser.DialectUnion, parser.DialectMySQL, parser.DialectMariaDB} {
				if _, err := parser.New().ParseOneStmtForDialect(sql, target); err == nil {
					t.Errorf("%s accepted invalid numeric type modifiers", target)
				}
			}
		})
	}
}

func TestNumericTypeModifierSyntaxAcceptsValidCombinations(t *testing.T) {
	for _, sql := range []string{
		"CREATE TABLE t (a INT)",
		"CREATE TABLE t (a INT SIGNED)",
		"CREATE TABLE t (a INT UNSIGNED)",
		"CREATE TABLE t (a INT ZEROFILL)",
		"CREATE TABLE t (a INT UNSIGNED ZEROFILL)",
		"CREATE TABLE t (a INT ZEROFILL UNSIGNED)",
		"SELECT CAST(1 AS INT)",
		"CREATE SEQUENCE s AS INT UNSIGNED ZEROFILL",
	} {
		t.Run(sql, func(t *testing.T) {
			if _, err := parser.New().ParseOneStmt(sql); err != nil {
				t.Fatalf("valid numeric type modifiers rejected: %v", err)
			}
		})
	}
}
