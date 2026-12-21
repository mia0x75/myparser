// Draft only: outside the repository; not compiled or executed.
package parser_test

import (
	"strings"
	"testing"

	"github.com/mia0x75/myparser/ast"
	parserpkg "github.com/mia0x75/myparser/parser"
	"github.com/mia0x75/parserkit/loc"
)

func TestSemanticAbortDiagnostics(t *testing.T) {
	for _, tc := range []struct {
		name, sql, message, laterMessage string
		warnings                         int
	}{
		// case SelectStmt:0:0 return@2030 site SelectStmt:0:0@2030 fixture dup_nofrom_after_lock; action grammar.y:1994-2030. Error text does not prove action arrival.
		{"dup_nofrom_after_lock", "SELECT 1 INTO @a FOR UPDATE INTO @b", "multiple INTO clauses in one query block", "", 0},
		// case SelectStmt:1:0 return@2041 site SelectStmt:1:0@2041 fixture dup_nofrom_before_lock; action grammar.y:2036-2041. Error text does not prove action arrival.
		{"dup_nofrom_before_lock", "SELECT 1 INTO @a INTO @b FOR UPDATE", "multiple INTO clauses in one query block", "", 0},
		// case SelectStmt:2:0 return@2091 site SelectStmt:2:0@2091 fixture dup_dual; SQL parser_regression_test.go:38; action grammar.y:2075-2091. Error text does not prove action arrival.
		{"dup_dual", "SELECT 1 INTO @a FROM DUAL INTO @b", "multiple INTO clauses in one query block", "", 0},
		// case SelectStmt:2:0 return@2091 site SelectStmt:2:0@2091 fixture dup_dual_after_lock; action grammar.y:2075-2091. Error text does not prove action arrival.
		{"dup_dual_after_lock", "SELECT 1 INTO @a FROM DUAL FOR UPDATE INTO @b", "multiple INTO clauses in one query block", "", 0},
		// case SelectStmt:3:0 return@2107 site SelectStmt:3:0@2107 fixture dup_dual_before_lock; action grammar.y:2097-2107. Error text does not prove action arrival.
		{"dup_dual_before_lock", "SELECT 1 INTO @a FROM DUAL INTO @b FOR UPDATE", "multiple INTO clauses in one query block", "", 0},
		// case SelectStmt:4:0 return@2135 site SelectStmt:4:0@2135 fixture dup_table; SQL parser_regression_test.go:37; action grammar.y:2119-2135. Error text does not prove action arrival.
		{"dup_table", "SELECT 1 INTO @a FROM t INTO @b", "multiple INTO clauses in one query block", "", 0},
		// case SelectStmt:4:0 return@2135 site SelectStmt:4:0@2135 fixture dup_table_after_lock; action grammar.y:2119-2135. Error text does not prove action arrival.
		{"dup_table_after_lock", "SELECT 1 INTO @a FROM t FOR UPDATE INTO @b", "multiple INTO clauses in one query block", "", 0},
		// case SelectStmt:5:0 return@2146 site SelectStmt:5:0@2146 fixture dup_table_before_lock; action grammar.y:2141-2146. Error text does not prove action arrival.
		{"dup_table_before_lock", "SELECT 1 INTO @a FROM t INTO @b FOR UPDATE", "multiple INTO clauses in one query block", "", 0},
		// case ValuesRowList:1:0 return@2896 site ValuesRowList:1:0@2896 fixture mixed_values; SQL parser_query_regression_test.go:276; action grammar.y:2891-2896. Error text does not prove action arrival.
		{"mixed_values", "values row(1),(2)", "VALUES cannot mix ROW and parenthesized row forms", "", 0},
		// case ValuesRowList:1:0 return@2896 site ValuesRowList:1:0@2896 fixture mixed_values_reverse; SQL parser_query_regression_test.go:277; action grammar.y:2891-2896. Error text does not prove action arrival.
		{"mixed_values_reverse", "values (1),row(2)", "VALUES cannot mix ROW and parenthesized row forms", "", 0},
		// case SetOpStmtWithoutSeparateTail:0:0 return@3638 site SetOpStmtWithoutSeparateTail:0:0@3638 fixture paged_select; SQL parser_query_regression_test.go:287; action grammar.y:3634-3638. Error text does not prove action arrival.
		{"paged_select", "select 1 order by 1 union select 2", "ORDER BY or LIMIT cannot precede another set operation operand", "", 0},
		// case SetOpStmtWithoutSeparateTail:1:0 return@3667 site SetOpStmtWithoutSeparateTail:1:0@3667 fixture paged_subselect; action grammar.y:3663-3667. Error text does not prove action arrival.
		{"paged_subselect", "SELECT 1 ORDER BY 1 UNION (SELECT 2)", "ORDER BY or LIMIT cannot precede another set operation operand", "", 0},
		// case SetOpStmtWithSeparateTail:0:0 return@3690 site SetOpStmtWithSeparateTail:0:0@3690 fixture paged_separate_tail; action grammar.y:3686-3690. Error text does not prove action arrival.
		{"paged_separate_tail", "SELECT 1 ORDER BY 1 UNION (SELECT 2) ORDER BY 1", "ORDER BY or LIMIT cannot precede another set operation operand", "", 0},
		// case ProcedureAnalyseStmt:0:0 return@4360 site ProcedureAnalyseStmt:0:0@4360 fixture analyse_into; SQL parser_query_regression_test.go:552; action grammar.y:4356-4360. Error text does not prove action arrival.
		{"analyse_into", "select 1 into @x procedure analyse()", "PROCEDURE ANALYSE cannot be combined with INTO", "", 0},
		// case ProcedureAnalyseStmt:1:0 return@4369 site ProcedureAnalyseStmt:1:0@4369 fixture analyse_set_into; action grammar.y:4365-4369. Error text does not prove action arrival.
		{"analyse_set_into", "SELECT 1 UNION SELECT 2 INTO @a PROCEDURE ANALYSE()", "PROCEDURE ANALYSE cannot be combined with INTO", "", 0},
		// case ProcedureAnalyseStmt:2:0 return@4378 site ProcedureAnalyseStmt:2:0@4378 fixture analyse_parenthesized_outer_tail; action grammar.y:4374-4378. Error text does not prove action arrival.
		{"analyse_parenthesized_outer_tail", "(SELECT 1) ORDER BY 1 PROCEDURE ANALYSE()", "PROCEDURE ANALYSE requires a SELECT query", "", 0},
		// case ReplaceStmt:0:0 return@4641 site ReplaceStmt:0:0@4641 fixture replace_alias; SQL parser_regression_test.go:2596; action grammar.y:4637-4641. Error text does not prove action arrival.
		{"replace_alias", "REPLACE INTO t1 VALUES (1) AS new", "REPLACE does not accept a row alias", "", 0},
		// case DefaultValueExpr:4:0 return@5141 site DefaultValueExpr:4:0@5141 fixture default_now; SQL names_test.go:528; action grammar.y:5137-5141. Error text does not prove action arrival.
		{"default_now", "CREATE TABLE t (x INT DEFAULT now)", "DEFAULT NOW requires parentheses", "", 0},
		// case FunctionCallKeyword:0:0 return@6539 site FunctionCallKeyword:0:0@6539 fixture log_empty; SQL parser_regression_test.go:33; action grammar.y:6534-6539. Error text does not prove action arrival.
		{"log_empty", "SELECT LOG()", "LOG requires one or two arguments", "", 0},
		// case FunctionCallKeyword:0:0 return@6539 site FunctionCallKeyword:0:0@6539 fixture log_three; SQL parser_regression_test.go:34; action grammar.y:6534-6539. Error text does not prove action arrival.
		{"log_three", "SELECT LOG(1,2,3)", "LOG requires one or two arguments", "", 0},
		// case FunctionCallNonKeyword:0:0 return@6706 site FunctionCallNonKeyword:0:0@6706 fixture binary_level; SQL parser_query_regression_test.go:267; action grammar.y:6701-6706. Error text does not prove action arrival.
		{"binary_level", "select weight_string('a' as binary(3) level 1)", "WEIGHT_STRING AS BINARY does not allow LEVEL", "", 0},
		// case WeightStringLength:0:0 return@7049 site WeightStringLength:0:0@7049 fixture weight_zero; SQL parser_query_regression_test.go:261; action grammar.y:7045-7049. Error text does not prove action arrival.
		{"weight_zero", "select weight_string('a' as char(0))", "length must be greater than zero", "", 0},
		// case WeightStringLength:1:0 return@7058 site WeightStringLength:1:0@7058 fixture weight_hex_zero; action grammar.y:7054-7058. Error text does not prove action arrival.
		{"weight_hex_zero", "SELECT WEIGHT_STRING('a' AS CHAR(0x0))", "expected a positive integer length", "", 0},
		// case WeightStringLength:1:0 return@7058 site WeightStringLength:1:0@7058 fixture weight_quoted_empty; action grammar.y:7054-7058. Error text does not prove action arrival.
		{"weight_quoted_empty", "SELECT WEIGHT_STRING('a' AS CHAR(X''))", "expected a positive integer length", "", 0},
		// case WeightStringLength:1:0 return@7058 site WeightStringLength:1:0@7058 fixture weight_hex_overflow; action grammar.y:7054-7058. Error text does not prove action arrival.
		{"weight_hex_overflow", "SELECT WEIGHT_STRING('a' AS CHAR(0x10000000000000000))", "expected a positive integer length", "", 0},
		// case HexInteger:0:0 return@7075 site HexInteger:0:0@7075 fixture hex_integer_quoted; SQL parser_query_regression_test.go:270; action grammar.y:7071-7075. Error text does not prove action arrival.
		{"hex_integer_quoted", "select weight_string('a' level x'02')", "expected a numeric 0x hexadecimal literal", "", 0},
		// case WeightStringParam:1:0 return@7091 site WeightStringParam:1:0@7091 fixture weight_param_overflow; action grammar.y:7087-7091. Error text does not prove action arrival.
		{"weight_param_overflow", "SELECT WEIGHT_STRING('a',0x10000000000000000,2,0)", "hexadecimal integer out of range", "", 0},
		// case AggregateExpr:12:0 return@7409 site AggregateExpr:12:0@7409 fixture json_window_distinct; SQL dialect_test.go:166; action grammar.y:7404-7409. Error text does not prove action arrival.
		{"json_window_distinct", "SELECT JSON_ARRAYAGG(DISTINCT a) OVER ()", "JSON_ARRAYAGG window calls do not accept DISTINCT, ORDER BY, or LIMIT", "", 0},
		// case AggregateExpr:12:0 return@7409 site AggregateExpr:12:0@7409 fixture json_window_order; SQL dialect_test.go:166; action grammar.y:7404-7409. Error text does not prove action arrival.
		{"json_window_order", "SELECT JSON_ARRAYAGG(a ORDER BY a) OVER ()", "JSON_ARRAYAGG window calls do not accept DISTINCT, ORDER BY, or LIMIT", "", 0},
		// case AggregateExpr:12:0 return@7409 site AggregateExpr:12:0@7409 fixture json_window_limit; SQL dialect_test.go:167; action grammar.y:7404-7409. Error text does not prove action arrival.
		{"json_window_limit", "SELECT JSON_ARRAYAGG(a LIMIT 1) OVER ()", "JSON_ARRAYAGG window calls do not accept DISTINCT, ORDER BY, or LIMIT", "", 0},
		// case FunctionCallGeneric:0:0 return@7601 site FunctionCallGeneric:0:0@7601 fixture now_negative; SQL parser_query_regression_test.go:295; action grammar.y:7596-7601. Error text does not prove action arrival.
		{"now_negative", "select now(-1)", "NOW precision must be a non-negative integer", "", 0},
		// case FunctionCallGeneric:0:0 return@7601 site FunctionCallGeneric:0:0@7601 fixture json_object_arity; SQL parser_query_regression_test.go:299; action grammar.y:7596-7601. Error text does not prove action arrival.
		{"json_object_arity", "select json_objectagg(a)", "JSON_OBJECTAGG requires two arguments", "", 0},
		// case TimestampUnit:9:0 return@7781 site TimestampUnit:9:0@7781 fixture timestamp_bad_unit; SQL parser_query_regression_test.go:283; action grammar.y:7773-7781. Error text does not prove action arrival.
		{"timestamp_bad_unit", "select timestampadd(sql_tsi_frac_second,1,'2000-01-01')", "invalid TIMESTAMPADD/TIMESTAMPDIFF unit", "", 0},
		// case TableElement:2:0 return@8602 site TableElement:2:0@8602 fixture period_bad; SQL names_test.go:530; action grammar.y:8597-8602. Error text does not prove action arrival.
		{"period_bad", "CREATE TABLE t (x INT, PERIOD FOR p (db.start_col, end_col))", "PERIOD FOR requires two unqualified column names", "", 0},
		// case ColumnDef:0:0 return@8633 site ColumnDef:0:0@8633 fixture column_invalid; path grammar.y:8614-8637; action grammar.y:8616-8633. Error text does not prove action arrival.
		{"column_invalid", "CREATE TABLE t(a INT AS (1) DEFAULT 1)", "Invalid column definition", "", 0},
		// case ColumnDef:1:0 return@8645 site ColumnDef:1:0@8645 fixture serial_null; SQL parser_regression_test.go:4795; action grammar.y:8638-8645. Error text does not prove action arrival.
		{"serial_null", "CREATE TABLE t1 (a SERIAL NULL)", "Invalid use of SERIAL with a NULL or AUTO_INCREMENT option", "", 0},
		// case ColumnDef:1:0 return@8645 site ColumnDef:1:0@8645 fixture serial_autoincrement; SQL parser_regression_test.go:4796; action grammar.y:8638-8645. Error text does not prove action arrival.
		{"serial_autoincrement", "CREATE TABLE t1 (a SERIAL AUTO_INCREMENT)", "Invalid use of SERIAL with a NULL or AUTO_INCREMENT option", "", 0},
		// case ColumnDef:1:0 return@8673 site ColumnDef:1:0@8673 fixture serial_generated; SQL ddl_test.go:25; path grammar.y:8637-8678; action grammar.y:8638-8673. Error text does not prove action arrival.
		{"serial_generated", "create table t(a serial as (1))", "Invalid column definition", "", 0},
		// case CreateFunctionStmt:0:0 return@10018 site CreateFunctionStmt:0:0@10018 fixture function_row_algorithm; action grammar.y:10014-10018. Error text does not prove action arrival.
		{"function_row_algorithm", "CREATE ALGORITHM=MERGE FUNCTION f() RETURNS ROW TYPE OF db.t RETURN 1", "ALGORITHM and SQL SECURITY are not valid for a function", "", 0},
		// case CreateFunctionStmt:0:0 return@10023 site CreateFunctionStmt:0:0@10023 fixture function_row_no_body; SQL local_query_test.go:94; action grammar.y:10014-10023. Error text does not prove action arrival.
		{"function_row_no_body", "create function f() returns row type of t", "a function body is required", "", 0},
		// case CreateFunctionStmt:1:0 return@10043 site CreateFunctionStmt:1:0@10043 fixture function_algorithm; SQL parser_regression_test.go:3813; action grammar.y:10039-10043. Error text does not prove action arrival.
		{"function_algorithm", "create algorithm = merge function f() returns int return 1", "ALGORITHM and SQL SECURITY are not valid for a function", "", 0},
		// case CreateFunctionStmt:1:0 return@10048 site CreateFunctionStmt:1:0@10048 fixture function_no_body; SQL parser_regression_test.go:3822; action grammar.y:10039-10048. Error text does not prove action arrival.
		{"function_no_body", "create function f() returns int", "a function body is required", "", 0},
		// case CreateProcedureStmt:0:0 return@10108 site CreateProcedureStmt:0:0@10108 fixture procedure_algorithm; SQL parser_regression_test.go:3817; action grammar.y:10104-10108. Error text does not prove action arrival.
		{"procedure_algorithm", "create algorithm = merge procedure p() select 1", "ALGORITHM and SQL SECURITY are not valid for a procedure", "", 0},
		// case CreateProcedureStmt:0:0 return@10113 site CreateProcedureStmt:0:0@10113 fixture procedure_no_body; SQL parser_regression_test.go:3823; action grammar.y:10104-10113. Error text does not prove action arrival.
		{"procedure_no_body", "create procedure p() deterministic", "a procedure body is required", "", 0},
		// case SequenceSignedInt:0:0 return@10554 site SequenceSignedInt:0:0@10554 fixture sequence_unsigned_overflow; SQL ddl_test.go:118; action grammar.y:10550-10554. Error text does not prove action arrival.
		{"sequence_unsigned_overflow", "create sequence s increment 9223372036854775808", "signed sequence integer out of range", "", 0},
		// case SequenceSignedInt:1:0 return@10563 site SequenceSignedInt:1:0@10563 fixture sequence_plus_overflow; SQL ddl_test.go:119; action grammar.y:10559-10563. Error text does not prove action arrival.
		{"sequence_plus_overflow", "create sequence s increment +18446744073709551615", "signed sequence integer out of range", "", 0},
		// case SequenceSignedInt:2:0 return@10572 site SequenceSignedInt:2:0@10572 fixture sequence_minus_overflow; action grammar.y:10568-10572. Error text does not prove action arrival.
		{"sequence_minus_overflow", "CREATE SEQUENCE s INCREMENT -9223372036854775809", "signed sequence integer out of range", "", 0},
		// case SequenceStartValue:2:0 return@10592 site SequenceStartValue:2:0@10592 fixture sequence_start_minus_overflow; SQL ddl_test.go:121; action grammar.y:10588-10592. Error text does not prove action arrival.
		{"sequence_start_minus_overflow", "create sequence s start -9223372036854775809", "signed sequence integer out of range", "", 0},
		// case FieldLen:0:0 return@11314 site FieldLen:0:0@11314 fixture field_length_overflow; SQL integer_bounds_test.go:13; action grammar.y:11311-11314. Error text does not prove action arrival.
		{"field_length_overflow", "create table t (a varchar(18446744073709551615))", "field length is out of range", "", 0},
		// case Precision:0:0 return@11412 site Precision:0:0@11412 fixture precision_flen_overflow; SQL parser_query_regression_test.go:301; action grammar.y:11406-11412. Error text does not prove action arrival.
		{"precision_flen_overflow", "create table t(a double(2147483648,0))", "Too big precision", "", 0},
		// case Precision:0:0 return@11412 site Precision:0:0@11412 fixture precision_decimal_overflow; SQL parser_query_regression_test.go:302; action grammar.y:11406-11412. Error text does not prove action arrival.
		{"precision_decimal_overflow", "create table t(a double(1,2147483648))", "Too big precision", "", 0},
		// case SpBeginStmt:0:0 return@11677 site SpBeginStmt:0:0@11677 fixture begin_label; SQL sp_stmt_test.go:66; action grammar.y:11673-11677. Error text does not prove action arrival.
		{"begin_label", "create procedure p() lbl: begin select 1; end other", "the end label 'other' does not match the begin label 'lbl'", "", 0},
		// case SpWhileStmt:0:0 return@11799 site SpWhileStmt:0:0@11799 fixture while_label; SQL sp_stmt_test.go:68; action grammar.y:11795-11799. Error text does not prove action arrival.
		{"while_label", "create procedure p() lbl: while 1 do select 1; end while other", "the end label 'other' does not match the begin label 'lbl'", "", 0},
		// case SpRepeatStmt:0:0 return@11817 site SpRepeatStmt:0:0@11817 fixture repeat_label; SQL sp_stmt_test.go:69; action grammar.y:11813-11817. Error text does not prove action arrival.
		{"repeat_label", "create procedure p() lbl: repeat select 1; until 1 end repeat other", "the end label 'other' does not match the begin label 'lbl'", "", 0},
		// case SpLoopStmt:0:0 return@11835 site SpLoopStmt:0:0@11835 fixture loop_label; SQL sp_stmt_test.go:67; action grammar.y:11831-11835. Error text does not prove action arrival.
		{"loop_label", "create procedure p() lbl: loop select 1; end loop other", "the end label 'other' does not match the begin label 'lbl'", "", 0},
		// case SpForStmt:0:0 return@11851 site SpForStmt:0:0@11851 fixture for_label; action grammar.y:11848-11851. Error text does not prove action arrival.
		{"for_label", "CREATE PROCEDURE p() BEGIN lbl: FOR i IN 1..2 DO SELECT i; END FOR other; END", "the end label 'other' does not match the begin label 'lbl'", "", 0},
		// case AlterFunctionStmt:0:0 return@12403 site AlterFunctionStmt:0:0@12403 fixture alter_function_empty; SQL parser_regression_test.go:3820; action grammar.y:12399-12403. Error text does not prove action arrival.
		{"alter_function_empty", "alter function f", "at least one routine characteristic is required", "", 0},
		// case AlterProcedureStmt:0:0 return@12420 site AlterProcedureStmt:0:0@12420 fixture alter_procedure_empty; SQL parser_regression_test.go:3821; action grammar.y:12416-12420. Error text does not prove action arrival.
		{"alter_procedure_empty", "alter procedure db.p", "at least one routine characteristic is required", "", 0},
		// case CreateTriggerStmt:0:0 return@12437 site CreateTriggerStmt:0:0@12437 fixture trigger_modifier; SQL parser_regression_test.go:3818; action grammar.y:12433-12437. Error text does not prove action arrival.
		{"trigger_modifier", "create sql security invoker trigger trg before insert on t for each row set @a=1", "ALGORITHM and SQL SECURITY are not valid for a trigger", "", 0},
		// case CreateTriggerStmt:0:0 return@12442 site CreateTriggerStmt:0:0@12442 fixture trigger_no_body; SQL parser_regression_test.go:3824; action grammar.y:12433-12442. Error text does not prove action arrival.
		{"trigger_no_body", "create trigger trg before insert on t for each row follows other", "a trigger body is required", "", 0},
		// case CreateTriggerStmt:0:0 return@12457 site CreateTriggerStmt:0:0@12457 fixture trigger_insert_of; SQL parser_regression_test.go:3826; action grammar.y:12433-12457. Error text does not prove action arrival.
		{"trigger_insert_of", "create trigger trg before insert of c1 on t for each row set @a=1", "UPDATE OF clause is only valid for UPDATE triggers", "", 0},
		// case CreateEventStmt:0:0 return@12476 site CreateEventStmt:0:0@12476 fixture event_modifier; SQL parser_regression_test.go:3819; action grammar.y:12472-12476. Error text does not prove action arrival.
		{"event_modifier", "create algorithm = merge event ev on schedule every 1 day do select 1", "ALGORITHM and SQL SECURITY are not valid for an event", "", 0},
		// case CreateEventStmt:0:0 return@12481 site CreateEventStmt:0:0@12481 fixture event_no_body; SQL parser_regression_test.go:3825; action grammar.y:12472-12481. Error text does not prove action arrival.
		{"event_no_body", "create event ev on schedule every 1 day do", "an event body is required", "", 0},
		// case AlterEventStmt:0:0 return@12509 site AlterEventStmt:0:0@12509 fixture alter_event_modifier; action grammar.y:12506-12509. Error text does not prove action arrival.
		{"alter_event_modifier", "ALTER ALGORITHM=MERGE EVENT ev ENABLE", "ALGORITHM and SQL SECURITY are not valid for an event", "", 0},
		// case AlterEventStmt:0:0 return@12520 site AlterEventStmt:0:0@12520 fixture alter_event_empty; action grammar.y:12506-12520. Error text does not prove action arrival.
		{"alter_event_empty", "ALTER EVENT ev", "ALTER EVENT requires at least one clause", "", 0},
		// case PartitionByClause:0:0 return@13070 site PartitionByClause:0:0@13070 fixture key_partition_range; SQL local_query_test.go:91; action grammar.y:13053-13070. Error text does not prove action arrival.
		{"key_partition_range", "alter table t partition by key(a) (partition p values less than (1))", "KEY partitions do not accept VALUES LESS THAN", "", 0},
		// case OptTransactionChainRelease:0:0 return@13556 site OptTransactionChainRelease:0:0@13556 fixture chain_release; SQL management_test.go:78; action grammar.y:13546-13556. Error text does not prove action arrival.
		{"chain_release", "commit and chain release", "CHAIN and RELEASE cannot both be enabled", "", 0},
		// case FieldItem:1:0 return@14766 site FieldItem:1:0@14766 fixture optional_field_bad; action grammar.y:14761-14766. Error text does not prove action arrival.
		{"optional_field_bad", "LOAD DATA INFILE 'f' INTO TABLE t FIELDS OPTIONALLY ENCLOSED BY 'ab'", "Field separator argument is not what is expected; check the manual", "", 0},
		// case FieldItem:2:0 return@14779 site FieldItem:2:0@14779 fixture enclosed_field_bad; SQL parser_regression_test.go:2688; action grammar.y:14774-14779. Error text does not prove action arrival.
		{"enclosed_field_bad", "load data infile 'aaa' into table aaa FIELDS  Enclosed by '\\\\b';", "Field separator argument is not what is expected; check the manual", "", 0},
		// case FieldItem:2:0 return@14779 site FieldItem:2:0@14779 fixture field_first_error; SQL parser_regression_test.go:2698; action grammar.y:14774-14779. Error text does not prove action arrival.
		{"field_first_error", "load data infile 'aaa' into table aaa FIELDS  Enclosed by '\\\\b' Escaped by '\\\\b' ;", "Field separator argument is not what is expected; check the manual", "", 0},
		// case FieldItem:3:0 return@14792 site FieldItem:3:0@14792 fixture escaped_field_bad; SQL parser_regression_test.go:2693; action grammar.y:14787-14792. Error text does not prove action arrival.
		{"escaped_field_bad", "load data infile 'aaa' into table aaa FIELDS  Escaped by '\\\\b';", "Field separator argument is not what is expected; check the manual", "", 0},
		// case SetStatementStmt:0:0 return@15440 site SetStatementStmt:0:0@15440 fixture set_statement_missing; SQL parser_query_regression_test.go:87; path grammar.y:15434-15449; action grammar.y:15436-15440. Error text does not prove action arrival.
		{"set_statement_missing", "set statement x=1 for", "SET STATEMENT requires a statement after FOR", "", 0},
		// case VariableAssignment:0:0 return@15700 site VariableAssignment:0:0@15700 fixture set_bare_scope; SQL set_scope_test.go:15; action grammar.y:15696-15700. Error text does not prove action arrival.
		{"set_bare_scope", "SET GLOBAL = DEFAULT", "requires a variable name before '='", "", 0},
		// case SetCharsetName:0:0 return@15937 site SetCharsetName:0:0@15937 fixture set_charset_unknown; SQL local_query_test.go:103; action grammar.y:15928-15937. Error text does not prove action arrival.
		{"set_charset_unknown", "set character set unknown_charset", "Unknown character set:", "", 0},
		// case ReplicaStartSuffix:0:0 return@16955 site ReplicaStartSuffix:0:0@16955 fixture start_name_channel; SQL compat_replication_test.go:302; action grammar.y:16947-16955. Error text does not prove action arrival.
		{"start_name_channel", "start slave '' for channel ''", "connection name and FOR CHANNEL cannot be specified together", "", 0},
		// case ReplicaStartSuffix:0:0 return@16955 site ReplicaStartSuffix:0:0@16955 fixture start_sql_thread_options; action grammar.y:16947-16955. Error text does not prove action arrival.
		{"start_sql_thread_options", "START REPLICA SQL_THREAD USER='Repl'", "START SQL_THREAD alone does not allow connection options", "", 0},
		// case ReplicaStartSuffix:0:0 return@16955 site ReplicaStartSuffix:0:0@16955 fixture start_dialect_conflict; SQL compat_replication_test.go:303; action grammar.y:16947-16955. Error text does not prove action arrival.
		{"start_dialect_conflict", "start replica 'c' until sql_after_mts_gaps", "replication clauses do not form a MySQL or MariaDB START statement", "", 0},
		// case ReplicaStopSuffix:0:0 return@17008 site ReplicaStopSuffix:0:0@17008 fixture stop_name_channel; SQL compat_replication_test.go:302; action grammar.y:17000-17008. Error text does not prove action arrival.
		{"stop_name_channel", "stop slave '' for channel ''", "Connection name and FOR CHANNEL cannot be specified together", "", 0},
		// case ReplicaUntil:0:0 return@17084 site ReplicaUntil:0:0@17084 fixture until_incomplete; SQL compat_replication_test.go:288; action grammar.y:17079-17084. Error text does not prove action arrival.
		{"until_incomplete", "start replica until source_log_file='bin.1'", "UNTIL requires one complete source or relay log file/position pair", "", 0},
		// case ReplicaUntil:0:0 return@17084 site ReplicaUntil:0:0@17084 fixture until_cross_pair; SQL compat_replication_test.go:290; action grammar.y:17079-17084. Error text does not prove action arrival.
		{"until_cross_pair", "start replica until source_log_file='bin.1', relay_log_pos=4", "UNTIL requires one complete source or relay log file/position pair", "", 0},
		// case ChangeMasterStmt:0:0 return@17360 site ChangeMasterStmt:0:0@17360 fixture change_master_conflict; SQL compat_replication_test.go:162; action grammar.y:17347-17360. Error text does not prove action arrival.
		{"change_master_conflict", "change master '' to master_host='h' for channel ''", "connection name and FOR CHANNEL cannot be specified together", "", 0},
		// case ChangeMasterStmt:0:0 return@17360 site ChangeMasterStmt:0:0@17360 fixture change_master_delay; SQL compat_replication_test.go:116; action grammar.y:17347-17360. Error text does not prove action arrival.
		{"change_master_delay", "change master to master_delay=2147483648", "MASTER_DELAY exceeds the maximum delay of 2147483647", "", 0},
		// case ChangeMasterStmt:0:0 return@17360 site ChangeMasterStmt:0:0@17360 fixture change_master_duplicate; SQL compat_replication_test.go:167; action grammar.y:17347-17360. Error text does not prove action arrival.
		{"change_master_duplicate", "change master to master_use_gtid=no, master_use_gtid=slave_pos", "duplicate MASTER_USE_GTID option", "", 0},
		// case ChangeMasterStmt:1:0 return@17379 site ChangeMasterStmt:1:0@17379 fixture change_source_dialect; SQL compat_replication_test.go:159; action grammar.y:17368-17379. Error text does not prove action arrival.
		{"change_source_dialect", "change replication source to master_use_gtid=slave_pos", "replication options do not form a MySQL or MariaDB CHANGE statement", "", 0},
		// case ReplicationBinaryValue:0:0 return@17818 site ReplicationBinaryValue:0:0@17818 fixture rep_binary_bad; SQL compat_replication_test.go:111; action grammar.y:17815-17818. Error text does not prove action arrival.
		{"rep_binary_bad", "change master to require_row_format=2", "Replication boolean option only accepts 0 or 1", "", 0},
		// case ReplicationStrictBinaryValue:0:0 return@17830 site ReplicationStrictBinaryValue:0:0@17830 fixture rep_strict_bad; SQL compat_replication_test.go:124; action grammar.y:17827-17830. Error text does not prove action arrival.
		{"rep_strict_bad", "change master to GTID_ONLY=2", "Replication boolean option only accepts integer 0 or 1", "", 0},
		// case ReplicationStrictBinaryValue:1:0 return@17838 site ReplicationStrictBinaryValue:1:0@17838 fixture rep_strict_hex_bad; SQL compat_replication_test.go:124; action grammar.y:17835-17838. Error text does not prove action arrival.
		{"rep_strict_hex_bad", "change master to GTID_ONLY=0x2", "Replication boolean option only accepts integer 0 or 1", "", 0},
		// case ReplicationHexNumber:0:0 return@17898 site ReplicationHexNumber:0:0@17898 fixture rep_hex_not_numeric; SQL compat_replication_test.go:109; action grammar.y:17894-17898. Error text does not prove action arrival.
		{"rep_hex_not_numeric", "change master to master_port=x'01'", "replication numbers require 0x hexadecimal notation, not X'...' string literals", "", 0},
		// case ReplicationHexNumber:0:0 return@17898 site ReplicationHexNumber:0:0@17898 fixture rep_hex_overflow; SQL compat_replication_test.go:110; action grammar.y:17894-17898. Error text does not prove action arrival.
		{"rep_hex_overflow", "change master to master_port=0x10000000000000000", "hexadecimal replication number exceeds uint64", "", 0},
		// case ReplicationAssignGTIDValue:2:0 return@17990 site ReplicationAssignGTIDValue:2:0@17990 fixture rep_uuid_bad; SQL compat_replication_test.go:113; action grammar.y:17987-17990. Error text does not prove action arrival.
		{"rep_uuid_bad", "change master to assign_gtids_to_anonymous_transactions='not-a-uuid'", "Invalid UUID for ASSIGN_GTIDS_TO_ANONYMOUS_TRANSACTIONS", "", 0},
		// case ReplicationPrivilegeValue:0:0 return@18004 site ReplicationPrivilegeValue:0:0@18004 fixture rep_user_current; SQL compat_replication_test.go:114; action grammar.y:17999-18004. Error text does not prove action arrival.
		{"rep_user_current", "change master to privilege_checks_user=current_user", "PRIVILEGE_CHECKS_USER requires a named account, not CURRENT_USER", "", 0},
		// case ReplicationPrivilegeValue:0:0 return@18004 site ReplicationPrivilegeValue:0:0@18004 fixture rep_user_empty; SQL compat_replication_test.go:115; action grammar.y:17999-18004. Error text does not prove action arrival.
		{"rep_user_empty", "change master to privilege_checks_user=''@'%'", "PRIVILEGE_CHECKS_USER requires a named account, not CURRENT_USER", "", 0},
		// case DiagnosticsStatementItem:0:0 return@19139 site DiagnosticsStatementItem:0:0@19139 fixture diagnostics_statement_bad; SQL compat_test.go:792; action grammar.y:19134-19139. Error text does not prove action arrival.
		{"diagnostics_statement_bad", "get diagnostics @a = bogus_name", "unknown diagnostics statement item 'bogus_name'", "", 0},
		// case DiagnosticsConditionItem:0:0 return@19155 site DiagnosticsConditionItem:0:0@19155 fixture diagnostics_condition_bad; SQL compat_test.go:794; action grammar.y:19150-19155. Error text does not prove action arrival.
		{"diagnostics_condition_bad", "get diagnostics condition 1 @a = row_count", "unknown diagnostics condition item 'row_count'", "", 0},
		// case DiagnosticsConditionItem:0:0 return@19155 site DiagnosticsConditionItem:0:0@19155 fixture diagnostics_condition_unknown; path grammar.y:19148-19166; action grammar.y:19150-19155. Error text does not prove action arrival.
		{"diagnostics_condition_unknown", "GET DIAGNOSTICS CONDITION 1 @a = bogus_name", "unknown diagnostics condition item 'bogus_name'", "", 0},
		// case OptThreadPriority:1:0 return@19691 site OptThreadPriority:1:0@19691 fixture thread_priority_overflow; SQL integer_bounds_test.go:14; action grammar.y:19687-19691. Error text does not prove action arrival.
		{"thread_priority_overflow", "create resource group rg type = system thread_priority 18446744073709551615", "thread priority is out of range", "", 0},
		// case CharsetName:0:0 return@20209 site CharsetName:0:0@20209 fixture charset_bad; SQL parser_regression_test.go:2713; action grammar.y:20204-20209. Error text does not prove action arrival.
		{"charset_bad", "ALTER SCHEMA t CHARACTER SET = 'SOME_INVALID_CHARSET'", "Unknown character set:", "", 0},
		// case CollationName:0:0 return@20225 site CollationName:0:0@20225 fixture collation_bad; SQL parser_regression_test.go:2723; action grammar.y:20221-20225. Error text does not prove action arrival.
		{"collation_bad", "ALTER SCHEMA t COLLATE = 'SOME_INVALID_COLLATION'", "Unknown collation:", "", 0},
		// case RoleNameString:1:0 return@20270 site RoleNameString:1:0@20270 fixture role_bad; SQL parser_regression_test.go:4787; action grammar.y:20267-20270. Error text does not prove action arrival.
		{"role_bad", "CREATE ROLE FILE", "Reserved word 'FILE' must be quoted to be used as a role name", "", 0},
		// case first-error order candidate FunctionCallKeyword:0:0 return@6539; action source grammar.y:6535-6539; not a separate return-site coverage claim.
		{"first_log_before_now", "SELECT LOG(), NOW(-1)", "LOG requires one or two arguments", "NOW precision must be a non-negative integer", 0},
		// case first-error order candidate CreateFunctionStmt:1:0 return@10043; action source grammar.y:10039-10048; not a separate return-site coverage claim.
		{"first_modifier_before_body", "CREATE ALGORITHM=MERGE FUNCTION f() RETURNS INT", "ALGORITHM and SQL SECURITY are not valid for a function", "a function body is required", 0},
		// case first-error order candidate WeightStringLength:0:0 return@7049; action source grammar.y:7045-7058; not a separate return-site coverage claim.
		{"first_length_before_level", "SELECT WEIGHT_STRING('a' AS BINARY(0) LEVEL 1)", "length must be greater than zero", "WEIGHT_STRING AS BINARY does not allow LEVEL", 0},
		// case first-error order candidate DefaultValueExpr:4:0 return@5141; action source grammar.y:5137-5141; not a separate return-site coverage claim.
		{"first_default_before_serial", "CREATE TABLE t(a INT DEFAULT now, b SERIAL NULL)", "DEFAULT NOW requires parentheses", "Invalid use of SERIAL", 0},
		// case first-error order candidate WeightStringLength:0:0 return@7049; action source grammar.y:7045-7058; not a separate return-site coverage claim.
		{"parameter_before_abort", "SELECT ?, WEIGHT_STRING('a' AS BINARY(0) LEVEL 1)", "length must be greater than zero", "WEIGHT_STRING AS BINARY does not allow LEVEL", 0},
		// Additional warning boundary, not one of the 89 return sites; SQL source tests/lexer_test.go:508.
		{"optimizer_hint_warning_before_log_abort", "SELECT /*+ BKA(t1) */ LOG()", "LOG requires one or two arguments", "", 1},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parserpkg.New()
			p.EnableWindowFunc(true)
			stmts, warns, err := p.ParseWithWarnings(tc.sql)
			if err == nil || stmts != nil {
				t.Fatalf("abort returned statements=%v, error=%v", stmts, err)
			}
			if !strings.Contains(err.Error(), tc.message) {
				t.Fatalf("first error=%q, want substring %q", err, tc.message)
			}
			if tc.laterMessage != "" && strings.Contains(err.Error(), tc.laterMessage) {
				t.Fatalf("later diagnostic replaced or joined the first: %v", err)
			}
			if len(warns) != tc.warnings {
				t.Fatalf("warnings=%v, want %d", warns, tc.warnings)
			}
		})
	}
}

