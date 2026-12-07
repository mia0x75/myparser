package parser

import (
	"github.com/mia0x75/myparser/ast"
	"github.com/mia0x75/myparser/auth"
	"github.com/mia0x75/myparser/model"
	"github.com/mia0x75/parserkit/loc"
)

func buildFunctionRowReturn(
	yylex yyLexer,
	inputOptViewAlgorithm interface{},
	inputOptViewSQLSecurity interface{},
	inputOptSpStmt ast.StmtNode,
	inputOptOrReplace interface{},
	inputOptDefinerClause interface{},
	inputOptIfNotExists interface{},
	inputRoutineName ast.Node,
	inputFuncParams interface{},
	inputTableName ast.Node,
	inputOptRoutineCharacteristics interface{},
	productionSpan loc.Span,
	output *ast.StmtNode,

) bool {

	if inputOptViewAlgorithm.(*model.ViewAlgorithm) != nil || inputOptViewSQLSecurity.(*model.ViewSecurity) != nil {
		yyAppendErr(yylex, yyErrorf(yylex, "ALGORITHM and SQL SECURITY are not valid for a function"))
		return false
	}
	body := inputOptSpStmt
	if body == nil {
		yyAppendErr(yylex, yyErrorf(yylex, "a function body is required"))
		return false
	}
	stmt := &ast.CreateFunctionStmt{}
	stmt.OrReplace = inputOptOrReplace.(bool)
	stmt.Definer = inputOptDefinerClause.(*auth.UserIdentity)
	stmt.IfNotExists = inputOptIfNotExists.(bool)
	stmt.Name = inputRoutineName.(*ast.TableName)
	stmt.Params = inputFuncParams.([]*ast.FuncParam)
	stmt.ReturnsRowType = inputTableName.(*ast.TableName)
	stmt.Characteristics = inputOptRoutineCharacteristics.(*ast.RoutineCharacteristics)
	stmt.Body = body
	*output = stmt

	(*output).SetSpan(productionSpan)
	return true
}

func buildFunctionReturn(
	yylex yyLexer,
	inputOptViewAlgorithm interface{},
	inputOptViewSQLSecurity interface{},
	inputOptSpStmt ast.StmtNode,
	inputOptOrReplace interface{},
	inputOptDefinerClause interface{},
	inputOptIfNotExists interface{},
	inputRoutineName ast.Node,
	inputFuncParams interface{},
	inputType ast.Node,
	inputOptRoutineCharacteristics interface{},
	productionSpan loc.Span,
	output *ast.StmtNode,

) bool {

	if inputOptViewAlgorithm.(*model.ViewAlgorithm) != nil || inputOptViewSQLSecurity.(*model.ViewSecurity) != nil {
		yyAppendErr(yylex, yyErrorf(yylex, "ALGORITHM and SQL SECURITY are not valid for a function"))
		return false
	}
	body := inputOptSpStmt
	if body == nil {
		yyAppendErr(yylex, yyErrorf(yylex, "a function body is required"))
		return false
	}
	stmt := &ast.CreateFunctionStmt{}
	stmt.OrReplace = inputOptOrReplace.(bool)
	stmt.Definer = inputOptDefinerClause.(*auth.UserIdentity)
	stmt.IfNotExists = inputOptIfNotExists.(bool)
	stmt.Name = inputRoutineName.(*ast.TableName)
	stmt.Params = inputFuncParams.([]*ast.FuncParam)
	stmt.ReturnType = inputType.(*ast.TypeName)
	stmt.Characteristics = inputOptRoutineCharacteristics.(*ast.RoutineCharacteristics)
	stmt.Body = body
	*output = stmt

	(*output).SetSpan(productionSpan)
	return true
}

