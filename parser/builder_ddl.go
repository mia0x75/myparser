package parser

import (
	"math"
	"strconv"
	"strings"

	"github.com/mia0x75/myparser/ast"
	"github.com/mia0x75/myparser/auth"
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

func buildCreateViewStmt(
	yylex yyLexer,
	replace bool,
	algorithm *model.ViewAlgorithm,
	definer *auth.UserIdentity,
	security *model.ViewSecurity,
	name *ast.TableName,
	columns interface{},
	query ast.QueryNode,
	check interface{},
	startOffset, endOffset int,
	productionSpan loc.Span,
) *ast.CreateViewStmt {
	query.SetText(strings.TrimSpace(yyGetParser(yylex).src[startOffset:]))
	stmt := &ast.CreateViewStmt{OrReplace: replace, ViewName: name, Select: query, Definer: definer}
	if algorithm != nil {
		stmt.Algorithm = *algorithm
	}
	if security != nil {
		stmt.Security = *security
	}
	if columns != nil {
		stmt.Columns = columns.([]lex.Ident)
	}
	if check != nil {
		stmt.HasCheckOption = true
		stmt.CheckOption = check.(model.ViewCheckOption)
		query.SetText(strings.TrimSpace(yyGetParser(yylex).src[startOffset:endOffset]))
	} else {
		stmt.CheckOption = model.CheckOptionCascaded
	}
	stmt.SetSpan(productionSpan)
	return stmt
}

func buildAlterViewStmt(
	yylex yyLexer,
	algorithm *model.ViewAlgorithm,
	definer *auth.UserIdentity,
	security *model.ViewSecurity,
	name *ast.TableName,
	columns interface{},
	query ast.QueryNode,
	check interface{},
	startOffset, endOffset int,
	productionSpan loc.Span,
) *ast.AlterViewStmt {
	query.SetText(strings.TrimSpace(yyGetParser(yylex).src[startOffset:]))
	stmt := &ast.AlterViewStmt{ViewName: name, Select: query, Definer: definer}
	if algorithm != nil {
		stmt.Algorithm = *algorithm
	}
	if security != nil {
		stmt.Security = *security
	}
	if columns != nil {
		stmt.Columns = columns.([]lex.Ident)
	}
	if check != nil {
		stmt.HasCheckOption = true
		stmt.CheckOption = check.(model.ViewCheckOption)
		query.SetText(strings.TrimSpace(yyGetParser(yylex).src[startOffset:endOffset]))
	} else {
		stmt.CheckOption = model.CheckOptionCascaded
	}
	stmt.SetSpan(productionSpan)
	return stmt
}

func buildLoadDataStmt(path string, duplicate ast.OnDuplicateKeyHandlingType, table *ast.TableName, targets []*ast.ColumnNameOrUserVar, ignoreLines uint64, local, fields, lines, assignments interface{}, productionSpan loc.Span) *ast.LoadDataStmt {
	stmt := &ast.LoadDataStmt{Path: path, OnDuplicate: duplicate, Table: table, ColumnsAndUserVars: targets, IgnoreLines: ignoreLines}
	if local != nil {
		stmt.IsLocal = true
		// LOCAL defaults to IGNORE unless REPLACE or IGNORE was written.
		if stmt.OnDuplicate == ast.OnDuplicateKeyHandlingError {
			stmt.OnDuplicate = ast.OnDuplicateKeyHandlingIgnore
		}
	}
	if fields != nil {
		stmt.FieldsInfo = fields.(*ast.FieldsClause)
	}
	if lines != nil {
		stmt.LinesInfo = lines.(*ast.LinesClause)
	}
	if assignments != nil {
		stmt.ColumnAssignments = assignments.([]*ast.Assignment)
	}
	columns := []ast.QualifiedName{}
	for _, target := range stmt.ColumnsAndUserVars {
		if target.ColumnName != nil {
			columns = append(columns, *target.ColumnName)
		}
	}
	stmt.Columns = columns
	stmt.SetSpan(productionSpan)
	return stmt
}

func buildLoadDataFields(items []*ast.FieldItem) *ast.FieldsClause {
	fields := &ast.FieldsClause{Terminated: "\t", Escaped: '\\'}
	for _, item := range items {
		switch item.Type {
		case ast.Terminated:
			fields.Terminated = item.Value
		case ast.Enclosed:
			var enclosed byte
			if len(item.Value) > 0 {
				enclosed = item.Value[0]
			}
			fields.Enclosed = enclosed
		case ast.Escaped:
			var escaped byte
			if len(item.Value) > 0 {
				escaped = item.Value[0]
			}
			fields.Escaped = escaped
		}
	}
	return fields
}

func buildCreateTableStmt(stmt *ast.CreateTableStmt, parts *createTableParts, productionSpan loc.Span) *ast.CreateTableStmt {
	if parts != nil {
		for _, element := range parts.elements {
			switch element := element.(type) {
			case *ast.ColumnDef:
				stmt.Columns = append(stmt.Columns, element)
			case *ast.Constraint:
				stmt.Constraints = append(stmt.Constraints, element)
			case *ast.PeriodDefinition:
				stmt.Periods = append(stmt.Periods, element)
			}
		}
		stmt.Query = parts.query
		stmt.ReferTable = parts.referTable
		stmt.Options = parts.options
		stmt.Partition = parts.partition
		stmt.OnDuplicate = parts.onDuplicate
	}
	stmt.SetSpan(productionSpan)
	return stmt
}

func finishCreateTableTail(parts *createTableParts, partition, duplicate interface{}) *createTableParts {
	parts.partition, _ = partition.(*ast.PartitionOptions)
	parts.onDuplicate = duplicate.(ast.OnDuplicateKeyHandlingType)
	return parts
}

func appendTableElement(elements, element interface{}) interface{} {
	if element == nil {
		return elements
	}
	return append(elements.([]ast.Node), element.(ast.Node))
}

func buildMixedTableOption(tp ast.TableOptionType, value interface{}) *ast.TableOption {
	option := &ast.TableOption{Tp: tp}
	if text, ok := value.(string); ok {
		option.StrValue = text
	} else {
		option.UintValue = value.(uint64)
	}
	return option
}

func captureGeneratedColumnExprText(yylex yyLexer, startOffset, endOffset int, expr ast.ExprNode) ast.ExprNode {
	expr.SetText(yyGetParser(yylex).src[startOffset:endOffset])
	return expr
}

func finishConstraintIndexOptions(constraint *ast.Constraint, options, indexType interface{}) *ast.Constraint {
	if options != nil {
		constraint.Option = options.(*ast.IndexOption)
	}
	if indexType != nil {
		if constraint.Option == nil {
			constraint.Option = &ast.IndexOption{}
		}
		constraint.Option.Tp = indexType.(model.IndexType)
	}
	return constraint
}

func finishConstraintName(yylex yyLexer, constraint *ast.Constraint, name string, nameSpan, productionSpan loc.Span) *ast.Constraint {
	if nameSpan != loc.InvalidSpan() {
		constraint.Name = syntaxIdentFromParts(yylex, name, nameSpan)
	}
	constraint.SetSpan(productionSpan)
	return constraint
}

func finishCharsetConversion(spec *ast.AlterTableSpec, collation interface{}, collationSpan, productionSpan loc.Span) *ast.AlterTableSpec {
	if collation != "" {
		option := &ast.TableOption{Tp: ast.TableOptionCollate, StrValue: collation.(string)}
		option.SetSpan(collationSpan)
		spec.Options = append(spec.Options, option)
	}
	spec.SetSpan(productionSpan)
	return spec
}

func partitionDefinitions(value interface{}) []*ast.PartitionDefinition {
	var definitions []*ast.PartitionDefinition
	if value != nil {
		definitions = value.([]*ast.PartitionDefinition)
	}
	return definitions
}

func finishHashPartitionOptions(partition *ast.PartitionOptions, count interface{}, productionSpan loc.Span) *ast.PartitionOptions {
	if count != nil {
		partition.Num = getUint64FromNUM(count)
	}
	partition.SetSpan(productionSpan)
	return partition
}

func finishPartitionOptions(partition *ast.PartitionOptions, count, sub interface{}, productionSpan loc.Span) *ast.PartitionOptions {
	if count != nil {
		partition.Num, partition.HasNum = getUint64FromNUM(count), true
	}
	if sub != nil {
		partition.Sub = sub.(*ast.PartitionOptions)
	}
	partition.SetSpan(productionSpan)
	return partition
}

func finishPartitionDefinition(definition *ast.PartitionDefinition, values, options interface{}) *ast.PartitionDefinition {
	switch value := values.(type) {
	case []ast.ExprNode:
		definition.LessThan = value
	case ast.ExprNode:
		definition.LessThan = make([]ast.ExprNode, 1)
		definition.LessThan[0] = value
		definition.OmitValueParentheses = true
	}
	if options != nil {
		definition.Options = options.([]*ast.TableOption)
	}
	return definition
}

func selectCreateIndexOption(input, fallback interface{}) *ast.IndexOption {
	var option *ast.IndexOption
	if input != nil {
		option = input.(*ast.IndexOption)
		if option.Tp == model.IndexTypeInvalid {
			if fallback != nil {
				option.Tp = fallback.(model.IndexType)
			}
		}
	} else {
		option = &ast.IndexOption{}
		if fallback != nil {
			option.Tp = fallback.(model.IndexType)
		}
	}
	return option
}

func mergeIndexOptions(left, right ast.Node) ast.Node {
	if left == nil {
		return right
	}
	mergedOptions := left.(*ast.IndexOption)
	nextOption := right.(*ast.IndexOption)
	if len(nextOption.Comment) > 0 {
		mergedOptions.Comment = nextOption.Comment
	} else if nextOption.Tp != 0 {
		mergedOptions.Tp = nextOption.Tp
	} else if nextOption.KeyBlockSize > 0 {
		mergedOptions.KeyBlockSize = nextOption.KeyBlockSize
	}
	return mergedOptions
}

func applyNumericTypeOptions(typeName *ast.TypeName, options []*ast.TypeOpt) *ast.TypeName {
	for _, option := range options {
		if option.IsUnsigned {
			typeName.Unsigned = true
		}
		if option.IsZerofill {
			typeName.Zerofill = true
		}
	}
	return typeName
}

func normalizeBitTypeLength(yylex yyLexer, core *pkast.BaseLiteralExpr) *pkast.BaseLiteralExpr {
	length := typeLength(core)
	if length < 1 {
		if core == nil {
			core = typeLiteral(yylex, pkast.LiteralInteger, "1", loc.InvalidSpan())
		} else {
			core.Value = "1"
		}
	} else if length > 64 {
		yyAppendErr(yylex, ErrTooBigDisplayWidth.GenWithStackByArgs(length))
	}
	return core
}

func realTypeCode(yylex yyLexer) interface{} {
	if yyGetParser(yylex).lexer.GetSQLMode().HasRealAsFloatMode() {
		return mysql.TypeFloat
	}
	return mysql.TypeDouble
}

func normalizeAnalyzeIndexNames(names []lex.Ident) []lex.Ident {
	if names == nil {
		names = []lex.Ident{}
	}
	return names
}

func foldKillLiteral(stmt *ast.KillStmt) *ast.KillStmt {
	expr := stmt.Expr
	if literal, ok := expr.(*ast.LiteralExpr); ok && literal.Kind == pkast.LiteralBoolean {
		if literal.Value == "true" {
			stmt.ConnectionID = 1
		}
		stmt.Expr = nil
	}
	if literal, ok := expr.(*ast.LiteralExpr); ok && literal.Kind == pkast.LiteralInteger {
		if id, err := strconv.ParseUint(literal.Value, 10, 64); err == nil {
			stmt.ConnectionID, stmt.Expr = id, nil
		}
	}
	return stmt
}

func finishLoadXMLTail(l yyLexer, stmt *ast.LoadXMLStmt, partitions interface{}, charset string, charsetSpan loc.Span, targets, assignments, local interface{}, inputTag interface{}, productionSpan loc.Span) *ast.LoadXMLStmt {
	stmt.Table.PartitionNames = partitions.([]lex.Ident)
	stmt.Charset = charsetName(syntaxIdentFromParts(l, charset, charsetSpan))
	stmt.ColumnsAndUserVars = targets.([]*ast.ColumnNameOrUserVar)
	if assignments != nil {
		stmt.ColumnAssignments = assignments.([]*ast.Assignment)
	}
	if local != nil {
		stmt.IsLocal = true
	}
	if tag := inputTag.(*ast.LoadXMLTagInfo); tag != nil {
		stmt.RowTag = tag.RowTag
		stmt.HasRowTag = tag.HasRowTag
	}
	stmt.SetSpan(productionSpan)
	return stmt
}
