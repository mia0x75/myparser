package parser

import (
	"strings"

	"github.com/mia0x75/myparser/ast"
	"github.com/mia0x75/myparser/charset"
	"github.com/mia0x75/myparser/opcode"
	pkast "github.com/mia0x75/parserkit/ast"
	"github.com/mia0x75/parserkit/lex"
	"github.com/mia0x75/parserkit/loc"
)

func buildIntroducedStringLiteral(
	yylex yyLexer,
	inputCharsetIntroducerToken string,
	inputStringLiteral interface{},
	inputRHS1CharsetIntroducerTokenSpan loc.Span,
	productionSpan loc.Span,
	output *ast.ExprNode,

) bool {
	// See https://dev.mysql.com/doc/refman/5.7/en/charset-literal.html
	_, err := charset.GetDefaultCollation(inputCharsetIntroducerToken)
	if err != nil {
		yyAppendErr(yylex, yyErrorf(yylex, "Get collation error for charset: %s", inputCharsetIntroducerToken))
		return false
	}
	*output = introduceLiteral(yylex, finalizeStringLiteral(yylex, inputStringLiteral.(*stringLiteralParts)), inputCharsetIntroducerToken, inputRHS1CharsetIntroducerTokenSpan, productionSpan)
	return true
}

func buildIntroducedHexLiteral(
	yylex yyLexer,
	inputCharsetIntroducerToken string,
	inputRHS2HexLiteralTokenSpan loc.Span,
	inputRHS1CharsetIntroducerTokenSpan loc.Span,
	productionSpan loc.Span,
	output *ast.ExprNode,

) bool {
	_, err := charset.GetDefaultCollation(inputCharsetIntroducerToken)
	if err != nil {
		yyAppendErr(yylex, err)
		return false
	}
	*output = introduceLiteral(yylex, binaryLiteral(yylex, pkast.LiteralHex, inputRHS2HexLiteralTokenSpan), inputCharsetIntroducerToken, inputRHS1CharsetIntroducerTokenSpan, productionSpan)
	return true
}

func buildIntroducedBitLiteral(
	yylex yyLexer,
	inputCharsetIntroducerToken string,
	inputRHS2BitLiteralTokenSpan loc.Span,
	inputRHS1CharsetIntroducerTokenSpan loc.Span,
	productionSpan loc.Span,
	output *ast.ExprNode,

) bool {
	_, err := charset.GetDefaultCollation(inputCharsetIntroducerToken)
	if err != nil {
		yyAppendErr(yylex, err)
		return false
	}
	*output = introduceLiteral(yylex, binaryLiteral(yylex, pkast.LiteralBit, inputRHS2BitLiteralTokenSpan), inputCharsetIntroducerToken, inputRHS1CharsetIntroducerTokenSpan, productionSpan)
	return true
}

func buildDefaultColumnValue(
	yylex yyLexer,
	inputColumnRef ast.ExprNode,
	output *ast.ExprNode,

) bool {
	expr := inputColumnRef.(*ast.ColumnRef)
	if len(expr.Name.Parts) == 1 && strings.EqualFold(expr.Name.Parts[0].Name, "now") {
		yyAppendErr(yylex, yyErrorf(yylex, "DEFAULT NOW requires parentheses"))
		return false
	}
	*output = expr
	return true
}

func buildKeywordFunctionCall(
	yylex yyLexer,
	inputOptExprList []ast.ExprNode,
	inputFunctionNameConflict string,
	inputRHS1FunctionNameConflictSpan loc.Span,
	productionSpan loc.Span,
	output *ast.ExprNode,

) bool {

	args := inputOptExprList
	if err := validateFunctionCall(inputFunctionNameConflict, args); err != nil {
		yyAppendErr(yylex, yyErrorf(yylex, "%v", err))
		return false
	}
	expr := &ast.FuncCallExpr{}
	expr.Name = functionName(yylex, inputFunctionNameConflict, inputRHS1FunctionNameConflictSpan)
	expr.Args = args
	*output = expr

	(*output).SetSpan(productionSpan)
	return true
}