func buildProcedureDeclaration(
	yylex yyLexer,
	inputOptViewAlgorithm interface{},
	inputOptViewSQLSecurity interface{},
	inputOptSpStmt ast.StmtNode,
	inputOptOrReplace interface{},
	inputOptDefinerClause interface{},
	inputOptIfNotExists interface{},
	inputRoutineName ast.Node,
	inputFuncParams interface{},
	inputOptRoutineCharacteristics interface{},
	productionSpan loc.Span,
	output *ast.StmtNode,

) bool {

	if inputOptViewAlgorithm.(*model.ViewAlgorithm) != nil || inputOptViewSQLSecurity.(*model.ViewSecurity) != nil {
		yyAppendErr(yylex, yyErrorf(yylex, "ALGORITHM and SQL SECURITY are not valid for a procedure"))
		return false
	}
	body := inputOptSpStmt
	if body == nil {
		yyAppendErr(yylex, yyErrorf(yylex, "a procedure body is required"))
		return false
	}
	stmt := &ast.CreateProcedureStmt{}
	stmt.OrReplace = inputOptOrReplace.(bool)
	stmt.Definer = inputOptDefinerClause.(*auth.UserIdentity)
	stmt.IfNotExists = inputOptIfNotExists.(bool)
	stmt.Name = inputRoutineName.(*ast.TableName)
	stmt.Params = inputFuncParams.([]*ast.FuncParam)
	stmt.Characteristics = inputOptRoutineCharacteristics.(*ast.RoutineCharacteristics)
	stmt.Body = body
	*output = stmt

	(*output).SetSpan(productionSpan)
	return true
}

func buildLabelledBlock(
	yylex yyLexer,
	inputOptSpLabelSuffix string,
	inputOptSpLabelPrefix string,
	inputOptSpAtomic interface{},
	inputOptSpStmtList interface{},
	inputRHS6OptSpLabelSuffixNameSpan loc.Span,
	inputRHS1OptSpLabelPrefixNameSpan loc.Span,
	productionSpan loc.Span,
	output *ast.StmtNode,

) bool {

	if syntaxIdentFromParts(yylex, inputOptSpLabelSuffix, inputRHS6OptSpLabelSuffixNameSpan).Present() && syntaxIdentFromParts(yylex, inputOptSpLabelPrefix, inputRHS1OptSpLabelPrefixNameSpan).Present() && syntaxIdentFromParts(yylex, inputOptSpLabelSuffix, inputRHS6OptSpLabelSuffixNameSpan).Name != syntaxIdentFromParts(yylex, inputOptSpLabelPrefix, inputRHS1OptSpLabelPrefixNameSpan).Name {
		yyAppendErr(yylex, yyErrorf(yylex, "the end label '%s' does not match the begin label '%s'", syntaxIdentFromParts(yylex, inputOptSpLabelSuffix, inputRHS6OptSpLabelSuffixNameSpan).Name, syntaxIdentFromParts(yylex, inputOptSpLabelPrefix, inputRHS1OptSpLabelPrefixNameSpan).Name))
		return false
	}
	stmt := &ast.BeginEndStmt{}
	stmt.NotAtomic = inputOptSpAtomic.(bool)
	stmt.List = inputOptSpStmtList.([]ast.StmtNode)

	stmt.Label = syntaxIdentFromParts(yylex, inputOptSpLabelPrefix, inputRHS1OptSpLabelPrefixNameSpan)
	stmt.SetSpan(productionSpan)
	*output = stmt
	return true
}

