package parser

import (
	"strconv"
	"strings"

	"github.com/mia0x75/myparser/ast"
	"github.com/mia0x75/myparser/auth"
	"github.com/mia0x75/myparser/charset"
	"github.com/mia0x75/parserkit/loc"
)

func buildTransactionOptions(
	yylex yyLexer,
	inputOptTransactionChain interface{},
	inputOptTransactionRelease interface{},
	output *ast.TransactionOptions,

) bool {
	transactionOptions := ast.TransactionOptions{}
	if inputOptTransactionChain != nil {
		transactionOptions.Chain = inputOptTransactionChain.(*bool)
	}
	if inputOptTransactionRelease != nil {
		transactionOptions.Release = inputOptTransactionRelease.(*bool)
	}
	if transactionOptions.Chain != nil && *transactionOptions.Chain && transactionOptions.Release != nil && *transactionOptions.Release {
		yyAppendErr(yylex, yyErrorf(yylex, "CHAIN and RELEASE cannot both be enabled"))
		return false
	}
	*output = transactionOptions
	return true
}

func buildSetStatement(
	yylex yyLexer,
	inputStatement ast.StmtNode,
	inputStatementAssignmentList interface{},
	productionSpan loc.Span,
	output *ast.StmtNode,

) bool {

	if inputStatement == nil {
		yyAppendErr(yylex, yyErrorf(yylex, "SET STATEMENT requires a statement after FOR"))
		return false
	}
	stmt := &ast.SetStatementStmt{}
	stmt.Variables = inputStatementAssignmentList.([]*ast.VariableAssignment)
	stmt.Stmt = inputStatement
	*output = stmt

	(*output).SetSpan(productionSpan)
	return true
}

func buildSystemVariableAssignment(
	yylex yyLexer,
	inputIdentifier string,
	inputSetExpr ast.ExprNode,
	inputRHS1IdentifierSpan loc.Span,
	productionSpan loc.Span,
	output *ast.Node,

) bool {

	if isBareSetScopeKeyword(inputIdentifier) {
		yyAppendErr(yylex, yyErrorf(yylex, "SET %s requires a variable name before '='", inputIdentifier))
		return false
	}
	assignment := &ast.VariableAssignment{}
	l := yylex
	name := inputIdentifier
	tokenSpan := inputRHS1IdentifierSpan
	kind := ast.VariableTargetSystem
	prefix := ast.VariablePrefixNone

	target := &ast.VariableTarget{}
	target.Name = syntaxName(syntaxIdent(l, name, tokenSpan))
	target.Kind = kind
	target.Prefix = prefix

	target.SetSpan(tokenSpan)
	assignment.Target = (*ast.VariableTarget)(target)

	assignment.Value = inputSetExpr
	*output = assignment

	(*output).(*ast.VariableAssignment).SetSpan(productionSpan)
	return true
}

func parseSetCharsetName(
	yylex yyLexer,
	inputStringName interface{},
	output *interface{},

) bool {
	// This legacy conversion pair is not a charset for DDL or SET NAMES.
	if strings.EqualFold(inputStringName.(string), "cp1250_latin2") {
		*output = "cp1250_latin2"
		return true
	}
	name, _, err := charset.GetCharsetInfo(inputStringName.(string))
	if err != nil {
		yyAppendErr(yylex, ErrUnknownCharacterSet.GenWithStackByArgs(inputStringName))
		return false
	}
	*output = name
	return true
}

func finishReplicaStartSuffix(
	yylex yyLexer,
	inputOptReplicaConnectionName interface{},
	inputOptReplicaStartTail interface{},
	inputOptReplicaThread interface{},
	output *interface{},

) bool {
	name := inputOptReplicaConnectionName.(*ast.ReplicaSuffix)
	suffix := inputOptReplicaStartTail.(*ast.ReplicaSuffix)
	suffix.Threads = inputOptReplicaThread.([]string)
	suffix.ConnectionName = name.ConnectionName
	suffix.HasConnectionName = name.HasConnectionName
	if err := validateReplicaStart(suffix); err != nil {
		yyAppendErr(yylex, yyErrorf(yylex, "%v", err))
		return false
	}
	*output = suffix
	return true
}

func finishReplicaStopSuffix(
	yylex yyLexer,
	inputOptReplicaConnectionName interface{},
	inputOptReplicaChannel interface{},
	inputOptReplicaThread interface{},
	output *interface{},

) bool {
	name := inputOptReplicaConnectionName.(*ast.ReplicaSuffix)
	suffix := inputOptReplicaChannel.(*ast.ReplicaSuffix)
	suffix.Threads = inputOptReplicaThread.([]string)
	suffix.ConnectionName = name.ConnectionName
	suffix.HasConnectionName = name.HasConnectionName
	if suffix.HasConnectionName && suffix.HasChannel {
		yyAppendErr(yylex, yyErrorf(yylex, "Connection name and FOR CHANNEL cannot be specified together"))
		return false
	}
	*output = suffix
	return true
}

