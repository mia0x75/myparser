package parser_test

import (
	"errors"
	"testing"

	parserpkg "github.com/mia0x75/myparser/parser"
)

func TestDuplicateCollateRejected(t *testing.T) {
	for _, sql := range []string{
		"ALTER TABLE `t1` ADD COLUMN `2f1` VARCHAR(20) COMMENT 'column f1' COLLATE utf8mb4_unicode_ci COLLATE utf8mb4_unicode_ci",
		"CREATE TABLE t(a VARCHAR(20) COLLATE ascii_bin COLLATE ascii_bin)",
		"CREATE TABLE t(a VARCHAR(20) COLLATE ascii_bin NOT NULL COLLATE ascii_general_ci)",
		"ALTER TABLE t MODIFY a VARCHAR(20) COLLATE ascii_bin COLLATE ascii_bin",
		"ALTER TABLE t CHANGE a b VARCHAR(20) COLLATE ascii_bin COLLATE ascii_bin",
		"ALTER TABLE t ADD (a VARCHAR(20) COLLATE ascii_bin COLLATE ascii_bin)",
		"CREATE TABLE t(a VARCHAR(20) AS ('x') COLLATE ascii_bin COLLATE ascii_bin)",
		"CREATE DATABASE d COLLATE ascii_bin COLLATE ascii_bin",
		"CREATE SCHEMA d DEFAULT COLLATE=ascii_bin CHARSET ascii COLLATE ascii_general_ci",
		"ALTER DATABASE d COLLATE ascii_bin COLLATE ascii_bin",
		"ALTER DATABASE COLLATE ascii_bin DEFAULT COLLATE=ascii_bin",
		"CREATE TABLE t(a INT) COLLATE ascii_bin COLLATE ascii_bin",
		"CREATE TABLE t(a INT) COLLATE ascii_bin, ENGINE=InnoDB, COLLATE ascii_general_ci",
		"ALTER TABLE t COLLATE ascii_bin COLLATE ascii_bin",
		"ALTER TABLE t COLLATE ascii_bin, COLLATE ascii_bin",
		"ALTER TABLE t COLLATE ascii_bin, ADD a INT, COLLATE ascii_bin",
		"ALTER TABLE t CONVERT TO CHARACTER SET ascii COLLATE ascii_bin COLLATE ascii_bin",
		"ALTER TABLE t CONVERT TO CHARACTER SET ascii COLLATE ascii_bin, COLLATE ascii_bin",
		"CREATE TABLE t(a INT) COLLATE ascii_bin /*! COLLATE ascii_bin */",
		"SET NAMES ascii COLLATE ascii_bin COLLATE ascii_bin",
	} {
		t.Run(sql, func(t *testing.T) {
			p := parserpkg.New()
			for _, target := range []parserpkg.Dialect{parserpkg.DialectUnion, parserpkg.DialectMySQL, parserpkg.DialectMariaDB} {
				_, err := p.ParseOneStmtForDialect(sql, target)
				if err == nil {
					t.Errorf("target %v accepted duplicate COLLATE", target)
				}
				var compatibilityError *parserpkg.DialectCompatibilityError
				if errors.As(err, &compatibilityError) {
					t.Errorf("target %v rejected duplicate only after parsing: %v", target, err)
				}
			}
			if _, err := p.Parse(sql); err == nil {
				t.Error("Parse accepted duplicate COLLATE")
			}
		})
	}
}

func TestIndependentCollateScopes(t *testing.T) {
	for _, sql := range []string{
		"CREATE TABLE t(a VARCHAR(20) COLLATE ascii_bin, b VARCHAR(20) COLLATE ascii_bin) COLLATE ascii_bin",
		"ALTER TABLE t ADD a VARCHAR(20) COLLATE ascii_bin, ADD b VARCHAR(20) COLLATE ascii_bin, COLLATE ascii_bin",
		"CREATE DATABASE d CHARSET ascii COLLATE ascii_bin",
		"ALTER DATABASE d DEFAULT COLLATE=ascii_bin",
		"ALTER TABLE t CONVERT TO CHARACTER SET ascii COLLATE ascii_bin",
		"SET NAMES ascii COLLATE ascii_bin",
		"SELECT 'x' COLLATE ascii_bin, 'y' COLLATE ascii_bin",
		"SELECT ('x' COLLATE ascii_bin) = ('y' COLLATE ascii_bin)",
		"SELECT (('x' COLLATE ascii_bin) = ('y' COLLATE ascii_bin)) COLLATE ascii_bin",
		"SELECT ('x' COLLATE ascii_bin); SELECT ('y' COLLATE ascii_bin)",
		"SELECT CONCAT('x' COLLATE ascii_bin, 'y' COLLATE ascii_bin) COLLATE ascii_bin",
		"CREATE TABLE t(a VARCHAR(20) DEFAULT ('x' COLLATE ascii_bin) COLLATE ascii_bin)",
		"SELECT 'COLLATE ascii_bin COLLATE ascii_bin' /* COLLATE COLLATE */",
	} {
		t.Run(sql, func(t *testing.T) {
			p := parserpkg.New()
			if _, err := p.Parse(sql); err != nil {
				t.Fatal(err)
			}
		})
	}
}

func TestRepeatedExpressionCollateRejected(t *testing.T) {
	for _, sql := range []string{
		"SELECT 'x' COLLATE ascii_bin COLLATE ascii_bin",
		"SELECT ('x' COLLATE ascii_bin) COLLATE ascii_general_ci",
		"SELECT ((('x' COLLATE ascii_bin))) COLLATE ascii_bin",
	} {
		t.Run(sql, func(t *testing.T) {
			if _, err := parserpkg.New().ParseOneStmt(sql); err == nil {
				t.Fatal("accepted repeated expression COLLATE")
			}
		})
	}
}
