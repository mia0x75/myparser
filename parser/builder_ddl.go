package parser

import (
	"math"
	"strconv"

	"github.com/mia0x75/myparser/ast"
	"github.com/mia0x75/myparser/model"
	"github.com/mia0x75/myparser/mysql"
	pkast "github.com/mia0x75/parserkit/ast"
	"github.com/mia0x75/parserkit/lex"
	"github.com/mia0x75/parserkit/loc"
)

type createTableParts struct {
	elements    []ast.Node
	options     []*ast.TableOption
	query       ast.QueryNode
	referTable  *ast.TableName
	partition   *ast.PartitionOptions
	onDuplicate ast.OnDuplicateKeyHandlingType
}

type triggerOrderParts struct {
	order string
	other lex.Ident
}

func buildPeriodDefinition(
	yylex yyLexer,
	inputColumnName5 interface{},
	inputColumnName7 interface{},
	inputIdentifier string,
	inputRHS3IdentifierSpan loc.Span,
	productionSpan loc.Span,
	output *ast.Node,

) bool {

	start, end := syntaxName(inputColumnName5.([]lex.Ident)...), syntaxName(inputColumnName7.([]lex.Ident)...)
	if len(start.Parts) != 1 || len(end.Parts) != 1 {
		yyAppendErr(yylex, yyErrorf(yylex, "PERIOD FOR requires two unqualified column names"))
		return false
	}
	period := &ast.PeriodDefinition{}
	period.Name = syntaxIdent(yylex, inputIdentifier, inputRHS3IdentifierSpan)
	period.Start = start
	period.End = end

	period.SetSpan(productionSpan)
	*output = period
	return true
}

func buildColumnDefinition(
	yylex yyLexer,
	inputColumnName interface{},
	inputType ast.Node,
	inputOptColumnOptionList interface{},
	productionSpan loc.Span,
	output *ast.Node,

) bool {

	name := syntaxName(inputColumnName.([]lex.Ident)...)
	var typ pkast.TypeNode = inputType.(*ast.TypeName)
	options := inputOptColumnOptionList.([]*ast.ColumnOption)
	resultSpan := productionSpan

	columnDef := &ast.ColumnDef{}
	columnDef.Name = name
	columnDef.Type = typ
	columnDef.Options = options

	columnDef.SetSpan(resultSpan)
	column := (*ast.ColumnDef)(columnDef)

	if !column.Validate() {
		yyAppendErr(yylex, yyErrorf(yylex, "Invalid column definition"))
		return false
	}
	*output = column
	return true
}

func buildSerialColumnDefinition(
	yylex yyLexer,
	inputOptColumnOptionList interface{},
	inputColumnName interface{},
	inputRHS2SerialKeywordSpan loc.Span,
	productionSpan loc.Span,
	output *ast.Node,

) bool {

	// SERIAL is an alias for BIGINT UNSIGNED NOT NULL AUTO_INCREMENT UNIQUE.
	// Reject options that conflict with SERIAL's implied flags.
	for _, opt := range inputOptColumnOptionList.([]*ast.ColumnOption) {
		if opt.Tp == ast.ColumnOptionNull || opt.Tp == ast.ColumnOptionAutoIncrement {
			yyAppendErr(yylex, yyErrorf(yylex, "Invalid use of SERIAL with a NULL or AUTO_INCREMENT option"))
			return false
		}
	}
	tp := newSyntaxType(mysql.TypeLonglong)
	tp.Unsigned = true
	tp.SetSpan(inputRHS2SerialKeywordSpan)
	notNull := &ast.ColumnOption{}
	notNull.Tp = ast.ColumnOptionNotNull
	autoIncrement := &ast.ColumnOption{}
	autoIncrement.Tp = ast.ColumnOptionAutoIncrement
	unique := &ast.ColumnOption{}
	unique.Tp = ast.ColumnOptionUniqKey
	options := []*ast.ColumnOption{notNull, autoIncrement, unique}
	name := syntaxName(inputColumnName.([]lex.Ident)...)
	var typ pkast.TypeNode = tp
	combinedOptions := append(options, inputOptColumnOptionList.([]*ast.ColumnOption)...)
	resultSpan := productionSpan

	columnDef := &ast.ColumnDef{}
	columnDef.Name = name
	columnDef.Type = typ
	columnDef.Options = combinedOptions

	columnDef.SetSpan(resultSpan)
	column := (*ast.ColumnDef)(columnDef)

	if !column.Validate() {
		yyAppendErr(yylex, yyErrorf(yylex, "Invalid column definition"))
		return false
	}
	*output = column
	return true
}

