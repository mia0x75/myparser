package parser

import (
	"strconv"

	"github.com/mia0x75/myparser/ast"
	"github.com/mia0x75/myparser/model"
	"github.com/mia0x75/myparser/mysql"
	pkast "github.com/mia0x75/parserkit/ast"
	"github.com/mia0x75/parserkit/lex"
	"github.com/mia0x75/parserkit/loc"
)

func finishInsertStmt(stmt *ast.InsertStmt, priority, ignore interface{}, table ast.Node, partitions interface{}, partitionSpan loc.Span, onDuplicate, returning interface{}, productionSpan loc.Span) *ast.InsertStmt {
	stmt.Priority = priority.(mysql.PriorityEnum)
	stmt.IgnoreErr = ignore.(bool)
	tn := table.(*ast.TableName)
	tn.PartitionNames = partitions.([]lex.Ident)
	tn.SetSpan(loc.Cover(tn.Span(), partitionSpan))
	stmt.Table = tn
	if onDuplicate != nil {
		stmt.OnDuplicate = onDuplicate.([]*ast.Assignment)
	}
	if returning != nil {
		stmt.Returning = returning.(*ast.FieldList)
	}
	stmt.SetSpan(productionSpan)
	return stmt
}

func buildAssignment(name ast.QualifiedName, expr ast.ExprNode, productionSpan loc.Span) *ast.Assignment {
	assignment := &ast.Assignment{}
	assignment.Target = columnRef(name, name.Span)
	assignment.Expr = expr
	assignment.SetSpan(productionSpan)
	return assignment
}

func buildUpdateStmt(priority interface{}, relation ast.Node, relationSpan loc.Span, assignments, ignore, hints interface{}, where, order, limit ast.Node, returning interface{}, productionSpan loc.Span) *ast.UpdateStmt {
	stmt := &ast.UpdateStmt{}
	stmt.Priority = priority.(mysql.PriorityEnum)
	stmt.Table = dmlRelation(relation.(ast.ResultSetNode), relationSpan)
	stmt.Assignments = assignments.([]*ast.Assignment)
	stmt.IgnoreErr = ignore.(bool)
	if hints != nil {
		stmt.TableHints = hints.([]*ast.OptimizerHint)
	}
	if where != nil {
		stmt.Where = where.(ast.ExprNode)
	}
	if order != nil {
		stmt.OrderBy = order.(*ast.OrderByClause)
	}
	if limit != nil {
		stmt.Limit = limit.(*ast.Limit)
	}
	if returning != nil {
		stmt.Returning = returning.(*ast.FieldList)
	}
	stmt.SetSpan(productionSpan)
	return stmt
}

func buildSingleTableDelete(table ast.Node, partitions interface{}, partitionSpan loc.Span, hints interface{}, hintSpan loc.Span, priority, quick, ignore, tableHints interface{}, where, order, limit ast.Node, returning interface{}, productionSpan loc.Span) *ast.DeleteStmt {
	tn := table.(*ast.TableName)
	tn.PartitionNames = partitions.([]lex.Ident)
	if len(tn.PartitionNames) > 0 {
		tn.SetSpan(loc.Cover(tn.Span(), partitionSpan))
	}
	ts := &ast.TableSource{BaseTableSource: pkast.BaseTableSource{Source: tn, Alias: lex.Ident{Span: loc.InvalidSpan()}}}
	ts.SetSpan(tn.Span())
	ts.IndexHints = hints.([]*ast.IndexHint)
	if len(ts.IndexHints) > 0 {
		ts.SetSpan(loc.Cover(ts.Span(), hintSpan))
	}
	stmt := &ast.DeleteStmt{}
	stmt.Table = ts
	stmt.Priority = priority.(mysql.PriorityEnum)
	stmt.Quick = quick.(bool)
	stmt.IgnoreErr = ignore.(bool)
	if tableHints != nil {
		stmt.TableHints = tableHints.([]*ast.OptimizerHint)
	}
	if where != nil {
		stmt.Where = where.(ast.ExprNode)
	}
	if order != nil {
		stmt.OrderBy = order.(*ast.OrderByClause)
	}
	if limit != nil {
		stmt.Limit = limit.(*ast.Limit)
	}
	if returning != nil {
		stmt.Returning = returning.(*ast.FieldList)
	}
	stmt.SetSpan(productionSpan)
	return stmt
}

func buildMultiTableDelete(priority, quick, ignore interface{}, beforeFrom bool, targets interface{}, using ast.Node, usingSpan loc.Span, hints interface{}, where, order, limit ast.Node, productionSpan loc.Span) *ast.DeleteStmt {
	stmt := &ast.DeleteStmt{}
	stmt.Priority = priority.(mysql.PriorityEnum)
	stmt.Quick = quick.(bool)
	stmt.IgnoreErr = ignore.(bool)
	stmt.IsMultiTable = true
	stmt.BeforeFrom = beforeFrom
	stmt.Targets = targets.([]*ast.TableName)
	stmt.Using = dmlRelation(using.(ast.ResultSetNode), usingSpan)
	if hints != nil {
		stmt.TableHints = hints.([]*ast.OptimizerHint)
	}
	if where != nil {
		stmt.Where = where.(ast.ExprNode)
	}
	if order != nil {
		stmt.OrderBy = order.(*ast.OrderByClause)
	}
	if limit != nil {
		stmt.Limit = limit.(*ast.Limit)
	}
	stmt.SetSpan(productionSpan)
	return stmt
}