func finishWeightStringCall(
	yylex yyLexer,
	inputOptWeightStringAs ast.Node,
	inputOptWeightStringLevel ast.Node,
	inputExpr ast.ExprNode,
	productionSpan loc.Span,
	output *ast.ExprNode,

) bool {
	expr := inputOptWeightStringAs.(*ast.WeightStringExpr)
	level := inputOptWeightStringLevel.(*ast.WeightStringExpr)
	if expr.CastType == ast.WeightStringCastBinary && level.HasLevel {
		yyAppendErr(yylex, yyErrorf(yylex, "WEIGHT_STRING AS BINARY does not allow LEVEL"))
		return false
	}
	expr.Expr = inputExpr
	expr.Levels = level.Levels
	expr.LevelRange = level.LevelRange
	expr.HasLevel = level.HasLevel
	expr.Level = level.Level
	expr.LevelOrder = level.LevelOrder
	expr.Reverse = level.Reverse
	*output = expr
	(*output).SetSpan(productionSpan)
	return true
}

func parseWeightStringLength(
	yylex yyLexer,
	inputLengthNum interface{},
	output *interface{},

) bool {
	value := inputLengthNum.(uint64)
	if value == 0 {
		yyAppendErr(yylex, yyErrorf(yylex, "length must be greater than zero"))
		return false
	}
	*output = value
	return true
}

func parseWeightStringHexLength(
	yylex yyLexer,
	inputRHS1HexLiteralTokenText string,
	output *interface{},

) bool {
	value, err := hexInteger(inputRHS1HexLiteralTokenText, true)
	if err != nil || value == 0 {
		yyAppendErr(yylex, yyErrorf(yylex, "expected a positive integer length"))
		return false
	}
	*output = value
	return true
}

func parseHexIntegerValue(
	yylex yyLexer,
	inputRHS1HexLiteralTokenText string,
	output *interface{},

) bool {
	value, err := hexInteger(inputRHS1HexLiteralTokenText, false)
	if err != nil {
		yyAppendErr(yylex, yyErrorf(yylex, "%v", err))
		return false
	}
	*output = value
	return true
}

func buildWeightStringHexParameter(
	yylex yyLexer,
	inputRHS1HexLiteralTokenSpan loc.Span,
	inputRHS1HexLiteralTokenText string,
	output *ast.ExprNode,

) bool {
	value, err := hexInteger(inputRHS1HexLiteralTokenText, true)
	if err != nil {
		yyAppendErr(yylex, yyErrorf(yylex, "%v", err))
		return false
	}
	*output = numericLiteral(yylex, value, inputRHS1HexLiteralTokenSpan)
	return true
}

func buildJSONArrayAggregate(
	yylex yyLexer,
	inputOptOverClause ast.Node,
	inputOptAggregateQuantifier interface{},
	inputOptOrderByClause ast.Node,
	inputOptQueryLimitClause ast.Node,
	inputJsonArrayAggregateFunction string,
	inputExpr ast.ExprNode,
	inputRHS1JsonArrayAggregateFunctionSpan loc.Span,
	productionSpan loc.Span,
	output *ast.ExprNode,

) bool {

	if inputOptOverClause != nil {
		if inputOptAggregateQuantifier.(bool) || inputOptOrderByClause != nil || inputOptQueryLimitClause != nil {
			yyAppendErr(yylex, yyErrorf(yylex, "JSON_ARRAYAGG window calls do not accept DISTINCT, ORDER BY, or LIMIT"))
			return false
		}
		expr := &ast.WindowFuncExpr{}
		expr.Name = functionName(yylex, inputJsonArrayAggregateFunction, inputRHS1JsonArrayAggregateFunctionSpan)
		expr.Args = []ast.ExprNode{inputExpr}
		expr.Spec = *(inputOptOverClause.(*ast.WindowSpec))
		*output = expr

	} else {
		expr := &ast.AggregateFuncExpr{}
		expr.Name = functionName(yylex, inputJsonArrayAggregateFunction, inputRHS1JsonArrayAggregateFunctionSpan)
		expr.Args = []ast.ExprNode{inputExpr}
		expr.Distinct = inputOptAggregateQuantifier.(bool)

		if inputOptOrderByClause != nil {
			expr.OrderBy = inputOptOrderByClause.(*ast.OrderByClause)
		}
		if inputOptQueryLimitClause != nil {
			expr.Limit = inputOptQueryLimitClause.(*ast.Limit)
		}
		*output = expr
	}
	(*output).SetSpan(productionSpan)
	return true
}

func buildSourceFunctionCall(
	yylex yyLexer,
	inputOptExprList []ast.ExprNode,
	inputIdentifierToken string,
	inputRHS1IdentifierTokenSpan loc.Span,
	inputRHS1IdentifierTokenOffset int,
	productionSpan loc.Span,
	output *ast.ExprNode,

) bool {

	args := inputOptExprList
	if err := validateSourceFunctionCall(yylex, inputRHS1IdentifierTokenOffset, inputIdentifierToken, args); err != nil {
		yyAppendErr(yylex, yyErrorf(yylex, "%v", err))
		return false
	}
	expr := &ast.FuncCallExpr{}
	expr.Name = functionName(yylex, inputIdentifierToken, inputRHS1IdentifierTokenSpan)
	expr.Args = args
	*output = expr

	(*output).SetSpan(productionSpan)
	return true
}

