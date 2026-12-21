package parser_test

import (
	"strings"
	"testing"

	"github.com/mia0x75/myparser/ast"
	pkast "github.com/mia0x75/parserkit/ast"
)

func TestStatementCoreNilReceivers(t *testing.T) {
	for _, tc := range []struct {
		name    string
		nilCore func() bool
	}{
		{"select", func() bool { return (*ast.SelectStmt)(nil).SelectStmtCore() == nil }},
		{"insert", func() bool { return (*ast.InsertStmt)(nil).InsertStmtCore() == nil }},
		{"update", func() bool { return (*ast.UpdateStmt)(nil).UpdateStmtCore() == nil }},
		{"delete", func() bool { return (*ast.DeleteStmt)(nil).DeleteStmtCore() == nil }},
	} {
		t.Run(tc.name, func(t *testing.T) {
			defer func() {
				if p := recover(); p != nil {
					t.Fatalf("nil statement core panicked: %v", p)
				}
			}()
			if !tc.nilCore() {
				t.Fatal("nil statement must return nil core")
			}
		})
	}
}

func TestParsedStatementsExposeSharedRoles(t *testing.T) {
	selectStmt, ok := mustParseOne(t, "SELECT a FROM t").(pkast.SelectStmtNode)
	if !ok || selectStmt.SelectStmtCore().Fields == nil || selectStmt.SelectStmtCore().From == nil {
		t.Fatalf("SELECT role = %#v", selectStmt)
	}
	selectStmt.SelectStmtCore().Distinct = true
	if got := restoreStmt(t, selectStmt); !strings.HasPrefix(got, "SELECT DISTINCT ") {
		t.Fatalf("core mutation did not reach SELECT restore: %q", got)
	}
	insert, ok := mustParseOne(t, "INSERT INTO t (a) VALUES (1)").(pkast.InsertStmtNode)
	if !ok || insert.InsertStmtCore().Table == nil || len(insert.InsertStmtCore().Values) != 1 {
		t.Fatalf("INSERT role = %#v", insert)
	}
	update, ok := mustParseOne(t, "UPDATE t SET a = 1 WHERE a = 2").(pkast.UpdateStmtNode)
	if !ok || len(update.UpdateStmtCore().Assignments) != 1 || update.UpdateStmtCore().Where == nil {
		t.Fatalf("UPDATE role = %#v", update)
	}
	deleteStmt, ok := mustParseOne(t, "DELETE FROM t WHERE a = 2").(pkast.DeleteStmtNode)
	if !ok || deleteStmt.DeleteStmtCore().Table == nil || deleteStmt.DeleteStmtCore().Where == nil {
		t.Fatalf("DELETE role = %#v", deleteStmt)
	}
}

func TestSelectCoreWithIsLive(t *testing.T) {
	stmt, ok := mustParseOne(t, "WITH c AS (SELECT 1) SELECT * FROM c").(pkast.SelectStmtNode)
	if !ok || stmt.SelectStmtCore().With == nil || len(stmt.SelectStmtCore().With.WithClauseCore().CTEs) != 1 {
		t.Fatalf("shared SELECT core lost WITH: %#v", stmt)
	}
	stmt.SelectStmtCore().With = nil
	if got := restoreStmt(t, stmt); strings.HasPrefix(got, "WITH ") {
		t.Fatalf("core WITH mutation did not reach outer restore: %q", got)
	}
}