func buildInsertRowAlias(name lex.Ident, columns interface{}, productionSpan loc.Span) *ast.InsertRowAlias {
	alias := &ast.InsertRowAlias{}
	alias.Name = name
	alias.Span = productionSpan
	if columns != nil {
		alias.Columns = columns.([]ast.QualifiedName)
	}
	return alias
}

func finishSelectNoFromTail(
	yylex yyLexer,
	inputSelectStmtWithoutFrom ast.Node,
	inputOptSelectLock interface{},
	inputOptOrderByClause ast.Node,
	inputOptQueryLimitClause ast.Node,
	inputOptSelectInto ast.Node,
	inputRHS2OptOrderByClauseOffset int,
	inputRHS3OptQueryLimitClauseOffset int,
	inputRHS4OptSelectLockOffset int,
	inputRHS5OptSelectIntoOffset int,
	productionSpan loc.Span,
	output *ast.StmtNode,

) bool {
	stmt := inputSelectStmtWithoutFrom.(*ast.SelectStmt)
	if inputOptSelectLock != nil {
		lock := inputOptSelectLock.(*ast.SelectLockInfo)
		stmt.LockTp = lock.Type
		stmt.LockedTables = lock.Tables
		stmt.LockWaitPolicy = lock.WaitPolicy
	}
	lastField := stmt.Fields.Items[len(stmt.Fields.Items)-1]
	if _, wildcard := lastField.Expr.(*ast.WildcardExpr); !wildcard && !lastField.Alias.Present() {
		src := yyGetParser(yylex).src
		var lastEnd int
		if inputOptOrderByClause != nil {
			lastEnd = inputRHS2OptOrderByClauseOffset - 1
		} else if inputOptQueryLimitClause != nil {
			lastEnd = inputRHS3OptQueryLimitClauseOffset - 1
		} else if inputOptSelectLock != nil {
			lastEnd = inputRHS4OptSelectLockOffset - 1
		} else if inputOptSelectInto != nil {
			lastEnd = inputRHS5OptSelectIntoOffset - 1
		} else {
			lastEnd = len(src)
			if src[lastEnd-1] == ';' {
				lastEnd--
			}
		}
		lastField.SetText(src[int(lastField.Span().Start):lastEnd])
	}
	if inputOptOrderByClause != nil {
		stmt.OrderBy = inputOptOrderByClause.(*ast.OrderByClause)
	}
	if inputOptQueryLimitClause != nil {
		stmt.Limit = inputOptQueryLimitClause.(*ast.Limit)
	}
	if err := setSelectInto(stmt, inputOptSelectInto); err != nil {
		yyAppendErr(yylex, err)
		return false
	}
	stmt.SetSpan(productionSpan)
	*output = stmt
	return true
}

func finishSelectNoFromIntoTail(
	yylex yyLexer,
	inputSelectStmtWithoutFrom ast.Node,
	inputSelectIntoClause ast.Node,
	inputOptSelectLock interface{},
	inputOptOrderByClause ast.Node,
	inputOptQueryLimitClause ast.Node,
	inputRHS2OptOrderByClauseOffset int,
	inputRHS3OptQueryLimitClauseOffset int,
	inputRHS4SelectIntoClauseOffset int,
	inputRHS5OptSelectLockOffset int,
	productionSpan loc.Span,
	output *ast.StmtNode,

) bool {
	stmt := inputSelectStmtWithoutFrom.(*ast.SelectStmt)
	if inputSelectIntoClause != nil {
		if err := setSelectInto(stmt, inputSelectIntoClause); err != nil {
			yyAppendErr(yylex, err)
			return false
		}
	}
	if inputOptSelectLock != nil {
		lock := inputOptSelectLock.(*ast.SelectLockInfo)
		stmt.LockTp = lock.Type
		stmt.LockedTables = lock.Tables
		stmt.LockWaitPolicy = lock.WaitPolicy
	}
	lastField := stmt.Fields.Items[len(stmt.Fields.Items)-1]
	if _, wildcard := lastField.Expr.(*ast.WildcardExpr); !wildcard && !lastField.Alias.Present() {
		src := yyGetParser(yylex).src
		var lastEnd int
		if inputOptOrderByClause != nil {
			lastEnd = inputRHS2OptOrderByClauseOffset - 1
		} else if inputOptQueryLimitClause != nil {
			lastEnd = inputRHS3OptQueryLimitClauseOffset - 1
		} else if inputSelectIntoClause != nil {
			lastEnd = inputRHS4SelectIntoClauseOffset - 1
		} else {
			lastEnd = inputRHS5OptSelectLockOffset - 1
		}
		lastField.SetText(src[int(lastField.Span().Start):lastEnd])
	}
	if inputOptOrderByClause != nil {
		stmt.OrderBy = inputOptOrderByClause.(*ast.OrderByClause)
	}
	if inputOptQueryLimitClause != nil {
		stmt.Limit = inputOptQueryLimitClause.(*ast.Limit)
	}
	stmt.SetSpan(productionSpan)
	*output = stmt
	return true
}