func parseTimestampUnit(
	yylex yyLexer,
	inputIdentifierToken string,
	output *string,

) bool {
	unit := strings.ToUpper(inputIdentifierToken)
	switch unit {
	case "SQL_TSI_SECOND", "SQL_TSI_MINUTE",
		"SQL_TSI_HOUR", "SQL_TSI_DAY", "SQL_TSI_WEEK", "SQL_TSI_MONTH", "SQL_TSI_QUARTER", "SQL_TSI_YEAR":
		*output = unit
	default:
		yyAppendErr(yylex, yyErrorf(yylex, "invalid TIMESTAMPADD/TIMESTAMPDIFF unit %q", inputIdentifierToken))
		return false
	}
	return true
}

func buildSequenceSignedLiteral(
	yylex yyLexer,
	inputIntegerLiteralToken interface{},
	inputNegative bool,
	inputSourceSpan loc.Span,
	output *ast.ExprNode,

) bool {
	value, err := sequenceSignedInt(yylex, inputIntegerLiteralToken, inputNegative, inputSourceSpan)
	if err != nil {
		yyAppendErr(yylex, yyErrorf(yylex, "%v", err))
		return false
	}
	*output = value
	return true
}

func buildBinaryExpr(op opcode.Op, left, right ast.ExprNode, productionSpan loc.Span) *ast.BinaryOperationExpr {
	expr := &ast.BinaryOperationExpr{BaseBinaryExpr: pkast.BaseBinaryExpr{
		Op:    pkast.Operator(op),
		Left:  left,
		Right: right,
	}}
	expr.SetSpan(productionSpan)
	return expr
}

func buildUnaryExpr(op opcode.Op, operand ast.ExprNode, productionSpan loc.Span) *ast.UnaryOperationExpr {
	expr := &ast.UnaryOperationExpr{BaseUnaryExpr: pkast.BaseUnaryExpr{
		Op:   pkast.Operator(op),
		Expr: operand,
	}}
	expr.SetSpan(productionSpan)
	return expr
}

func buildNotExpr(operand ast.ExprNode, productionSpan loc.Span) ast.ExprNode {
	if exists, ok := operand.(*ast.ExistsSubqueryExpr); ok {
		exists.Not = true
		exists.SetSpan(productionSpan)
		return operand
	}
	return buildUnaryExpr(opcode.Not, operand, productionSpan)
}

func buildLikeExpr(
	operand, pattern ast.ExprNode,
	not bool,
	escapeExpr ast.ExprNode,
	productionSpan loc.Span,
) *ast.PatternLikeExpr {
	escape := byte('\\')
	if text, ok := literalStringValue(escapeExpr); ok {
		if len(text) <= 1 {
			escapeExpr = nil
		}
		if len(text) == 1 {
			escape = text[0]
			escapeExpr = nil
		}
	}
	expr := &ast.PatternLikeExpr{
		Expr:       operand,
		Pattern:    pattern,
		Not:        not,
		Escape:     escape,
		EscapeExpr: escapeExpr,
	}
	expr.SetSpan(productionSpan)
	return expr
}

func buildCaseExpr(
	value ast.ExprNode,
	clauses []*ast.WhenClause,
	otherwise interface{},
	productionSpan loc.Span,
) *ast.CaseExpr {
	expr := &ast.CaseExpr{WhenClauses: clauses}
	if value != nil {
		expr.Value = value
	}
	if otherwise != nil {
		expr.ElseClause = otherwise.(ast.ExprNode)
	}
	expr.SetSpan(productionSpan)
	return expr
}

func buildCurrentTimeExpr(name ast.QualifiedName, args []ast.ExprNode, productionSpan loc.Span) *ast.FuncCallExpr {
	expr := &ast.FuncCallExpr{}
	expr.Name = name
	expr.Args = args
	expr.SetSpan(productionSpan)
	return expr
}

func buildDefaultSpatialCall(name ast.QualifiedName, args []ast.ExprNode, productionSpan loc.Span) *ast.FuncCallExpr {
	expr := &ast.FuncCallExpr{}
	expr.Name = name
	expr.Args = args
	expr.SetSpan(productionSpan)
	return expr
}