func buildLabelledWhile(
	yylex yyLexer,
	inputOptSpLabelSuffix string,
	inputOptSpLabelPrefix string,
	inputExpr ast.ExprNode,
	inputOptSpStmtList interface{},
	inputRHS8OptSpLabelSuffixNameSpan loc.Span,
	inputRHS1OptSpLabelPrefixNameSpan loc.Span,
	productionSpan loc.Span,
	output *ast.StmtNode,

) bool {

	if syntaxIdentFromParts(yylex, inputOptSpLabelSuffix, inputRHS8OptSpLabelSuffixNameSpan).Present() && syntaxIdentFromParts(yylex, inputOptSpLabelPrefix, inputRHS1OptSpLabelPrefixNameSpan).Present() && syntaxIdentFromParts(yylex, inputOptSpLabelSuffix, inputRHS8OptSpLabelSuffixNameSpan).Name != syntaxIdentFromParts(yylex, inputOptSpLabelPrefix, inputRHS1OptSpLabelPrefixNameSpan).Name {
		yyAppendErr(yylex, yyErrorf(yylex, "the end label '%s' does not match the begin label '%s'", syntaxIdentFromParts(yylex, inputOptSpLabelSuffix, inputRHS8OptSpLabelSuffixNameSpan).Name, syntaxIdentFromParts(yylex, inputOptSpLabelPrefix, inputRHS1OptSpLabelPrefixNameSpan).Name))
		return false
	}
	stmt := &ast.WhileStmt{}
	stmt.Label = syntaxIdentFromParts(yylex, inputOptSpLabelPrefix, inputRHS1OptSpLabelPrefixNameSpan)
	stmt.Condition = inputExpr
	stmt.List = inputOptSpStmtList.([]ast.StmtNode)
	*output = stmt

	(*output).SetSpan(productionSpan)
	return true
}

func buildLabelledRepeat(
	yylex yyLexer,
	inputOptSpLabelSuffix string,
	inputOptSpLabelPrefix string,
	inputExpr ast.ExprNode,
	inputOptSpStmtList interface{},
	inputRHS8OptSpLabelSuffixNameSpan loc.Span,
	inputRHS1OptSpLabelPrefixNameSpan loc.Span,
	productionSpan loc.Span,
	output *ast.StmtNode,

) bool {

	if syntaxIdentFromParts(yylex, inputOptSpLabelSuffix, inputRHS8OptSpLabelSuffixNameSpan).Present() && syntaxIdentFromParts(yylex, inputOptSpLabelPrefix, inputRHS1OptSpLabelPrefixNameSpan).Present() && syntaxIdentFromParts(yylex, inputOptSpLabelSuffix, inputRHS8OptSpLabelSuffixNameSpan).Name != syntaxIdentFromParts(yylex, inputOptSpLabelPrefix, inputRHS1OptSpLabelPrefixNameSpan).Name {
		yyAppendErr(yylex, yyErrorf(yylex, "the end label '%s' does not match the begin label '%s'", syntaxIdentFromParts(yylex, inputOptSpLabelSuffix, inputRHS8OptSpLabelSuffixNameSpan).Name, syntaxIdentFromParts(yylex, inputOptSpLabelPrefix, inputRHS1OptSpLabelPrefixNameSpan).Name))
		return false
	}
	stmt := &ast.RepeatStmt{}
	stmt.Label = syntaxIdentFromParts(yylex, inputOptSpLabelPrefix, inputRHS1OptSpLabelPrefixNameSpan)
	stmt.Condition = inputExpr
	stmt.List = inputOptSpStmtList.([]ast.StmtNode)
	*output = stmt

	(*output).SetSpan(productionSpan)
	return true
}

func buildLabelledLoop(
	yylex yyLexer,
	inputOptSpLabelSuffix string,
	inputOptSpLabelPrefix string,
	inputOptSpStmtList interface{},
	inputRHS6OptSpLabelSuffixNameSpan loc.Span,
	inputRHS1OptSpLabelPrefixNameSpan loc.Span,
	productionSpan loc.Span,
	output *ast.StmtNode,

) bool {

	if syntaxIdentFromParts(yylex, inputOptSpLabelSuffix, inputRHS6OptSpLabelSuffixNameSpan).Present() && syntaxIdentFromParts(yylex, inputOptSpLabelPrefix, inputRHS1OptSpLabelPrefixNameSpan).Present() && syntaxIdentFromParts(yylex, inputOptSpLabelSuffix, inputRHS6OptSpLabelSuffixNameSpan).Name != syntaxIdentFromParts(yylex, inputOptSpLabelPrefix, inputRHS1OptSpLabelPrefixNameSpan).Name {
		yyAppendErr(yylex, yyErrorf(yylex, "the end label '%s' does not match the begin label '%s'", syntaxIdentFromParts(yylex, inputOptSpLabelSuffix, inputRHS6OptSpLabelSuffixNameSpan).Name, syntaxIdentFromParts(yylex, inputOptSpLabelPrefix, inputRHS1OptSpLabelPrefixNameSpan).Name))
		return false
	}
	stmt := &ast.LoopStmt{}
	stmt.Label = syntaxIdentFromParts(yylex, inputOptSpLabelPrefix, inputRHS1OptSpLabelPrefixNameSpan)
	stmt.List = inputOptSpStmtList.([]ast.StmtNode)
	*output = stmt

	(*output).SetSpan(productionSpan)
	return true
}