func TestSemanticAbortParserReuseAndRetainedAST(t *testing.T) {
	p := parserpkg.New()
	p.EnableWindowFunc(true)
	const retainedSQL = "SELECT ? + ?"
	old, err := p.ParseOneStmt(retainedSQL)
	if err != nil {
		t.Fatal(err)
	}
	var retained []*ast.ParamMarkerExpr
	if _, ok := old.Accept(parameterCollector{params: &retained}); !ok || len(retained) != 2 {
		t.Fatal("initial parameter traversal failed")
	}
	before := restoreStmt(t, old)
	oldParamSpans := []loc.Span{retained[0].Span(), retained[1].Span()}
	type nodeSnapshot struct {
		node ast.Node
		text string
		span loc.Span
	}
	var snapshots []nodeSnapshot
	if _, ok := old.Accept(extensionVisitor{enter: func(n ast.Node) (ast.Node, bool) {
		snapshots = append(snapshots, nodeSnapshot{n, n.Text(), n.Span()})
		return n, false
	}}); !ok {
		t.Fatal("initial AST traversal failed")
	}
	_, warns, err := p.ParseWithWarnings("SELECT ?, WEIGHT_STRING('a' AS BINARY(0) LEVEL 1)")
	if err == nil || len(warns) != 0 || !strings.Contains(err.Error(), "length must be greater than zero") {
		t.Fatalf("abort error=%v warnings=%v", err, warns)
	}
	const recoverySQL = "SELECT ?; SELECT ? + ?"
	stmts, warns, err := p.ParseWithWarnings(recoverySQL)
	if err != nil || len(stmts) != 2 || len(warns) != 0 {
		t.Fatalf("reuse: statements=%d warnings=%v error=%v", len(stmts), warns, err)
	}
	for i, stmt := range stmts {
		var params []*ast.ParamMarkerExpr
		if _, ok := stmt.Accept(parameterCollector{params: &params}); !ok || len(params) != i+1 {
			t.Fatalf("statement %d parameter traversal=%v, want %d parameters", i, ok, i+1)
		}
		for j, param := range params {
			raw, spanErr := param.Span().Slice(recoverySQL)
			if spanErr != nil || raw != "?" || param.Index != j {
				t.Fatalf("statement %d parameter %d: index=%d span=%v raw=%q error=%v", i, j, param.Index, param.Span(), raw, spanErr)
			}
		}
	}
	if restoreStmt(t, old) != before {
		t.Fatal("later parses changed the retained AST restore")
	}
	for _, snapshot := range snapshots {
		if snapshot.node.Text() != snapshot.text || snapshot.node.Span() != snapshot.span {
			t.Fatalf("later parses changed retained %T text/span", snapshot.node)
		}
	}
	for i, param := range retained {
		raw, spanErr := param.Span().Slice(retainedSQL)
		if spanErr != nil || raw != "?" || param.Index != i || param.Span() != oldParamSpans[i] {
			t.Fatalf("later parses changed retained parameter %d", i)
		}
	}
}