func finishSelectDualTail(
	yylex yyLexer,
	inputSelectStmtFromDualTable ast.Node,
	inputOptOrderByClause ast.Node,
	inputOptQueryLimitClause ast.Node,
	inputOptSelectLock interface{},
	inputOptSelectInto ast.Node,
	productionSpan loc.Span,
	output *ast.StmtNode,

) bool {
	stmt := inputSelectStmtFromDualTable.(*ast.SelectStmt)
	if inputOptOrderByClause != nil {
		stmt.OrderBy = inputOptOrderByClause.(*ast.OrderByClause)
	}
	if inputOptQueryLimitClause != nil {
		stmt.Limit = inputOptQueryLimitClause.(*ast.Limit)
	}
	if inputOptSelectLock != nil {
		lock := inputOptSelectLock.(*ast.SelectLockInfo)
		stmt.LockTp = lock.Type
		stmt.LockedTables = lock.Tables
		stmt.LockWaitPolicy = lock.WaitPolicy
	}
	if err := setSelectInto(stmt, inputOptSelectInto); err != nil {
		yyAppendErr(yylex, err)
		return false
	}
	stmt.SetSpan(productionSpan)
	*output = stmt
	return true
}

func finishSelectDualIntoTail(
	yylex yyLexer,
	inputSelectStmtFromDualTable ast.Node,
	inputOptOrderByClause ast.Node,
	inputOptQueryLimitClause ast.Node,
	inputSelectIntoClause ast.Node,
	inputOptSelectLock interface{},
	productionSpan loc.Span,
	output *ast.StmtNode,

) bool {
	stmt := inputSelectStmtFromDualTable.(*ast.SelectStmt)
	if inputOptOrderByClause != nil {
		stmt.OrderBy = inputOptOrderByClause.(*ast.OrderByClause)
	}
	if inputOptQueryLimitClause != nil {
		stmt.Limit = inputOptQueryLimitClause.(*ast.Limit)
	}
	if err := setSelectInto(stmt, inputSelectIntoClause); err != nil {
		yyAppendErr(yylex, err)
		return false
	}
	if inputOptSelectLock != nil {
		lock := inputOptSelectLock.(*ast.SelectLockInfo)
		stmt.LockTp = lock.Type
		stmt.LockedTables = lock.Tables
		stmt.LockWaitPolicy = lock.WaitPolicy
	}
	stmt.SetSpan(productionSpan)
	*output = stmt
	return true
}

func finishSelectTableTail(
	yylex yyLexer,
	inputSelectStmtFromTable ast.Node,
	inputOptSelectLock interface{},
	inputOptOrderByClause ast.Node,
	inputOptQueryLimitClause ast.Node,
	inputOptSelectInto ast.Node,
	productionSpan loc.Span,
	output *ast.StmtNode,

) bool {
	stmt := inputSelectStmtFromTable.(*ast.SelectStmt)
	if inputOptSelectLock != nil {
		lock := inputOptSelectLock.(*ast.SelectLockInfo)
		stmt.LockTp = lock.Type
		stmt.LockedTables = lock.Tables
		stmt.LockWaitPolicy = lock.WaitPolicy
	}
	if inputOptOrderByClause != nil {
		stmt.OrderBy = inputOptOrderByClause.(*ast.OrderByClause)
	}
	if inputOptQueryLimitClause != nil {
		stmt.Limit = inputOptQueryLimitClause.(*ast.Limit)
	}
	if err := setSelectInto(stmt, inputOptSelectInto); err != nil {
		yyAppendErr(yylex, err)
		return false
	}
	stmt.SetSpan(productionSpan)
	*output = stmt
	return true
}

func finishSelectTableIntoTail(
	yylex yyLexer,
	inputSelectStmtFromTable ast.Node,
	inputSelectIntoClause ast.Node,
	inputOptSelectLock interface{},
	inputOptOrderByClause ast.Node,
	inputOptQueryLimitClause ast.Node,
	productionSpan loc.Span,
	output *ast.StmtNode,

) bool {
	stmt := inputSelectStmtFromTable.(*ast.SelectStmt)
	if inputSelectIntoClause != nil {
		if err := setSelectInto(stmt, inputSelectIntoClause); err != nil {
			yyAppendErr(yylex, err)
			return false
		}
	}
	if inputOptSelectLock != nil {
		lock := inputOptSelectLock.(*ast.SelectLockInfo)
		stmt.LockTp = lock.Type
		stmt.LockedTables = lock.Tables
		stmt.LockWaitPolicy = lock.WaitPolicy
	}
	if inputOptOrderByClause != nil {
		stmt.OrderBy = inputOptOrderByClause.(*ast.OrderByClause)
	}
	if inputOptQueryLimitClause != nil {
		stmt.Limit = inputOptQueryLimitClause.(*ast.Limit)
	}
	stmt.SetSpan(productionSpan)
	*output = stmt
	return true
}

func buildSelectHead(
	yylex yyLexer,
	inputSelectStmtOptions interface{},
	inputSelectStmtFieldList interface{},
	inputOptSelectInto ast.Node,
	output *ast.Node,

) bool {

	options := inputSelectStmtOptions.(*selectOptionState)
	stmt := &ast.SelectStmt{}
	stmt.Distinct = options.distinct
	stmt.Fields = inputSelectStmtFieldList.(*ast.FieldList)
	stmt.SelectStmtOpts = options.options

	if into, ok := inputOptSelectInto.(*ast.SelectIntoStatement); ok && into != nil {
		into.BeforeFrom = true
	}
	if err := setSelectInto(stmt, inputOptSelectInto); err != nil {
		yyAppendErr(yylex, err)
		return false
	}
	*output = stmt
	return true
}