func buildLabelledFor(
	yylex yyLexer,
	inputOptSpLabelSuffix string,
	inputOptSpLabelPrefix string,
	inputSpForBody ast.StmtNode,
	inputRHS3OptSpLabelSuffixNameSpan loc.Span,
	inputRHS1OptSpLabelPrefixNameSpan loc.Span,
	productionSpan loc.Span,
	output *ast.StmtNode,

) bool {
	if syntaxIdentFromParts(yylex, inputOptSpLabelSuffix, inputRHS3OptSpLabelSuffixNameSpan).Present() && syntaxIdentFromParts(yylex, inputOptSpLabelPrefix, inputRHS1OptSpLabelPrefixNameSpan).Present() && syntaxIdentFromParts(yylex, inputOptSpLabelSuffix, inputRHS3OptSpLabelSuffixNameSpan).Name != syntaxIdentFromParts(yylex, inputOptSpLabelPrefix, inputRHS1OptSpLabelPrefixNameSpan).Name {
		yyAppendErr(yylex, yyErrorf(yylex, "the end label '%s' does not match the begin label '%s'", syntaxIdentFromParts(yylex, inputOptSpLabelSuffix, inputRHS3OptSpLabelSuffixNameSpan).Name, syntaxIdentFromParts(yylex, inputOptSpLabelPrefix, inputRHS1OptSpLabelPrefixNameSpan).Name))
		return false
	}
	stmt := inputSpForBody.(*ast.ForStmt)
	stmt.Label = syntaxIdentFromParts(yylex, inputOptSpLabelPrefix, inputRHS1OptSpLabelPrefixNameSpan)
	stmt.SetSpan(productionSpan)
	*output = stmt
	return true
}

func buildAlterFunction(
	yylex yyLexer,
	inputOptRoutineCharacteristics interface{},
	inputTableName ast.Node,
	productionSpan loc.Span,
	output *ast.StmtNode,

) bool {

	if !inputOptRoutineCharacteristics.(*ast.RoutineCharacteristics).HasAny() {
		yyAppendErr(yylex, yyErrorf(yylex, "at least one routine characteristic is required"))
		return false
	}
	stmt := &ast.AlterFunctionStmt{}
	stmt.Name = inputTableName.(*ast.TableName)
	stmt.Characteristics = inputOptRoutineCharacteristics.(*ast.RoutineCharacteristics)
	*output = stmt

	(*output).SetSpan(productionSpan)
	return true
}

func buildAlterProcedure(
	yylex yyLexer,
	inputOptRoutineCharacteristics interface{},
	inputTableName ast.Node,
	productionSpan loc.Span,
	output *ast.StmtNode,

) bool {

	if !inputOptRoutineCharacteristics.(*ast.RoutineCharacteristics).HasAny() {
		yyAppendErr(yylex, yyErrorf(yylex, "at least one routine characteristic is required"))
		return false
	}
	stmt := &ast.AlterProcedureStmt{}
	stmt.Name = inputTableName.(*ast.TableName)
	stmt.Characteristics = inputOptRoutineCharacteristics.(*ast.RoutineCharacteristics)
	*output = stmt

	(*output).SetSpan(productionSpan)
	return true
}