func TestSemanticAbortAdjacentSuccessBoundaries(t *testing.T) {
	t.Run("charset_early_success", func(t *testing.T) {
		p := parserpkg.New()
		stmts, warns, err := p.ParseWithWarnings("set character set cp1250_latin2")
		if err != nil || len(stmts) != 1 || len(warns) != 0 {
			t.Fatalf("early success: statements=%d warnings=%v error=%v", len(stmts), warns, err)
		}
		assignment := stmts[0].(*ast.SetStmt).Variables[0]
		literal, ok := assignment.Value.(*ast.LiteralExpr)
		if assignment.Kind != ast.VariableAssignmentCharset || !ok || literal.Value != "cp1250_latin2" {
			t.Fatalf("early success lost charset assignment: %#v", assignment)
		}
	})
	t.Run("optimizer_hint_warning_conversion", func(t *testing.T) {
		p := parserpkg.New()
		stmts, warns, err := p.ParseWithWarnings("SELECT /*+ BKA(t1) */ 1")
		if err != nil || len(stmts) != 1 || len(warns) != 1 || restoreStmt(t, stmts[0]) != "SELECT 1" {
			t.Fatalf("warning conversion: statements=%d warnings=%v error=%v", len(stmts), warns, err)
		}
	})
	// Keep the original quoted diagnostic label and SQL unchanged: "quoted hex LEVEL".
}

func TestSemanticAbortBitWidthDiagnosticReportedFirst(t *testing.T) {
	// NumericType:4:0 is BIT(65), not FLOAT. The parser returns errs[0]; this does not prove a later FieldLen diagnostic was generated.
	p := parserpkg.New()
	stmts, _, err := p.ParseWithWarnings("CREATE TABLE t(a BIT(65), b VARCHAR(18446744073709551615))")
	if err == nil || stmts != nil || !strings.Contains(err.Error(), "Display width out of range for column") {
		t.Fatalf("BIT width first diagnostic: statements=%v error=%v", stmts, err)
	}
	// The separate field_length_overflow fixture in TestSemanticAbortDiagnostics checks FieldLen on its own.
}