func buildJSONTableValueColumn(
	name lex.Ident,
	kind ast.JSONTableColumnKind,
	dataType *ast.TypeName,
	path string,
	behaviors []*ast.JSONTableBehavior,
	productionSpan loc.Span,
) *ast.JSONTableColumn {
	column := &ast.JSONTableColumn{}
	column.Name = name
	column.Kind = kind
	column.Type = dataType
	column.Path = path
	column.Behaviors = behaviors
	column.SetSpan(productionSpan)
	return column
}

func buildNamedTableSource(
	input ast.Node,
	partitions interface{},
	partitionSpan loc.Span,
	alias ast.Node,
	hints interface{},
	productionSpan loc.Span,
) *ast.TableSource {
	tn := input.(*ast.TableName)
	tn.PartitionNames = partitions.([]lex.Ident)
	if len(tn.PartitionNames) > 0 {
		tn.SetSpan(loc.Cover(tn.Span(), partitionSpan))
	}
	table := alias.(*ast.TableSource)
	table.Source = tn
	table.IndexHints = hints.([]*ast.IndexHint)
	table.SetSpan(productionSpan)
	return table
}

func finishDerivedTableSource(
	table *ast.TableSource,
	source ast.ResultSetNode,
	columns []lex.Ident,
	productionSpan loc.Span,
) *ast.TableSource {
	table.Source, table.Columns = source, columns
	table.SetSpan(productionSpan)
	return table
}

func finishGroupedJoin(yylex yyLexer, input ast.Node, productionSpan loc.Span) *ast.JoinExpr {
	parser := yyGetParser(yylex)
	if parser.joinGroups == nil {
		parser.joinGroups = make(map[*ast.JoinExpr]bool)
	}
	join := input.(*ast.JoinExpr)
	parser.joinGroups[join] = true
	join.SetSpan(productionSpan)
	return join
}

func finishLateralTableSource(
	table *ast.TableSource,
	source ast.ResultSetNode,
	productionSpan loc.Span,
) *ast.TableSource {
	table.Source, table.Lateral = source, true
	table.SetSpan(productionSpan)
	return table
}

func finishLateralSelectSource(
	yylex yyLexer,
	input, alias ast.Node,
	closeOffset int,
	productionSpan loc.Span,
) *ast.TableSource {
	stmt := input.(*ast.SelectStmt)
	endOffset := yyGetParser(yylex).endOffset(closeOffset)
	yyGetParser(yylex).setLastSelectFieldText(stmt, endOffset)
	return finishLateralTableSource(alias.(*ast.TableSource), stmt, productionSpan)
}

func buildIndexHint(
	names []lex.Ident,
	kind ast.IndexHintType,
	scope ast.IndexHintScope,
	productionSpan loc.Span,
) *ast.IndexHint {
	hint := &ast.IndexHint{}
	hint.IndexNames = names
	hint.Span = productionSpan
	hint.HintType = kind
	hint.HintScope = scope
	return hint
}

func buildTableRefs(source ast.Node, productionSpan loc.Span) *ast.JoinExpr {
	if join, ok := source.(*ast.JoinExpr); ok {
		return join
	}
	return newJoinExpr(productionSpan, pkast.BaseJoinExpr{Left: source.(ast.ResultSetNode)})
}

func buildSelectCore(stmt *ast.SelectStmt, where, group, having ast.Node, window interface{}, productionSpan loc.Span) *ast.SelectStmt {
	if where != nil {
		stmt.Where = where.(ast.ExprNode)
	}
	if group != nil {
		stmt.GroupBy = group.(*ast.GroupByClause)
	}
	if having != nil {
		stmt.Having = having.(ast.ExprNode)
	}
	if window != nil {
		stmt.WindowSpecs = window.([]pkast.WindowSpecNode)
	}
	stmt.SetSpan(productionSpan)
	return stmt
}

func finishSelectFromDual(
	yylex yyLexer,
	input ast.Node,
	where, group, having ast.Node,
	window interface{},
	dualOffset int,
	productionSpan loc.Span,
) *ast.SelectStmt {
	stmt := input.(*ast.SelectStmt)
	last := stmt.Fields.Items[len(stmt.Fields.Items)-1]
	if _, wildcard := last.Expr.(*ast.WildcardExpr); !wildcard && !last.Alias.Present() {
		lastEnd := dualOffset - 1
		last.SetText(yyGetParser(yylex).src[int(last.Span().Start):lastEnd])
	}
	return buildSelectCore(stmt, where, group, having, window, productionSpan)
}

func finishSelectFromTable(
	yylex yyLexer,
	input, from, where, group, having ast.Node,
	window interface{},
	fromOffset int,
	productionSpan loc.Span,
) *ast.SelectStmt {
	stmt := input.(*ast.SelectStmt)
	stmt.From = from.(*ast.TableRefsClause)
	last := stmt.Fields.Items[len(stmt.Fields.Items)-1]
	if _, wildcard := last.Expr.(*ast.WildcardExpr); !wildcard && !last.Alias.Present() {
		lastEnd := yyGetParser(yylex).endOffset(fromOffset)
		last.SetText(yyGetParser(yylex).src[int(last.Span().Start):lastEnd])
	}
	return buildSelectCore(stmt, where, group, having, window, productionSpan)
}

func buildProcedureAnalyse(args []ast.ExprNode, productionSpan loc.Span) *ast.ProcedureAnalyseClause {
	clause := &ast.ProcedureAnalyseClause{}
	clause.Args = args
	clause.SetSpan(productionSpan)
	return clause
}

