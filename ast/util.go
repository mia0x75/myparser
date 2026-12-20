package ast

// IsReadOnly checks whether the input ast is readOnly.
func IsReadOnly(node Node) bool {
	switch st := node.(type) {
	case *SelectStmt:
		return selectIsReadOnly(node, st)
	case *QueryTailStmt:
		query := st.Query
		for {
			inner, ok := query.(*QueryTailStmt)
			if !ok {
				break
			}
			query = inner.Query
		}
		selectStmt, ok := query.(*SelectStmt)
		if !ok {
			return false
		}
		return selectIsReadOnly(node, selectStmt)
	case *ExplainStmt, *DoStmt:
		return true
	default:
		return false
	}
}

func selectIsReadOnly(node Node, st *SelectStmt) bool {
	if st.LockTp == SelectLockForUpdate {
		return false
	}

	checker := readOnlyChecker{
		readOnly: true,
	}

	node.Accept(&checker)
	return checker.readOnly
}

// readOnlyChecker checks whether a query's ast is readonly, if it satisfied
// 1. selectstmt;
// 2. need not to set var;
// it is readonly statement.
type readOnlyChecker struct {
	readOnly bool
}

// Enter implements Visitor interface.
func (checker *readOnlyChecker) Enter(in Node) (out Node, skipChildren bool) {
	switch node := in.(type) {
	case *VariableExpr:
		// like func rewriteVariable(), this stands for SetVar.
		if node.Target != nil && node.Target.Kind != VariableTargetSystem && node.Value != nil {
			checker.readOnly = false
			return in, true
		}
	case *SelectStmt:
		// SELECT ... INTO writes a file or assigns user variables.
		if node.Into != nil {
			checker.readOnly = false
			return in, true
		}
		// A nested locking read (subquery or derived table) still takes a
		// lock; the top-level lock is already checked by IsReadOnly.
		if node.LockTp == SelectLockForUpdate {
			checker.readOnly = false
			return in, true
		}
	case *SetOprStmt:
		if node.Into != nil {
			checker.readOnly = false
			return in, true
		}
	case *QueryTailStmt:
		if node.Into != nil || node.LockTp == SelectLockForUpdate {
			checker.readOnly = false
			return in, true
		}
	}
	return in, false
}

// Leave implements Visitor interface.
func (checker *readOnlyChecker) Leave(in Node) (out Node, ok bool) {
	return in, checker.readOnly
}