func buildFieldLength(
	yylex yyLexer,
	inputLengthNum interface{},
	inputRHS2LengthNumSpan loc.Span,
	output *interface{},

) bool {
	if inputLengthNum.(uint64) > math.MaxInt64 {
		yyAppendErr(yylex, yyErrorf(yylex, "field length is out of range"))
		return false
	}
	*output = typeLiteral(yylex, pkast.LiteralInteger, strconv.FormatUint(inputLengthNum.(uint64), 10), inputRHS2LengthNumSpan)
	return true
}

func buildNumericPrecision(
	yylex yyLexer,
	inputLengthNum2 interface{},
	inputLengthNum4 interface{},
	inputRHS2LengthNumSpan loc.Span,
	inputRHS4LengthNumSpan loc.Span,
	output *interface{},

) bool {
	flen, decimal := inputLengthNum2.(uint64), inputLengthNum4.(uint64)
	// Both pinned servers reject floating-point display widths and
	// fractional digits above the signed 32-bit range during parsing.
	if flen > math.MaxInt32 || decimal > math.MaxInt32 {
		yyAppendErr(yylex, yyErrorf(yylex, "Too big precision"))
		return false
	}
	*output = []*pkast.BaseLiteralExpr{
		typeLiteral(yylex, pkast.LiteralInteger, strconv.FormatUint(flen, 10), inputRHS2LengthNumSpan),
		typeLiteral(yylex, pkast.LiteralInteger, strconv.FormatUint(decimal, 10), inputRHS4LengthNumSpan),
	}
	return true
}

func buildKeyPartitionOptions(
	yylex yyLexer,
	inputOptColumnNameList interface{},
	inputOptLinear string,
	inputOptPartitionNum interface{},
	inputOptPartitionDefinitionList interface{},
	productionSpan loc.Span,
	output *ast.Node,

) bool {

	partition := &ast.PartitionOptions{}
	partition.Tp = model.PartitionTypeKey
	partition.ColumnNames = inputOptColumnNameList.([]ast.QualifiedName)
	partition.Num = 1
	partition.HasNum = true
	partition.Linear = inputOptLinear != ""

	if inputOptPartitionNum != nil {
		partition.Num = getUint64FromNUM(inputOptPartitionNum)
	}
	if inputOptPartitionDefinitionList != nil {
		partition.Definitions = inputOptPartitionDefinitionList.([]*ast.PartitionDefinition)
		for _, def := range partition.Definitions {
			if def.LessThan != nil {
				yyAppendErr(yylex, yyErrorf(yylex, "KEY partitions do not accept VALUES LESS THAN"))
				return false
			}
		}
	}
	*output = partition
	partition.SetSpan(productionSpan)
	return true
}

func buildDelimitedFieldItem(
	yylex yyLexer,
	inputFieldKind int,
	inputStringLiteralToken string,
	output *interface{},

) bool {

	str := inputStringLiteralToken
	if str != "\\" && len(str) > 1 {
		yyAppendErr(yylex, ErrWrongFieldTerminators.GenWithStackByArgs())
		return false
	}
	fieldItem := &ast.FieldItem{}
	fieldItem.Type = inputFieldKind
	fieldItem.Value = str
	*output = fieldItem
	return true
}
