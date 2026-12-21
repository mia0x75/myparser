package ast

import pkast "github.com/mia0x75/parserkit/ast"

func (n *SelectStmt) SelectStmtCore() *pkast.BaseSelectStmt {
	if n == nil {
		return nil
	}
	return &n.BaseSelectStmt
}

func (n *InsertStmt) InsertStmtCore() *pkast.BaseInsertStmt {
	if n == nil {
		return nil
	}
	return &n.BaseInsertStmt
}

func (n *UpdateStmt) UpdateStmtCore() *pkast.BaseUpdateStmt {
	if n == nil {
		return nil
	}
	return &n.BaseUpdateStmt
}

func (n *DeleteStmt) DeleteStmtCore() *pkast.BaseDeleteStmt {
	if n == nil {
		return nil
	}
	return &n.BaseDeleteStmt
}

var (
	_ pkast.SelectStmtNode = (*SelectStmt)(nil)
	_ pkast.InsertStmtNode = (*InsertStmt)(nil)
	_ pkast.UpdateStmtNode = (*UpdateStmt)(nil)
	_ pkast.DeleteStmtNode = (*DeleteStmt)(nil)
)