func buildReplicaUntil(
	yylex yyLexer,
	inputReplicaUntilFileOptionList interface{},
	output *interface{},

) bool {

	options := inputReplicaUntilFileOptionList.([]*ast.ReplicationOption)
	if err := validateReplicaUntilFiles(options); err != nil {
		yyAppendErr(yylex, yyErrorf(yylex, "%v", err))
		return false
	}
	suffix := &ast.ReplicaSuffix{}
	suffix.UntilOptions = options
	*output = suffix
	return true
}

func buildChangeMaster(
	yylex yyLexer,
	inputOptReplicaConnectionName interface{},
	inputOptReplicaChannel interface{},
	inputReplicationOptionList interface{},
	productionSpan loc.Span,
	output *ast.StmtNode,

) bool {

	name := inputOptReplicaConnectionName.(*ast.ReplicaSuffix)
	channel := inputOptReplicaChannel.(*ast.ReplicaSuffix)
	stmt := &ast.ChangeMasterStmt{}
	stmt.Options = inputReplicationOptionList.([]*ast.ReplicationOption)
	stmt.ConnectionName = name.ConnectionName
	stmt.HasConnectionName = name.HasConnectionName
	stmt.Channel = channel.Channel
	stmt.HasChannel = channel.HasChannel

	if err := validateChangeMaster(stmt); err != nil {
		yyAppendErr(yylex, yyErrorf(yylex, "%v", err))
		return false
	}
	stmt.SetSpan(productionSpan)
	*output = stmt
	return true
}

func buildChangeSource(
	yylex yyLexer,
	inputOptReplicaChannel interface{},
	inputReplicationOptionList interface{},
	productionSpan loc.Span,
	output *ast.StmtNode,

) bool {

	channel := inputOptReplicaChannel.(*ast.ReplicaSuffix)
	stmt := &ast.ChangeMasterStmt{}
	stmt.Replica = true
	stmt.Options = inputReplicationOptionList.([]*ast.ReplicationOption)
	stmt.Channel = channel.Channel
	stmt.HasChannel = channel.HasChannel

	if err := validateChangeMaster(stmt); err != nil {
		yyAppendErr(yylex, yyErrorf(yylex, "%v", err))
		return false
	}
	stmt.SetSpan(productionSpan)
	*output = stmt
	return true
}

func buildReplicationBoolean(
	yylex yyLexer,
	inputReplicationUnsignedValue ast.ExprNode,
	output *ast.ExprNode,

) bool {
	if !replicationBinaryValue(inputReplicationUnsignedValue) {
		yyAppendErr(yylex, yyErrorf(yylex, "Replication boolean option only accepts 0 or 1"))
		return false
	}
	*output = inputReplicationUnsignedValue
	return true
}

func buildStrictNumericReplicationBoolean(
	yylex yyLexer,
	inputNUM interface{},
	inputRHS1NUMSpan loc.Span,
	output *ast.ExprNode,

) bool {
	if getUint64FromNUM(inputNUM) > 1 {
		yyAppendErr(yylex, yyErrorf(yylex, "Replication boolean option only accepts integer 0 or 1"))
		return false
	}
	*output = numericLiteral(yylex, inputNUM, inputRHS1NUMSpan)
	return true
}

func buildStrictReplicationBoolean(
	yylex yyLexer,
	inputReplicationHexNumber ast.ExprNode,
	output *ast.ExprNode,

) bool {
	if !replicationBinaryValue(inputReplicationHexNumber) {
		yyAppendErr(yylex, yyErrorf(yylex, "Replication boolean option only accepts integer 0 or 1"))
		return false
	}
	*output = inputReplicationHexNumber
	return true
}

func buildReplicationHexNumber(
	yylex yyLexer,
	inputHexLiteralToken interface{},
	inputRHS1HexLiteralTokenSpan loc.Span,
	inputRHS1HexLiteralTokenText string,
	output *ast.ExprNode,

) bool {
	value, err := replicationHexNumber(inputHexLiteralToken, inputRHS1HexLiteralTokenText, inputRHS1HexLiteralTokenSpan)
	if err != nil {
		yyAppendErr(yylex, yyErrorf(yylex, "%v", err))
		return false
	}
	*output = value
	return true
}