func buildDateIntervalExpr(
	name ast.QualifiedName,
	args []ast.ExprNode,
	unit lex.Ident,
	intervalFirst bool,
	productionSpan loc.Span,
) *ast.FuncCallExpr {
	expr := &ast.FuncCallExpr{}
	expr.Name = name
	expr.Args = args
	expr.Unit = unit
	expr.IntervalFirst = intervalFirst
	expr.SetSpan(productionSpan)
	return expr
}

func buildRankingWindowFunc(name ast.QualifiedName, spec *ast.WindowSpec, productionSpan loc.Span) *ast.WindowFuncExpr {
	expr := &ast.WindowFuncExpr{}
	expr.Name = name
	expr.Spec = *spec
	expr.SetSpan(productionSpan)
	return expr
}

func buildLeadLagWindowFunc(
	name ast.QualifiedName,
	firstArg ast.ExprNode,
	optionalArgs interface{},
	ignoreNull bool,
	spec *ast.WindowSpec,
	productionSpan loc.Span,
) *ast.WindowFuncExpr {
	args := []ast.ExprNode{firstArg}
	if optionalArgs != nil {
		args = append(args, optionalArgs.([]ast.ExprNode)...)
	}
	expr := &ast.WindowFuncExpr{}
	expr.Name = name
	expr.Args = args
	expr.IgnoreNull = ignoreNull
	expr.Spec = *spec
	expr.SetSpan(productionSpan)
	return expr
}

func buildWindowFuncExpr(
	name ast.QualifiedName,
	args []ast.ExprNode,
	fromLast, ignoreNull bool,
	spec *ast.WindowSpec,
	productionSpan loc.Span,
) *ast.WindowFuncExpr {
	expr := &ast.WindowFuncExpr{}
	expr.Name = name
	expr.Args = args
	expr.FromLast = fromLast
	expr.IgnoreNull = ignoreNull
	expr.Spec = *spec
	expr.SetSpan(productionSpan)
	return expr
}

func buildLastValueFunc(
	name ast.QualifiedName,
	args []ast.ExprNode,
	suffix interface{},
	productionSpan loc.Span,
) ast.ExprNode {
	if window, ok := suffix.(*lastValueWindow); ok {
		expr := &ast.WindowFuncExpr{}
		expr.Name = name
		expr.Args = args
		expr.IgnoreNull = window.ignoreNull
		expr.Spec = window.spec
		expr.SetSpan(productionSpan)
		return expr
	}
	// MariaDB also treats LAST_VALUE without OVER as a scalar function.
	expr := &ast.FuncCallExpr{}
	expr.Name = name
	expr.Args = args
	expr.SetSpan(productionSpan)
	return expr
}

func buildLeadLagOffsetAndDefault(offset ast.ExprNode, defaultValue interface{}) []ast.ExprNode {
	args := []ast.ExprNode{offset}
	if defaultValue != nil {
		args = append(args, defaultValue.(ast.ExprNode))
	}
	return args
}

type aggregateFuncOptions struct {
	distinct  bool
	star      bool
	spec      interface{}
	orderBy   interface{}
	separator interface{}
	limit     interface{}
}

func buildAggregateFunc(
	name ast.QualifiedName,
	args []ast.ExprNode,
	options aggregateFuncOptions,
	productionSpan loc.Span,
) ast.ExprNode {
	if options.spec != nil {
		expr := &ast.WindowFuncExpr{}
		expr.Name = name
		expr.Args = args
		expr.Distinct = options.distinct
		expr.Star = options.star
		expr.Spec = *options.spec.(*ast.WindowSpec)
		if options.orderBy != nil {
			expr.OrderBy = options.orderBy.(*ast.OrderByClause)
		}
		if options.separator != nil {
			expr.Separator = options.separator.(ast.ExprNode)
		}
		if options.limit != nil {
			expr.Limit = options.limit.(*ast.Limit)
		}
		expr.SetSpan(productionSpan)
		return expr
	}
	expr := &ast.AggregateFuncExpr{}
	expr.Name = name
	expr.Args = args
	expr.Distinct = options.distinct
	expr.Star = options.star
	if options.orderBy != nil {
		expr.OrderBy = options.orderBy.(*ast.OrderByClause)
	}
	if options.separator != nil {
		expr.Separator = options.separator.(ast.ExprNode)
	}
	if options.limit != nil {
		expr.Limit = options.limit.(*ast.Limit)
	}
	expr.SetSpan(productionSpan)
	return expr
}