func buildTableStmt(table *ast.TableName, productionSpan loc.Span) *ast.TableStmt {
	stmt := &ast.TableStmt{}
	stmt.Table = table
	stmt.SetSpan(productionSpan)
	return stmt
}

func finishSelectOptions(state *selectOptionState, hints interface{}) *selectOptionState {
	if hints != nil {
		state.options.TableHints = hints.([]*ast.OptimizerHint)
	}
	return state
}

func buildOptimizerHint(value uint64, productionSpan loc.Span) *ast.OptimizerHint {
	hint := &ast.OptimizerHint{}
	hint.Kind = ast.OptimizerHintMaxExecutionTime
	hint.MaxExecutionTime = value
	hint.SetSpan(productionSpan)
	return hint
}

func buildSelectInto(kind ast.SelectIntoType, filename string, targets []*ast.VariableTarget, productionSpan loc.Span) *ast.SelectIntoStatement {
	clause := &ast.SelectIntoStatement{}
	clause.Tp = kind
	clause.FileName = filename
	clause.Targets = targets
	clause.SetSpan(productionSpan)
	return clause
}

func finishSelectOutfile(clause *ast.SelectIntoStatement, filename string, productionSpan loc.Span) *ast.SelectIntoStatement {
	clause.FileName = filename
	clause.SetSpan(productionSpan)
	return clause
}

func buildSelectOutfileOptions(charset string, fields *ast.FieldsClause, lines *ast.LinesClause) *ast.SelectIntoStatement {
	clause := &ast.SelectIntoStatement{}
	clause.Tp = ast.SelectIntoOutfile
	clause.Charset = charset
	clause.Fields = fields
	clause.Lines = lines
	return clause
}

func buildSelectItem(expr ast.ExprNode, alias lex.Ident, productionSpan loc.Span) *ast.SelectItem {
	item := &ast.SelectItem{}
	item.Expr = expr
	item.Alias = alias
	item.SetSpan(productionSpan)
	return item
}

func buildWildcardSelectItem(qualifier ast.QualifiedName, productionSpan loc.Span) *ast.SelectItem {
	wildcard := &ast.WildcardExpr{}
	wildcard.Qualifier = qualifier
	wildcard.SetSpan(productionSpan)
	return buildSelectItem(wildcard, lex.Ident{Span: loc.InvalidSpan()}, productionSpan)
}

func buildSelectFieldList(items []*ast.SelectItem, productionSpan loc.Span) *ast.FieldList {
	fields := &ast.FieldList{}
	fields.Items = items
	fields.SetSpan(productionSpan)
	return fields
}

func appendSelectField(yylex yyLexer, fields []*ast.SelectItem, item interface{}, commaOffset int) []*ast.SelectItem {
	last := fields[len(fields)-1]
	if _, wildcard := last.Expr.(*ast.WildcardExpr); !wildcard && !last.Alias.Present() {
		state := yyGetParser(yylex)
		lastEnd := state.endOffset(commaOffset)
		last.SetText(state.src[int(last.Span().Start):lastEnd])
	}
	return append(fields, item.(*ast.SelectItem))
}

func buildGroupBy(items []*syntaxByItem, suffix interface{}, productionSpan loc.Span) *ast.GroupByClause {
	group := syntaxGroupBy(items, productionSpan)
	switch suffix.(int) {
	case 1:
		group.WithRollup = true
	case 2:
		group.WithCube = true
	case 3:
		group.CheckOption = model.CheckOptionCascaded
		group.HasCheckOption = true
	case 4:
		group.CheckOption = model.CheckOptionLocal
		group.HasCheckOption = true
	}
	return group
}

func buildSyntaxByItem(expr ast.ExprNode, direction interface{}, productionSpan loc.Span) *syntaxByItem {
	if literal, ok := expr.(*ast.LiteralExpr); ok {
		switch literal.Kind {
		case pkast.LiteralBoolean:
			position := 0
			if literal.Value == "true" {
				position = 1
			}
			positionExpr := &ast.PositionExpr{}
			positionExpr.N = position
			expr = positionExpr
		case pkast.LiteralInteger:
			if position, err := strconv.Atoi(literal.Value); err == nil {
				positionExpr := &ast.PositionExpr{}
				positionExpr.N = position
				expr = positionExpr
			}
		}
		if position, ok := expr.(*ast.PositionExpr); ok {
			position.SetSpan(literal.Span())
			position.SetText(literal.Text())
		}
	}
	return &syntaxByItem{expr: expr, desc: direction.(bool), span: productionSpan}
}

func buildSubquery(query ast.QueryNode, productionSpan loc.Span) *ast.SubqueryExpr {
	expr := &ast.SubqueryExpr{}
	expr.Query = query
	expr.SetSpan(productionSpan)
	return expr
}

func buildSubSelect(
	query ast.QueryNode,
	state *parseState,
	adjustFieldText bool,
	sourceStart, sourceEnd int,
	productionSpan loc.Span,
) *ast.SubqueryExpr {
	if adjustFieldText {
		state.setLastSelectFieldText(query.(*ast.SelectStmt), state.endOffset(sourceEnd))
	}
	query.SetText(state.src[sourceStart:sourceEnd])
	return buildSubquery(query, productionSpan)
}

func finishParenQueryTail(tail parenQueryTailShape, lock interface{}, into ast.Node) *parenQueryTailShape {
	if lock != nil {
		tail.Lock = lock.(*ast.SelectLockInfo)
	}
	if into != nil {
		tail.Into = into.(*ast.SelectIntoStatement)
	}
	return &tail
}