func buildCreateTrigger(
	yylex yyLexer,
	inputOptViewAlgorithm interface{},
	inputOptViewSQLSecurity interface{},
	inputOptSpStmt ast.StmtNode,
	inputOptOrReplace interface{},
	inputOptDefinerClause interface{},
	inputOptIfNotExists interface{},
	inputTableName8 ast.Node,
	inputTriggerTime interface{},
	inputTriggerEvent interface{},
	inputTableName13 ast.Node,
	inputOptTriggerUpdateColumns interface{},
	inputOptTriggerOrder triggerOrderParts,
	productionSpan loc.Span,
	output *ast.StmtNode,

) bool {

	if inputOptViewAlgorithm.(*model.ViewAlgorithm) != nil || inputOptViewSQLSecurity.(*model.ViewSecurity) != nil {
		yyAppendErr(yylex, yyErrorf(yylex, "ALGORITHM and SQL SECURITY are not valid for a trigger"))
		return false
	}
	body := inputOptSpStmt
	if body == nil {
		yyAppendErr(yylex, yyErrorf(yylex, "a trigger body is required"))
		return false
	}
	stmt := &ast.CreateTriggerStmt{}
	stmt.OrReplace = inputOptOrReplace.(bool)
	stmt.Definer = inputOptDefinerClause.(*auth.UserIdentity)
	stmt.IfNotExists = inputOptIfNotExists.(bool)
	stmt.Name = inputTableName8.(*ast.TableName)
	stmt.Time = inputTriggerTime.(string)
	stmt.Event = inputTriggerEvent.(string)
	stmt.Table = inputTableName13.(*ast.TableName)
	stmt.Body = body

	if cols := inputOptTriggerUpdateColumns.([]ast.QualifiedName); cols != nil {
		if stmt.Event != "UPDATE" {
			yyAppendErr(yylex, yyErrorf(yylex, "UPDATE OF clause is only valid for UPDATE triggers"))
			return false
		}
		stmt.UpdateColumns = cols
	}
	if order := inputOptTriggerOrder; order.order != "" {
		stmt.Order = order.order
		stmt.OtherTriggerName = order.other
	}
	*output = stmt
	(*output).SetSpan(productionSpan)
	return true
}

func buildCreateEvent(
	yylex yyLexer,
	inputOptViewAlgorithm interface{},
	inputOptViewSQLSecurity interface{},
	inputOptSpStmt ast.StmtNode,
	inputOptDefinerClause interface{},
	inputOptIfNotExists interface{},
	inputTableName ast.Node,
	inputEventSchedule interface{},
	inputOptEventStatus interface{},
	inputOptEventOnCompletion interface{},
	inputOptEventComment interface{},
	productionSpan loc.Span,
	output *ast.StmtNode,

) bool {

	if inputOptViewAlgorithm.(*model.ViewAlgorithm) != nil || inputOptViewSQLSecurity.(*model.ViewSecurity) != nil {
		yyAppendErr(yylex, yyErrorf(yylex, "ALGORITHM and SQL SECURITY are not valid for an event"))
		return false
	}
	body := inputOptSpStmt
	if body == nil {
		yyAppendErr(yylex, yyErrorf(yylex, "an event body is required"))
		return false
	}
	stmt := &ast.CreateEventStmt{}
	stmt.Definer = inputOptDefinerClause.(*auth.UserIdentity)
	stmt.IfNotExists = inputOptIfNotExists.(bool)
	stmt.Name = inputTableName.(*ast.TableName)
	stmt.Schedule = inputEventSchedule.(*ast.EventSchedule)
	stmt.Status = inputOptEventStatus.(ast.EventStatus)
	stmt.Body = body

	if preserve := inputOptEventOnCompletion.(*bool); preserve != nil {
		stmt.OnCompletion = true
		stmt.Preserve = *preserve
	}
	if comment := inputOptEventComment.(*string); comment != nil {
		stmt.Comment = *comment
		stmt.CommentSpecified = true
	}
	*output = stmt
	(*output).SetSpan(productionSpan)
	return true
}