func buildCurrentTimePrecisionExpr(
	name ast.QualifiedName,
	precision interface{},
	productionSpan loc.Span,
) *ast.FuncCallExpr {
	args := []ast.ExprNode{}
	if precision != nil {
		args = append(args, precision.(ast.ExprNode))
	}
	return buildCurrentTimeExpr(name, args, productionSpan)
}

func buildStringFunction(
	name ast.QualifiedName,
	args []ast.ExprNode,
	trimDirection ast.TrimDirectionType,
	formatSelector lex.Ident,
	productionSpan loc.Span,
) *ast.FuncCallExpr {
	expr := &ast.FuncCallExpr{}
	expr.Name = name
	expr.Args = args
	expr.TrimDirection = trimDirection
	expr.FormatSelector = formatSelector
	expr.SetSpan(productionSpan)
	return expr
}

func buildWeightStringLevels(levels []ast.WeightStringLevel) *ast.WeightStringExpr {
	first := levels[0]
	return &ast.WeightStringExpr{
		HasLevel: true, Levels: levels, Level: first.Number,
		LevelOrder: first.Order, Reverse: first.Reverse,
	}
}

func buildWeightStringLevel(number uint64, flags int) ast.WeightStringLevel {
	level := ast.WeightStringLevel{Number: number, Reverse: flags&4 != 0}
	if flags&1 != 0 {
		level.Order = ast.WeightStringLevelOrderAsc
	} else if flags&2 != 0 {
		level.Order = ast.WeightStringLevelOrderDesc
	}
	return level
}

func buildFunctionCall(name ast.QualifiedName, args []ast.ExprNode, productionSpan loc.Span) *ast.FuncCallExpr {
	expr := &ast.FuncCallExpr{}
	expr.Name = name
	expr.Args = args
	expr.SetSpan(productionSpan)
	return expr
}

func buildMatchAgainstExpr(
	columns []ast.QualifiedName,
	expr ast.ExprNode,
	modifier int,
	productionSpan loc.Span,
) *ast.MatchAgainst {
	match := &ast.MatchAgainst{Columns: columns, Expr: expr}
	switch modifier {
	case 1:
		match.Modifier = ast.MatchAgainstBoolean
	case 2:
		match.QueryExpansion = true
	}
	match.SetSpan(productionSpan)
	return match
}

func buildParenthesesExpr(expr ast.ExprNode, innerText string, productionSpan loc.Span) *ast.ParenthesesExpr {
	expr.SetText(innerText)
	paren := &ast.ParenthesesExpr{Expr: expr}
	paren.SetSpan(productionSpan)
	return paren
}

func buildFuncCastExpr(
	expr ast.ExprNode,
	typeName *ast.TypeName,
	functionType ast.CastFunctionType,
	productionSpan loc.Span,
) *ast.FuncCastExpr {
	cast := &ast.FuncCastExpr{Expr: expr, Type: typeName, FunctionType: functionType}
	cast.SetSpan(productionSpan)
	return cast
}

func buildFuncCastWithTimeZone(
	expr ast.ExprNode,
	typeName *ast.TypeName,
	timeZone *ast.CastTimeZone,
	productionSpan loc.Span,
) *ast.FuncCastExpr {
	cast := buildFuncCastExpr(expr, typeName, ast.CastFunction, productionSpan)
	cast.TimeZone = timeZone
	return cast
}

func buildConvertCharsetExpr(
	name ast.QualifiedName,
	expr ast.ExprNode,
	charset lex.Ident,
	productionSpan loc.Span,
) *ast.FuncCallExpr {
	call := buildFunctionCall(name, []ast.ExprNode{expr}, productionSpan)
	call.Charset = charset
	return call
}

func buildJSONExtractOperator(
	yylex yyLexer,
	expr ast.ExprNode,
	path ast.ExprNode,
	productionSpan loc.Span,
) *ast.FuncCallExpr {
	return buildFunctionCall(
		functionName(yylex, ast.JSONExtract, loc.InvalidSpan()),
		[]ast.ExprNode{expr, path},
		productionSpan,
	)
}

func buildJSONUnquoteExtractOperator(
	yylex yyLexer,
	expr ast.ExprNode,
	path ast.ExprNode,
	productionSpan loc.Span,
) *ast.FuncCallExpr {
	// Preserve the synthetic extraction node's zero-value span storage.
	extract := &ast.FuncCallExpr{}
	extract.Name = functionName(yylex, ast.JSONExtract, loc.InvalidSpan())
	extract.Args = []ast.ExprNode{expr, path}
	return buildFunctionCall(
		functionName(yylex, ast.JSONUnquote, loc.InvalidSpan()),
		[]ast.ExprNode{extract},
		productionSpan,
	)
}