func nameWindowSpec(spec *ast.WindowSpec, name lex.Ident, productionSpan loc.Span) *ast.WindowSpec {
	spec.Name = name
	spec.SetSpan(productionSpan)
	return spec
}

func buildWindowAlias(name lex.Ident, productionSpan loc.Span) *ast.WindowSpec {
	spec := &ast.WindowSpec{}
	spec.Name = name
	spec.Ref = lex.Ident{Span: loc.InvalidSpan()}
	spec.OnlyAlias = true
	spec.SetSpan(productionSpan)
	return spec
}

func buildWindowSpec(ref lex.Ident, partition, order, frame ast.Node, productionSpan loc.Span) *ast.WindowSpec {
	spec := &ast.WindowSpec{}
	spec.Name = lex.Ident{Span: loc.InvalidSpan()}
	spec.Ref = ref
	spec.SetSpan(productionSpan)
	if partition != nil {
		spec.PartitionBy = partition.(*ast.PartitionByClause)
	}
	if order != nil {
		spec.OrderBy = order.(*ast.OrderByClause)
	}
	if frame != nil {
		spec.Frame = frame.(*ast.FrameClause)
	}
	return spec
}

func buildWindowFrameClause(
	frame *ast.FrameClause,
	kind ast.FrameType,
	extent ast.FrameExtent,
	typeOffset int,
	productionSpan loc.Span,
) *ast.FrameClause {
	if frame == nil {
		frame = &ast.FrameClause{}
	}
	frame.Type, frame.Extent = kind, extent
	frame.TypeOffset = typeOffset
	frame.SetSpan(productionSpan)
	return frame
}

func buildWindowFrameExtent(start *ast.FrameBound) *ast.FrameExtent {
	end := &ast.FrameBound{}
	end.Type = ast.CurrentRow
	return &ast.FrameExtent{Start: start, End: end}
}

func buildWindowFrameBetween(start, end *ast.FrameBound, startSpan, endSpan loc.Span) *ast.FrameExtent {
	start.SetSpan(startSpan)
	end.SetSpan(endSpan)
	return &ast.FrameExtent{Start: start, End: end}
}

func buildWindowFrameBound(
	kind ast.BoundType,
	unbounded bool,
	expr ast.ExprNode,
	unit lex.Ident,
	exprOffset int,
	productionSpan loc.Span,
) *ast.FrameBound {
	bound := &ast.FrameBound{}
	bound.Type = kind
	bound.Unbounded = unbounded
	bound.Expr = expr
	bound.Unit = unit
	bound.ExprOffset = exprOffset
	bound.SetSpan(productionSpan)
	return bound
}

func buildWindowFrameExclusion(exclusion pkast.WindowFrameExclusion, offset int) *ast.FrameClause {
	frame := &ast.FrameClause{}
	frame.Exclusion = exclusion
	frame.ExclusionOffset = offset
	return frame
}

func buildWithClause(ctes []ast.CTENode, recursive bool, cycle []lex.Ident, productionSpan loc.Span) *ast.WithClause {
	clause := &ast.WithClause{}
	clause.IsRecursive = recursive
	clause.CTEs = ctes
	clause.CycleColumns = cycle
	clause.SetSpan(productionSpan)
	return clause
}

func buildCommonTableExpr(name lex.Ident, columns []lex.Ident, query ast.StmtNode, productionSpan loc.Span) *ast.CommonTableExpression {
	cte := &ast.CommonTableExpression{}
	cte.Name = name
	cte.Columns = columns
	cte.Query = query
	cte.SetSpan(productionSpan)
	return cte
}

func attachQueryWith(query ast.StmtNode, clause *ast.WithClause, productionSpan loc.Span) ast.StmtNode {
	switch stmt := query.(type) {
	case *ast.SelectStmt:
		stmt.With = clause
	case *ast.SetOprStmt:
		stmt.With = clause
	}
	query.SetSpan(productionSpan)
	return query
}

func buildSelectLock(lockType ast.SelectLockType, tables []*ast.TableName, wait ast.SelectLockWaitPolicy) *ast.SelectLockInfo {
	return &ast.SelectLockInfo{Type: lockType, Tables: tables, WaitPolicy: wait}
}

func buildQueryLimit(offset, count ast.ExprNode, productionSpan loc.Span) *ast.Limit {
	limit := &ast.Limit{}
	limit.Offset = offset
	limit.Count = count
	limit.SetSpan(productionSpan)
	return limit
}

func buildValuesStmt(rows []pkast.RowNode, keywordOffset int, productionSpan loc.Span) *ast.ValuesStmt {
	stmt := &ast.ValuesStmt{}
	stmt.Rows = rows
	stmt.ValuesKeywordOffset = keywordOffset
	stmt.SetSpan(productionSpan)
	return stmt
}

func buildValuesRow(items []ast.ExprNode, omitRowKeyword bool, productionSpan loc.Span) *ast.RowExpr {
	expr := &ast.RowExpr{}
	expr.Items = items
	expr.OmitRowKeyword = omitRowKeyword
	expr.SetSpan(productionSpan)
	return expr
}

func appendValuesRow(
	yylex yyLexer,
	inputValuesRowList interface{},
	inputValuesRow ast.Node,
	output *interface{},

) bool {
	rows := inputValuesRowList.([]pkast.RowNode)
	next := inputValuesRow.(*ast.RowExpr)
	if rows[0].(*ast.RowExpr).OmitRowKeyword != next.OmitRowKeyword {
		yyAppendErr(yylex, yyErrorf(yylex, "VALUES cannot mix ROW and parenthesized row forms"))
		return false
	}
	*output = append(rows, next)
	return true
}