func finishAlterEvent(
	yylex yyLexer,
	inputOptViewAlgorithm interface{},
	inputOptViewSQLSecurity interface{},
	inputOptAlterEventClauses ast.Node,
	inputOptDefinerClause interface{},
	inputTableName ast.Node,
	inputOptEventDo ast.Node,
	productionSpan loc.Span,
	output *ast.StmtNode,

) bool {
	if inputOptViewAlgorithm.(*model.ViewAlgorithm) != nil || inputOptViewSQLSecurity.(*model.ViewSecurity) != nil {
		yyAppendErr(yylex, yyErrorf(yylex, "ALGORITHM and SQL SECURITY are not valid for an event"))
		return false
	}
	stmt := inputOptAlterEventClauses.(*ast.AlterEventStmt)
	stmt.Definer = inputOptDefinerClause.(*auth.UserIdentity)
	stmt.Name = inputTableName.(*ast.TableName)
	if body, ok := inputOptEventDo.(ast.StmtNode); ok && body != nil {
		stmt.Body = body
	}
	if stmt.Schedule == nil && !stmt.OnCompletion && stmt.Status == ast.EventStatusDefault &&
		!stmt.CommentSpecified && stmt.RenameName == nil && stmt.Body == nil {
		yyAppendErr(yylex, yyErrorf(yylex, "ALTER EVENT requires at least one clause"))
		return false
	}
	*output = stmt
	(*output).SetSpan(productionSpan)
	return true
}

func mergeRoutineCharacteristics(characteristics, characteristic *ast.RoutineCharacteristics) *ast.RoutineCharacteristics {
	if characteristic.LanguageSpecified {
		characteristics.Language = characteristic.Language
		characteristics.LanguageSpecified = true
	}
	if characteristic.DeterministicSpecified {
		characteristics.Deterministic = characteristic.Deterministic
		characteristics.DeterministicSpecified = true
	}
	if characteristic.DataAccessSpecified {
		characteristics.DataAccess = characteristic.DataAccess
		characteristics.DataAccessSpecified = true
	}
	if characteristic.SecuritySpecified {
		characteristics.Security = characteristic.Security
		characteristics.SecuritySpecified = true
	}
	if characteristic.CommentSpecified {
		characteristics.Comment = characteristic.Comment
		characteristics.CommentSpecified = true
	}
	return characteristics
}

func prependSpIfClause(conditions []*ast.IfClause, first *ast.IfClause, firstSpan loc.Span, rest interface{}) []*ast.IfClause {
	first.SetSpan(firstSpan)
	conditions = append(conditions, first)
	return append(conditions, rest.([]*ast.IfClause)...)
}

func finishSpCaseValue(stmt *ast.CaseStmt, value ast.ExprNode, span loc.Span) *ast.CaseStmt {
	if value != nil {
		stmt.Value = value
	}
	stmt.SetSpan(span)
	return stmt
}

func syntaxSpLocalTarget(l yyLexer, name string, span loc.Span) *ast.VariableTarget {
	target := &ast.VariableTarget{Name: syntaxName(syntaxIdent(l, name, span)), Kind: ast.VariableTargetLocal, Prefix: ast.VariablePrefixNone}
	target.SetSpan(span)
	return target
}

func finishSpDeclareDefault(stmt *ast.DeclareStmt, value ast.Node, span loc.Span) *ast.DeclareStmt {
	if value != nil {
		stmt.Default = value.(ast.ExprNode)
	}
	stmt.SetSpan(span)
	return stmt
}

func mergeAlterEventClauses(stmt, clause *ast.AlterEventStmt) *ast.AlterEventStmt {
	if clause.Schedule != nil {
		stmt.Schedule = clause.Schedule
	}
	if clause.OnCompletion {
		stmt.OnCompletion = true
		stmt.Preserve = clause.Preserve
	}
	if clause.Status != ast.EventStatusDefault {
		stmt.Status = clause.Status
	}
	if clause.CommentSpecified {
		stmt.Comment = clause.Comment
		stmt.CommentSpecified = true
	}
	if clause.RenameName != nil {
		stmt.RenameName = clause.RenameName
	}
	return stmt
}