func buildAssignGTIDUUID(
	yylex yyLexer,
	inputStringLiteralToken string,
	inputRHS1StringLiteralTokenSpan loc.Span,
	output *ast.ExprNode,

) bool {
	if !validReplicationUUID(inputStringLiteralToken) {
		yyAppendErr(yylex, yyErrorf(yylex, "Invalid UUID for ASSIGN_GTIDS_TO_ANONYMOUS_TRANSACTIONS"))
		return false
	}
	*output = stringLiteral(yylex, inputStringLiteralToken, inputRHS1StringLiteralTokenSpan)
	return true
}

func buildReplicationPrivilege(
	yylex yyLexer,
	inputUsername interface{},
	productionSpan loc.Span,
	output *ast.ExprNode,

) bool {

	user := inputUsername.(*auth.UserIdentity)
	if user.CurrentUser || user.Username == "" {
		yyAppendErr(yylex, yyErrorf(yylex, "PRIVILEGE_CHECKS_USER requires a named account, not CURRENT_USER"))
		return false
	}
	replicationOptionValue := &ast.ReplicationOptionValue{}
	replicationOptionValue.User = user
	*output = replicationOptionValue

	(*output).(*ast.ReplicationOptionValue).SetSpan(productionSpan)
	return true
}

func buildStatementDiagnosticsItem(
	yylex yyLexer,
	inputDiagnosticsTarget ast.Node,
	inputIdentifier string,
	productionSpan loc.Span,
	output *ast.Node,

) bool {
	diagnosticsItem := inputDiagnosticsTarget.(*ast.DiagnosticsItem)
	name, ok := diagnosticsStatementItemName(inputIdentifier)
	if !ok {
		yyAppendErr(yylex, yyErrorf(yylex, "unknown diagnostics statement item '%s'", inputIdentifier))
		return false
	}
	diagnosticsItem.Name = name
	diagnosticsItem.SetSpan(productionSpan)
	*output = diagnosticsItem
	return true
}

func buildConditionDiagnosticsItem(
	yylex yyLexer,
	inputDiagnosticsTarget ast.Node,
	inputDiagnosticsConditionItemName string,
	productionSpan loc.Span,
	output *ast.Node,

) bool {
	diagnosticsItem := inputDiagnosticsTarget.(*ast.DiagnosticsItem)
	name, ok := diagnosticsConditionItemName(inputDiagnosticsConditionItemName)
	if !ok {
		yyAppendErr(yylex, yyErrorf(yylex, "unknown diagnostics condition item '%s'", inputDiagnosticsConditionItemName))
		return false
	}
	diagnosticsItem.Name = name
	diagnosticsItem.SetSpan(productionSpan)
	*output = diagnosticsItem
	return true
}

func parseThreadPriority(
	yylex yyLexer,
	inputIntegerLiteralToken interface{},
	output *interface{},

) bool {
	v, err := strconv.Atoi(strconv.FormatUint(getUint64FromNUM(inputIntegerLiteralToken), 10))
	if err != nil {
		yyAppendErr(yylex, yyErrorf(yylex, "thread priority is out of range"))
		return false
	}
	*output = &v
	return true
}

func parseCharsetName(
	yylex yyLexer,
	inputStringName interface{},
	inputRHS1StringNameSpan loc.Span,
	output *string,
	outputNameSpan *loc.Span,

) bool {
	// Validate input charset name to keep the same behavior as parser of MySQL.
	_, _, err := charset.GetCharsetInfo(inputStringName.(string))
	if err != nil {
		yyAppendErr(yylex, ErrUnknownCharacterSet.GenWithStackByArgs(inputStringName))
		return false
	}
	*output, *outputNameSpan = syntaxIdentParts(yylex, inputStringName.(string), inputRHS1StringNameSpan)
	return true
}

func parseCollationName(
	yylex yyLexer,
	inputStringName interface{},
	output *interface{},

) bool {
	info, err := charset.GetCollationByName(inputStringName.(string))
	if err != nil {
		yyAppendErr(yylex, err)
		return false
	}
	*output = info.Name
	return true
}

func parseRoleName(
	yylex yyLexer,
	inputIdentifierToken string,
	inputRHS1IdentifierTokenOffset int,
	output *interface{},

) bool {
	if isReservedRoleName(yyGetParser(yylex).src, inputRHS1IdentifierTokenOffset, inputIdentifierToken) {
		yyAppendErr(yylex, yyErrorf(yylex, "Reserved word '%s' must be quoted to be used as a role name", inputIdentifierToken))
		return false
	}
	*output = inputIdentifierToken
	return true
}

func appendRoleUsers(users []*auth.UserIdentity, roles []*auth.RoleIdentity) []*auth.UserIdentity {
	for _, role := range roles {
		users = append(users, &auth.UserIdentity{Username: role.Username, Hostname: role.Hostname})
	}
	return users
}