func appendValuesSetOp(
	yylex yyLexer,
	inputParts interface{},
	inputNext ast.Node,
	inputOperator interface{},
	operatorOffset int,
) setOprParts {
	parts := inputParts.(setOprParts)
	if selectStmt, ok := parts[len(parts)-1].query.(*ast.SelectStmt); ok {
		endOffset := yyGetParser(yylex).endOffset(operatorOffset)
		yyGetParser(yylex).setLastSelectFieldText(selectStmt, endOffset)
	}
	next := inputNext.(ast.QueryNode)
	return append(parts, setOprPart{query: next, operator: *inputOperator.(*ast.SetOprType)})
}

func appendSetOpClause(
	yylex yyLexer,
	inputLeft, inputRight, inputOperator interface{},
	operatorOffset int,
) setOprParts {
	leftParts := inputLeft.(setOprParts)
	rightParts := inputRight.(setOprParts)
	if selectStmt, ok := leftParts[len(leftParts)-1].query.(*ast.SelectStmt); ok {
		endOffset := yyGetParser(yylex).endOffset(operatorOffset)
		yyGetParser(yylex).setLastSelectFieldText(selectStmt, endOffset)
	}
	rightParts[0].operator = *inputOperator.(*ast.SetOprType)
	return append(leftParts, rightParts...)
}

func buildSetOpGroup(input ast.StmtNode, productionSpan loc.Span) *ast.QueryTailStmt {
	stmt := &ast.QueryTailStmt{}
	stmt.Query = input.(ast.QueryNode)
	stmt.Parenthesized = true
	stmt.SetSpan(productionSpan)
	return stmt
}

func setOpType(distinct bool, operator, allOperator ast.SetOprType) *ast.SetOprType {
	tp := operator
	if !distinct {
		tp = allOperator
	}
	return &tp
}

func finishValuesSetOp(
	yylex yyLexer,
	inputValuesSetOpList interface{},
	productionSpan loc.Span,
	output *ast.StmtNode,

) bool {
	parts := inputValuesSetOpList.(setOprParts)
	setOprStmt := buildSetOpr(parts)
	if setOprStmt == nil {
		yyAppendErr(yylex, yyErrorf(yylex, "invalid VALUES set operation"))
		return false
	}
	if selectStmt, ok := parts[len(parts)-1].query.(*ast.SelectStmt); ok {
		if err := moveSelectPagination(setOprStmt, selectStmt); err != nil {
			yyAppendErr(yylex, err)
			return false
		}
	}
	setOprStmt.SetSpan(productionSpan)
	*output = setOprStmt
	return true
}

func finishSelectSetOp(
	yylex yyLexer,
	inputSetOpClauseList interface{},
	inputSelectStmt ast.StmtNode,
	inputSetOp interface{},
	inputRHS2SetOpOffset int,
	productionSpan loc.Span,
	output *ast.StmtNode,

) bool {
	setOprList := inputSetOpClauseList.(setOprParts)
	if setOprOperandsPaged(setOprList) {
		yyAppendErr(yylex, yyErrorf(yylex, "ORDER BY or LIMIT cannot precede another set operation operand"))
		return false
	}
	if precedingSelectStmt, isSelect := setOprList[len(setOprList)-1].query.(*ast.SelectStmt); isSelect {
		endOffset := yyGetParser(yylex).endOffset(inputRHS2SetOpOffset)
		yyGetParser(yylex).setLastSelectFieldText(precedingSelectStmt, endOffset)
	}
	selectStmt := inputSelectStmt.(*ast.SelectStmt)
	// The trailing ORDER BY / LIMIT of the last operand belongs to the
	// whole set operation, so move them up.
	pagination := &ast.SetOprStmt{}
	if err := moveSelectPagination(pagination, selectStmt); err != nil {
		yyAppendErr(yylex, err)
		return false
	}
	setOprList = append(setOprList, setOprPart{query: selectStmt, operator: *inputSetOp.(*ast.SetOprType)})
	setOprStmt := buildSetOpr(setOprList)
	if setOprStmt == nil {
		yyAppendErr(yylex, yyErrorf(yylex, "invalid SELECT set operation"))
		return false
	}
	setOprStmt.Tail = pagination.Tail
	setOprStmt.SetSpan(productionSpan)
	*output = setOprStmt
	return true
}

func finishSubquerySetOp(
	yylex yyLexer,
	inputSetOpClauseList interface{},
	inputSubSelect ast.ExprNode,
	inputSetOp interface{},
	inputRHS2SetOpOffset int,
	productionSpan loc.Span,
	output *ast.StmtNode,

) bool {
	setOprList := inputSetOpClauseList.(setOprParts)
	if setOprOperandsPaged(setOprList) {
		yyAppendErr(yylex, yyErrorf(yylex, "ORDER BY or LIMIT cannot precede another set operation operand"))
		return false
	}
	if selectStmt, isSelect := setOprList[len(setOprList)-1].query.(*ast.SelectStmt); isSelect {
		endOffset := yyGetParser(yylex).endOffset(inputRHS2SetOpOffset)
		yyGetParser(yylex).setLastSelectFieldText(selectStmt, endOffset)
	}
	nextQuery := setOprQueryFromSubSelect(inputSubSelect.(*ast.SubqueryExpr))
	setOprStmt := buildSetOpr(append(setOprList, setOprPart{query: nextQuery, operator: *inputSetOp.(*ast.SetOprType)}))
	if setOprStmt == nil {
		yyAppendErr(yylex, yyErrorf(yylex, "invalid SELECT set operation"))
		return false
	}
	setOprStmt.SetSpan(productionSpan)
	*output = setOprStmt
	return true
}

