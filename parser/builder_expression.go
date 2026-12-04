package parser

import (
	"strings"

	"github.com/mia0x75/myparser/ast"
	"github.com/mia0x75/myparser/charset"
	pkast "github.com/mia0x75/parserkit/ast"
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