func optionalUserAuth(input interface{}) *ast.AuthOption {
	if input != nil {
		return input.(*ast.AuthOption)
	}
	return nil
}

func scopeVariableAssignments(assignments []*ast.VariableAssignment, scope ast.VariableScope, system bool) []*ast.VariableAssignment {
	for _, assignment := range assignments {
		if assignment.Target != nil {
			if system {
				assignment.Target.Kind = ast.VariableTargetSystem
			}
			assignment.Target.Scope = scope
			assignment.Target.ScopeExplicit = true
		}
	}
	return assignments
}

func defaultSetSystemScope(target *ast.VariableTarget) *ast.VariableTarget {
	if !target.ScopeExplicit {
		target.Scope, target.ScopeExplicit = ast.VariableScopeSession, true
	}
	return target
}

func oneShotTransactionAssignments(assignments []*ast.VariableAssignment) []*ast.VariableAssignment {
	for i := 0; i < len(assignments); i++ {
		if assignments[i].Target != nil && len(assignments[i].Target.Name.Parts) == 1 && assignments[i].Target.Name.Parts[0].Name == "tx_isolation" {
			// This special session variable applies isolation to one transaction.
			assignments[i].Target.Name.Parts[0].Name = "tx_isolation_one_shot"
		}
	}
	return assignments
}

func firstTransactionCharacteristics(input interface{}) interface{} {
	if input != nil {
		return input
	}
	return []*ast.VariableAssignment{}
}

func appendTransactionCharacteristics(left, right interface{}) interface{} {
	if right != nil {
		assignments := right.([]*ast.VariableAssignment)
		return append(left.([]*ast.VariableAssignment), assignments...)
	}
	return left
}

func attachShowFilter(stmt *ast.ShowStmt, filter ast.Node) *ast.ShowStmt {
	if filter != nil {
		if pattern, ok := filter.(*ast.PatternLikeExpr); ok && pattern.Expr == nil {
			stmt.Pattern = pattern
		} else {
			stmt.Where = filter.(ast.ExprNode)
		}
	}
	return stmt
}

func showOptionalRoles(input interface{}) []*auth.RoleIdentity {
	if input != nil {
		return input.([]*auth.RoleIdentity)
	}
	return nil
}

func showOptionalLimit(input ast.Node) *ast.Limit {
	if input != nil {
		return input.(*ast.Limit)
	}
	return nil
}

func showProfileParts(types, args interface{}, limit ast.Node) ([]int, *int64, *ast.Limit) {
	var profileTypes []int
	var profileArgs *int64
	if types != nil {
		profileTypes = types.([]int)
	}
	if args != nil {
		profileArgs = args.(*int64)
	}
	return profileTypes, profileArgs, showOptionalLimit(limit)
}

func prepareSQLParts(input interface{}) (string, bool, *ast.VariableExpr) {
	var text string
	var present bool
	var variable *ast.VariableExpr
	switch value := input.(type) {
	case string:
		text, present = value, true
	case *ast.VariableExpr:
		variable = value
	}
	return text, present, variable
}

func mergeReplicaStartTail(first, second, options interface{}, channelFirst bool) *ast.ReplicaSuffix {
	left := first.(*ast.ReplicaSuffix)
	right := second.(*ast.ReplicaSuffix)
	suffix, channel := left, right
	if channelFirst {
		channel, suffix = left, right
		suffix.Channel = channel.Channel
		suffix.HasChannel = true
		suffix.ChannelBeforeUntil = len(suffix.UntilOptions) != 0 || suffix.UntilAfterGaps
	} else {
		suffix.ConnectionOptions = options.([]*ast.ReplicationOption)
		suffix.Channel = channel.Channel
		suffix.HasChannel = channel.HasChannel
	}
	return suffix
}

func appendReplicaConnectionOptions(head *ast.ReplicationOption, tails ...interface{}) []*ast.ReplicationOption {
	options := []*ast.ReplicationOption{head}
	for _, tail := range tails {
		options = append(options, tail.([]*ast.ReplicationOption)...)
	}
	return options
}

func selectResetOptions(options []*ast.ResetStmt) *ast.ResetStmt {
	if len(options) == 1 {
		return options[0]
	}
	return &ast.ResetStmt{Options: options}
}

func handlerAliasTable(l yyLexer, value string, span loc.Span) *ast.TableName {
	name := syntaxName(syntaxIdent(l, value, span))
	table := &ast.TableName{}
	table.Name = name
	table.SetSpan(name.Span)
	return table
}

func handlerWhereExpr(value ast.Node) ast.ExprNode {
	if value != nil {
		return value.(ast.ExprNode)
	}
	return nil
}

func resourceGroupThreadPriority(value interface{}) *int {
	if value != nil {
		return value.(*int)
	}
	return nil
}