func finishSubquerySetOpTail(
	yylex yyLexer,
	inputSetOpClauseList interface{},
	inputSubSelect ast.ExprNode,
	inputSetOp interface{},
	inputParenQueryTail parenQueryTailShape,
	inputRHS2SetOpOffset int,
	productionSpan loc.Span,
	output *ast.StmtNode,

) bool {
	setOprList := inputSetOpClauseList.(setOprParts)
	if setOprOperandsPaged(setOprList) {
		yyAppendErr(yylex, yyErrorf(yylex, "ORDER BY or LIMIT cannot precede another set operation operand"))
		return false
	}
	if selectStmt, isSelect := setOprList[len(setOprList)-1].query.(*ast.SelectStmt); isSelect {
		endOffset := yyGetParser(yylex).endOffset(inputRHS2SetOpOffset)
		yyGetParser(yylex).setLastSelectFieldText(selectStmt, endOffset)
	}
	nextQuery := setOprQueryFromSubSelect(inputSubSelect.(*ast.SubqueryExpr))
	setOprStmt := buildSetOpr(append(setOprList, setOprPart{query: nextQuery, operator: *inputSetOp.(*ast.SetOprType)}))
	if setOprStmt == nil {
		yyAppendErr(yylex, yyErrorf(yylex, "invalid SELECT set operation"))
		return false
	}
	tail := inputParenQueryTail
	setOprStmt.Tail = tail.pagination()
	setOprStmt.Into = tail.Into
	if tail.Lock != nil {
		setOprStmt.LockTp = tail.Lock.Type
		setOprStmt.LockedTables = tail.Lock.Tables
		setOprStmt.LockWaitPolicy = tail.Lock.WaitPolicy
	}
	setOprStmt.SetSpan(productionSpan)
	*output = setOprStmt
	return true
}

func attachProcedureAnalyseStatement(
	yylex yyLexer,
	inputStatement ast.StmtNode,
	inputProcedureAnalyseClause ast.Node,
	inputOptSelectLock interface{},
	productionSpan loc.Span,
	output *ast.StmtNode,

) bool {
	stmt := inputStatement
	if inner, ok := stmt.(*ast.QueryTailStmt); ok && inner.Parenthesized {
		stmt = &ast.QueryTailStmt{
			BaseQueryTailStmt: pkast.BaseQueryTailStmt{Query: inner},
		}
	}
	if err := attachProcedureAnalyse(stmt, inputProcedureAnalyseClause.(*ast.ProcedureAnalyseClause), inputOptSelectLock); err != nil {
		yyAppendErr(yylex, yyErrorf(yylex, "%v", err))
		return false
	}
	stmt.SetSpan(productionSpan)
	*output = stmt
	return true
}

func buildReplaceStatement(
	yylex yyLexer,
	inputInsertValues ast.Node,
	inputOptPriority interface{},
	inputTableName ast.Node,
	inputOptPartitionNameList interface{},
	inputRHS6OptPartitionNameListSpan loc.Span,
	productionSpan loc.Span,
	output *ast.StmtNode,

) bool {
	stmt := inputInsertValues.(*ast.InsertStmt)
	if stmt.RowAlias != nil {
		yyAppendErr(yylex, yyErrorf(yylex, "REPLACE does not accept a row alias"))
		return false
	}
	stmt.IsReplace = true
	stmt.Priority = inputOptPriority.(mysql.PriorityEnum)
	tn := inputTableName.(*ast.TableName)
	tn.PartitionNames = inputOptPartitionNameList.([]lex.Ident)
	if len(tn.PartitionNames) > 0 {
		tn.SetSpan(loc.Cover(tn.Span(), inputRHS6OptPartitionNameListSpan))
	}
	stmt.Table = tn
	stmt.SetSpan(productionSpan)
	*output = stmt
	return true
}

func cachePartitionEntry(input ast.Node, inputPartitions, indexes interface{}, partitionSpan, indexSpan loc.Span) *ast.CacheIndexTable {
	table := input.(*ast.TableName)
	partitions := inputPartitions.([]lex.Ident)
	table.PartitionNames = partitions
	table.SetSpan(loc.Cover(table.Span(), partitionSpan))
	entry := &ast.CacheIndexTable{Table: table, PartitionAll: len(partitions) == 0, IndexNames: indexes.([]lex.Ident)}
	entry.SetSpan(loc.Cover(table.Span(), indexSpan))
	return entry
}

func loadPartitionEntry(input ast.Node, inputPartitions, indexes, ignore interface{}, partitionSpan, productionSpan loc.Span) *ast.LoadIndexTable {
	table := input.(*ast.TableName)
	partitions := inputPartitions.([]lex.Ident)
	table.PartitionNames = partitions
	table.SetSpan(loc.Cover(table.Span(), partitionSpan))
	entry := &ast.LoadIndexTable{Table: table, PartitionAll: len(partitions) == 0, IndexNames: indexes.([]lex.Ident), IgnoreLeaves: ignore.(bool)}
	entry.SetSpan(loc.Span{Start: table.Span().Start, End: productionSpan.End})
	return entry
}
