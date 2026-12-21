// MySQL and MariaDB grammar for Go.
// This grammar is compatible with goyacc (golang.org/x/tools/cmd/goyacc).
//
// Regenerate from the module root with goyacc v0.52.0 and yaccspan:
//   go generate ./parser

%{
package parser

import (
	"fmt"
	"strings"

	pkast "github.com/mia0x75/parserkit/ast"
	"github.com/mia0x75/parserkit/lex"
	"github.com/mia0x75/parserkit/loc"

	"github.com/mia0x75/myparser/ast"
	"github.com/mia0x75/myparser/auth"
	"github.com/mia0x75/myparser/charset"
	"github.com/mia0x75/myparser/model"
	"github.com/mia0x75/myparser/mysql"
	"github.com/mia0x75/myparser/opcode"
)

%}

// Semantic values
%union {
	// Shared values.
	span                     loc.Span
	text                     string
	expr               ast.ExprNode
	exprList              []ast.ExprNode
	selectItemList              []*ast.SelectItem
	stmtList               []ast.StmtNode
	node                     ast.Node

	// Dialect-specific values.
	offset                   int
	stmt                ast.StmtNode
	value                    interface{}
	nameSpan                 loc.Span
	// Keep large, infrequent values indirect to limit every parser's fixed-stack size.
	frameExtent              *ast.FrameExtent
	weightStringLevel        ast.WeightStringLevel
	transactionOptions       ast.TransactionOptions
	queryTailParts           *parenQueryTailShape
	triggerOrderParts        *triggerOrderParts
}

// Start symbol
%start Start

// Literals
%token <text> charsetIntroducerToken                     57347 /* "UNDERSCORE_CHARSET" */
%token <text> doubleAtIdentifierToken                    57350 /* "identifier with double leading at" */
%token <text> identifierToken                            57346 /* "identifier" */
%token <text> singleAtIdentifierToken                    57349 /* "identifier with single leading at" */
%token <text> stringLiteralToken                         57348 /* "string literal" */
%token <value> bitLiteralToken                            58087 /* "bit literal" */
%token <value> decimalLiteralToken                        58084 /* "decimal literal" */
%token <value> floatLiteralToken                          58083 /* "floating-point literal" */
%token <value> hexLiteralToken                            58086 /* "hexadecimal literal" */
%token <value> integerLiteralToken                        58085 /* "integer literal" */
%token <value> parameterToken                             58099 /* "?" */

// Operators and Punctuation
%token <text> concatenationToken                         57355 /* "||" */
%token <text> logicalAndToken                            57354 /* "&&" */
%token <text> logicalOrToken                             57709
%token <value> assignmentToken                            58089 /* ":=" */
%token <value> bitClearToken                              58088 /* "&^" */
%token <value> equalToken                                 58090 /* "=" */
%token <value> greaterEqualToken                          58091 /* ">=" */
%token <value> jsonExtractToken                           58093 /* "->" */
%token <value> jsonUnquoteExtractToken                    58094 /* "->>" */
%token <value> lessEqualToken                             58092 /* "<=" */
%token <value> notEqualAngleToken                         58097 /* "<>" */
%token <value> notEqualToken                              58096 /* "!=" */
%token <value> nullSafeEqualToken                         58098 /* "<=>" */
%token <value> rangeDotsToken                             58101 /* ".." */
%token <value> shiftLeftToken                             58095 /* "<<" */
%token <value> shiftRightToken                            58100 /* ">>" */
%token highPrecedenceNotToken                     58102

// Reserved Keywords
%token <text> addKeyword                                 57356 /* "ADD" */
%token <text> againstKeyword                             57568 /* "AGAINST" */
%token <text> allKeyword                                 57357 /* "ALL" */
%token <text> alterKeyword                               57358 /* "ALTER" */
%token <text> analyzeKeyword                             57359 /* "ANALYZE" */
%token <text> andKeyword                                 57360 /* "AND" */
%token <text> asKeyword                                  57361 /* "AS" */
%token <text> ascKeyword                                 57362 /* "ASC" */
%token <text> betweenKeyword                             57363 /* "BETWEEN" */
%token <text> bigintKeyword                              57364 /* "BIGINT" */
%token <text> binaryKeyword                              57365 /* "BINARY" */
%token <text> blobKeyword                                57366 /* "BLOB" */
%token <text> bothKeyword                                57367 /* "BOTH" */
%token <text> byKeyword                                  57368 /* "BY" */
%token <text> callKeyword                                57369 /* "CALL" */
%token <text> cascadeKeyword                             57370 /* "CASCADE" */
%token <text> caseKeyword                                57371 /* "CASE" */
%token <text> changeKeyword                              57372 /* "CHANGE" */
%token <text> charKeyword                                57374 /* "CHAR" */
%token <text> characterKeyword                           57373 /* "CHARACTER" */
%token <text> checkKeyword                               57375 /* "CHECK" */
%token <text> cloneKeyword                               57569 /* "CLONE" */
%token <text> collateKeyword                             57376 /* "COLLATE" */
%token <text> columnKeyword                              57377 /* "COLUMN" */
%token <text> componentKeyword                           57570 /* "COMPONENT" */
%token <text> constraintKeyword                          57378 /* "CONSTRAINT" */
%token <text> convertKeyword                             57379 /* "CONVERT" */
%token <text> createKeyword                              57380 /* "CREATE" */
%token <text> crossKeyword                               57381 /* "CROSS" */
%token <text> cumeDistKeyword                            57382 /* "CUME_DIST" */
%token <text> currentDateKeyword                         57383 /* "CURRENT_DATE" */
%token <text> currentRoleKeyword                         57387 /* "CURRENT_ROLE" */
%token <text> currentTimeKeyword                         57384 /* "CURRENT_TIME" */
%token <text> currentTimestampKeyword                    57385 /* "CURRENT_TIMESTAMP" */
%token <text> currentUserKeyword                         57386 /* "CURRENT_USER" */
%token <text> databaseKeyword                            57388 /* "DATABASE" */
%token <text> databasesKeyword                           57389 /* "DATABASES" */
%token <text> dayHourKeyword                             57390 /* "DAY_HOUR" */
%token <text> dayMicrosecondKeyword                      57391 /* "DAY_MICROSECOND" */
%token <text> dayMinuteKeyword                           57392 /* "DAY_MINUTE" */
%token <text> daySecondKeyword                           57393 /* "DAY_SECOND" */
%token <text> decimalKeyword                             57394 /* "DECIMAL" */
%token <text> defaultKeyword                             57395 /* "DEFAULT" */
%token <text> delayedKeyword                             57396 /* "DELAYED" */
%token <text> deleteKeyword                              57397 /* "DELETE" */
%token <text> denseRankKeyword                           57398 /* "DENSE_RANK" */
%token <text> descKeyword                                57399 /* "DESC" */
%token <text> describeKeyword                            57400 /* "DESCRIBE" */
%token <text> diagnosticsKeyword                         57571 /* "DIAGNOSTICS" */
%token <text> distinctKeyword                            57401 /* "DISTINCT" */
%token <text> distinctrowKeyword                         57402 /* "DISTINCTROW" */
%token <text> divKeyword                                 57403 /* "DIV" */
%token <text> doubleKeyword                              57404 /* "DOUBLE" */
%token <text> dropKeyword                                57405 /* "DROP" */
%token <text> dualKeyword                                57406 /* "DUAL" */
%token <text> elseKeyword                                57407 /* "ELSE" */
%token <text> enclosedKeyword                            57408 /* "ENCLOSED" */
%token <text> errorKeyword                               57566 /* "ERROR" */
%token <text> escapedKeyword                             57409 /* "ESCAPED" */
%token <text> exceptKeyword                              57412 /* "EXCEPT" */
%token <text> existsKeyword                              57410 /* "EXISTS" */
%token <text> expansionKeyword                           57572 /* "EXPANSION" */
%token <text> explainKeyword                             57411 /* "EXPLAIN" */
%token <text> falseKeyword                               57414 /* "FALSE" */
%token <text> firstValueKeyword                          57415 /* "FIRST_VALUE" */
%token <text> floatKeyword                               57416 /* "FLOAT" */
%token <text> forKeyword                                 57417 /* "FOR" */
%token <text> forceKeyword                               57418 /* "FORCE" */
%token <text> foreignKeyword                             57419 /* "FOREIGN" */
%token <text> fromKeyword                                57420 /* "FROM" */
%token <text> fulltextKeyword                            57421 /* "FULLTEXT" */
%token <text> generatedKeyword                           57422 /* "GENERATED" */
%token <text> getKeyword                                 57573 /* "GET" */
%token <text> grantKeyword                               57423 /* "GRANT" */
%token <text> groupKeyword                               57424 /* "GROUP" */
%token <text> groupsKeyword                              57425 /* "GROUPS" */
%token <text> gtidsKeyword                               57574 /* "GTIDS" */
%token <text> havingKeyword                              57426 /* "HAVING" */
%token <text> highPriorityKeyword                        57427 /* "HIGH_PRIORITY" */
%token <text> hourMicrosecondKeyword                     57428 /* "HOUR_MICROSECOND" */
%token <text> hourMinuteKeyword                          57429 /* "HOUR_MINUTE" */
%token <text> hourSecondKeyword                          57430 /* "HOUR_SECOND" */
%token <text> ifKeyword                                  57431 /* "IF" */
%token <text> ignoreKeyword                              57432 /* "IGNORE" */
%token <text> inKeyword                                  57433 /* "IN" */
%token <text> indexKeyword                               57434 /* "INDEX" */
%token <text> infileKeyword                              57435 /* "INFILE" */
%token <text> innerKeyword                               57436 /* "INNER" */
%token <text> inoutKeyword                               57488 /* "INOUT" */
%token <text> insertKeyword                              57441 /* "INSERT" */
%token <text> installKeyword                             57575 /* "INSTALL" */
%token <text> instanceKeyword                            57576 /* "INSTANCE" */
%token <text> int1Keyword                                57443 /* "INT1" */
%token <text> int2Keyword                                57444 /* "INT2" */
%token <text> int3Keyword                                57445 /* "INT3" */
%token <text> int4Keyword                                57446 /* "INT4" */
%token <text> int8Keyword                                57447 /* "INT8" */
%token <text> intKeyword                                 57442 /* "INT" */
%token <text> integerKeyword                             57437 /* "INTEGER" */
%token <text> intersectKeyword                           57413 /* "INTERSECT" */
%token <text> intervalKeyword                            57438 /* "INTERVAL" */
%token <text> intoKeyword                                57439 /* "INTO" */
%token <text> isKeyword                                  57440 /* "IS" */
%token <text> joinKeyword                                57448 /* "JOIN" */
%token <text> jsonTableKeyword                           57565 /* "JSON_TABLE" */
%token <text> keyKeyword                                 57449 /* "KEY" */
%token <text> keysKeyword                                57450 /* "KEYS" */
%token <text> killKeyword                                57451 /* "KILL" */
%token <text> lagKeyword                                 57452 /* "LAG" */
%token <text> lastValueKeyword                           57453 /* "LAST_VALUE" */
%token <text> lateralKeyword                             57564 /* "LATERAL" */
%token <text> leadKeyword                                57454 /* "LEAD" */
%token <text> leadingKeyword                             57455 /* "LEADING" */
%token <text> leftKeyword                                57456 /* "LEFT" */
%token <text> likeKeyword                                57457 /* "LIKE" */
%token <text> limitKeyword                               57458 /* "LIMIT" */
%token <text> linearKeyword                              57460 /* "LINEAR" */
%token <text> linesKeyword                               57459 /* "LINES" */
%token <text> loadKeyword                                57461 /* "LOAD" */
%token <text> localtimeKeyword                           57462 /* "LOCALTIME" */
%token <text> localtimestampKeyword                      57463 /* "LOCALTIMESTAMP" */
%token <text> lockKeyword                                57464 /* "LOCK" */
%token <text> longKeyword                                57552 /* "LONG" */
%token <text> longblobKeyword                            57465 /* "LONGBLOB" */
%token <text> longtextKeyword                            57466 /* "LONGTEXT" */
%token <text> lowPriorityKeyword                         57467 /* "LOW_PRIORITY" */
%token <text> matchKeyword                               57577 /* "MATCH" */
%token <text> maxvalueKeyword                            57468 /* "MAXVALUE" */
%token <text> mediumblobKeyword                          57469 /* "MEDIUMBLOB" */
%token <text> mediumintKeyword                           57470 /* "MEDIUMINT" */
%token <text> mediumtextKeyword                          57471 /* "MEDIUMTEXT" */
%token <text> minuteMicrosecondKeyword                   57472 /* "MINUTE_MICROSECOND" */
%token <text> minuteSecondKeyword                        57473 /* "MINUTE_SECOND" */
%token <text> modKeyword                                 57474 /* "MOD" */
%token <text> naturalKeyword                             57567 /* "NATURAL" */
%token <text> noWriteToBinlogKeyword                     57476 /* "NO_WRITE_TO_BINLOG" */
%token <text> notKeyword                                 57475 /* "NOT" */
%token <text> nthValueKeyword                            57477 /* "NTH_VALUE" */
%token <text> ntileKeyword                               57478 /* "NTILE" */
%token <text> nullKeyword                                57479 /* "NULL" */
%token <text> numericKeyword                             57480 /* "NUMERIC" */
%token <text> nvarcharKeyword                            57481 /* "NVARCHAR" */
%token <text> onKeyword                                  57482 /* "ON" */
%token <text> optionKeyword                              57483 /* "OPTION" */
%token <text> optionallyKeyword                          57484 /* "OPTIONALLY" */
%token <text> orKeyword                                  57485 /* "OR" */
%token <text> orderKeyword                               57486 /* "ORDER" */
%token <text> outKeyword                                 57489 /* "OUT" */
%token <text> outerKeyword                               57487 /* "OUTER" */
%token <text> overKeyword                                57490 /* "OVER" */
%token <text> packKeysKeyword                            57491 /* "PACK_KEYS" */
%token <text> partitionKeyword                           57492 /* "PARTITION" */
%token <text> percentRankKeyword                         57493 /* "PERCENT_RANK" */
%token <text> precisionKeyword                           57494 /* "PRECISION" */
%token <text> primaryKeyword                             57495 /* "PRIMARY" */
%token <text> procedureKeyword                           57496 /* "PROCEDURE" */
%token <text> rangeKeyword                               57498 /* "RANGE" */
%token <text> rankKeyword                                57499 /* "RANK" */
%token <text> readKeyword                                57500 /* "READ" */
%token <text> realKeyword                                57501 /* "REAL" */
%token <text> recursiveKeyword                           57509 /* "RECURSIVE" */
%token <text> referencesKeyword                          57502 /* "REFERENCES" */
%token <text> regexpKeyword                              57503 /* "REGEXP" */
%token <text> renameKeyword                              57504 /* "RENAME" */
%token <text> repeatKeyword                              57505 /* "REPEAT" */
%token <text> replaceKeyword                             57506 /* "REPLACE" */
%token <text> replicaKeyword                             57578 /* "REPLICA" */
%token <text> requireKeyword                             57507 /* "REQUIRE" */
%token <text> resetKeyword                               57579 /* "RESET" */
%token <text> restrictKeyword                            57508 /* "RESTRICT" */
%token <text> returningKeyword                           57511 /* "RETURNING" */
%token <text> revokeKeyword                              57510 /* "REVOKE" */
%token <text> rightKeyword                               57512 /* "RIGHT" */
%token <text> rlikeKeyword                               57513 /* "RLIKE" */
%token <text> rowKeyword                                 57514 /* "ROW" */
%token <text> rowNumberKeyword                           57516 /* "ROW_NUMBER" */
%token <text> rowsKeyword                                57515 /* "ROWS" */
%token <text> secondMicrosecondKeyword                   57517 /* "SECOND_MICROSECOND" */
%token <text> selectKeyword                              57518 /* "SELECT" */
%token <text> setKeyword                                 57519 /* "SET" */
%token <text> shardRowIdBitsKeyword                      57497 /* "SHARD_ROW_ID_BITS" */
%token <text> showKeyword                                57520 /* "SHOW" */
%token <text> shutdownKeyword                            57580 /* "SHUTDOWN" */
%token <text> smallintKeyword                            57521 /* "SMALLINT" */
%token <text> soundsKeyword                              57581 /* "SOUNDS" */
%token <text> spatialKeyword                             57585 /* "SPATIAL" */
%token <text> sqlBigResultKeyword                        57523 /* "SQL_BIG_RESULT" */
%token <text> sqlCalcFoundRowsKeyword                    57524 /* "SQL_CALC_FOUND_ROWS" */
%token <text> sqlKeyword                                 57522 /* "SQL" */
%token <text> sqlSmallResultKeyword                      57525 /* "SQL_SMALL_RESULT" */
%token <text> sslKeyword                                 57526 /* "SSL" */
%token <text> stackedKeyword                             57582 /* "STACKED" */
%token <text> startingKeyword                            57527 /* "STARTING" */
%token <text> stopKeyword                                57583 /* "STOP" */
%token <text> storedKeyword                              57530 /* "STORED" */
%token <text> straightJoinKeyword                        57528 /* "STRAIGHT_JOIN" */
%token <text> tableKeyword                               57529 /* "TABLE" */
%token <text> terminatedKeyword                          57531 /* "TERMINATED" */
%token <text> thenKeyword                                57532 /* "THEN" */
%token <text> tinyblobKeyword                            57533 /* "TINYBLOB" */
%token <text> tinyintKeyword                             57534 /* "TINYINT" */
%token <text> tinytextKeyword                            57535 /* "TINYTEXT" */
%token <text> toKeyword                                  57536 /* "TO" */
%token <text> trailingKeyword                            57537 /* "TRAILING" */
%token <text> triggerKeyword                             57538 /* "TRIGGER" */
%token <text> trueKeyword                                57539 /* "TRUE" */
%token <text> uninstallKeyword                           57584 /* "UNINSTALL" */
%token <text> unionKeyword                               57541 /* "UNION" */
%token <text> uniqueKeyword                              57540 /* "UNIQUE" */
%token <text> unlockKeyword                              57542 /* "UNLOCK" */
%token <text> unsignedKeyword                            57543 /* "UNSIGNED" */
%token <text> updateKeyword                              57544 /* "UPDATE" */
%token <text> usageKeyword                               57545 /* "USAGE" */
%token <text> useKeyword                                 57546 /* "USE" */
%token <text> usingKeyword                               57547 /* "USING" */
%token <text> utcDateKeyword                             57548 /* "UTC_DATE" */
%token <text> utcTimeKeyword                             57550 /* "UTC_TIME" */
%token <text> utcTimestampKeyword                        57549 /* "UTC_TIMESTAMP" */
%token <text> valuesKeyword                              57551 /* "VALUES" */
%token <text> varbinaryKeyword                           57554 /* "VARBINARY" */
%token <text> varcharKeyword                             57553 /* "VARCHAR" */
%token <text> virtualKeyword                             57555 /* "VIRTUAL" */
%token <text> whenKeyword                                57556 /* "WHEN" */
%token <text> whereKeyword                               57557 /* "WHERE" */
%token <text> windowKeyword                              57559 /* "WINDOW" */
%token <text> withKeyword                                57560 /* "WITH" */
%token <text> writeKeyword                               57558 /* "WRITE" */
%token <text> xorKeyword                                 57561 /* "XOR" */
%token <text> yearMonthKeyword                           57562 /* "YEAR_MONTH" */
%token <text> zerofillKeyword                            57563 /* "ZEROFILL" */

// Nonreserved Keywords

// Nonreserved: Unreserved
%token <text> accountKeyword                             57586 /* "ACCOUNT" */
%token <text> actionKeyword                              57587 /* "ACTION" */
%token <text> afterKeyword                               57588 /* "AFTER" */
%token <text> aggregateKeyword                           57851 /* "AGGREGATE" */
%token <text> algorithmKeyword                           57590 /* "ALGORITHM" */
%token <text> alwaysKeyword                              57589 /* "ALWAYS" */
%token <text> analyseKeyword                             57999 /* "ANALYSE" */
%token <text> anyKeyword                                 57591 /* "ANY" */
%token <text> arrayKeyword                               57914 /* "ARRAY" */
%token <text> asciiKeyword                               57592 /* "ASCII" */
%token <text> assignGtidsToAnonymousTransactionsKeyword  57971 /* "ASSIGN_GTIDS_TO_ANONYMOUS_TRANSACTIONS" */
%token <text> atKeyword                                  57795 /* "AT" */
%token <text> atomicKeyword                              57813 /* "ATOMIC" */
%token <text> autoIncrementKeyword                       57593 /* "AUTO_INCREMENT" */
%token <text> autoextendSizeKeyword                      57868 /* "AUTOEXTEND_SIZE" */
%token <text> avgKeyword                                 57595 /* "AVG" */
%token <text> avgRowLengthKeyword                        57594 /* "AVG_ROW_LENGTH" */
%token <text> backupKeyword                              57596 /* "BACKUP" */
%token <text> beforeKeyword                              57793 /* "BEFORE" */
%token <text> beginKeyword                               57597 /* "BEGIN" */
%token <text> binlogKeyword                              57598 /* "BINLOG" */
%token <text> bitKeyword                                 57599 /* "BIT" */
%token <text> blockKeyword                               57600 /* "BLOCK" */
%token <text> boolKeyword                                57602 /* "BOOL" */
%token <text> booleanKeyword                             57601 /* "BOOLEAN" */
%token <text> btreeKeyword                               57603 /* "BTREE" */
%token <text> bucketsKeyword                             57794 /* "BUCKETS" */
%token <text> byteKeyword                                57605 /* "BYTE" */
%token <text> cacheKeyword                               57845 /* "CACHE" */
%token <text> cascadedKeyword                            57606 /* "CASCADED" */
%token <text> chainKeyword                               57607 /* "CHAIN" */
%token <text> channelKeyword                             57902 /* "CHANNEL" */
%token <text> charsetKeyword                             57608 /* "CHARSET" */
%token <text> checksumKeyword                            57609 /* "CHECKSUM" */
%token <text> cipherKeyword                              57610 /* "CIPHER" */
%token <text> cleanupKeyword                             57611 /* "CLEANUP" */
%token <text> clientKeyword                              57612 /* "CLIENT" */
%token <text> closeKeyword                               57814 /* "CLOSE" */
%token <text> coalesceKeyword                            57613 /* "COALESCE" */
%token <text> collationKeyword                           57614 /* "COLLATION" */
%token <text> columnsKeyword                             57615 /* "COLUMNS" */
%token <text> commentKeyword                             57616 /* "COMMENT" */
%token <text> commitKeyword                              57617 /* "COMMIT" */
%token <text> committedKeyword                           57618 /* "COMMITTED" */
%token <text> compactKeyword                             57619 /* "COMPACT" */
%token <text> completionKeyword                          57796 /* "COMPLETION" */
%token <text> compressedKeyword                          57620 /* "COMPRESSED" */
%token <text> compressionKeyword                         57621 /* "COMPRESSION" */
%token <text> concurrentKeyword                          57917 /* "CONCURRENT" */
%token <text> conditionKeyword                           57815 /* "CONDITION" */
%token <text> connectionKeyword                          57622 /* "CONNECTION" */
%token <text> consistentKeyword                          57623 /* "CONSISTENT" */
%token <text> containsKeyword                            57797 /* "CONTAINS" */
%token <text> contextKeyword                             57624 /* "CONTEXT" */
%token <text> continueKeyword                            57816 /* "CONTINUE" */
%token <text> cpuKeyword                                 57625 /* "CPU" */
%token <text> cubeKeyword                                57860 /* "CUBE" */
%token <text> currentKeyword                             57626 /* "CURRENT" */
%token <text> currentPosKeyword                          57993 /* "CURRENT_POS" */
%token <text> cursorKeyword                              57817 /* "CURSOR" */
%token <text> cycleKeyword                               57846 /* "CYCLE" */
%token <text> dataKeyword                                57628 /* "DATA" */
%token <text> datafileKeyword                            57862 /* "DATAFILE" */
%token <text> dateKeyword                                57629 /* "DATE" */
%token <text> datetimeKeyword                            57630 /* "DATETIME" */
%token <text> dayKeyword                                 57627 /* "DAY" */
%token <text> deallocateKeyword                          57631 /* "DEALLOCATE" */
%token <text> declareKeyword                             57818 /* "DECLARE" */
%token <text> defaultAuthKeyword                         57991 /* "DEFAULT_AUTH" */
%token <text> definerKeyword                             57632 /* "DEFINER" */
%token <text> delayKeyWriteKeyword                       57633 /* "DELAY_KEY_WRITE" */
%token <text> deterministicKeyword                       57798 /* "DETERMINISTIC" */
%token <text> directoryKeyword                           57903 /* "DIRECTORY" */
%token <text> disableKeyword                             57634 /* "DISABLE" */
%token <text> discardKeyword                             57883 /* "DISCARD" */
%token <text> doDomainIdsKeyword                         57976 /* "DO_DOMAIN_IDS" */
%token <text> doKeyword                                  57635 /* "DO" */
%token <text> dumpfileKeyword                            57890 /* "DUMPFILE" */
%token <text> duplicateKeyword                           57636 /* "DUPLICATE" */
%token <text> dynamicKeyword                             57637 /* "DYNAMIC" */
%token <text> eachKeyword                                57799 /* "EACH" */
%token <text> elseifKeyword                              57819 /* "ELSEIF" */
%token <text> emptyKeyword                               57901 /* "EMPTY" */
%token <text> enableKeyword                              57638 /* "ENABLE" */
%token <text> endKeyword                                 57639 /* "END" */
%token <text> endsKeyword                                57800 /* "ENDS" */
%token <text> engineKeyword                              57640 /* "ENGINE" */
%token <text> enginesKeyword                             57641 /* "ENGINES" */
%token <text> enumKeyword                                57642 /* "ENUM" */
%token <text> errorsKeyword                              57783 /* "ERRORS" */
%token <text> escapeKeyword                              57645 /* "ESCAPE" */
%token <text> eventKeyword                               57643 /* "EVENT" */
%token <text> eventsKeyword                              57644 /* "EVENTS" */
%token <text> everyKeyword                               57801 /* "EVERY" */
%token <text> exchangeKeyword                            57882 /* "EXCHANGE" */
%token <text> excludeKeyword                             57646 /* "EXCLUDE" */
%token <text> exclusiveKeyword                           57647 /* "EXCLUSIVE" */
%token <text> executeKeyword                             57648 /* "EXECUTE" */
%token <text> exitKeyword                                57820 /* "EXIT" */
%token <text> expireKeyword                              57649 /* "EXPIRE" */
%token <text> extendedKeyword                            57650 /* "EXTENDED" */
%token <text> extentSizeKeyword                          57866 /* "EXTENT_SIZE" */
%token <text> faultsKeyword                              57656 /* "FAULTS" */
%token <text> fetchKeyword                               57821 /* "FETCH" */
%token <text> fieldsKeyword                              57657 /* "FIELDS" */
%token <text> fileBlockSizeKeyword                       57865 /* "FILE_BLOCK_SIZE" */
%token <text> firstKeyword                               57658 /* "FIRST" */
%token <text> fixedKeyword                               57659 /* "FIXED" */
%token <text> flushKeyword                               57660 /* "FLUSH" */
%token <text> followingKeyword                           57661 /* "FOLLOWING" */
%token <text> followsKeyword                             57802 /* "FOLLOWS" */
%token <text> formatKeyword                              57662 /* "FORMAT" */
%token <text> foundKeyword                               57822 /* "FOUND" */
%token <text> fullKeyword                                57663 /* "FULL" */
%token <text> functionKeyword                            57664 /* "FUNCTION" */
%token <text> generateKeyword                            57997 /* "GENERATE" */
%token <text> geometryKeyword                            58000 /* "GEOMETRY" */
%token <text> geometrycollectionKeyword                  58007 /* "GEOMETRYCOLLECTION" */
%token <text> getMasterPublicKeyKeyword                  57958 /* "GET_MASTER_PUBLIC_KEY" */
%token <text> getSourcePublicKeyKeyword                  57959 /* "GET_SOURCE_PUBLIC_KEY" */
%token <text> globalKeyword                              57760 /* "GLOBAL" */
%token <text> grantsKeyword                              57665 /* "GRANTS" */
%token <text> gtidOnlyKeyword                            57973 /* "GTID_ONLY" */
%token <text> handlerKeyword                             57823 /* "HANDLER" */
%token <text> hashKeyword                                57666 /* "HASH" */
%token <text> hourKeyword                                57667 /* "HOUR" */
%token <text> identifiedKeyword                          57668 /* "IDENTIFIED" */
%token <text> ignoreDomainIdsKeyword                     57977 /* "IGNORE_DOMAIN_IDS" */
%token <text> ignoreServerIdsKeyword                     57975 /* "IGNORE_SERVER_IDS" */
%token <text> immediateKeyword                           57651 /* "IMMEDIATE" */
%token <text> importKeyword                              57884 /* "IMPORT" */
%token <text> incrementKeyword                           57843 /* "INCREMENT" */
%token <text> indexesKeyword                             57671 /* "INDEXES" */
%token <text> inet4Keyword                               57788 /* "INET4" */
%token <text> inet6Keyword                               57789 /* "INET6" */
%token <text> initialSizeKeyword                         57867 /* "INITIAL_SIZE" */
%token <text> invisibleKeyword                           57895 /* "INVISIBLE" */
%token <text> invokerKeyword                             57672 /* "INVOKER" */
%token <text> ioKeyword                                  57673 /* "IO" */
%token <text> ioThreadKeyword                            57904 /* "IO_THREAD" */
%token <text> ipcKeyword                                 57674 /* "IPC" */
%token <text> isolationKeyword                           57669 /* "ISOLATION" */
%token <text> issuerKeyword                              57670 /* "ISSUER" */
%token <text> iterateKeyword                             57824 /* "ITERATE" */
%token <text> jsonKeyword                                57675 /* "JSON" */
%token <text> keyBlockSizeKeyword                        57677 /* "KEY_BLOCK_SIZE" */
%token <text> languageKeyword                            57803 /* "LANGUAGE" */
%token <text> lastKeyword                                57679 /* "LAST" */
%token <text> leaveKeyword                               57825 /* "LEAVE" */
%token <text> leavesKeyword                              57905 /* "LEAVES" */
%token <text> lessKeyword                                57680 /* "LESS" */
%token <text> levelKeyword                               57681 /* "LEVEL" */
%token <text> linestringKeyword                          58002 /* "LINESTRING" */
%token <text> localKeyword                               57678 /* "LOCAL" */
%token <text> lockedKeyword                              57837 /* "LOCKED" */
%token <text> logKeyword                                 57792 /* "LOG" */
%token <text> logfileKeyword                             57873 /* "LOGFILE" */
%token <text> logsKeyword                                57791 /* "LOGS" */
%token <text> loopKeyword                                57826 /* "LOOP" */
%token <text> masterAutoPositionKeyword                  57966 /* "MASTER_AUTO_POSITION" */
%token <text> masterBindKeyword                          57920 /* "MASTER_BIND" */
%token <text> masterCompressionAlgorithmsKeyword         57962 /* "MASTER_COMPRESSION_ALGORITHMS" */
%token <text> masterConnectRetryKeyword                  57928 /* "MASTER_CONNECT_RETRY" */
%token <text> masterDelayKeyword                         57932 /* "MASTER_DELAY" */
%token <text> masterDemoteToReplicaKeyword               57980 /* "MASTER_DEMOTE_TO_REPLICA" */
%token <text> masterDemoteToSlaveKeyword                 57979 /* "MASTER_DEMOTE_TO_SLAVE" */
%token <text> masterGTIDPosKeyword                       57987 /* "MASTER_GTID_POS" */
%token <text> masterHeartbeatPeriodKeyword               57960 /* "MASTER_HEARTBEAT_PERIOD" */
%token <text> masterHostKeyword                          57918 /* "MASTER_HOST" */
%token <text> masterKeyword                              57682 /* "MASTER" */
%token <text> masterLogFileKeyword                       57981 /* "MASTER_LOG_FILE" */
%token <text> masterLogPosKeyword                        57983 /* "MASTER_LOG_POS" */
%token <text> masterPasswordKeyword                      57924 /* "MASTER_PASSWORD" */
%token <text> masterPortKeyword                          57926 /* "MASTER_PORT" */
%token <text> masterPublicKeyPathKeyword                 57956 /* "MASTER_PUBLIC_KEY_PATH" */
%token <text> masterRetryCountKeyword                    57930 /* "MASTER_RETRY_COUNT" */
%token <text> masterSSLCaKeyword                         57936 /* "MASTER_SSL_CA" */
%token <text> masterSSLCapathKeyword                     57938 /* "MASTER_SSL_CAPATH" */
%token <text> masterSSLCertKeyword                       57940 /* "MASTER_SSL_CERT" */
%token <text> masterSSLCipherKeyword                     57942 /* "MASTER_SSL_CIPHER" */
%token <text> masterSSLCrlKeyword                        57948 /* "MASTER_SSL_CRL" */
%token <text> masterSSLCrlpathKeyword                    57950 /* "MASTER_SSL_CRLPATH" */
%token <text> masterSSLKeyKeyword                        57944 /* "MASTER_SSL_KEY" */
%token <text> masterSSLKeyword                           57934 /* "MASTER_SSL" */
%token <text> masterSSLVerifyServerCertKeyword           57946 /* "MASTER_SSL_VERIFY_SERVER_CERT" */
%token <text> masterTLSCiphersuitesKeyword               57954 /* "MASTER_TLS_CIPHERSUITES" */
%token <text> masterTLSVersionKeyword                    57952 /* "MASTER_TLS_VERSION" */
%token <text> masterUseGTIDKeyword                       57978 /* "MASTER_USE_GTID" */
%token <text> masterUserKeyword                          57922 /* "MASTER_USER" */
%token <text> masterZstdCompressionLevelKeyword          57964 /* "MASTER_ZSTD_COMPRESSION_LEVEL" */
%token <text> maxConnectionsPerHourKeyword               57689 /* "MAX_CONNECTIONS_PER_HOUR" */
%token <text> maxQueriesPerHourKeyword                   57690 /* "MAX_QUERIES_PER_HOUR" */
%token <text> maxRowsKeyword                             57688 /* "MAX_ROWS" */
%token <text> maxSizeKeyword                             57869 /* "MAX_SIZE" */
%token <text> maxUpdatesPerHourKeyword                   57691 /* "MAX_UPDATES_PER_HOUR" */
%token <text> maxUserConnectionsKeyword                  57692 /* "MAX_USER_CONNECTIONS" */
%token <text> memberKeyword                              57906 /* "MEMBER" */
%token <text> memoryKeyword                              57693 /* "MEMORY" */
%token <text> mergeKeyword                               57694 /* "MERGE" */
%token <text> microsecondKeyword                         57683 /* "MICROSECOND" */
%token <text> migrateKeyword                             57856 /* "MIGRATE" */
%token <text> minRowsKeyword                             57695 /* "MIN_ROWS" */
%token <text> minuteKeyword                              57684 /* "MINUTE" */
%token <text> minvalueKeyword                            57844 /* "MINVALUE" */
%token <text> modeKeyword                                57685 /* "MODE" */
%token <text> modifiesKeyword                            57804 /* "MODIFIES" */
%token <text> modifyKeyword                              57686 /* "MODIFY" */
%token <text> monthKeyword                               57687 /* "MONTH" */
%token <text> multilinestringKeyword                     58005 /* "MULTILINESTRING" */
%token <text> multipointKeyword                          58004 /* "MULTIPOINT" */
%token <text> multipolygonKeyword                        58006 /* "MULTIPOLYGON" */
%token <text> namesKeyword                               57696 /* "NAMES" */
%token <text> nationalKeyword                            57697 /* "NATIONAL" */
%token <text> nestedKeyword                              57899 /* "NESTED" */
%token <text> networkNamespaceKeyword                    57974 /* "NETWORK_NAMESPACE" */
%token <text> neverKeyword                               57698 /* "NEVER" */
%token <text> nextKeyword                                57907 /* "NEXT" */
%token <text> noKeyword                                  57699 /* "NO" */
%token <text> nocacheKeyword                             57850 /* "NOCACHE" */
%token <text> nocycleKeyword                             57849 /* "NOCYCLE" */
%token <text> nodegroupKeyword                           57870 /* "NODEGROUP" */
%token <text> nomaxvalueKeyword                          57847 /* "NOMAXVALUE" */
%token <text> nominvalueKeyword                          57848 /* "NOMINVALUE" */
%token <text> noneKeyword                                57700 /* "NONE" */
%token <text> nowaitKeyword                              57835 /* "NOWAIT" */
%token <text> nullsKeyword                               57701 /* "NULLS" */
%token <text> objectKeyword                              57915 /* "OBJECT" */
%token <text> ofKeyword                                  57805 /* "OF" */
%token <text> offKeyword                                 57998 /* "OFF" */
%token <text> offsetKeyword                              57702 /* "OFFSET" */
%token <text> oneKeyword                                 57858 /* "ONE" */
%token <text> onlyKeyword                                57703 /* "ONLY" */
%token <text> openKeyword                                57753 /* "OPEN" */
%token <text> optimizeKeyword                            57892 /* "OPTIMIZE" */
%token <text> optionsKeyword                             57864 /* "OPTIONS" */
%token <text> ordinalityKeyword                          57900 /* "ORDINALITY" */
%token <text> othersKeyword                              57704 /* "OTHERS" */
%token <text> outfileKeyword                             57889 /* "OUTFILE" */
%token <text> pageKeyword                                57705 /* "PAGE" */
%token <text> partitioningKeyword                        57888 /* "PARTITIONING" */
%token <text> partitionsKeyword                          57707 /* "PARTITIONS" */
%token <text> passwordKeyword                            57706 /* "PASSWORD" */
%token <text> pathKeyword                                57898 /* "PATH" */
%token <text> periodKeyword                              57708 /* "PERIOD" */
%token <text> persistKeyword                             57652 /* "PERSIST" */
%token <text> persistOnlyKeyword                         57653 /* "PERSIST_ONLY" */
%token <text> persistentKeyword                          57654 /* "PERSISTENT" */
%token <text> phaseKeyword                               57859 /* "PHASE" */
%token <text> pluginDirKeyword                           57992 /* "PLUGIN_DIR" */
%token <text> pluginKeyword                              57908 /* "PLUGIN" */
%token <text> pluginsKeyword                             57710 /* "PLUGINS" */
%token <text> pointKeyword                               58001 /* "POINT" */
%token <text> polygonKeyword                             58003 /* "POLYGON" */
%token <text> precedesKeyword                            57806 /* "PRECEDES" */
%token <text> precedingKeyword                           57711 /* "PRECEDING" */
%token <text> prepareKeyword                             57712 /* "PREPARE" */
%token <text> preserveKeyword                            57807 /* "PRESERVE" */
%token <text> prevKeyword                                57909 /* "PREV" */
%token <text> privilegeChecksUserKeyword                 57972 /* "PRIVILEGE_CHECKS_USER" */
%token <text> privilegesKeyword                          57713 /* "PRIVILEGES" */
%token <text> processKeyword                             57714 /* "PROCESS" */
%token <text> processlistKeyword                         57715 /* "PROCESSLIST" */
%token <text> profileKeyword                             57716 /* "PROFILE" */
%token <text> profilesKeyword                            57717 /* "PROFILES" */
%token <text> purgeKeyword                               57790 /* "PURGE" */
%token <text> quarterKeyword                             57718 /* "QUARTER" */
%token <text> queriesKeyword                             57720 /* "QUERIES" */
%token <text> queryKeyword                               57719 /* "QUERY" */
%token <text> quickKeyword                               57721 /* "QUICK" */
%token <text> readsKeyword                               57808 /* "READS" */
%token <text> recoverKeyword                             57722 /* "RECOVER" */
%token <text> redoBufferSizeKeyword                      57876 /* "REDO_BUFFER_SIZE" */
%token <text> redundantKeyword                           57723 /* "REDUNDANT" */
%token <text> relayLogFileKeyword                        57985 /* "RELAY_LOG_FILE" */
%token <text> relayLogPosKeyword                         57986 /* "RELAY_LOG_POS" */
%token <text> releaseKeyword                             57840 /* "RELEASE" */
%token <text> reloadKeyword                              57724 /* "RELOAD" */
%token <text> removeKeyword                              57887 /* "REMOVE" */
%token <text> reorganizeKeyword                          57881 /* "REORGANIZE" */
%token <text> repairKeyword                              57891 /* "REPAIR" */
%token <text> repeatableKeyword                          57725 /* "REPEATABLE" */
%token <text> replicaPosKeyword                          57995 /* "REPLICA_POS" */
%token <text> replicasKeyword                            57910 /* "REPLICAS" */
%token <text> replicationKeyword                         57727 /* "REPLICATION" */
%token <text> requireRowFormatKeyword                    57969 /* "REQUIRE_ROW_FORMAT" */
%token <text> requireTablePrimaryKeyCheckKeyword         57970 /* "REQUIRE_TABLE_PRIMARY_KEY_CHECK" */
%token <text> resignalKeyword                            57827 /* "RESIGNAL" */
%token <text> resourceKeyword                            57872 /* "RESOURCE" */
%token <text> respectKeyword                             57726 /* "RESPECT" */
%token <text> resumeKeyword                              57855 /* "RESUME" */
%token <text> returnKeyword                              57810 /* "RETURN" */
%token <text> returnsKeyword                             57809 /* "RETURNS" */
%token <text> reverseKeyword                             57728 /* "REVERSE" */
%token <text> roleKeyword                                57729 /* "ROLE" */
%token <text> rollbackKeyword                            57730 /* "ROLLBACK" */
%token <text> rollupKeyword                              57838 /* "ROLLUP" */
%token <text> routineKeyword                             57731 /* "ROUTINE" */
%token <text> rowCountKeyword                            57732 /* "ROW_COUNT" */
%token <text> rowFormatKeyword                           57733 /* "ROW_FORMAT" */
%token <text> rtreeKeyword                               57604 /* "RTREE" */
%token <text> savepointKeyword                           57841 /* "SAVEPOINT" */
%token <text> scalarKeyword                              57916 /* "SCALAR" */
%token <text> scheduleKeyword                            57811 /* "SCHEDULE" */
%token <text> secondKeyword                              57734 /* "SECOND" */
%token <text> securityKeyword                            57735 /* "SECURITY" */
%token <text> separatorKeyword                           57736 /* "SEPARATOR" */
%token <text> sequenceKeyword                            57842 /* "SEQUENCE" */
%token <text> serialKeyword                              57676 /* "SERIAL" */
%token <text> serializableKeyword                        57737 /* "SERIALIZABLE" */
%token <text> serverKeyword                              57861 /* "SERVER" */
%token <text> sessionKeyword                             57738 /* "SESSION" */
%token <text> shareKeyword                               57739 /* "SHARE" */
%token <text> sharedKeyword                              57740 /* "SHARED" */
%token <text> signalKeyword                              57828 /* "SIGNAL" */
%token <text> signedKeyword                              57741 /* "SIGNED" */
%token <text> skipKeyword                                57836 /* "SKIP" */
%token <text> slaveKeyword                               57742 /* "SLAVE" */
%token <text> slavePosKeyword                            57994 /* "SLAVE_POS" */
%token <text> slavesKeyword                              57911 /* "SLAVES" */
%token <text> slowKeyword                                57743 /* "SLOW" */
%token <text> snapshotKeyword                            57744 /* "SNAPSHOT" */
%token <text> someKeyword                                57759 /* "SOME" */
%token <text> sonameKeyword                              57852 /* "SONAME" */
%token <text> sourceAutoPositionKeyword                  57967 /* "SOURCE_AUTO_POSITION" */
%token <text> sourceBindKeyword                          57921 /* "SOURCE_BIND" */
%token <text> sourceCompressionAlgorithmsKeyword         57963 /* "SOURCE_COMPRESSION_ALGORITHMS" */
%token <text> sourceConnectRetryKeyword                  57929 /* "SOURCE_CONNECT_RETRY" */
%token <text> sourceConnectionAutoFailoverKeyword        57968 /* "SOURCE_CONNECTION_AUTO_FAILOVER" */
%token <text> sourceDelayKeyword                         57933 /* "SOURCE_DELAY" */
%token <text> sourceHeartbeatPeriodKeyword               57961 /* "SOURCE_HEARTBEAT_PERIOD" */
%token <text> sourceHostKeyword                          57919 /* "SOURCE_HOST" */
%token <text> sourceKeyword                              57754 /* "SOURCE" */
%token <text> sourceLogFileKeyword                       57982 /* "SOURCE_LOG_FILE" */
%token <text> sourceLogPosKeyword                        57984 /* "SOURCE_LOG_POS" */
%token <text> sourcePasswordKeyword                      57925 /* "SOURCE_PASSWORD" */
%token <text> sourcePortKeyword                          57927 /* "SOURCE_PORT" */
%token <text> sourcePublicKeyPathKeyword                 57957 /* "SOURCE_PUBLIC_KEY_PATH" */
%token <text> sourceRetryCountKeyword                    57931 /* "SOURCE_RETRY_COUNT" */
%token <text> sourceSSLCaKeyword                         57937 /* "SOURCE_SSL_CA" */
%token <text> sourceSSLCapathKeyword                     57939 /* "SOURCE_SSL_CAPATH" */
%token <text> sourceSSLCertKeyword                       57941 /* "SOURCE_SSL_CERT" */
%token <text> sourceSSLCipherKeyword                     57943 /* "SOURCE_SSL_CIPHER" */
%token <text> sourceSSLCrlKeyword                        57949 /* "SOURCE_SSL_CRL" */
%token <text> sourceSSLCrlpathKeyword                    57951 /* "SOURCE_SSL_CRLPATH" */
%token <text> sourceSSLKeyKeyword                        57945 /* "SOURCE_SSL_KEY" */
%token <text> sourceSSLKeyword                           57935 /* "SOURCE_SSL" */
%token <text> sourceSSLVerifyServerCertKeyword           57947 /* "SOURCE_SSL_VERIFY_SERVER_CERT" */
%token <text> sourceTLSCiphersuitesKeyword               57955 /* "SOURCE_TLS_CIPHERSUITES" */
%token <text> sourceTLSVersionKeyword                    57953 /* "SOURCE_TLS_VERSION" */
%token <text> sourceUserKeyword                          57923 /* "SOURCE_USER" */
%token <text> sourceZstdCompressionLevelKeyword          57965 /* "SOURCE_ZSTD_COMPRESSION_LEVEL" */
%token <text> sqlAfterGtidsKeyword                       57989 /* "SQL_AFTER_GTIDS" */
%token <text> sqlAfterMtsGapsKeyword                     57990 /* "SQL_AFTER_MTS_GAPS" */
%token <text> sqlBeforeGtidsKeyword                      57988 /* "SQL_BEFORE_GTIDS" */
%token <text> sqlBufferResultKeyword                     57745 /* "SQL_BUFFER_RESULT" */
%token <text> sqlCacheKeyword                            57746 /* "SQL_CACHE" */
%token <text> sqlNoCacheKeyword                          57747 /* "SQL_NO_CACHE" */
%token <text> sqlStateKeyword                            57830 /* "SQLSTATE" */
%token <text> sqlThreadKeyword                           57912 /* "SQL_THREAD" */
%token <text> sqlexceptionKeyword                        57829 /* "SQLEXCEPTION" */
%token <text> sqlwarningKeyword                          57831 /* "SQLWARNING" */
%token <text> sridKeyword                                58008 /* "SRID" */
%token <text> startKeyword                               57748 /* "START" */
%token <text> startsKeyword                              57812 /* "STARTS" */
%token <text> statementKeyword                           57655 /* "STATEMENT" */
%token <text> statsPersistentKeyword                     57749 /* "STATS_PERSISTENT" */
%token <text> statusKeyword                              57750 /* "STATUS" */
%token <text> streamKeyword                              57996 /* "STREAM" */
%token <text> stringKeyword                              57853 /* "STRING" */
%token <text> subjectKeyword                             57755 /* "SUBJECT" */
%token <text> subpartitionKeyword                        57756 /* "SUBPARTITION" */
%token <text> subpartitionsKeyword                       57757 /* "SUBPARTITIONS" */
%token <text> superKeyword                               57758 /* "SUPER" */
%token <text> suspendKeyword                             57857 /* "SUSPEND" */
%token <text> swapsKeyword                               57751 /* "SWAPS" */
%token <text> switchesKeyword                            57752 /* "SWITCHES" */
%token <text> systemKeyword                              57880 /* "SYSTEM" */
%token <text> tablesKeyword                              57761 /* "TABLES" */
%token <text> tablespaceKeyword                          57762 /* "TABLESPACE" */
%token <text> temporaryKeyword                           57763 /* "TEMPORARY" */
%token <text> temptableKeyword                           57764 /* "TEMPTABLE" */
%token <text> textKeyword                                57765 /* "TEXT" */
%token <text> thanKeyword                                57766 /* "THAN" */
%token <text> threadPriorityKeyword                      57877 /* "THREAD_PRIORITY" */
%token <text> tiesKeyword                                57768 /* "TIES" */
%token <text> timeKeyword                                57767 /* "TIME" */
%token <text> timestampKeyword                           57769 /* "TIMESTAMP" */
%token <text> traditionalKeyword                         57896 /* "TRADITIONAL" */
%token <text> transactionKeyword                         57770 /* "TRANSACTION" */
%token <text> treeKeyword                                57897 /* "TREE" */
%token <text> triggersKeyword                            57771 /* "TRIGGERS" */
%token <text> truncateKeyword                            57772 /* "TRUNCATE" */
%token <text> typeKeyword                                57879 /* "TYPE" */
%token <text> unboundedKeyword                           57773 /* "UNBOUNDED" */
%token <text> uncommittedKeyword                         57774 /* "UNCOMMITTED" */
%token <text> undefinedKeyword                           57777 /* "UNDEFINED" */
%token <text> undoBufferSizeKeyword                      57875 /* "UNDO_BUFFER_SIZE" */
%token <text> undoKeyword                                57832 /* "UNDO" */
%token <text> undofileKeyword                            57878 /* "UNDOFILE" */
%token <text> unknownKeyword                             57775 /* "UNKNOWN" */
%token <text> untilKeyword                               57833 /* "UNTIL" */
%token <text> upgradeKeyword                             57893 /* "UPGRADE" */
%token <text> userKeyword                                57776 /* "USER" */
%token <text> uuidKeyword                                57787 /* "UUID" */
%token <text> validationKeyword                          57885 /* "VALIDATION" */
%token <text> valueKeyword                               57778 /* "VALUE" */
%token <text> variablesKeyword                           57779 /* "VARIABLES" */
%token <text> vcpuKeyword                                57874 /* "VCPU" */
%token <text> viewKeyword                                57780 /* "VIEW" */
%token <text> visibleKeyword                             57894 /* "VISIBLE" */
%token <text> waitKeyword                                57871 /* "WAIT" */
%token <text> warningsKeyword                            57781 /* "WARNINGS" */
%token <text> weekKeyword                                57784 /* "WEEK" */
%token <text> whileKeyword                               57834 /* "WHILE" */
%token <text> withinKeyword                              57782 /* "WITHIN" */
%token <text> withoutKeyword                             57886 /* "WITHOUT" */
%token <text> workKeyword                                57839 /* "WORK" */
%token <text> wrapperKeyword                             57863 /* "WRAPPER" */
%token <text> x509Keyword                                57785 /* "X509" */
%token <text> xaKeyword                                  57854 /* "XA" */
%token <text> xmlKeyword                                 57913 /* "XML" */
%token <text> yearKeyword                                57786 /* "YEAR" */
%token <text> zoneKeyword                                58009 /* "ZONE" */

// Nonreserved: NotKeywordToken identifier permission
%token <text> adddateKeyword                             58010 /* "ADDDATE" */
%token <text> bitAndKeyword                              58011 /* "BIT_AND" */
%token <text> bitOrKeyword                               58012 /* "BIT_OR" */
%token <text> bitXorKeyword                              58013 /* "BIT_XOR" */
%token <text> castKeyword                                58014 /* "CAST" */
%token <text> copyKeyword                                58015 /* "COPY" */
%token <text> countKeyword                               58016 /* "COUNT" */
%token <text> curtimeKeyword                             58017 /* "CURTIME" */
%token <text> dateAddKeyword                             58018 /* "DATE_ADD" */
%token <text> dateSubKeyword                             58019 /* "DATE_SUB" */
%token <text> extractKeyword                             58020 /* "EXTRACT" */
%token <text> getFormatKeyword                           58021 /* "GET_FORMAT" */
%token <text> groupConcatKeyword                         58022 /* "GROUP_CONCAT" */
%token <text> inplaceKeyword                             58024 /* "INPLACE" */
%token <text> instantKeyword                             58025 /* "INSTANT" */
%token <text> internalKeyword                            58026 /* "INTERNAL" */
%token <text> maxExecutionTimeKeyword                    58029 /* "MAX_EXECUTION_TIME" */
%token <text> maxKeyword                                 58028 /* "MAX" */
%token <text> minKeyword                                 58027 /* "MIN" */
%token <text> nextRowIdKeyword                           58023 /* "NEXT_ROW_ID" */
%token <text> nowKeyword                                 58030 /* "NOW" */
%token <text> positionKeyword                            58031 /* "POSITION" */
%token <text> recentKeyword                              58032 /* "RECENT" */
%token <text> stdKeyword                                 58033 /* "STD" */
%token <text> stddevKeyword                              58034 /* "STDDEV" */
%token <text> stddevPopKeyword                           58035 /* "STDDEV_POP" */
%token <text> stddevSampKeyword                          58036 /* "STDDEV_SAMP" */
%token <text> subdateKeyword                             58037 /* "SUBDATE" */
%token <text> substringKeyword                           58039 /* "SUBSTRING" */
%token <text> sumKeyword                                 58038 /* "SUM" */
%token <text> timestampaddKeyword                        58040 /* "TIMESTAMPADD" */
%token <text> timestampdiffKeyword                       58041 /* "TIMESTAMPDIFF" */
%token <text> tokudbDefaultKeyword                       58042 /* "TOKUDB_DEFAULT" */
%token <text> tokudbFastKeyword                          58043 /* "TOKUDB_FAST" */
%token <text> tokudbLzmaKeyword                          58044 /* "TOKUDB_LZMA" */
%token <text> tokudbQuicklzKeyword                       58045 /* "TOKUDB_QUICKLZ" */
%token <text> tokudbSmallKeyword                         58047 /* "TOKUDB_SMALL" */
%token <text> tokudbSnappyKeyword                        58046 /* "TOKUDB_SNAPPY" */
%token <text> tokudbUncompressedKeyword                  58048 /* "TOKUDB_UNCOMPRESSED" */
%token <text> tokudbZlibKeyword                          58049 /* "TOKUDB_ZLIB" */
%token <text> topKeyword                                 58050 /* "TOP" */
%token <text> trimKeyword                                58051 /* "TRIM" */
%token <text> varPopKeyword                              58053 /* "VAR_POP" */
%token <text> varSampKeyword                             58054 /* "VAR_SAMP" */
%token <text> varianceKeyword                            58052 /* "VARIANCE" */
%token <text> weightStringKeyword                        58055 /* "WEIGHT_STRING" */

// Nonreserved: Contextual builtin functions
%token <text> addDateFunction                            58056
%token <text> bitAndFunction                             58057
%token <text> bitOrFunction                              58058
%token <text> bitXorFunction                             58059
%token <text> castFunction                               58060
%token <text> countFunction                              58061
%token <text> currentDateFunction                        58062
%token <text> currentTimeFunction                        58063
%token <text> dateAddFunction                            58064
%token <text> dateSubFunction                            58065
%token <text> extractFunction                            58066
%token <text> groupConcatFunction                        58067
%token <text> jsonArrayAggregateFunction                 58068
%token <text> maxFunction                                58069
%token <text> minFunction                                58070
%token <text> nowFunction                                58071
%token <text> populationStandardDeviationFunction        58077
%token <text> populationVarianceFunction                 58081
%token <text> positionFunction                           58072
%token <text> sampleStandardDeviationFunction            58078
%token <text> sampleVarianceFunction                     58082
%token <text> substringFunction                          58074
%token <text> subtractDateFunction                       58073
%token <text> sumFunction                                58075
%token <text> sysDateFunction                            58076
%token <text> trimFunction                               58079
%token <text> userFunction                               58080

// Virtual Tokens

// Virtual: Lookahead
%token ignoreNullsToken                           58104
%token respectNullsToken                          58103

// Virtual: Lexer Sentinel
%token <text> hintBeginToken                             57352 /* "hintBegin is a virtual token for optimizer hint grammar" */
%token <text> hintEndToken                               57353 /* "hintEnd is a virtual token for optimizer hint grammar" */
%token <text> invalidToken                               57351 /* "a special token never used by parser, used by lexer to indicate error" */

// Virtual: Precedence Marker
%token aboveCommaPrecedence                       58120
%token belowCharsetPrecedence                     58112
%token belowCommaPrecedence                       58119
%token belowCreateTableSelectPrecedence           58110
%token belowEqualPrecedence                       58117
%token belowInsertValuesPrecedence                58108
%token belowKeyPrecedence                         58113
%token belowOnPrecedence                          58116
%token belowSetPrecedence                         58107
%token belowStringLiteralPrecedence               58106
%token belowWithinPrecedence                      58121
%token conditionlessJoinPrecedence                58114
%token createTableSelectPrecedence                58111
%token emptyPrecedence                            58105
%token insertValuesPrecedence                     58109
%token unaryMinusPrecedence                       58118

// Precedence and associativity (lowest first)

// Precedence and associativity
// Lower precedence comes first; this order is semantic.
%left      emptyPrecedence
%left      intoKeyword
%left      withKeyword
%left      connectionKeyword queryKeyword
%left      valueKeyword arrayKeyword objectKeyword scalarKeyword withoutKeyword
%left      sqlBufferResultKeyword
%left      sqlBigResultKeyword
%left      sqlSmallResultKeyword
%left      sqlCacheKeyword sqlNoCacheKeyword
%left      belowStringLiteralPrecedence
%left      stringLiteralToken
%left      belowSetPrecedence
%left      setKeyword
%left      belowInsertValuesPrecedence
%left      insertValuesPrecedence
%left      belowCreateTableSelectPrecedence
%left      createTableSelectPrecedence
%left      belowCharsetPrecedence
%left      charsetKeyword
%left      belowKeyPrecedence
%left      keyKeyword
%left      conditionlessJoinPrecedence
%left      joinKeyword straightJoinKeyword innerKeyword crossKeyword leftKeyword rightKeyword fullKeyword naturalKeyword
%left      belowOnPrecedence
%left      onKeyword usingKeyword
%right     assignmentToken
%left      concatenationToken orKeyword logicalOrToken
%left      xorKeyword
%left      logicalAndToken andKeyword
%left      betweenKeyword
%left      memberKeyword soundsKeyword
%left      belowEqualPrecedence
%left      equalToken greaterEqualToken lessEqualToken notEqualToken notEqualAngleToken nullSafeEqualToken '>' '<' isKeyword inKeyword regexpKeyword rlikeKeyword
%left      likeKeyword
%left      '|'
%left      '&'
%left      shiftRightToken shiftLeftToken
%left      '-' '+'
%left      '*' '/' '%' divKeyword modKeyword
%left      '^'
%left      '~' unaryMinusPrecedence
%right     notKeyword highPrecedenceNotToken
%right     collateKeyword
%left      intervalKeyword
%left      '(' ')'
%left      quickKeyword
%left      escapeKeyword
%left      belowCommaPrecedence
%left      ','
%left      aboveCommaPrecedence
%left      belowWithinPrecedence
%left      withinKeyword

// Semantic type: text
%type <text> CharsetName
%type <text> CharsetOrCharacterSet
%type <text> CurrentTimeFunctionName
%type <text> CurrentTimeKeyword
%type <text> DatabaseKeyword
%type <text> DeallocateKeyword
%type <text> DiagnosticsConditionItemName
%type <text> DistinctKeyword
%type <text> ExplainFormat
%type <text> ExplainKeyword
%type <text> FieldAsName
%type <text> FieldsOrColumns
%type <text> FromOrIn
%type <text> FunctionNameConflict
%type <text> FunctionNameDateArith
%type <text> FunctionNameDateArithMultiForms
%type <text> FunctionNameDatetimePrecision
%type <text> FunctionNameIdentifier
%type <text> FunctionNameWithOptionalParens
%type <text> GetFormatSelector
%type <text> Identifier
%type <text> InnerJoinOperator
%type <text> IsolationLevel
%type <text> KeyOrIndex
%type <text> LoadIndexName
%type <text> LockType
%type <text> LogAnd
%type <text> LogOr
%type <text> NotKeywordToken
%type <text> OptAs
%type <text> OptColumnKeyword
%type <text> OptConstraintKeyword
%type <text> OptDefault
%type <text> OptExistingWindowName
%type <text> OptFieldAsName
%type <text> OptFileCharsetClause
%type <text> OptHandlerAlias
%type <text> OptIndexName
%type <text> OptIntegerKeyword
%type <text> OptInto
%type <text> OptIsJSONType
%type <text> OptIsJSONUniqueKeys
%type <text> OptLinear
%type <text> OptLoadXMLPriority
%type <text> OptOuter
%type <text> OptPrimary
%type <text> OptShowDatabaseName
%type <text> OptSpLabelPrefix
%type <text> OptSpLabelSuffix
%type <text> OptTable
%type <text> OptTypeCharsetClause
%type <text> RegexpKeyword
%type <text> ReplicaThread
%type <text> ReplicationBooleanOptionName
%type <text> ReplicationIDListOptionName
%type <text> ReplicationLogFileOptionName
%type <text> ReplicationMariaBooleanDefaultOptionName
%type <text> ReplicationMariaBooleanOptionName
%type <text> ReplicationNumericDefaultOptionName
%type <text> ReplicationNumericOptionName
%type <text> ReplicationStrictBinaryOptionName
%type <text> ReplicationStringDefaultOptionName
%type <text> ReplicationStringOptionName
%type <text> ReplicationTLSCipherSuitesOptionName
%type <text> ResourceGroupType
%type <text> ServerOptionName
%type <text> ShowIndexKeyword
%type <text> SpLabelName
%type <text> SpVarName
%type <text> SpatialFunctionName
%type <text> TableKeyword
%type <text> TimeUnit
%type <text> TimestampUnit
%type <text> UnreservedKeyword
%type <text> ValuesKeyword
%type <text> Varchar
%type <text> WindowFuncAliasName
%type <text> WindowName

// Semantic type: expr
%type <expr> AggregateExpr
%type <expr> BitExpr
%type <expr> BooleanPrimaryExpr
%type <expr> ColumnRef
%type <expr> CurrentTimeFunction
%type <expr> DefaultValueExpr
%type <expr> DiagnosticsConditionNumber
%type <expr> Expr
%type <expr> ExprOrDefault
%type <expr> FunctionCallGeneric
%type <expr> FunctionCallKeyword
%type <expr> FunctionCallNonKeyword
%type <expr> Literal
%type <expr> MaxValueOrExpression
%type <expr> OptExpr
%type <expr> PredicateExpr
%type <expr> ReplicationAssignGTIDValue
%type <expr> ReplicationBinaryValue
%type <expr> ReplicationBoolOrDefaultValue
%type <expr> ReplicationBoolValue
%type <expr> ReplicationHexNumber
%type <expr> ReplicationNumber
%type <expr> ReplicationNumberOrDefaultValue
%type <expr> ReplicationPrimaryKeyCheckValue
%type <expr> ReplicationPrivilegeValue
%type <expr> ReplicationStrictBinaryValue
%type <expr> ReplicationStringOrDefaultValue
%type <expr> ReplicationStringOrNullValue
%type <expr> ReplicationUnsignedNumber
%type <expr> ReplicationUnsignedOrDefaultValue
%type <expr> ReplicationUnsignedValue
%type <expr> ReplicationUseGTIDValue
%type <expr> SequenceBoundValue
%type <expr> SequenceSignedInt
%type <expr> SequenceStartValue
%type <expr> SetExpr
%type <expr> SignedLiteral
%type <expr> SimpleExpr
%type <expr> SubSelect
%type <expr> SystemVariable
%type <expr> UserVariable
%type <expr> Variable
%type <expr> WeightStringParam

// Semantic type: exprList
%type <exprList> ExprList
%type <exprList> MaxValueOrExpressionList
%type <exprList> OptExprList

// Semantic type: selectItemList
%type <selectItemList> FieldList

// Semantic type: stmtList
%type <stmtList> Start
%type <stmtList> StatementList

// Semantic type: node
%type <node> AlterEventClause
%type <node> AlterTableSpec
%type <node> Assignment
%type <node> BlobType
%type <node> CTEBody
%type <node> CacheIndexName
%type <node> CacheIndexTable
%type <node> CastDatetimeType
%type <node> CastType
%type <node> ColumnDef
%type <node> ColumnOption
%type <node> ColumnSetValue
%type <node> CommonTableExpr
%type <node> ComponentSetValue
%type <node> Constraint
%type <node> ConstraintElem
%type <node> DateAndTimeType
%type <node> DiagnosticsConditionItem
%type <node> DiagnosticsInfo
%type <node> DiagnosticsStatementItem
%type <node> DiagnosticsTarget
%type <node> EscapedTableRef
%type <node> FlushOption
%type <node> GroupByClause
%type <node> IndexColName
%type <node> IndexKeyPart
%type <node> IndexOption
%type <node> InsertValues
%type <node> JSONTableBehavior
%type <node> JSONTableColumn
%type <node> JSONTableExpr
%type <node> JSONTableNestedPath
%type <node> JSONTableOnEmpty
%type <node> JSONTableOnError
%type <node> JoinTable
%type <node> LikeTableWithOrWithoutParen
%type <node> LimitOption
%type <node> LoadDataSetItem
%type <node> LoadIndexTable
%type <node> LogfileGroupOption
%type <node> NumLiteral
%type <node> NumericType
%type <node> OptAlterEventClauses
%type <node> OptAnalyzePersistent
%type <node> OptColumnPosition
%type <node> OptElse
%type <node> OptEventDo
%type <node> OptEventEnds
%type <node> OptEventStarts
%type <node> OptFuncDatetimePrec
%type <node> OptGroupByClause
%type <node> OptGroupConcatSeparator
%type <node> OptHandlerLimit
%type <node> OptHandlerWhere
%type <node> OptHavingClause
%type <node> OptIndexOptions
%type <node> OptLeadLagDefault
%type <node> OptLikeEscape
%type <node> OptLimitClause
%type <node> OptLoadXMLIgnoreLines
%type <node> OptOnDelete
%type <node> OptOnUpdate
%type <node> OptOrderByClause
%type <node> OptOverClause
%type <node> OptPartition
%type <node> OptQueryLimitClause
%type <node> OptReferentialActions
%type <node> OptSelectInto
%type <node> OptShowLikeOrWhere
%type <node> OptSpDeclareDefault
%type <node> OptSubPartition
%type <node> OptTableAsName
%type <node> OptWeightStringAs
%type <node> OptWeightStringLevel
%type <node> OptWhereClause
%type <node> OptWindowFrameClause
%type <node> OptWindowFrameExclusion
%type <node> OptWindowOrderByClause
%type <node> OptWindowPartitionClause
%type <node> OrderByClause
%type <node> OverClause
%type <node> PartDefOption
%type <node> PartitionByClause
%type <node> PartitionDefinition
%type <node> PrivElem
%type <node> PrivLevel
%type <node> ProcedureAnalyseClause
%type <node> ReferDef
%type <node> RenameUserPair
%type <node> ReplicationFileOption
%type <node> ReplicationOption
%type <node> ResetOption
%type <node> ResourceGroupVCPU
%type <node> RoutineName
%type <node> SelectIntoClause
%type <node> SelectIntoOutfileOptions
%type <node> SelectStmtBasic
%type <node> SelectStmtFromDualTable
%type <node> SelectStmtFromTable
%type <node> SelectStmtWithoutFrom
%type <node> SequenceOption
%type <node> ServerOption
%type <node> SetDefaultRoleOption
%type <node> SetOpLimit
%type <node> SetRoleOption
%type <node> ShowTableTarget
%type <node> ShowTargetFilterable
%type <node> SpLocalName
%type <node> SpName
%type <node> SpRowField
%type <node> SpWhenClause
%type <node> SpatialType
%type <node> StatementAssignment
%type <node> StringType
%type <node> TableAsName
%type <node> TableElement
%type <node> TableFactor
%type <node> TableLock
%type <node> TableLockList
%type <node> TableName
%type <node> TableOptimizerHint
%type <node> TableOption
%type <node> TableRef
%type <node> TableRefs
%type <node> TableRefsClause
%type <node> TableToTable
%type <node> TablespaceOption
%type <node> TextType
%type <node> Type
%type <node> UDFReturnType
%type <node> ValuesRow
%type <node> ValuesSetOpGroup
%type <node> ValuesSetOpOperand
%type <node> VariableAssignment
%type <node> ViewName
%type <node> WhenClause
%type <node> WhereClause
%type <node> WindowDefinition
%type <node> WindowFrameBound
%type <node> WindowFrameStart
%type <node> WindowFuncCall
%type <node> WindowNameOrSpec
%type <node> WindowSpec
%type <node> WindowSpecDetails
%type <node> WithClause
%type <node> WithinGroupOrderBy

// Semantic type: stmt
%type <stmt> AlterDatabaseStmt
%type <stmt> AlterEventStmt
%type <stmt> AlterFunctionStmt
%type <stmt> AlterLogfileGroupStmt
%type <stmt> AlterProcedureStmt
%type <stmt> AlterResourceGroupStmt
%type <stmt> AlterServerStmt
%type <stmt> AlterTableStmt
%type <stmt> AlterTablespaceStmt
%type <stmt> AlterUserStmt
%type <stmt> AlterViewStmt
%type <stmt> AnalyzeTableStmt
%type <stmt> BackupStmt
%type <stmt> BeginTransactionStmt
%type <stmt> BinlogStmt
%type <stmt> CacheIndexStmt
%type <stmt> CallStmt
%type <stmt> ChangeMasterStmt
%type <stmt> CheckTableStmt
%type <stmt> ChecksumTableStmt
%type <stmt> CloneStmt
%type <stmt> CommitStmt
%type <stmt> CreateDatabaseStmt
%type <stmt> CreateEventStmt
%type <stmt> CreateFunctionStmt
%type <stmt> CreateIndexStmt
%type <stmt> CreateLogfileGroupStmt
%type <stmt> CreateProcedureStmt
%type <stmt> CreateResourceGroupStmt
%type <stmt> CreateRoleStmt
%type <stmt> CreateSequenceStmt
%type <stmt> CreateServerStmt
%type <stmt> CreateTableStmt
%type <stmt> CreateTablespaceStmt
%type <stmt> CreateTriggerStmt
%type <stmt> CreateUserStmt
%type <stmt> CreateViewStmt
%type <stmt> DeallocateStmt
%type <stmt> DeleteStmt
%type <stmt> DoStmt
%type <stmt> DropDatabaseStmt
%type <stmt> DropEventStmt
%type <stmt> DropFunctionStmt
%type <stmt> DropIndexStmt
%type <stmt> DropLogfileGroupStmt
%type <stmt> DropProcedureStmt
%type <stmt> DropResourceGroupStmt
%type <stmt> DropRoleStmt
%type <stmt> DropSequenceStmt
%type <stmt> DropServerStmt
%type <stmt> DropTableStmt
%type <stmt> DropTablespaceStmt
%type <stmt> DropTriggerStmt
%type <stmt> DropUserStmt
%type <stmt> DropViewStmt
%type <stmt> EmptyStmt
%type <stmt> ExecuteStmt
%type <stmt> ExplainStmt
%type <stmt> ExplainTarget
%type <stmt> ExplainTargetNoInto
%type <stmt> ExplainableStmt
%type <stmt> FlushStmt
%type <stmt> GetDiagnosticsStmt
%type <stmt> GrantRoleStmt
%type <stmt> GrantStmt
%type <stmt> HandlerStmt
%type <stmt> ImportTableStmt
%type <stmt> InsertStmt
%type <stmt> InstallComponentStmt
%type <stmt> InstallPluginStmt
%type <stmt> KillStmt
%type <stmt> LoadDataStmt
%type <stmt> LoadIndexStmt
%type <stmt> LoadXMLStmt
%type <stmt> LockTablesStmt
%type <stmt> OptSpStmt
%type <stmt> OptimizeTableStmt
%type <stmt> ParenthesizedQueryStmt
%type <stmt> PrepareStmt
%type <stmt> ProcedureAnalyseStmt
%type <stmt> PurgeStmt
%type <stmt> ReleaseSavepointStmt
%type <stmt> RenameTableStmt
%type <stmt> RenameUserStmt
%type <stmt> RepairTableStmt
%type <stmt> ReplaceStmt
%type <stmt> ReplicaControlStmt
%type <stmt> ResetStmt
%type <stmt> ReturnStmt
%type <stmt> RevokeRoleStmt
%type <stmt> RevokeStmt
%type <stmt> RollbackStmt
%type <stmt> SavepointStmt
%type <stmt> SelectStmt
%type <stmt> SetDefaultRoleStmt
%type <stmt> SetOpStmt
%type <stmt> SetOpStmtWithSeparateTail
%type <stmt> SetOpStmtWithoutSeparateTail
%type <stmt> SetRoleStmt
%type <stmt> SetStatementStmt
%type <stmt> SetStmt
%type <stmt> ShowStmt
%type <stmt> ShutdownStmt
%type <stmt> SpBeginStmt
%type <stmt> SpCaseStmt
%type <stmt> SpCloseStmt
%type <stmt> SpDeclareStmt
%type <stmt> SpFetchStmt
%type <stmt> SpForBody
%type <stmt> SpForStmt
%type <stmt> SpIfStmt
%type <stmt> SpIterateStmt
%type <stmt> SpLeaveStmt
%type <stmt> SpLoopStmt
%type <stmt> SpOpenStmt
%type <stmt> SpRepeatStmt
%type <stmt> SpResignalStmt
%type <stmt> SpSignalStmt
%type <stmt> SpStartTransactionStmt
%type <stmt> SpStmt
%type <stmt> SpWhileStmt
%type <stmt> Statement
%type <stmt> TableStmt
%type <stmt> TopLevelForStmt
%type <stmt> TruncateTableStmt
%type <stmt> UninstallComponentStmt
%type <stmt> UninstallPluginStmt
%type <stmt> UnlockTablesStmt
%type <stmt> UpdateStmt
%type <stmt> UseStmt
%type <stmt> ValuesSetOpStmt
%type <stmt> ValuesStmt
%type <stmt> ViewSelect
%type <stmt> WithDeleteStmt
%type <stmt> WithSelectStmt
%type <stmt> WithUpdateStmt
%type <stmt> XAStmt

// Semantic type: value
%type <value> AdminPartition
%type <value> AlterAlgorithm
%type <value> AlterTableSpecList
%type <value> AnalyzeColumnList
%type <value> AnalyzeIndexList
%type <value> AnyOrAll
%type <value> AssignmentList
%type <value> AuthString
%type <value> BetweenOrNotOp
%type <value> BinaryOrMaster
%type <value> BitValueType
%type <value> BooleanType
%type <value> ByItem
%type <value> ByItemList
%type <value> CacheIndexTableList
%type <value> CastTimeZone
%type <value> ClearPasswordExpireOptions
%type <value> CollationName
%type <value> ColumnDefList
%type <value> ColumnList
%type <value> ColumnName
%type <value> ColumnNameList
%type <value> ColumnNameOrUserVariable
%type <value> ColumnNameOrUserVariableList
%type <value> ColumnOptionList
%type <value> CommonTableExprList
%type <value> CompareOp
%type <value> ComponentSetValueList
%type <value> ConnectionOption
%type <value> ConnectionOptionList
%type <value> CreateTableBody
%type <value> CreateTableDefinition
%type <value> CreateTableOptionList
%type <value> CreateTableTail
%type <value> DBName
%type <value> DatabaseOption
%type <value> DatabaseOptionList
%type <value> DiagnosticsConditionItemList
%type <value> DiagnosticsStatementItemList
%type <value> EventSchedule
%type <value> ExecuteUsingList
%type <value> Field
%type <value> FieldItem
%type <value> FieldItemList
%type <value> FieldLen
%type <value> FixedPointType
%type <value> FloatingPointType
%type <value> FuncDatetimePrecList
%type <value> FuncParam
%type <value> FuncParamList
%type <value> FuncParams
%type <value> HandlerDirection
%type <value> HandlerRKeyFunction
%type <value> HandlerRKeyMode
%type <value> HashString
%type <value> HexInteger
%type <value> InOrNotOp
%type <value> IndexColNameList
%type <value> IndexHint
%type <value> IndexHintList
%type <value> IndexHintType
%type <value> IndexKeyPartList
%type <value> IndexType
%type <value> IntegerType
%type <value> IsOrNotOp
%type <value> JSONTableColumnList
%type <value> JSONTablePath
%type <value> JoinType
%type <value> LengthNum
%type <value> LikeOrNotOp
%type <value> LoadDataSetList
%type <value> LoadIndexNameList
%type <value> LoadIndexTableList
%type <value> LockClause
%type <value> NUM
%type <value> NumericTypeOption
%type <value> OptAggregateQuantifier
%type <value> OptAlterTableOptionList
%type <value> OptAuthOption
%type <value> OptBinaryModifier
%type <value> OptBuckets
%type <value> OptCacheIndexList
%type <value> OptCastPrecision
%type <value> OptChannel
%type <value> OptCharacterTypeModifiers
%type <value> OptCloneSSL
%type <value> OptCollationClause
%type <value> OptColumnNameList
%type <value> OptColumnNameOrUserVariableList
%type <value> OptColumnOptionList
%type <value> OptColumnSetValueList
%type <value> OptConnectionOptions
%type <value> OptCreateIndexType
%type <value> OptCreateTableSelect
%type <value> OptDatabaseOptionList
%type <value> OptDefinerClause
%type <value> OptDiagnosticsArea
%type <value> OptDuplicate
%type <value> OptEmptyParens
%type <value> OptEq
%type <value> OptEventComment
%type <value> OptEventOnCompletion
%type <value> OptEventStatus
%type <value> OptExchangePartitionValidation
%type <value> OptExecuteUsing
%type <value> OptFieldLen
%type <value> OptFields
%type <value> OptForce
%type <value> OptFromFirstLast
%type <value> OptFull
%type <value> OptFuncDatetimePrecList
%type <value> OptGeneratedColumnStorage
%type <value> OptGroupByWith
%type <value> OptIfExists
%type <value> OptIfNotExists
%type <value> OptIgnore
%type <value> OptIgnoreLines
%type <value> OptIndexHintList
%type <value> OptIndexHintScope
%type <value> OptIndexNameList
%type <value> OptIndexType
%type <value> OptInsertRowAlias
%type <value> OptInsertRowAliasColumns
%type <value> OptJSONTableBehaviors
%type <value> OptKillTarget
%type <value> OptLastValueSuffix
%type <value> OptLeadLagOffsetAndDefault
%type <value> OptLines
%type <value> OptLinesTerminated
%type <value> OptLoadDataSetSpec
%type <value> OptLoadIndexIgnoreLeaves
%type <value> OptLoadXMLRowTag
%type <value> OptLocal
%type <value> OptLockedTableList
%type <value> OptLogfileGroupOptionList
%type <value> OptMatchAgainst
%type <value> OptNoWriteToBinLogAlias
%type <value> OptNullTreatment
%type <value> OptNumericPrecision
%type <value> OptNumericTypeOptionList
%type <value> OptObjectType
%type <value> OptOnDuplicateKeyUpdateClause
%type <value> OptOrReplace
%type <value> OptParenthesizedColumnList
%type <value> OptParenthesizedColumnNameOrUserVariableList
%type <value> OptPartDefOptions
%type <value> OptPartDefValues
%type <value> OptPartitionDefinitionList
%type <value> OptPartitionKeyword
%type <value> OptPartitionNameList
%type <value> OptPartitionNum
%type <value> OptPasswordOrLockOptionList
%type <value> OptPriority
%type <value> OptQuick
%type <value> OptReplicaChannel
%type <value> OptReplicaConnectionName
%type <value> OptReplicaConnectionOptions
%type <value> OptReplicaDefaultAuth
%type <value> OptReplicaPassword
%type <value> OptReplicaPluginDir
%type <value> OptReplicaStartTail
%type <value> OptReplicaThread
%type <value> OptReplicaUntil
%type <value> OptReplicationIDList
%type <value> OptRequireClause
%type <value> OptResetAll
%type <value> OptResourceGroupState
%type <value> OptRestrictOrCascade
%type <value> OptReturningClause
%type <value> OptRoutineCharacteristics
%type <value> OptSelectLock
%type <value> OptSelectLockWait
%type <value> OptSelectOptions
%type <value> OptSelectOptionsNoCache
%type <value> OptSequenceOptionList
%type <value> OptServerOptionList
%type <value> OptSetOpQuantifier
%type <value> OptSetQuantifierDefaultAll
%type <value> OptSetQuantifierDefaultDistinct
%type <value> OptShowProfileArgs
%type <value> OptShowProfileTypeList
%type <value> OptShowScope
%type <value> OptSortDirection
%type <value> OptSpAtomic
%type <value> OptSpCaseElse
%type <value> OptSpConditionValue
%type <value> OptSpElse
%type <value> OptSpElseIfClauseList
%type <value> OptSpSignalInfoItemList
%type <value> OptSpStmtList
%type <value> OptStarting
%type <value> OptSubPartitionNum
%type <value> OptTableMaintenanceOptionList
%type <value> OptTableNameList
%type <value> OptTableOptimizerHints
%type <value> OptTablePersistence
%type <value> OptTablespaceOptionList
%type <value> OptThreadPriority
%type <value> OptTransactionChain
%type <value> OptTransactionRelease
%type <value> OptTriggerUpdateColumns
%type <value> OptUndo
%type <value> OptUnique
%type <value> OptUsingRoles
%type <value> OptVCPUList
%type <value> OptVariableAssignmentList
%type <value> OptViewAlgorithm
%type <value> OptViewCheckOption
%type <value> OptViewFieldList
%type <value> OptViewSQLSecurity
%type <value> OptWeightStringLevelFlags
%type <value> OptWindowClause
%type <value> OptWithCycle
%type <value> OptWithGrantOption
%type <value> OptWithReadLock
%type <value> OptXACommitExtra
%type <value> OptXAEndExtra
%type <value> OptXAStartExtra
%type <value> OptYearLen
%type <value> PartDefOptionList
%type <value> PartitionDefinitionList
%type <value> PartitionNameList
%type <value> PasswordExpire
%type <value> PasswordOrLockOption
%type <value> PasswordOrLockOptionList
%type <value> PasswordValue
%type <value> Precision
%type <value> PrepareSQL
%type <value> PrivElemList
%type <value> PrivType
%type <value> ReferentialAction
%type <value> RegexpOrNotOp
%type <value> RenameUserPairList
%type <value> ReplicaChannel
%type <value> ReplicaConnectionOptions
%type <value> ReplicaStartSuffix
%type <value> ReplicaStopSuffix
%type <value> ReplicaThreadList
%type <value> ReplicaUntil
%type <value> ReplicaUntilFileOptionList
%type <value> ReplicationIDList
%type <value> ReplicationLiteralMode
%type <value> ReplicationOptionList
%type <value> RequireList
%type <value> RequireListElement
%type <value> ResetOptionList
%type <value> ResetPersistName
%type <value> RoleNameString
%type <value> RoleSpec
%type <value> RoleSpecList
%type <value> Rolename
%type <value> RolenameList
%type <value> RoutineCharacteristic
%type <value> RowFormat
%type <value> RowValue
%type <value> RowValueContents
%type <value> RowValueElementList
%type <value> SelectLockClause
%type <value> SelectOption
%type <value> SelectStmtFieldList
%type <value> SelectStmtOptions
%type <value> ServerOptionList
%type <value> SetAssignmentEq
%type <value> SetCharsetName
%type <value> SetOp
%type <value> SetOpClause
%type <value> SetOpClauseList
%type <value> SetQuantifier
%type <value> ShowProfileType
%type <value> ShowProfileTypeList
%type <value> SpConditionValue
%type <value> SpConditionValueList
%type <value> SpHandlerAction
%type <value> SpLocalNameList
%type <value> SpNameList
%type <value> SpRowFieldList
%type <value> SpRowType
%type <value> SpSignalInfoItem
%type <value> SpSignalInfoItemList
%type <value> SpStmtList
%type <value> SpVarNameList
%type <value> SpWhenClauseList
%type <value> StatementAssignmentList
%type <value> StatsPersistentVal
%type <value> StringList
%type <value> StringLiteral
%type <value> StringName
%type <value> Symbol
%type <value> TableElementList
%type <value> TableMaintenanceOption
%type <value> TableNameList
%type <value> TableOptimizerHintList
%type <value> TableOptionList
%type <value> TableToTableList
%type <value> TransactionCharacteristic
%type <value> TransactionCharacteristicList
%type <value> TriggerEvent
%type <value> TriggerTime
%type <value> TrimDirection
%type <value> UnsignedInteger
%type <value> UserSpec
%type <value> UserSpecList
%type <value> Username
%type <value> UsernameList
%type <value> VCPUList
%type <value> ValuesList
%type <value> ValuesRowList
%type <value> ValuesSetOpList
%type <value> ValuesStmtKeyword
%type <value> WeightStringLength
%type <value> WeightStringLevelList
%type <value> WhenClauseList
%type <value> WindowDefinitionList
%type <value> WindowFrameUnits
%type <value> XAIdent

// Semantic type: frameExtent
%type <frameExtent> WindowFrameBetween
%type <frameExtent> WindowFrameExtent

// Semantic type: weightStringLevel
%type <weightStringLevel> WeightStringLevelItem

// Semantic type: transactionOptions
%type <transactionOptions> OptTransactionChainRelease

// Semantic type: queryTailParts
%type <queryTailParts> ParenQueryTail

// Semantic type: triggerOrderParts
%type <triggerOrderParts> OptTriggerOrder

%%

// Top-Level Entry

// Grammar entry points
Start:
	StatementList
		{
		setParseResult(yylex, $1)
		}
	;

StatementList:
	StatementList ';' Statement
		{
		$$ = appendStatement(yylex, $1, $3, yyS[yypt].span)
		}
	| Statement
		{
		$$ = appendStatement(yylex, nil, $1, yyS[yypt].span)
		}
	;

Statement:
	SelectStmt
	| InsertStmt
	| UpdateStmt
	| DeleteStmt
	| CreateTableStmt
	| AlterTableStmt
	| RenameTableStmt
	| DropTableStmt
	| DropDatabaseStmt
	| DropIndexStmt
	| DropViewStmt
	| DropFunctionStmt
	| DropProcedureStmt
	| DropTriggerStmt
	| DropEventStmt
	| DropUserStmt
	| DropRoleStmt
	| DropSequenceStmt
	| CreateIndexStmt
	| CreateViewStmt
	| AlterViewStmt
	| CreateFunctionStmt
	| ReplaceStmt
	| SetOpStmt
	| CreateProcedureStmt
	| CreateTriggerStmt
	| CreateEventStmt
	| CreateUserStmt
	| CreateRoleStmt
	| CreateDatabaseStmt
	| CreateSequenceStmt
	| AlterDatabaseStmt
	| AlterUserStmt
	| AlterFunctionStmt
	| AlterProcedureStmt
	| AlterEventStmt
	| BeginTransactionStmt
	| CommitStmt
	| RollbackStmt
	| SavepointStmt
	| ReleaseSavepointStmt
	| XAStmt
	| ExplainStmt
	| CallStmt
	| DoStmt
	| GrantStmt
	| GrantRoleStmt
	| RevokeStmt
	| RevokeRoleStmt
	| DeallocateStmt
	| ExecuteStmt
	| PrepareStmt
	| ValuesStmt
	| ValuesSetOpStmt
	| TableStmt
	| WithSelectStmt
	| WithUpdateStmt
	| WithDeleteStmt
	| ParenthesizedQueryStmt
	| ProcedureAnalyseStmt
	| TruncateTableStmt
	| LockTablesStmt
	| UnlockTablesStmt
	| UseStmt
	| ReturnStmt
	| SetStmt
	| SetStatementStmt
	| SetRoleStmt
	| SetDefaultRoleStmt
	| ShowStmt
	| CreateTablespaceStmt
	| AlterTablespaceStmt
	| DropTablespaceStmt
	| CreateServerStmt
	| AlterServerStmt
	| DropServerStmt
	| CreateResourceGroupStmt
	| AlterResourceGroupStmt
	| DropResourceGroupStmt
	| CreateLogfileGroupStmt
	| AlterLogfileGroupStmt
	| DropLogfileGroupStmt
	| CheckTableStmt
	| RepairTableStmt
	| OptimizeTableStmt
	| ChecksumTableStmt
	| AnalyzeTableStmt
	| BackupStmt
	| BinlogStmt
	| FlushStmt
	| KillStmt
	| LoadDataStmt
	| ChangeMasterStmt
	| ReplicaControlStmt
	| ResetStmt
	| ShutdownStmt
	| HandlerStmt
	| CacheIndexStmt
	| LoadIndexStmt
	| LoadXMLStmt
	| RenameUserStmt
	| ImportTableStmt
	| InstallPluginStmt
	| UninstallPluginStmt
	| InstallComponentStmt
	| UninstallComponentStmt
	| CloneStmt
	| GetDiagnosticsStmt
	| TopLevelForStmt
	| PurgeStmt
	| EmptyStmt
	;

EmptyStmt:
	/* EMPTY */

	{
		$$ = nil
		}
	;

// Query / SELECT / SetOps / CTE / Window

/* https://dev.mysql.com/doc/refman/8.0/en/json-table-functions.html */
JSONTableExpr:
	jsonTableKeyword '(' Expr ',' stringLiteralToken columnsKeyword '(' JSONTableColumnList ')' ')'
		{
		table := &ast.JSONTable{Expr: $3, Path: $5, Columns: $8.([]*ast.JSONTableColumn)}
		table.SetSpan(yyVAL.span)
		$$ = table
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/json-table-functions.html */
JSONTableColumnList:
	JSONTableColumn
		{
		$$ = []*ast.JSONTableColumn{$1.(*ast.JSONTableColumn)}
		}
	| JSONTableColumnList ',' JSONTableColumn
		{
		$$ = append($1.([]*ast.JSONTableColumn), $3.(*ast.JSONTableColumn))
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/json-table-functions.html */
/* https://mariadb.com/docs/server/reference/sql-functions/special-functions/json-functions/json_table */
JSONTableColumn:
	Identifier forKeyword ordinalityKeyword
		{
		column := &ast.JSONTableColumn{Name: syntaxIdent(yylex, $1, yyS[yypt-2].span), Kind: ast.JSONTableColumnOrdinality}
		column.SetSpan(yyVAL.span)
		$$ = column
		}
	| Identifier Type JSONTablePath OptJSONTableBehaviors
		{
		$$ = buildJSONTableValueColumn(syntaxIdent(yylex, $1, yyS[yypt-3].span), ast.JSONTableColumnPath, $2.(*ast.TypeName), $3.(string), $4.([]*ast.JSONTableBehavior), yyVAL.span)
		}
	| Identifier Type existsKeyword JSONTablePath OptJSONTableBehaviors
		{
		$$ = buildJSONTableValueColumn(syntaxIdent(yylex, $1, yyS[yypt-4].span), ast.JSONTableColumnExists, $2.(*ast.TypeName), $4.(string), $5.([]*ast.JSONTableBehavior), yyVAL.span)
		}
	| nestedKeyword JSONTableNestedPath columnsKeyword '(' JSONTableColumnList ')'
		{
		$$ = $2.(*ast.JSONTableColumn)
		$$.(*ast.JSONTableColumn).Columns = $5.([]*ast.JSONTableColumn)
		$$.SetSpan(yyVAL.span)
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/json-table-functions.html */
JSONTablePath:
	pathKeyword stringLiteralToken
		{
		$$ = $2
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/json-table-functions.html */
JSONTableNestedPath:
	JSONTablePath
		{
		$$ = &ast.JSONTableColumn{Name: lex.Ident{Span: loc.InvalidSpan()}, Kind: ast.JSONTableColumnNested, Path: $1.(string), PathKeyword: true}
		}
	| stringLiteralToken
		{
		$$ = &ast.JSONTableColumn{Name: lex.Ident{Span: loc.InvalidSpan()}, Kind: ast.JSONTableColumnNested, Path: $1}
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/json-table-functions.html */
OptJSONTableBehaviors:
	/* EMPTY */

	{
		$$ = []*ast.JSONTableBehavior(nil)
		}
	| JSONTableOnEmpty
		{
		$$ = []*ast.JSONTableBehavior{$1.(*ast.JSONTableBehavior)}
		}
	| JSONTableOnError
		{
		$$ = []*ast.JSONTableBehavior{$1.(*ast.JSONTableBehavior)}
		}
	| JSONTableOnEmpty JSONTableOnError
		{
		$$ = []*ast.JSONTableBehavior{$1.(*ast.JSONTableBehavior), $2.(*ast.JSONTableBehavior)}
		}
	| JSONTableOnError JSONTableOnEmpty
		{
		$$ = []*ast.JSONTableBehavior{$1.(*ast.JSONTableBehavior), $2.(*ast.JSONTableBehavior)}
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/json-table-functions.html */
JSONTableOnEmpty:
	JSONTableBehavior onKeyword emptyKeyword
		{
		$$ = $1.(*ast.JSONTableBehavior)
		$$.(*ast.JSONTableBehavior).On = ast.JSONTableBehaviorOnEmpty
		$$.SetSpan(yyVAL.span)
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/json-table-functions.html */
JSONTableOnError:
	JSONTableBehavior onKeyword errorKeyword
		{
		$$ = $1.(*ast.JSONTableBehavior)
		$$.(*ast.JSONTableBehavior).On = ast.JSONTableBehaviorOnError
		$$.SetSpan(yyVAL.span)
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/json-table-functions.html */
/* https://mariadb.com/docs/server/reference/sql-functions/special-functions/json-functions/json_table */
JSONTableBehavior:
	nullKeyword
		{

		behavior := &ast.JSONTableBehavior{}
		behavior.Kind = ast.JSONTableBehaviorNull
		$$ = behavior
		}
	| errorKeyword
		{

		behavior := &ast.JSONTableBehavior{}
		behavior.Kind = ast.JSONTableBehaviorError
		$$ = behavior
		}
	| defaultKeyword SignedLiteral
		{
		$$ = &ast.JSONTableBehavior{Kind: ast.JSONTableBehaviorDefault, Value: $2}
		}
	;

ViewSelect:
	SelectStmt
	| SetOpStmt
	| WithSelectStmt
	| ParenthesizedQueryStmt
	;

// Queries
SelectStmt:
	SelectStmtWithoutFrom OptOrderByClause OptQueryLimitClause OptSelectLock OptSelectInto
		{ if !finishSelectNoFromTail(yylex, $1, $4, $2, $3, $5, yyS[yypt-3].offset, yyS[yypt-2].offset, yyS[yypt-1].offset, yyS[yypt].offset, yyVAL.span, &$$) { return 1 } }
	| SelectStmtWithoutFrom OptOrderByClause OptQueryLimitClause SelectIntoClause OptSelectLock
		{ if !finishSelectNoFromIntoTail(yylex, $1, $4, $5, $2, $3, yyS[yypt-3].offset, yyS[yypt-2].offset, yyS[yypt-1].offset, yyS[yypt].offset, yyVAL.span, &$$) { return 1 } }
	| SelectStmtFromDualTable OptOrderByClause OptQueryLimitClause OptSelectLock OptSelectInto
		{ if !finishSelectDualTail(yylex, $1, $2, $3, $4, $5, yyVAL.span, &$$) { return 1 } }
	| SelectStmtFromDualTable OptOrderByClause OptQueryLimitClause SelectIntoClause OptSelectLock
		{ if !finishSelectDualIntoTail(yylex, $1, $2, $3, $4, $5, yyVAL.span, &$$) { return 1 } }
	| SelectStmtFromTable OptOrderByClause OptQueryLimitClause OptSelectLock OptSelectInto
		{ if !finishSelectTableTail(yylex, $1, $4, $2, $3, $5, yyVAL.span, &$$) { return 1 } }
	| SelectStmtFromTable OptOrderByClause OptQueryLimitClause SelectIntoClause OptSelectLock
		{ if !finishSelectTableIntoTail(yylex, $1, $4, $5, $2, $3, yyVAL.span, &$$) { return 1 } }
	;

SelectStmtWithoutFrom:
	SelectStmtBasic OptWhereClause OptGroupByClause OptHavingClause OptWindowClause
		{
		$$ = buildSelectCore($1.(*ast.SelectStmt), $2, $3, $4, $5, yyVAL.span)
		}
	;

ProcedureAnalyseClause:
	procedureKeyword analyseKeyword '(' OptExprList ')'
		{
		$$ = buildProcedureAnalyse($4, yyVAL.span)
		}
	;

FromDual:
	fromKeyword dualKeyword
	;

WithClause:
	withKeyword CommonTableExprList
		{
		$$ = buildWithClause($2.([]ast.CTENode), false, nil, yyVAL.span)
		}
	| withKeyword recursiveKeyword CommonTableExprList OptWithCycle
		{
		$$ = buildWithClause($3.([]ast.CTENode), true, $4.([]lex.Ident), yyVAL.span)
		}
	;

OptWithCycle:
	/* EMPTY */
	{

		$$ = []lex.Ident{}
		}
	| cycleKeyword ColumnList restrictKeyword
		{
		$$ = $2.([]lex.Ident)
		}
	;

CommonTableExprList:
	CommonTableExpr
		{
		$$ = []ast.CTENode{$1.(ast.CTENode)}
		}
	| CommonTableExprList ',' CommonTableExpr
		{
		$$ = append($1.([]ast.CTENode), $3.(ast.CTENode))
		}
	;

CommonTableExpr:
	Identifier OptParenthesizedColumnList asKeyword CTEBody
		{
		$$ = buildCommonTableExpr(syntaxIdent(yylex, $1, yyS[yypt-3].span), $2.([]lex.Ident), $4.(ast.StmtNode), yyVAL.span)
		}
	;

CTEBody:
	'(' SelectStmt ')'
		{
		$$ = $2.(*ast.SelectStmt)
		}
	| '(' SetOpStmt ')'
		{
		$$ = $2.(*ast.SetOprStmt)
		}
	| '(' ValuesSetOpStmt ')'
		{
		$$ = $2.(*ast.SetOprStmt)
		}
	| '(' WithSelectStmt ')'
		{
		$$ = $2.(ast.QueryNode)
		}
	| '(' ParenthesizedQueryStmt ')'
		{
		$$ = $2.(ast.QueryNode)
		}
	;

SelectStmtBasic:
	selectKeyword SelectStmtOptions SelectStmtFieldList OptSelectInto
		{ if !buildSelectHead(yylex, $2, $3, $4, &$$) { return 1 } }
	;

SelectStmtFromDualTable:
	SelectStmtBasic FromDual OptWhereClause OptGroupByClause OptHavingClause OptWindowClause
		{
		$$ = finishSelectFromDual(yylex, $1, $3, $4, $5, $6, yyS[yypt-4].offset, yyVAL.span)
		}
	;

SelectStmtFromTable:
	SelectStmtBasic fromKeyword TableRefsClause OptWhereClause OptGroupByClause OptHavingClause OptWindowClause
		{
		$$ = finishSelectFromTable(yylex, $1, $3, $4, $5, $6, $7, yyS[yypt-5].offset, yyVAL.span)
		}
	;

FieldList:
	Field
		{
		$$ = []*ast.SelectItem{$1.(*ast.SelectItem)}
		}
	| FieldList ',' Field
		{
		$$ = appendSelectField(yylex, $1, $3, yyS[yypt-1].offset)
		}
	;

Field:
	'*'
		{
		$$ = buildWildcardSelectItem(syntaxName(), yyVAL.span)
		}
	| Identifier '.' '*'
		{
		$$ = buildWildcardSelectItem(syntaxName(syntaxIdent(yylex, $1, yyS[yypt-2].span)), yyVAL.span)
		}
	| Identifier '.' Identifier '.' '*'
		{
		name := syntaxName(syntaxIdent(yylex, $1, yyS[yypt-4].span), syntaxIdent(yylex, $3, yyS[yypt-2].span))
		$$ = buildWildcardSelectItem(name, yyVAL.span)
		}
	| Expr OptFieldAsName
		{
		$$ = buildSelectItem($1, syntaxIdent(yylex, $2, yyS[yypt].span), yyVAL.span)
		}
	;

OptFieldAsName:
	/* EMPTY */

	{
		$$ = ""
		}
	| FieldAsName
		{
		$$ = $1
		}
	;

FieldAsName:
	Identifier
		{
		$$ = $1
		}
	| asKeyword Identifier
		{
		$$ = $2
		yyVAL.span = yyS[yypt].span
		}
	| stringLiteralToken
		{
		$$ = $1
		}
	| asKeyword stringLiteralToken
		{
		$$ = $2
		yyVAL.span = yyS[yypt].span
		}
	| asKeyword WindowFuncAliasName
		{
		$$ = $2
		yyVAL.span = yyS[yypt].span
		}
	;

TableRefsClause:
	TableRefs
		{
		clause := &ast.TableRefsClause{BaseFromClause: pkast.BaseFromClause{Table: $1.(*ast.JoinExpr)}}
		clause.SetSpan(yyVAL.span)
		$$ = clause
		}
	;

TableRefs:
	EscapedTableRef
		{
		$$ = buildTableRefs($1, yyVAL.span)
		}
	| TableRefs ',' EscapedTableRef
		{
		$$ = newJoinExpr(yyVAL.span, pkast.BaseJoinExpr{Left: $1.(ast.ResultSetNode), Right: $3.(ast.ResultSetNode), Type: pkast.JoinTypeInner})
		}
	;

EscapedTableRef:
	TableRef %prec belowSetPrecedence
		{
		$$ = $1
		}
	;

TableRef:
	TableFactor
		{
		$$ = $1
		}
	| JoinTable
		{
		$$ = $1
		}
	;

TableFactor:
	TableName OptPartitionNameList OptTableAsName OptIndexHintList
		{
		$$ = buildNamedTableSource($1, $2, yyS[yypt-2].span, $3, $4, yyVAL.span)
		}
	| SubSelect TableAsName OptParenthesizedColumnList
		{
		$$ = finishDerivedTableSource($2.(*ast.TableSource), $1.(*ast.SubqueryExpr).Query, $3.([]lex.Ident), yyVAL.span)
		}
	| '(' ValuesStmt ')' TableAsName OptParenthesizedColumnList
		{
		$$ = finishDerivedTableSource($4.(*ast.TableSource), $2.(*ast.ValuesStmt), $5.([]lex.Ident), yyVAL.span)
		}
	| '(' TableRefs ')'
		{
		$$ = finishGroupedJoin(yylex, $2, yyVAL.span)
		}
	/* https://dev.mysql.com/doc/refman/8.0/en/lateral-derived-tables.html */
	| lateralKeyword '(' SelectStmt ')' TableAsName
		{
		$$ = finishLateralSelectSource(yylex, $3, $5, yyS[yypt-1].offset, yyVAL.span)
		}
	/* https://dev.mysql.com/doc/refman/8.0/en/lateral-derived-tables.html */
	| lateralKeyword '(' SetOpStmt ')' TableAsName
		{
		$$ = finishLateralTableSource($5.(*ast.TableSource), $3.(*ast.SetOprStmt), yyVAL.span)
		}
	/* https://dev.mysql.com/doc/refman/8.0/en/json-table-functions.html */
	| JSONTableExpr TableAsName
		{
		$$ = $2.(*ast.TableSource)
		$$.(*ast.TableSource).Source = $1.(*ast.JSONTable)
		$$.SetSpan(yyVAL.span)
		}
	;

JoinTable:
	TableRef InnerJoinOperator TableRef %prec conditionlessJoinPrecedence /* Use %prec to evaluate production TableRef before cross join */
		{
		j := yyGetParser(yylex).addCrossJoin($1.(ast.ResultSetNode), $3.(ast.ResultSetNode))
		j.SetSpan(yyVAL.span)
		$$ = j
		}
	| TableRef InnerJoinOperator TableRef onKeyword Expr
		{
		$$ = newJoinExpr(yyVAL.span, pkast.BaseJoinExpr{Left: $1.(ast.ResultSetNode), Right: $3.(ast.ResultSetNode), Type: pkast.JoinTypeInner, On: $5})
		}
	| TableRef InnerJoinOperator TableRef usingKeyword '(' ColumnNameList ')'
		{
		$$ = newJoinExpr(yyVAL.span, pkast.BaseJoinExpr{Left: $1.(ast.ResultSetNode), Right: $3.(ast.ResultSetNode), Type: pkast.JoinTypeInner, Using: $6.([]ast.QualifiedName)})
		}
	| TableRef JoinType OptOuter joinKeyword TableRef onKeyword Expr
		{
		$$ = newJoinExpr(yyVAL.span, pkast.BaseJoinExpr{Left: $1.(ast.ResultSetNode), Right: $5.(ast.ResultSetNode), Type: $2.(pkast.JoinType), On: $7})
		}
	| TableRef JoinType OptOuter joinKeyword TableRef usingKeyword '(' ColumnNameList ')'
		{
		$$ = newJoinExpr(yyVAL.span, pkast.BaseJoinExpr{Left: $1.(ast.ResultSetNode), Right: $5.(ast.ResultSetNode), Type: $2.(pkast.JoinType), Using: $8.([]ast.QualifiedName)})
		}
	| TableRef naturalKeyword joinKeyword TableRef
		{
		$$ = newJoinExpr(yyVAL.span, pkast.BaseJoinExpr{Left: $1.(ast.ResultSetNode), Right: $4.(ast.ResultSetNode), Type: pkast.JoinTypeInner, Natural: true})
		}
	| TableRef naturalKeyword innerKeyword joinKeyword TableRef
		{
		$$ = newJoinExpr(yyVAL.span, pkast.BaseJoinExpr{Left: $1.(ast.ResultSetNode), Right: $5.(ast.ResultSetNode), Type: pkast.JoinTypeInner, Natural: true})
		}
	| TableRef naturalKeyword JoinType OptOuter joinKeyword TableRef
		{
		$$ = newJoinExpr(yyVAL.span, pkast.BaseJoinExpr{Left: $1.(ast.ResultSetNode), Right: $6.(ast.ResultSetNode), Type: $3.(pkast.JoinType), Natural: true})
		}
	| TableRef straightJoinKeyword TableRef
		{
		join := newJoinExpr(yyVAL.span, pkast.BaseJoinExpr{Left: $1.(ast.ResultSetNode), Right: $3.(ast.ResultSetNode), Type: pkast.JoinTypeInner})
		join.StraightJoin = true
		$$ = join
		}
	| TableRef straightJoinKeyword TableRef onKeyword Expr
		{
		join := newJoinExpr(yyVAL.span, pkast.BaseJoinExpr{Left: $1.(ast.ResultSetNode), Right: $3.(ast.ResultSetNode), Type: pkast.JoinTypeInner, On: $5})
		join.StraightJoin = true
		$$ = join
		}
	| TableRef straightJoinKeyword TableRef usingKeyword '(' ColumnNameList ')'
		{
		join := newJoinExpr(yyVAL.span, pkast.BaseJoinExpr{Left: $1.(ast.ResultSetNode), Right: $3.(ast.ResultSetNode), Type: pkast.JoinTypeInner, Using: $6.([]ast.QualifiedName)})
		join.StraightJoin = true
		$$ = join
		}
	;

JoinType:
	leftKeyword
		{
		$$ = pkast.JoinTypeLeft
		}
	| rightKeyword
		{
		$$ = pkast.JoinTypeRight
		}
	;

OptOuter:
	/* EMPTY */

	{

		}
	| outerKeyword
	;

InnerJoinOperator:
	joinKeyword
	| crossKeyword joinKeyword
	| innerKeyword joinKeyword
	;

ValuesStmt:
	ValuesStmtKeyword ValuesRowList
		{
		$$ = buildValuesStmt($2.([]pkast.RowNode), $1.(int), yyVAL.span)
		}
	;

ValuesStmtKeyword:
	valuesKeyword
		{
		$$ = yyGetParser(yylex).startOffset(&yyS[yypt])
		}
	;

TableStmt:
	tableKeyword TableName
		{
		$$ = buildTableStmt($2.(*ast.TableName), yyVAL.span)
		}
	;

ValuesRowList:
	ValuesRow
		{
		$$ = []pkast.RowNode{$1.(*ast.RowExpr)}
		}
	| ValuesRowList ',' ValuesRow
		{ if !appendValuesRow(yylex, $1, $3, &$$) { return 1 } }
	;

ValuesRow:
	rowKeyword '(' ExprList ')'
		{
		$$ = buildValuesRow($3, false, yyVAL.span)
		}
	| '(' ExprList ')'
		{
		$$ = buildValuesRow($2, true, yyVAL.span)
		}
	;

OptTableAsName:
	/* EMPTY */

	{

		tableSource := &ast.TableSource{}
		tableSource.BaseTableSource.Alias = lex.Ident{Span: loc.InvalidSpan()}
		$$ = tableSource
		}
	| TableAsName
		{
		$$ = $1
		}
	;

TableAsName:
	Identifier
		{

		tableSource := &ast.TableSource{}
		tableSource.BaseTableSource.Alias = syntaxIdent(yylex, $1, yyS[yypt].span)
		$$ = tableSource
		}
	| asKeyword Identifier
		{

		tableSource := &ast.TableSource{}
		tableSource.BaseTableSource.Alias = syntaxIdent(yylex, $2, yyS[yypt].span)
		$$ = tableSource
		}
	;

IndexHintType:
	useKeyword KeyOrIndex
		{
		$$ = ast.HintUse
		}
	| ignoreKeyword KeyOrIndex
		{
		$$ = ast.HintIgnore
		}
	| forceKeyword KeyOrIndex
		{
		$$ = ast.HintForce
		}
	;

OptIndexHintScope:
	/* EMPTY */

	{
		$$ = ast.HintForScan
		}
	| forKeyword joinKeyword
		{
		$$ = ast.HintForJoin
		}
	| forKeyword orderKeyword byKeyword
		{
		$$ = ast.HintForOrderBy
		}
	| forKeyword groupKeyword byKeyword
		{
		$$ = ast.HintForGroupBy
		}
	;

IndexHint:
	IndexHintType OptIndexHintScope '(' OptIndexNameList ')'
		{
		$$ = buildIndexHint($4.([]lex.Ident), $1.(ast.IndexHintType), $2.(ast.IndexHintScope), yyVAL.span)
		}
	;

IndexHintList:
	IndexHint
		{
		$$ = []*ast.IndexHint{$1.(*ast.IndexHint)}
		}
	| IndexHintList IndexHint
		{
		$$ = append($1.([]*ast.IndexHint), $2.(*ast.IndexHint))
		}
	;

OptIndexHintList:
	/* EMPTY */

	{
		var hintList []*ast.IndexHint
		$$ = hintList
		}
	| IndexHintList
		{
		$$ = $1
		}
	;

OptWhereClause:
	/* EMPTY */

	{
		$$ = nil
		}
	| WhereClause
		{
		$$ = $1
		}
	;

WhereClause:
	whereKeyword Expr
		{
		$$ = $2
		}
	;

GroupByClause:
	groupKeyword byKeyword ByItemList OptGroupByWith
		{
		$$ = buildGroupBy($3.([]*syntaxByItem), $4, yyVAL.span)
		}
	;

OptGroupByWith:
	/* EMPTY */
	%prec emptyPrecedence
		{
		$$ = 0
		}
	| withKeyword rollupKeyword
		{
		$$ = 1
		}
	| withKeyword cubeKeyword
		{
		$$ = 2
		}
	| withKeyword cascadedKeyword checkKeyword optionKeyword
		{
		$$ = 3
		}
	| withKeyword localKeyword checkKeyword optionKeyword
		{
		$$ = 4
		}
	;

OptHavingClause:
	/* EMPTY */

	{
		$$ = nil
		}
	| havingKeyword Expr
		{
		$2.SetSpan(yyS[yypt].span)
		$$ = $2
		}
	;

OrderByClause:
	orderKeyword byKeyword ByItemList
		{
		$$ = syntaxOrderBy($3.([]*syntaxByItem), yyVAL.span)
		}
	;

WithinGroupOrderBy:
	orderKeyword byKeyword ByItem
		{
		$$ = syntaxOrderBy([]*syntaxByItem{$3.(*syntaxByItem)}, yyVAL.span)
		}
	;

OptOrderByClause:
	/* EMPTY */

	{
		$$ = nil
		}
	| OrderByClause
		{
		$$ = $1
		}
	;

ByItemList:
	ByItem
		{
		$$ = []*syntaxByItem{$1.(*syntaxByItem)}
		}
	| ByItemList ',' ByItem
		{
		$$ = append($1.([]*syntaxByItem), $3.(*syntaxByItem))
		}
	;

ByItem:
	Expr OptSortDirection
		{
		$$ = buildSyntaxByItem($1, $2, yyVAL.span)
		}
	;

OptSortDirection:
	/* EMPTY */

	{
		$$ = false
		}
		// ASC by default
	| ascKeyword
		{
		$$ = false
		}
	| descKeyword
		{
		$$ = true
		}
	;

OptQueryLimitClause:
	/* EMPTY */

	{
		$$ = nil
		}
	| limitKeyword LimitOption
		{
		$$ = buildQueryLimit(nil, $2.(ast.ExprNode), yyVAL.span)
		}
	| limitKeyword LimitOption ',' LimitOption
		{
		$$ = buildQueryLimit($2.(ast.ExprNode), $4.(ast.ExprNode), yyVAL.span)
		}
	| limitKeyword LimitOption offsetKeyword LimitOption
		{
		$$ = buildQueryLimit($4.(ast.ExprNode), $2.(ast.ExprNode), yyVAL.span)
		}
	;

SelectStmtOptions:
	OptTableOptimizerHints OptSelectOptions %prec emptyPrecedence
		{
		$$ = finishSelectOptions($2.(*selectOptionState), $1)
		}
	;

OptSelectOptions:
	OptSelectOptionsNoCache %prec emptyPrecedence
	| OptSelectOptionsNoCache sqlCacheKeyword OptSelectOptionsNoCache
		{
		state := mergeSelectOptionStates($1.(*selectOptionState), $3.(*selectOptionState))
		state.options.SQLCache = true
		$$ = state
		}
	| OptSelectOptionsNoCache sqlNoCacheKeyword OptSelectOptionsNoCache
		{
		state := mergeSelectOptionStates($1.(*selectOptionState), $3.(*selectOptionState))
		state.options.SQLCache = false
		$$ = state
		}
	;

OptSelectOptionsNoCache:
	/* EMPTY */

	{
		$$ = newSelectOptionState()
		}
	| OptSelectOptionsNoCache SelectOption
		{
		state := $1.(*selectOptionState)
		applySelectOption(state, $2.(string))
		$$ = state
		}
	;

SelectOption:
	allKeyword
		{
		$$ = "ALL"
		}
	| DistinctKeyword
		{
		$$ = "DISTINCT"
		}
	| lowPriorityKeyword
		{
		$$ = "LOW_PRIORITY"
		}
	| highPriorityKeyword
		{
		$$ = "HIGH_PRIORITY"
		}
	| delayedKeyword
		{
		$$ = "DELAYED"
		}
	| sqlSmallResultKeyword
		{
		$$ = "SQL_SMALL_RESULT"
		}
	| sqlBigResultKeyword
		{
		$$ = "SQL_BIG_RESULT"
		}
	| sqlBufferResultKeyword
		{
		$$ = "SQL_BUFFER_RESULT"
		}
	| sqlCalcFoundRowsKeyword
		{
		$$ = "SQL_CALC_FOUND_ROWS"
		}
	| straightJoinKeyword
		{
		$$ = "STRAIGHT_JOIN"
		}
	;

OptTableOptimizerHints:
	/* EMPTY */
	{

		$$ = nil
		}
	| hintBeginToken TableOptimizerHintList hintEndToken
		{
		$$ = $2
		}
	| hintBeginToken error hintEndToken
		{
		Errflag = 0
		yyGetParser(yylex).lastErrorAsWarn()
		$$ = nil
		}
	;

TableOptimizerHintList:
	TableOptimizerHint
		{
		$$ = []*ast.OptimizerHint{$1.(*ast.OptimizerHint)}
		}
	| TableOptimizerHintList TableOptimizerHint
		{
		$$ = append($1.([]*ast.OptimizerHint), $2.(*ast.OptimizerHint))
		}
	;

TableOptimizerHint:
	maxExecutionTimeKeyword '(' NUM ')'
		{
		$$ = buildOptimizerHint(getUint64FromNUM($3), yyVAL.span)
		}
	;

SelectStmtFieldList:
	FieldList
		{
		$$ = buildSelectFieldList($1, yyVAL.span)
		}
	;

OptGroupByClause:
	/* EMPTY */
	{

		$$ = nil
		}
	| GroupByClause
	;

// See https://dev.mysql.com/doc/refman/5.7/en/subqueries.html
SubSelect:
	'(' SelectStmt ')'
		{
		$$ = buildSubSelect($2.(*ast.SelectStmt), yyGetParser(yylex), true, yyS[yypt-1].offset, yyS[yypt].offset, yyVAL.span)
		}
	| '(' SetOpStmt ')'
		{
		$$ = buildSubSelect($2.(*ast.SetOprStmt), yyGetParser(yylex), false, yyS[yypt-1].offset, yyS[yypt].offset, yyVAL.span)
		}
	| '(' WithSelectStmt ')'
		{
		$$ = buildSubSelect($2.(ast.QueryNode), yyGetParser(yylex), false, yyS[yypt-1].offset, yyS[yypt].offset, yyVAL.span)
		}
	| '(' SubSelect ')'
		{
		expr := $2.(*ast.SubqueryExpr)
		inner := parenthesizedQuery(expr, expr.Span())
		$$ = buildSubquery(inner, yyVAL.span)
		}
	| '(' SubSelect ParenQueryTail ')'
		{
		queryTail := parenQueryTail($2.(*ast.SubqueryExpr).Query, *$3)
		queryTail.SetSpan(loc.Cover(yyS[yypt-2].span, yyS[yypt-1].span))
		$$ = buildSubSelect(queryTail, yyGetParser(yylex), false, yyS[yypt-2].offset, yyS[yypt].offset, yyVAL.span)
		}
	;

// See https://dev.mysql.com/doc/refman/5.7/en/innodb-locking-reads.html
OptSelectLock:
	/* EMPTY */
	%prec emptyPrecedence
		{
		$$ = nil
		}
	| SelectLockClause
	;

SelectLockClause:
	forKeyword updateKeyword OptLockedTableList OptSelectLockWait
		{
		$$ = buildSelectLock(ast.SelectLockForUpdate, $3.([]*ast.TableName), $4.(ast.SelectLockWaitPolicy))
		}
	| forKeyword shareKeyword OptLockedTableList OptSelectLockWait
		{
		$$ = buildSelectLock(ast.SelectLockForShare, $3.([]*ast.TableName), $4.(ast.SelectLockWaitPolicy))
		}
	| lockKeyword inKeyword shareKeyword modeKeyword
		{

		lock := &ast.SelectLockInfo{}
		lock.Type = ast.SelectLockInShareMode
		$$ = lock
		}
	;

OptLockedTableList:
	/* EMPTY */
	{

		$$ = ([]*ast.TableName)(nil)
		}
	| ofKeyword TableNameList
		{
		$$ = $2.([]*ast.TableName)
		}
	;

OptSelectLockWait:
	/* EMPTY */
	{

		$$ = ast.SelectLockWaitDefault
		}
	| nowaitKeyword
		{
		$$ = ast.SelectLockWaitNoWait
		}
	| skipKeyword lockedKeyword
		{
		$$ = ast.SelectLockWaitSkipLocked
		}
	;

// See https://dev.mysql.com/doc/refman/8.0/en/union.html
// See https://mariadb.com/kb/en/intersect/
// See https://mariadb.com/kb/en/except/
ValuesSetOpStmt:
	ValuesSetOpList
		{ if !finishValuesSetOp(yylex, $1, yyVAL.span, &$$) { return 1 } }
	;

ValuesSetOpList:
	ValuesStmt SetOp ValuesSetOpOperand
		{
		first := $1.(*ast.ValuesStmt)
		next := $3.(ast.QueryNode)
		$$ = setOprParts{{query: first}, {query: next, operator: *$2.(*ast.SetOprType)}}
		}
	| SetOpClauseList SetOp ValuesStmt
		{
		$$ = appendValuesSetOp(yylex, $1, $3, $2, yyS[yypt-1].offset)
		}
	| SetOpClauseList SetOp ValuesSetOpGroup
		{
		$$ = appendValuesSetOp(yylex, $1, $3, $2, yyS[yypt-1].offset)
		}
	| ValuesSetOpGroup SetOp ValuesSetOpOperand
		{
		first := $1.(ast.QueryNode)
		next := $3.(ast.QueryNode)
		$$ = setOprParts{{query: first}, {query: next, operator: *$2.(*ast.SetOprType)}}
		}
	| ValuesSetOpList SetOp ValuesSetOpOperand
		{
		$$ = appendValuesSetOp(yylex, $1, $3, $2, yyS[yypt-1].offset)
		}
	;

ValuesSetOpOperand:
	SetOpClause
		{
		$$ = $1.(setOprParts)[0].query
		}
	| ValuesStmt
		{
		$$ = $1.(*ast.ValuesStmt)
		}
	| ValuesSetOpGroup
		{
		$$ = $1.(ast.QueryNode)
		}
	;

ValuesSetOpGroup:
	'(' ValuesSetOpStmt ')'
		// Do not add ValuesSetOprStmt to SubSelect: that would make VALUES '('
		// ambiguous with the VALUES(column) expression in general expression contexts.
		{
		$$ = buildSetOpGroup($2, yyVAL.span)
		}
	;

SetOpStmt:
	SetOpStmtWithoutSeparateTail
	| SetOpStmtWithSeparateTail
	;

SetOpStmtWithoutSeparateTail:
	SetOpClauseList SetOp SelectStmt
		{ if !finishSelectSetOp(yylex, $1, $3, $2, yyS[yypt-1].offset, yyVAL.span, &$$) { return 1 } }
	| SetOpClauseList SetOp SubSelect
		{ if !finishSubquerySetOp(yylex, $1, $3, $2, yyS[yypt-1].offset, yyVAL.span, &$$) { return 1 } }
	;

SetOpStmtWithSeparateTail:
	SetOpClauseList SetOp SubSelect ParenQueryTail
		{ if !finishSubquerySetOpTail(yylex, $1, $3, $2, *$4, yyS[yypt-2].offset, yyVAL.span, &$$) { return 1 } }
	;

SetOpClauseList:
	SetOpClause
	| SetOpClauseList SetOp SetOpClause
		{
		$$ = appendSetOpClause(yylex, $1, $3, $2, yyS[yypt-1].offset)
		}
	;

SetOpClause:
	SelectStmt
		{
		$$ = setOprParts{{query: $1.(*ast.SelectStmt)}}
		}
	| SubSelect
		{
		$$ = setOprParts{{query: setOprQueryFromSubSelect($1.(*ast.SubqueryExpr))}}
		}
	;

SetOp:
	unionKeyword OptSetOpQuantifier
		{
		$$ = setOpType($2.(bool), ast.Union, ast.UnionAll)
		}
	| exceptKeyword OptSetOpQuantifier
		{
		$$ = setOpType($2.(bool), ast.Except, ast.ExceptAll)
		}
	| intersectKeyword OptSetOpQuantifier
		{
		$$ = setOpType($2.(bool), ast.Intersect, ast.IntersectAll)
		}
	;

OptSetOpQuantifier:
	OptSetQuantifierDefaultDistinct
	;

// SetOprLimit is a non-empty LIMIT clause, used so that a set operation
// operand followed by an optional LIMIT does not introduce a reduce/reduce
// conflict against the operand-without-LIMIT production.
SetOpLimit:
	limitKeyword LimitOption
		{
		$$ = buildQueryLimit(nil, $2.(ast.ExprNode), yyVAL.span)
		}
	| limitKeyword LimitOption ',' LimitOption
		{
		$$ = buildQueryLimit($2.(ast.ExprNode), $4.(ast.ExprNode), yyVAL.span)
		}
	| limitKeyword LimitOption offsetKeyword LimitOption
		{
		$$ = buildQueryLimit($4.(ast.ExprNode), $2.(ast.ExprNode), yyVAL.span)
		}
	;

OptWindowClause:
	/* EMPTY */

	{
		$$ = nil
		}
	| windowKeyword WindowDefinitionList
		{
		$$ = $2.([]pkast.WindowSpecNode)
		}
	;

WindowDefinitionList:
	WindowDefinition
		{
		$$ = []pkast.WindowSpecNode{$1.(*ast.WindowSpec)}
		}
	| WindowDefinitionList ',' WindowDefinition
		{
		$$ = append($1.([]pkast.WindowSpecNode), $3.(*ast.WindowSpec))
		}
	;

WindowDefinition:
	WindowName asKeyword WindowSpec
		{
		$$ = nameWindowSpec($3.(*ast.WindowSpec), syntaxIdent(yylex, $1, yyS[yypt-2].span), yyVAL.span)
		}
	;

WindowSpec:
	'(' WindowSpecDetails ')'
		{
		windowSpec := $2.(*ast.WindowSpec)
		windowSpec.SetSpan(yyVAL.span)
		$$ = windowSpec
		}
	;

WindowSpecDetails:
	OptExistingWindowName OptWindowPartitionClause OptWindowOrderByClause OptWindowFrameClause
		{
		$$ = buildWindowSpec(syntaxIdent(yylex, $1, yyS[yypt-3].span), $2, $3, $4, yyVAL.span)
		}
	;

OptExistingWindowName:
	/* EMPTY */

	{
		$$ = ""
		}
	| WindowName
		{
		$$ = $1
		}
	;

OptWindowPartitionClause:
	/* EMPTY */

	{
		$$ = nil
		}
	| partitionKeyword byKeyword ByItemList
		{
		$$ = syntaxPartitionBy($3.([]*syntaxByItem), yyVAL.span)
		}
	;

OptWindowOrderByClause:
	/* EMPTY */

	{
		$$ = nil
		}
	| orderKeyword byKeyword ByItemList
		{
		$$ = syntaxOrderBy($3.([]*syntaxByItem), yyVAL.span)
		}
	;

OptWindowFrameClause:
	/* EMPTY */

	{
		$$ = nil
		}
	| WindowFrameUnits WindowFrameExtent OptWindowFrameExclusion
		{
		frame, _ := $3.(*ast.FrameClause)
		$$ = buildWindowFrameClause(frame, $1.(ast.FrameType), *$2, yyS[yypt-2].offset, yyVAL.span)
		}
	;

WindowFrameExtent:
	WindowFrameStart
		{
		$$ = buildWindowFrameExtent($1.(*ast.FrameBound))
		}
	| WindowFrameBetween
		{
		$$ = $1
		}
	;

WindowFrameStart:
	unboundedKeyword precedingKeyword
		{
		$$ = buildWindowFrameBound(ast.Preceding, true, nil, lex.Ident{}, 0, yyVAL.span)
		}
	| NumLiteral precedingKeyword
		{
		$$ = buildWindowFrameBound(ast.Preceding, false, $1.(ast.ExprNode), lex.Ident{}, 0, yyVAL.span)
		}
	| StringLiteral precedingKeyword
		{
		$$ = buildWindowFrameBound(ast.Preceding, false, finalizeStringLiteral(yylex, $1.(*stringLiteralParts)), lex.Ident{}, yyS[yypt-1].offset, yyVAL.span)
		}
	| parameterToken precedingKeyword
		{
		$$ = buildWindowFrameBound(ast.Preceding, false, yyGetParser(yylex).newParamMarkerExpr(yyS[yypt-1].span), lex.Ident{}, 0, yyVAL.span)
		}
	| intervalKeyword Expr TimeUnit precedingKeyword
		{
		$$ = buildWindowFrameBound(ast.Preceding, false, $2, syntaxIdent(yylex, $3, yyS[yypt-1].span), 0, yyVAL.span)
		}
	| currentKeyword rowKeyword
		{
		$$ = buildWindowFrameBound(ast.CurrentRow, false, nil, lex.Ident{}, 0, yyVAL.span)
		}
	;

WindowFrameBetween:
	betweenKeyword WindowFrameBound andKeyword WindowFrameBound
		{
		$$ = buildWindowFrameBetween($2.(*ast.FrameBound), $4.(*ast.FrameBound), yyS[yypt-2].span, yyS[yypt].span)
		}
	;

WindowFrameBound:
	WindowFrameStart
		{
		bound := $1.(*ast.FrameBound)
		bound.SetSpan(yyVAL.span)
		$$ = bound
		}
	| unboundedKeyword followingKeyword
		{
		$$ = buildWindowFrameBound(ast.Following, true, nil, lex.Ident{}, 0, yyVAL.span)
		}
	| NumLiteral followingKeyword
		{
		$$ = buildWindowFrameBound(ast.Following, false, $1.(ast.ExprNode), lex.Ident{}, 0, yyVAL.span)
		}
	| StringLiteral followingKeyword
		{
		$$ = buildWindowFrameBound(ast.Following, false, finalizeStringLiteral(yylex, $1.(*stringLiteralParts)), lex.Ident{}, yyS[yypt-1].offset, yyVAL.span)
		}
	| parameterToken followingKeyword
		{
		$$ = buildWindowFrameBound(ast.Following, false, yyGetParser(yylex).newParamMarkerExpr(yyS[yypt-1].span), lex.Ident{}, 0, yyVAL.span)
		}
	| intervalKeyword Expr TimeUnit followingKeyword
		{
		$$ = buildWindowFrameBound(ast.Following, false, $2, syntaxIdent(yylex, $3, yyS[yypt-1].span), 0, yyVAL.span)
		}
	;

OptOverClause:
	/* EMPTY */

	{
		$$ = nil
		}
	| OverClause
		{
		spec := $1.(*ast.WindowSpec)
		$$ = spec
		}
	;

OverClause:
	overKeyword WindowNameOrSpec
		{
		windowSpec := $2.(*ast.WindowSpec)
		windowSpec.SetSpan(yyVAL.span)
		$$ = windowSpec
		}
	;

WindowNameOrSpec:
	WindowName
		{
		$$ = buildWindowAlias(syntaxIdent(yylex, $1, yyS[yypt].span), yyVAL.span)
		}
	| WindowSpec
		{
		$$ = $1.(*ast.WindowSpec)
		}
	;

OptWindowFrameExclusion:
	/* EMPTY */

	{
		$$ = nil
		}
	| excludeKeyword currentKeyword rowKeyword
		{
		$$ = buildWindowFrameExclusion(pkast.WindowFrameExcludeCurrentRow, yyS[yypt-2].offset)
		}
	| excludeKeyword groupKeyword
		{
		$$ = buildWindowFrameExclusion(pkast.WindowFrameExcludeGroup, yyS[yypt-1].offset)
		}
	| excludeKeyword tiesKeyword
		{
		$$ = buildWindowFrameExclusion(pkast.WindowFrameExcludeTies, yyS[yypt-1].offset)
		}
	| excludeKeyword noKeyword othersKeyword
		{
		$$ = buildWindowFrameExclusion(pkast.WindowFrameExcludeNoOthers, yyS[yypt-2].offset)
		}
	;

WindowFrameUnits:
	rowsKeyword
		{
		$$ = ast.FrameType(ast.Rows)
		}
	| rangeKeyword
		{
		$$ = ast.FrameType(ast.Ranges)
		}
	| groupsKeyword
		{
		$$ = ast.FrameType(ast.Groups)
		}
	;

WithSelectStmt:
	WithClause SelectStmt
		{
		$$ = attachQueryWith($2.(*ast.SelectStmt), $1.(*ast.WithClause), yyVAL.span)
		}
	| WithClause SetOpStmt
		{
		$$ = attachQueryWith($2.(*ast.SetOprStmt), $1.(*ast.WithClause), yyVAL.span)
		}
	| WithClause ValuesSetOpStmt
		{
		$$ = attachQueryWith($2.(*ast.SetOprStmt), $1.(*ast.WithClause), yyVAL.span)
		}
	| WithClause ParenthesizedQueryStmt
		{
		$$ = withClauseParenthesizedSelect($1.(*ast.WithClause), $2.(ast.QueryNode), yyVAL.span)
		}
	;

OptSelectInto:
	/* EMPTY */
	%prec emptyPrecedence
		{
		$$ = nil
		}
	| SelectIntoClause
	;

SelectIntoClause:
	intoKeyword SpNameList
		{
		$$ = buildSelectInto(ast.SelectIntoVarList, "", $2.([]*ast.VariableTarget), yyVAL.span)
		}
	| intoKeyword outfileKeyword stringLiteralToken SelectIntoOutfileOptions
		{
		$$ = finishSelectOutfile($4.(*ast.SelectIntoStatement), $3, yyVAL.span)
		}
	| intoKeyword dumpfileKeyword stringLiteralToken
		{
		$$ = buildSelectInto(ast.SelectIntoDumpfile, $3, nil, yyVAL.span)
		}
	;

SelectIntoOutfileOptions:
	OptFileCharsetClause OptFields OptLines
		{
		$$ = buildSelectOutfileOptions(charsetName(syntaxIdentFromParts(yylex, $1, yyS[yypt-2].nameSpan)), $2.(*ast.FieldsClause), $3.(*ast.LinesClause))
		}
	;

// A nonempty tail avoids ambiguity with ordinary parenthesized expressions.
ParenQueryTail:
	OrderByClause OptQueryLimitClause OptSelectLock OptSelectInto
		{
		limit, _ := $2.(*ast.Limit)
		$$ = finishParenQueryTail(parenQueryTailShape{OrderBy: $1.(*ast.OrderByClause), Limit: limit}, $3, $4)
		}
	| OrderByClause OptQueryLimitClause SelectIntoClause OptSelectLock
		{
		limit, _ := $2.(*ast.Limit)
		$$ = finishParenQueryTail(parenQueryTailShape{OrderBy: $1.(*ast.OrderByClause), Limit: limit, Into: $3.(*ast.SelectIntoStatement)}, $4, nil)
		}
	| SetOpLimit OptSelectLock OptSelectInto
		{
		$$ = finishParenQueryTail(parenQueryTailShape{Limit: $1.(*ast.Limit)}, $2, $3)
		}
	| SetOpLimit SelectIntoClause OptSelectLock
		{
		$$ = finishParenQueryTail(parenQueryTailShape{Limit: $1.(*ast.Limit), Into: $2.(*ast.SelectIntoStatement)}, $3, nil)
		}
	| SelectLockClause OptSelectInto
		{
		$$ = finishParenQueryTail(parenQueryTailShape{Lock: $1.(*ast.SelectLockInfo)}, nil, $2)
		}
	| SelectIntoClause OptSelectLock
		{
		$$ = finishParenQueryTail(parenQueryTailShape{Into: $1.(*ast.SelectIntoStatement)}, $2, nil)
		}
	;

ParenthesizedQueryStmt:
	SubSelect %prec '('
		{
		$$ = parenthesizedQuery($1.(*ast.SubqueryExpr), yyVAL.span)
		}
	| SubSelect ParenQueryTail %prec '('
		{
		sub := $1.(*ast.SubqueryExpr); inner := parenthesizedQuery(sub, sub.Span())
		queryTail := parenQueryTail(inner, *$2); queryTail.Parenthesized = false; queryTail.SetSpan(yyVAL.span); $$ = queryTail
		}
	;

ProcedureAnalyseStmt:
	SelectStmt ProcedureAnalyseClause OptSelectLock
		{ if !attachProcedureAnalyseStatement(yylex, $1, $2, $3, yyVAL.span, &$$) { return 1 } }
	| SetOpStmt ProcedureAnalyseClause OptSelectLock
		{ if !attachProcedureAnalyseStatement(yylex, $1, $2, $3, yyVAL.span, &$$) { return 1 } }
	| ParenthesizedQueryStmt ProcedureAnalyseClause OptSelectLock
		{ if !attachProcedureAnalyseStatement(yylex, $1, $2, $3, yyVAL.span, &$$) { return 1 } }
	;

// DML (INSERT/UPDATE/DELETE)

// Data manipulation statements
InsertStmt:
	insertKeyword OptTableOptimizerHints OptPriority OptIgnore OptInto TableName OptPartitionNameList InsertValues OptOnDuplicateKeyUpdateClause OptReturningClause
		{
		$$ = finishInsertStmt($8.(*ast.InsertStmt), $3, $4, $6, $7, yyS[yypt-3].span, $9, $10, yyVAL.span)
		}
	;

OptReturningClause:
	/* EMPTY */
	{

		$$ = (*ast.FieldList)(nil)
		}
	| returningKeyword FieldList
		{
		fieldList := &ast.FieldList{Items: $2}
		fieldList.SetSpan(yyS[yypt].span)
		$$ = fieldList
		}
	;

InsertValues:
	'(' OptColumnNameList ')' ValuesKeyword ValuesList OptInsertRowAlias
		{
		$$ = &ast.InsertStmt{BaseInsertStmt: pkast.BaseInsertStmt{Columns: syntaxInsertColumns($2.([]ast.QualifiedName)), Values: $5.([][]ast.ExprNode)}, RowAlias: $6.(*ast.InsertRowAlias)}
		}
	| '(' OptColumnNameList ')' SelectStmt
		{
		$$ = &ast.InsertStmt{BaseInsertStmt: pkast.BaseInsertStmt{Columns: syntaxInsertColumns($2.([]ast.QualifiedName)), Query: $4.(*ast.SelectStmt)}}
		}
	| '(' OptColumnNameList ')' '(' SelectStmt ')'
		{
		$$ = &ast.InsertStmt{BaseInsertStmt: pkast.BaseInsertStmt{Columns: syntaxInsertColumns($2.([]ast.QualifiedName)), Query: $5.(*ast.SelectStmt)}}
		}
	| '(' OptColumnNameList ')' SetOpStmt
		{
		$$ = &ast.InsertStmt{BaseInsertStmt: pkast.BaseInsertStmt{Columns: syntaxInsertColumns($2.([]ast.QualifiedName)), Query: $4.(*ast.SetOprStmt)}}
		}
	| '(' OptColumnNameList ')' WithSelectStmt
		{
		$$ = &ast.InsertStmt{BaseInsertStmt: pkast.BaseInsertStmt{Columns: syntaxInsertColumns($2.([]ast.QualifiedName)), Query: $4.(ast.QueryNode)}}
		}
	| '(' OptColumnNameList ')' '(' WithSelectStmt ')'
		{
		$$ = &ast.InsertStmt{BaseInsertStmt: pkast.BaseInsertStmt{Columns: syntaxInsertColumns($2.([]ast.QualifiedName)), Query: $5.(ast.QueryNode)}}
		}
	| ValuesKeyword ValuesList OptInsertRowAlias %prec insertValuesPrecedence
		{
		$$ = &ast.InsertStmt{BaseInsertStmt: pkast.BaseInsertStmt{Values: $2.([][]ast.ExprNode)}, RowAlias: $3.(*ast.InsertRowAlias)}
		}
	| '(' SelectStmt ')'
		{

		stmt := &ast.InsertStmt{}
		stmt.BaseInsertStmt.Query = $2.(*ast.SelectStmt)
		$$ = stmt
		}
	| SelectStmt
		{

		stmt := &ast.InsertStmt{}
		stmt.BaseInsertStmt.Query = $1.(*ast.SelectStmt)
		$$ = stmt
		}
	| SetOpStmt
		{

		stmt := &ast.InsertStmt{}
		stmt.BaseInsertStmt.Query = $1.(*ast.SetOprStmt)
		$$ = stmt
		}
	| WithSelectStmt
		{

		stmt := &ast.InsertStmt{}
		stmt.BaseInsertStmt.Query = $1.(ast.QueryNode)
		$$ = stmt
		}
	| '(' WithSelectStmt ')'
		{

		stmt := &ast.InsertStmt{}
		stmt.BaseInsertStmt.Query = $2.(ast.QueryNode)
		$$ = stmt
		}
	| setKeyword OptColumnSetValueList OptInsertRowAlias
		{
		$$ = &ast.InsertStmt{Assignments: $2.([]*ast.Assignment), RowAlias: $3.(*ast.InsertRowAlias)}
		}
	;

ValuesKeyword:
	valueKeyword
	| valuesKeyword
	;

ValuesList:
	RowValue
		{
		$$ = [][]ast.ExprNode{$1.([]ast.ExprNode)}
		}
	| ValuesList ',' RowValue
		{
		$$ = append($1.([][]ast.ExprNode), $3.([]ast.ExprNode))
		}
	;

RowValue:
	'(' RowValueContents ')'
		{
		$$ = $2
		}
	;

RowValueContents:
	RowValueElementList
	;

// MySQL and MariaDB accept an empty VALUES() row, this parser rejects it
// as non-human usage (see testdata/mtr/report/manual-review.md).
RowValueElementList:
	RowValueElementList ',' ExprOrDefault
		{
		$$ = append($1.([]ast.ExprNode), $3)
		}
	| ExprOrDefault
		{
		$$ = []ast.ExprNode{$1}
		}
	;

ExprOrDefault:
	Expr
	| defaultKeyword
		{
		expr := &ast.DefaultExpr{}
		expr.SetSpan(yyVAL.span)
		$$ = expr
		}
	;

ColumnSetValue:
	ColumnName equalToken ExprOrDefault
		{
		$$ = buildAssignment(syntaxName($1.([]lex.Ident)...), $3, yyVAL.span)
		}
	;

OptColumnSetValueList:
	/* EMPTY */

	{
		$$ = []*ast.Assignment{}
		}
	| ColumnSetValue
		{
		$$ = []*ast.Assignment{$1.(*ast.Assignment)}
		}
	| OptColumnSetValueList ',' ColumnSetValue
		{
		$$ = append($1.([]*ast.Assignment), $3.(*ast.Assignment))
		}
	;

/*
 * ON DUPLICATE KEY UPDATE col_name=expr [, col_name=expr] ...
 * See https://dev.mysql.com/doc/refman/5.7/en/insert-on-duplicate.html
 */
OptOnDuplicateKeyUpdateClause:
	/* EMPTY */

	{
		$$ = nil
		}
	| onKeyword duplicateKeyword keyKeyword updateKeyword AssignmentList
		{
		$$ = $5
		}
	;

// Insert Statements END
// Replace Statements
// See https://dev.mysql.com/doc/refman/5.7/en/replace.html
ReplaceStmt:
	replaceKeyword OptTableOptimizerHints OptPriority OptInto TableName OptPartitionNameList InsertValues
		{ if !buildReplaceStatement(yylex, $7, $3, $5, $6, yyS[yypt-1].span, yyVAL.span, &$$) { return 1 } }
	;

AssignmentList:
	Assignment
		{
		$$ = []*ast.Assignment{$1.(*ast.Assignment)}
		}
	| AssignmentList ',' Assignment
		{
		$$ = append($1.([]*ast.Assignment), $3.(*ast.Assignment))
		}
	;

Assignment:
	ColumnName equalToken ExprOrDefault
		{
		$$ = buildAssignment(syntaxName($1.([]lex.Ident)...), $3, yyVAL.span)
		}
	;

UpdateStmt:
	updateKeyword OptTableOptimizerHints OptPriority OptIgnore TableRef setKeyword AssignmentList OptWhereClause OptOrderByClause OptLimitClause OptReturningClause
		{
		$$ = buildUpdateStmt($3, $5, yyS[yypt-6].span, $7, $4, $2, $8, $9, $10, $11, yyVAL.span)
		}
	| updateKeyword OptTableOptimizerHints OptPriority OptIgnore TableRefs setKeyword AssignmentList OptWhereClause OptReturningClause
		{
		$$ = buildUpdateStmt($3, $5, yyS[yypt-4].span, $7, $4, $2, $8, nil, nil, $9, yyVAL.span)
		}
	;

DeleteStmt:
	deleteKeyword OptTableOptimizerHints OptPriority OptQuick OptIgnore fromKeyword TableName OptPartitionNameList OptIndexHintList OptWhereClause OptOrderByClause OptLimitClause OptReturningClause
		{
		$$ = buildSingleTableDelete($7, $8, yyS[yypt-5].span, $9, yyS[yypt-4].span, $3, $4, $5, $2, $10, $11, $12, $13, yyVAL.span)
		}
	| deleteKeyword OptTableOptimizerHints OptPriority OptQuick OptIgnore TableNameList fromKeyword TableRefs OptWhereClause
		{
		$$ = buildMultiTableDelete($3, $4, $5, true, $6, $8, yyS[yypt-1].span, $2, $9, nil, nil, yyVAL.span)
		}
	| deleteKeyword OptTableOptimizerHints OptPriority OptQuick OptIgnore fromKeyword TableNameList usingKeyword TableRefs OptWhereClause OptOrderByClause OptLimitClause
		{
		$$ = buildMultiTableDelete($3, $4, $5, false, $7, $9, yyS[yypt-3].span, $2, $10, $11, $12, yyVAL.span)
		}
	;

OptColumnNameOrUserVariableList:
	/* EMPTY */

	{
		$$ = []*ast.ColumnNameOrUserVar{}
		}
	| ColumnNameOrUserVariableList
		{
		$$ = $1.([]*ast.ColumnNameOrUserVar)
		}
	;

ColumnNameOrUserVariableList:
	ColumnNameOrUserVariable
		{
		$$ = []*ast.ColumnNameOrUserVar{$1.(*ast.ColumnNameOrUserVar)}
		}
	| ColumnNameOrUserVariableList ',' ColumnNameOrUserVariable
		{
		$$ = append($1.([]*ast.ColumnNameOrUserVar), $3.(*ast.ColumnNameOrUserVar))
		}
	;

ColumnNameOrUserVariable:
	ColumnName
		{

		columnNameOrUserVar := &ast.ColumnNameOrUserVar{}
		columnNameOrUserVar.ColumnName = namePointer(syntaxName($1.([]lex.Ident)...))
		$$ = columnNameOrUserVar
		}
	| UserVariable
		{

		columnNameOrUserVar := &ast.ColumnNameOrUserVar{}
		columnNameOrUserVar.UserVar = $1.(*ast.VariableExpr)
		$$ = columnNameOrUserVar
		}
	;

OptParenthesizedColumnNameOrUserVariableList:
	/* EMPTY */

	{
		$$ = []*ast.ColumnNameOrUserVar{}
		}
	| '(' OptColumnNameOrUserVariableList ')'
		{
		$$ = $2.([]*ast.ColumnNameOrUserVar)
		}
	;

OptQuick:
	/* EMPTY */
	%prec emptyPrecedence
		{
		$$ = false
		}
	| quickKeyword
		{
		$$ = true
		}
	;

OptIgnore:
	/* EMPTY */

	{
		$$ = false
		}
	| ignoreKeyword
		{
		$$ = true
		}
	;

OptLimitClause:
	/* EMPTY */

	{
		$$ = nil
		}
	| limitKeyword LimitOption
		{
		limit := &ast.Limit{BaseLimit: pkast.BaseLimit{Count: $2.(ast.ExprNode)}}
		limit.SetSpan(yyVAL.span)
		$$ = limit
		}
	;

OptPriority:
	/* EMPTY */

	{
		$$ = mysql.NoPriority
		}
	| lowPriorityKeyword
		{
		$$ = mysql.LowPriority
		}
	| highPriorityKeyword
		{
		$$ = mysql.HighPriority
		}
	| delayedKeyword
		{
		$$ = mysql.DelayedPriority
		}
	;

WithUpdateStmt:
	WithClause UpdateStmt
		{
		$$ = $2
		$$.(*ast.UpdateStmt).With = $1.(*ast.WithClause)
		$$.SetSpan(yyVAL.span)
		}
	;

WithDeleteStmt:
	WithClause DeleteStmt
		{
		$$ = $2
		$$.(*ast.DeleteStmt).With = $1.(*ast.WithClause)
		$$.SetSpan(yyVAL.span)
		}
	;

// https://dev.mysql.com/doc/refman/5.7/en/insert.html
// INSERT [LOW_PRIORITY | DELAYED | HIGH_PRIORITY] [IGNORE]
// [INTO] tbl_name
// [PARTITION (partition_name [, partition_name] ...)]
// [(col_name [, col_name] ...)]
// {VALUES | VALUE} (value_list) [, (value_list)] ...
// [ON DUPLICATE KEY UPDATE assignment_list]
// INSERT [LOW_PRIORITY | DELAYED | HIGH_PRIORITY] [IGNORE]
// [INTO] tbl_name
// [PARTITION (partition_name [, partition_name] ...)]
// SET assignment_list
// [ON DUPLICATE KEY UPDATE assignment_list]
// INSERT [LOW_PRIORITY | HIGH_PRIORITY] [IGNORE]
// [INTO] tbl_name
// [PARTITION (partition_name [, partition_name] ...)]
// [(col_name [, col_name] ...)]
// SELECT ...
// [ON DUPLICATE KEY UPDATE assignment_list]
// value:
// {expr | DEFAULT}
// value_list:
// value [, value] ...
// assignment:
// col_name = value
// assignment_list:
// assignment [, assignment] ...
// INSERT statement with optional PARTITION clause.
OptInsertRowAlias:
	/* EMPTY */
	{

		$$ = (*ast.InsertRowAlias)(nil)
		}
	| asKeyword Identifier OptInsertRowAliasColumns
		{
		$$ = buildInsertRowAlias(syntaxIdent(yylex, $2, yyS[yypt-1].span), $3, yyVAL.span)
		}
	;

OptInsertRowAliasColumns:
	/* EMPTY */
	{

		$$ = ([]ast.QualifiedName)(nil)
		}
	| '(' ColumnNameList ')'
		{
		$$ = $2.([]ast.QualifiedName)
		}
	;

OptInto:
	/* EMPTY */

	{

		}
	| intoKeyword
	;

// Expressions & Predicates

Literal:
	falseKeyword
		{
		$$ = syntaxLiteral(yylex, pkast.LiteralBoolean, "false", yyS[yypt].span)
		}
	| nullKeyword
		{
		$$ = syntaxLiteral(yylex, pkast.LiteralNull, "null", yyS[yypt].span)
		}
	| trueKeyword
		{
		$$ = syntaxLiteral(yylex, pkast.LiteralBoolean, "true", yyS[yypt].span)
		}
	| floatLiteralToken
		{
		$$ = numericLiteral(yylex, $1, yyS[yypt].span)
		}
	| decimalLiteralToken
		{
		$$ = numericLiteral(yylex, $1, yyS[yypt].span)
		}
	| integerLiteralToken
		{
		$$ = numericLiteral(yylex, $1, yyS[yypt].span)
		}
	| StringLiteral %prec belowStringLiteralPrecedence
		{
		$$ = finalizeStringLiteral(yylex, $1.(*stringLiteralParts))
		}
	| charsetIntroducerToken StringLiteral %prec belowStringLiteralPrecedence
		{ if !buildIntroducedStringLiteral(yylex, $1, $2, yyS[yypt-1].span, yyVAL.span, &$$) { return 1 } }
	| charsetIntroducerToken hexLiteralToken
		{ if !buildIntroducedHexLiteral(yylex, $1, yyS[yypt].span, yyS[yypt-1].span, yyVAL.span, &$$) { return 1 } }
	| charsetIntroducerToken bitLiteralToken
		{ if !buildIntroducedBitLiteral(yylex, $1, yyS[yypt].span, yyS[yypt-1].span, yyVAL.span, &$$) { return 1 } }
	| hexLiteralToken
		{
		$$ = binaryLiteral(yylex, pkast.LiteralHex, yyS[yypt].span)
		}
	| bitLiteralToken
		{
		$$ = binaryLiteral(yylex, pkast.LiteralBit, yyS[yypt].span)
		}
	;

StringLiteral:
	stringLiteralToken
		{
		$$ = newStringLiteralParts($1, yyS[yypt].span)
		}
	| StringLiteral stringLiteralToken
		{
		$$ = appendStringLiteralParts($1.(*stringLiteralParts), $2, yyVAL.span)
		}
	;

StringList:
	stringLiteralToken
		{
		$$ = []*pkast.BaseLiteralExpr{typeLiteral(yylex, pkast.LiteralString, $1, yyS[yypt].span)}
		}
	| StringList ',' stringLiteralToken
		{
		$$ = append($1.([]*pkast.BaseLiteralExpr), typeLiteral(yylex, pkast.LiteralString, $3, yyS[yypt].span))
		}
	;

// MySQL expression defaults require parentheses; MariaDB also accepts bare
// functions, column references, and variables. Bare arithmetic is not allowed.
DefaultValueExpr:
	CurrentTimeFunction
	| SignedLiteral
	| FunctionCallGeneric
	| FunctionCallNonKeyword
	| ColumnRef
		{ if !buildDefaultColumnValue(yylex, $1, &$$) { return 1 } }
	| Variable
	| AggregateExpr
	| SpatialFunctionName '(' OptExprList ')'
		{
		$$ = buildDefaultSpatialCall(functionName(yylex, $1, yyS[yypt-3].span), $3, yyVAL.span)
		}
	| '(' Expr ')'
		{
		expr := &ast.ParenthesesExpr{}; expr.Expr = $2
		expr.SetSpan(yyVAL.span); $$ = expr
		}
	| SubSelect
	| castKeyword '(' Expr asKeyword CastType ')'
		{
		$$ = buildFuncCastExpr($3, syntaxTypeNode(yylex, $5.(*ast.TypeName), yyS[yypt-1].span), ast.CastFunction, yyVAL.span)
		}
	| castFunction '(' Expr asKeyword CastType ')'
		{
		$$ = buildFuncCastExpr($3, syntaxTypeNode(yylex, $5.(*ast.TypeName), yyS[yypt-1].span), ast.CastFunction, yyVAL.span)
		}
	;

CurrentTimeFunction:
	CurrentTimeKeyword
		{
		$$ = buildCurrentTimeExpr(functionName(yylex, "CURRENT_TIMESTAMP", yyS[yypt].span), nil, yyVAL.span)
		}
	| CurrentTimeFunctionName '(' ')'
		{
		$$ = buildCurrentTimeExpr(functionName(yylex, "CURRENT_TIMESTAMP", yyS[yypt-2].span), nil, yyVAL.span)
		}
	| CurrentTimeFunctionName '(' NUM ')'
		{
		$$ = buildCurrentTimeExpr(functionName(yylex, "CURRENT_TIMESTAMP", yyS[yypt-3].span), []ast.ExprNode{numericLiteral(yylex, $3, yyS[yypt-1].span)}, yyVAL.span)
		}
	;

/*
* See https://dev.mysql.com/doc/refman/5.7/en/date-and-time-functions.html#function_localtime
* CurrentTimeKeyword synonyms are canonicalized to CURRENT_TIMESTAMP for defaults.
*/
CurrentTimeFunctionName:
	currentTimestampKeyword
	| localtimeKeyword
	| localtimestampKeyword
	| nowFunction
	;

CurrentTimeKeyword:
	currentTimestampKeyword
	| localtimeKeyword
	| localtimestampKeyword
	;

SignedLiteral:
	Literal
		{
		$$ = $1
		}
	| '+' NumLiteral
		{
		$$ = buildUnaryExpr(opcode.Plus, $2.(ast.ExprNode), yyVAL.span)
		}
	| '-' NumLiteral
		{
		$$ = buildUnaryExpr(opcode.Minus, $2.(ast.ExprNode), yyVAL.span)
		}
	;

NumLiteral:
	integerLiteralToken
		{
		$$ = numericLiteral(yylex, $1, yyS[yypt].span)
		}
	| floatLiteralToken
		{
		$$ = numericLiteral(yylex, $1, yyS[yypt].span)
		}
	| decimalLiteralToken
		{
		$$ = numericLiteral(yylex, $1, yyS[yypt].span)
		}
	;

LengthNum:
	NUM
		{
		$$ = getUint64FromNUM($1)
		}
	;

NUM:
	integerLiteralToken
	;

HashString:
	stringLiteralToken
		{
		$$ = $1
		}
	;

BitExpr:
	BitExpr '|' BitExpr
		{
		$$ = buildBinaryExpr(opcode.Or, $1, $3, yyVAL.span)
		}
	| BitExpr '&' BitExpr
		{
		$$ = buildBinaryExpr(opcode.And, $1, $3, yyVAL.span)
		}
	| BitExpr shiftLeftToken BitExpr
		{
		$$ = buildBinaryExpr(opcode.LeftShift, $1, $3, yyVAL.span)
		}
	| BitExpr shiftRightToken BitExpr
		{
		$$ = buildBinaryExpr(opcode.RightShift, $1, $3, yyVAL.span)
		}
	| BitExpr '+' BitExpr
		{
		$$ = buildBinaryExpr(opcode.Plus, $1, $3, yyVAL.span)
		}
	| BitExpr '-' BitExpr
		{
		$$ = buildBinaryExpr(opcode.Minus, $1, $3, yyVAL.span)
		}
	| BitExpr '+' intervalKeyword Expr TimeUnit %prec '+'
		{
		$$ = buildDateIntervalExpr(functionName(yylex, "DATE_ADD", loc.InvalidSpan()),
		[]ast.ExprNode{$1, $4}, syntaxIdent(yylex, $5, yyS[yypt].span), false, yyVAL.span)
		}
	| BitExpr '-' intervalKeyword Expr TimeUnit %prec '+'
		{
		$$ = buildDateIntervalExpr(functionName(yylex, "DATE_SUB", loc.InvalidSpan()),
		[]ast.ExprNode{$1, $4}, syntaxIdent(yylex, $5, yyS[yypt].span), false, yyVAL.span)
		}
	| BitExpr '*' BitExpr
		{
		$$ = buildBinaryExpr(opcode.Mul, $1, $3, yyVAL.span)
		}
	| BitExpr '/' BitExpr
		{
		$$ = buildBinaryExpr(opcode.Div, $1, $3, yyVAL.span)
		}
	| BitExpr '%' BitExpr
		{
		$$ = buildBinaryExpr(opcode.Mod, $1, $3, yyVAL.span)
		}
	| BitExpr divKeyword BitExpr
		{
		$$ = buildBinaryExpr(opcode.IntDiv, $1, $3, yyVAL.span)
		}
	| BitExpr modKeyword BitExpr
		{
		$$ = buildBinaryExpr(opcode.Mod, $1, $3, yyVAL.span)
		}
	| BitExpr '^' BitExpr
		{
		$$ = buildBinaryExpr(opcode.Xor, $1, $3, yyVAL.span)
		}
	| SimpleExpr %prec emptyPrecedence
	;

LimitOption:
	LengthNum
		{
		$$ = numericLiteral(yylex, $1, yyS[yypt].span)
		}
	| parameterToken
		{
		$$ = yyGetParser(yylex).newParamMarkerExpr(yyS[yypt].span)
		}
	;

Variable:
	SystemVariable
	| UserVariable
	;

SystemVariable:
	doubleAtIdentifierToken
		{
		$$ = &ast.VariableExpr{Target: syntaxSystemVariableTarget(yylex, $1, yyS[yypt].span)}
		$$.SetSpan(yyVAL.span)
		}
	;

UserVariable:
	singleAtIdentifierToken
		{
		$$ = &ast.VariableExpr{Target: syntaxAtVariableTarget(yylex, $1, yyS[yypt].span)}
		$$.SetSpan(yyVAL.span)
		}
	;

// Expressions
Expr:
	singleAtIdentifierToken assignmentToken Expr
		{
		$$ = &ast.VariableExpr{Target: syntaxAtVariableTarget(yylex, $1, yyS[yypt-2].span), Value: $3}
		$$.SetSpan(yyVAL.span)
		}
	| Expr LogOr Expr %prec concatenationToken
		{
		$$ = buildBinaryExpr(opcode.LogicOr, $1, $3, yyVAL.span)
		}
	| Expr xorKeyword Expr
		{
		$$ = buildBinaryExpr(opcode.LogicXor, $1, $3, yyVAL.span)
		}
	| Expr LogAnd Expr %prec logicalAndToken
		{
		$$ = buildBinaryExpr(opcode.LogicAnd, $1, $3, yyVAL.span)
		}
	| notKeyword Expr
		{
		$$ = buildNotExpr($2, yyVAL.span)
		}
	| BooleanPrimaryExpr IsOrNotOp trueKeyword %prec isKeyword
		{
		$$ = &ast.IsTruthExpr{Expr: $1, Not: !$2.(bool), True: 1}
		$$.SetSpan(yyVAL.span)
		}
	| BooleanPrimaryExpr IsOrNotOp falseKeyword %prec isKeyword
		{
		$$ = &ast.IsTruthExpr{Expr: $1, Not: !$2.(bool), True: 0}
		$$.SetSpan(yyVAL.span)
		}
	| BooleanPrimaryExpr IsOrNotOp unknownKeyword %prec isKeyword
		{
		$$ = &ast.IsNullExpr{Expr: $1, Not: !$2.(bool)}
		$$.SetSpan(yyVAL.span)
		}
	/* https://mariadb.com/docs/server/reference/sql-structure/operators/comparison-operators/is-json */
	| BooleanPrimaryExpr IsOrNotOp jsonKeyword OptIsJSONType OptIsJSONUniqueKeys %prec isKeyword
		{
		$$ = &ast.IsJSONExpr{Expr: $1, Not: !$2.(bool), Type: $4, UniqueKeys: $5}
		$$.SetSpan(yyVAL.span)
		}
	| BooleanPrimaryExpr %prec emptyPrecedence
	;

/* MariaDB 12.3: https://mariadb.com/docs/server/reference/sql-structure/operators/comparison-operators/is-json */
OptIsJSONType:
	/* EMPTY */
	%prec emptyPrecedence
		{
		$$ = ""
		}
	| valueKeyword
		{
		$$ = "VALUE"
		}
	| arrayKeyword
		{
		$$ = "ARRAY"
		}
	| objectKeyword
		{
		$$ = "OBJECT"
		}
	| scalarKeyword
		{
		$$ = "SCALAR"
		}
	;

/* MariaDB 12.3: https://mariadb.com/docs/server/reference/sql-structure/operators/comparison-operators/is-json */
OptIsJSONUniqueKeys:
	/* EMPTY */
	%prec emptyPrecedence
		{
		$$ = ""
		}
	| withKeyword uniqueKeyword
		{
		$$ = "WITH UNIQUE KEYS"
		}
	| withKeyword uniqueKeyword keysKeyword
		{
		$$ = "WITH UNIQUE KEYS"
		}
	| withoutKeyword uniqueKeyword
		{
		$$ = "WITHOUT UNIQUE KEYS"
		}
	| withoutKeyword uniqueKeyword keysKeyword
		{
		$$ = "WITHOUT UNIQUE KEYS"
		}
	;

MaxValueOrExpression:
	maxvalueKeyword
		{
		$$ = &ast.MaxValueExpr{}
		$$.SetSpan(yyVAL.span)
		}
	| Expr
		{
		$$ = $1
		}
	;

LogOr:
	logicalOrToken
	| orKeyword
	;

LogAnd:
	logicalAndToken
	| andKeyword
	;

WhenClauseList:
	WhenClause
		{
		$$ = []*ast.WhenClause{$1.(*ast.WhenClause)}
		}
	| WhenClauseList WhenClause
		{
		$$ = append($1.([]*ast.WhenClause), $2.(*ast.WhenClause))
		}
	;

WhenClause:
	whenKeyword Expr thenKeyword Expr
		{
		$$ = &ast.WhenClause{Expr: $2, Result: $4}
		$$.(*ast.WhenClause).SetSpan(yyVAL.span)
		}
	;

OptElse:
	/* EMPTY */

	{
		$$ = nil
		}
	| elseKeyword Expr
		{
		$$ = $2
		}
	;

WindowFuncCall:
	rowNumberKeyword '(' ')' OverClause
		{
		$$ = buildRankingWindowFunc(functionName(yylex, $1, yyS[yypt-3].span), $4.(*ast.WindowSpec), yyVAL.span)
		}
	| rankKeyword '(' ')' OverClause
		{
		$$ = buildRankingWindowFunc(functionName(yylex, $1, yyS[yypt-3].span), $4.(*ast.WindowSpec), yyVAL.span)
		}
	| denseRankKeyword '(' ')' OverClause
		{
		$$ = buildRankingWindowFunc(functionName(yylex, $1, yyS[yypt-3].span), $4.(*ast.WindowSpec), yyVAL.span)
		}
	| cumeDistKeyword '(' ')' OverClause
		{
		$$ = buildRankingWindowFunc(functionName(yylex, $1, yyS[yypt-3].span), $4.(*ast.WindowSpec), yyVAL.span)
		}
	| percentRankKeyword '(' ')' OverClause
		{
		$$ = buildRankingWindowFunc(functionName(yylex, $1, yyS[yypt-3].span), $4.(*ast.WindowSpec), yyVAL.span)
		}
	| ntileKeyword '(' Expr ')' OverClause
		{
		$$ = buildWindowFuncExpr(functionName(yylex, $1, yyS[yypt-4].span), []ast.ExprNode{$3}, false, false, $5.(*ast.WindowSpec), yyVAL.span)
		}
	| leadKeyword '(' Expr OptLeadLagOffsetAndDefault ')' OptNullTreatment OverClause
		{
		$$ = buildLeadLagWindowFunc(functionName(yylex, $1, yyS[yypt-6].span), $3, $4, $6.(bool), $7.(*ast.WindowSpec), yyVAL.span)
		}
	| lagKeyword '(' Expr OptLeadLagOffsetAndDefault ')' OptNullTreatment OverClause
		{
		$$ = buildLeadLagWindowFunc(functionName(yylex, $1, yyS[yypt-6].span), $3, $4, $6.(bool), $7.(*ast.WindowSpec), yyVAL.span)
		}
	| firstValueKeyword '(' Expr ')' OptNullTreatment OverClause
		{
		$$ = buildWindowFuncExpr(functionName(yylex, $1, yyS[yypt-5].span), []ast.ExprNode{$3}, false, $5.(bool), $6.(*ast.WindowSpec), yyVAL.span)
		}
	| lastValueKeyword '(' Expr ')' OptLastValueSuffix
		{
		$$ = buildLastValueFunc(functionName(yylex, $1, yyS[yypt-4].span), []ast.ExprNode{$3}, $5, yyVAL.span)
		}
	| lastValueKeyword '(' Expr ',' ExprList ')'
		{
		$$ = buildLastValueFunc(functionName(yylex, $1, yyS[yypt-5].span), append([]ast.ExprNode{$3}, $5...), nil, yyVAL.span)
		}
	| nthValueKeyword '(' Expr ',' Expr ')' OptFromFirstLast OptNullTreatment OverClause
		{
		$$ = buildWindowFuncExpr(functionName(yylex, $1, yyS[yypt-8].span), []ast.ExprNode{$3, $5}, $7.(bool), $8.(bool), $9.(*ast.WindowSpec), yyVAL.span)
		}
	;

OptLeadLagOffsetAndDefault:
	/* EMPTY */

	{
		$$ = nil
		}
	| ',' Expr OptLeadLagDefault
		{
		$$ = buildLeadLagOffsetAndDefault($2, $3)
		}
	;

OptLeadLagDefault:
	/* EMPTY */

	{
		$$ = nil
		}
	| ',' Expr
		{
		$$ = $2
		}
	;

OptNullTreatment:
	/* EMPTY */

	{
		$$ = false
		}
	| respectNullsToken
		{
		$$ = false
		}
	| ignoreNullsToken
		{
		$$ = true
		}
	;

/* LAST_VALUE is a window function in MySQL and MariaDB and a scalar information
   function in MariaDB. The suffix keeps both spellings in one production so the
   parser stays free of shift/reduce conflicts. */
OptLastValueSuffix:
	/* EMPTY */

	{
		$$ = nil
		}
	| OverClause
		{
		$$ = &lastValueWindow{spec: *($1.(*ast.WindowSpec))}
		}
	| respectNullsToken OverClause
		{
		$$ = &lastValueWindow{spec: *($2.(*ast.WindowSpec))}
		}
	| ignoreNullsToken OverClause
		{
		$$ = &lastValueWindow{spec: *($2.(*ast.WindowSpec)), ignoreNull: true}
		}
	;

OptFromFirstLast:
	/* EMPTY */

	{
		$$ = false
		}
	| fromKeyword firstKeyword
		{
		$$ = false
		}
	| fromKeyword lastKeyword
		{
		$$ = true
		}
	;

ColumnRef:
	Identifier
		{
		$$ = columnRef(syntaxName(syntaxIdent(yylex, $1, yyS[yypt].span)), yyVAL.span)
		}
	| windowKeyword
		{
		$$ = columnRef(syntaxName(syntaxIdent(yylex, $1, yyS[yypt].span)), yyVAL.span)
		}
	| rankKeyword %prec emptyPrecedence
		{
		$$ = columnRef(syntaxName(syntaxIdent(yylex, $1, yyS[yypt].span)), yyVAL.span)
		}
	| Identifier '.' Identifier
		{
		$$ = columnRef(syntaxName(syntaxIdent(yylex, $1, yyS[yypt-2].span), syntaxIdent(yylex, $3, yyS[yypt].span)), yyVAL.span)
		}
	| '.' Identifier '.' Identifier
		{
		$$ = columnRef(syntaxName(syntaxIdent(yylex, $2, yyS[yypt-2].span), syntaxIdent(yylex, $4, yyS[yypt].span)), yyVAL.span)
		}
	| Identifier '.' Identifier '.' Identifier
		{
		$$ = columnRef(syntaxName(syntaxIdent(yylex, $1, yyS[yypt-4].span), syntaxIdent(yylex, $3, yyS[yypt-2].span), syntaxIdent(yylex, $5, yyS[yypt].span)), yyVAL.span)
		}
	;

SimpleExpr:
	ColumnRef
	| FunctionCallKeyword
	| FunctionCallNonKeyword
	| FunctionCallGeneric
	| intervalKeyword Expr TimeUnit '+' Expr %prec intervalKeyword
		{
		$$ = buildDateIntervalExpr(functionName(yylex, "DATE_ADD", loc.InvalidSpan()),
		[]ast.ExprNode{$5, $2}, syntaxIdent(yylex, $3, yyS[yypt-2].span), true, yyVAL.span)
		}
	| cubeKeyword '(' OptExprList ')'
		{
		$$ = buildFunctionCall(functionName(yylex, $1, yyS[yypt-3].span), $3, yyVAL.span)
		}
	| rollupKeyword '(' OptExprList ')'
		{
		$$ = buildFunctionCall(functionName(yylex, $1, yyS[yypt-3].span), $3, yyVAL.span)
		}
	| SimpleExpr collateKeyword StringName %prec unaryMinusPrecedence
		{
		expr := $1
		for {
			parenthesized, ok := expr.(*ast.ParenthesesExpr)
			if !ok {
				break
			}
			expr = parenthesized.Expr
		}
		if _, repeated := expr.(*ast.CollateExpr); repeated {
			yylex.Error("duplicate COLLATE clause")
			return 1
		}
		$$ = &ast.CollateExpr{Expr: $1, Collation: $3.(string)}
		$$.SetSpan(yyVAL.span)
		}
	| WindowFuncCall
		{
		$$ = $1.(ast.ExprNode)
		}
	/* https://dev.mysql.com/doc/refman/8.0/en/fulltext-search.html */
	| matchKeyword '(' ColumnNameList ')' againstKeyword '(' BitExpr OptMatchAgainst ')'
		{
		$$ = buildMatchAgainstExpr($3.([]ast.QualifiedName), $7, $8.(int), yyVAL.span)
		}
	| Literal
	| parameterToken
		{
		$$ = yyGetParser(yylex).newParamMarkerExpr(yyS[yypt].span)
		}
	| Variable
	| AggregateExpr
	| '!' SimpleExpr %prec unaryMinusPrecedence
		{
		$$ = buildUnaryExpr(opcode.Not, $2, yyVAL.span)
		}
	| '~' SimpleExpr %prec unaryMinusPrecedence
		{
		$$ = buildUnaryExpr(opcode.BitNeg, $2, yyVAL.span)
		}
	| '-' SimpleExpr %prec unaryMinusPrecedence
		{
		$$ = buildUnaryExpr(opcode.Minus, $2, yyVAL.span)
		}
	| '+' SimpleExpr %prec unaryMinusPrecedence
		{
		$$ = buildUnaryExpr(opcode.Plus, $2, yyVAL.span)
		}
	| SimpleExpr concatenationToken SimpleExpr
		{
		$$ = buildFunctionCall(functionName(yylex, ast.Concat, loc.InvalidSpan()), []ast.ExprNode{$1, $3}, yyVAL.span)
		}
	| highPrecedenceNotToken SimpleExpr %prec unaryMinusPrecedence
		{
		$$ = buildUnaryExpr(opcode.Not, $2, yyVAL.span)
		}
	| SubSelect %prec emptyPrecedence /* Complete nested query parentheses before treating the subquery as a scalar. */
	| '(' Expr ')'
		{
		start := yyGetParser(yylex).startOffset(&yyS[yypt-1])
		end := yyGetParser(yylex).endOffset(yyS[yypt].offset)
		$$ = buildParenthesesExpr($2, yyGetParser(yylex).src[start:end], yyVAL.span)
		}
	| '(' ExprList ',' Expr ')'
		{
		$$ = buildValuesRow(append($2, $4), false, yyVAL.span)
		}
	| rowKeyword '(' ExprList ',' Expr ')'
		{
		$$ = buildValuesRow(append($3, $5), false, yyVAL.span)
		}
	| existsKeyword SubSelect
		{
		$$ = &ast.ExistsSubqueryExpr{Sel: $2.(*ast.SubqueryExpr)}
		$$.SetSpan(yyVAL.span)
		}
	| binaryKeyword SimpleExpr %prec unaryMinusPrecedence
		{
		typeName := syntaxTypeNode(yylex, ast.NewTypeName("BINARY"), yyS[yypt-1].span)
		$$ = buildFuncCastExpr($2, typeName, ast.CastBinaryOperator, yyVAL.span)
		}
	| castFunction '(' Expr asKeyword CastType ')'
		{
		typeName := syntaxTypeNode(yylex, $5.(*ast.TypeName), yyS[yypt-1].span)
		$$ = buildFuncCastExpr($3, typeName, ast.CastFunction, yyVAL.span)
		}
	| castFunction '(' Expr CastTimeZone asKeyword CastDatetimeType ')'
		{
		typeName := syntaxTypeNode(yylex, $6.(*ast.TypeName), yyS[yypt-1].span)
		$$ = buildFuncCastWithTimeZone($3, typeName, $4.(*ast.CastTimeZone), yyVAL.span)
		}
	| caseKeyword OptExpr WhenClauseList OptElse endKeyword
		{
		$$ = buildCaseExpr($2, $3.([]*ast.WhenClause), $4, yyVAL.span)
		}
	| convertKeyword '(' Expr ',' CastType ')'
		{
		typeName := syntaxTypeNode(yylex, $5.(*ast.TypeName), yyS[yypt-1].span)
		$$ = buildFuncCastExpr($3, typeName, ast.CastConvertFunction, yyVAL.span)
		}
	| convertKeyword '(' Expr usingKeyword CharsetName ')'
		{
		charset := syntaxIdentFromParts(yylex, $5, yyS[yypt-1].nameSpan)
		charset.Name = charsetName(charset)
		$$ = buildConvertCharsetExpr(functionName(yylex, $1, yyS[yypt-5].span), $3, charset, yyVAL.span)
		}
	| defaultKeyword '(' ColumnRef ')'
		{
		$$ = &ast.DefaultExpr{Name: $3.(*ast.ColumnRef).Name}
		$$.SetSpan(yyVAL.span)
		}
	| valuesKeyword '(' ColumnRef ')' %prec belowInsertValuesPrecedence
		{
		$$ = &ast.ValuesExpr{Column: $3.(*ast.ColumnRef)}
		$$.SetSpan(yyVAL.span)
		}
	| valueKeyword '(' ColumnRef ')'
		{
		$$ = &ast.ValuesExpr{Column: $3.(*ast.ColumnRef), Singular: true}
		$$.SetSpan(yyVAL.span)
		}
	| ColumnRef jsonExtractToken stringLiteralToken
		{
		path := stringLiteral(yylex, $3, yyS[yypt].span)
		$$ = buildJSONExtractOperator(yylex, $1, path, yyVAL.span)
		}
	| ColumnRef jsonUnquoteExtractToken stringLiteralToken
		{
		path := stringLiteral(yylex, $3, yyS[yypt].span)
		$$ = buildJSONUnquoteExtractOperator(yylex, $1, path, yyVAL.span)
		}
	;

DistinctKeyword:
	distinctKeyword
	| distinctrowKeyword
	;

SetQuantifier:
	allKeyword
		{
		$$ = false
		}
	| DistinctKeyword
		{
		$$ = true
		}
	;

OptSetQuantifierDefaultAll:
	/* EMPTY */

	{
		$$ = false
		}
	| SetQuantifier
	;

OptSetQuantifierDefaultDistinct:
	/* EMPTY */

	{
		$$ = true
		}
	| SetQuantifier
	;

OptAggregateQuantifier:
	OptSetQuantifierDefaultAll
	| DistinctKeyword allKeyword
		{
		$$ = true
		}
	;

FunctionNameConflict:
	asciiKeyword
	| charsetKeyword
	| coalesceKeyword
	| collationKeyword
	| dateKeyword
	| databaseKeyword
	| dayKeyword
	| hourKeyword
	| ifKeyword
	| formatKeyword
	| leftKeyword
	| logKeyword
	| microsecondKeyword
	| minuteKeyword
	| monthKeyword
	| nowFunction
	| quarterKeyword
	| repeatKeyword
	| replaceKeyword
	| reverseKeyword
	| rightKeyword
	| rowCountKeyword
	| secondKeyword
	| timeKeyword
	| timestampKeyword
	| truncateKeyword
	| userKeyword
	| weekKeyword
	| yearKeyword
	| uuidKeyword
	;

OptEmptyParens:
	/* EMPTY */
	{

		}
	| '(' ')'
		{

		}
	;

FunctionNameWithOptionalParens:
	currentUserKeyword
	| currentDateKeyword
	| currentRoleKeyword
	| utcDateKeyword
	;

FunctionNameDatetimePrecision:
	currentTimeKeyword
	| currentTimestampKeyword
	| localtimeKeyword
	| localtimestampKeyword
	| utcTimeKeyword
	| utcTimestampKeyword
	;

FunctionCallKeyword:
	FunctionNameConflict '(' OptExprList ')'
		{ if !buildKeywordFunctionCall(yylex, $3, $1, yyS[yypt-3].span, yyVAL.span, &$$) { return 1 } }
	| intervalKeyword '(' Expr ',' ExprList ')'
		{
		$$ = buildFunctionCall(functionName(yylex, $1, yyS[yypt-5].span), append([]ast.ExprNode{$3}, $5...), yyVAL.span)
		}
	| SpatialFunctionName '(' OptExprList ')'
		{
		$$ = buildFunctionCall(functionName(yylex, $1, yyS[yypt-3].span), $3, yyVAL.span)
		}
	| userFunction '(' OptExprList ')'
		{
		$$ = buildFunctionCall(functionName(yylex, $1, yyS[yypt-3].span), $3, yyVAL.span)
		}
	| FunctionNameWithOptionalParens OptEmptyParens
		{
		$$ = buildFunctionCall(functionName(yylex, $1, yyS[yypt-1].span), nil, yyVAL.span)
		}
	| currentDateFunction '(' ')'
		{
		$$ = buildCurrentTimeExpr(functionName(yylex, $1, yyS[yypt-2].span), nil, yyVAL.span)
		}
	| FunctionNameDatetimePrecision OptFuncDatetimePrec
		{
		$$ = buildCurrentTimePrecisionExpr(functionName(yylex, $1, yyS[yypt-1].span), $2, yyVAL.span)
		}
	| charKeyword '(' ExprList ')'
		{
		$$ = buildStringFunction(functionName(yylex, ast.CharFunc, yyS[yypt-3].span), append($3, syntaxLiteral(yylex, pkast.LiteralNull, "null", loc.InvalidSpan())), ast.TrimBothDefault, lex.Ident{}, yyVAL.span)
		}
	| charKeyword '(' ExprList usingKeyword CharsetName ')'
		{
		charset := stringLiteral(yylex, charsetName(syntaxIdentFromParts(yylex, $5, yyS[yypt-1].nameSpan)), yyS[yypt-1].span)
		$$ = buildStringFunction(functionName(yylex, ast.CharFunc, yyS[yypt-5].span), append($3, charset), ast.TrimBothDefault, lex.Ident{}, yyVAL.span)
		}
	| dateKeyword stringLiteralToken
		{
		$$ = buildCurrentTimeExpr(functionName(yylex, ast.DateLiteral, yyS[yypt-1].span), []ast.ExprNode{stringLiteral(yylex, $2, yyS[yypt].span)}, yyVAL.span)
		}
	| timeKeyword stringLiteralToken
		{
		$$ = buildCurrentTimeExpr(functionName(yylex, ast.TimeLiteral, yyS[yypt-1].span), []ast.ExprNode{stringLiteral(yylex, $2, yyS[yypt].span)}, yyVAL.span)
		}
	| timestampKeyword stringLiteralToken
		{
		$$ = buildCurrentTimeExpr(functionName(yylex, ast.TimestampLiteral, yyS[yypt-1].span), []ast.ExprNode{stringLiteral(yylex, $2, yyS[yypt].span)}, yyVAL.span)
		}
	| insertKeyword '(' OptExprList ')'
		{
		$$ = buildFunctionCall(functionName(yylex, ast.InsertFunc, yyS[yypt-3].span), $3, yyVAL.span)
		}
	| modKeyword '(' BitExpr ',' BitExpr ')'
		{
		$$ = buildBinaryExpr(opcode.Mod, $3, $5, yyVAL.span)
		}
	| passwordKeyword '(' OptExprList ')'
		{
		$$ = buildFunctionCall(functionName(yylex, ast.PasswordFunc, yyS[yypt-3].span), $3, yyVAL.span)
		}
	;

FunctionCallNonKeyword:
	weightStringKeyword '(' Expr OptWeightStringAs OptWeightStringLevel ')'
		{ if !finishWeightStringCall(yylex, $4, $5, $3, yyVAL.span, &$$) { return 1 } }
	| weightStringKeyword '(' Expr ',' WeightStringParam ',' WeightStringParam ',' WeightStringParam ')'
		{
		$$ = &ast.WeightStringExpr{Expr: $3, Params: []ast.ExprNode{$5, $7, $9}}
		$$.SetSpan(yyVAL.span)
		}
	| currentTimeFunction '(' OptFuncDatetimePrecList ')'
		{
		$$ = buildCurrentTimeExpr(functionName(yylex, $1, yyS[yypt-3].span), $3.([]ast.ExprNode), yyVAL.span)
		}
	| sysDateFunction '(' OptFuncDatetimePrecList ')'
		{
		$$ = buildCurrentTimeExpr(functionName(yylex, $1, yyS[yypt-3].span), $3.([]ast.ExprNode), yyVAL.span)
		}
	| FunctionNameDateArithMultiForms '(' Expr ',' Expr ')'
		{
		$$ = buildDateIntervalExpr(functionName(yylex, $1, yyS[yypt-5].span), []ast.ExprNode{$3, $5}, syntaxIdent(yylex, "DAY", loc.InvalidSpan()), false, yyVAL.span)
		}
	| FunctionNameDateArithMultiForms '(' Expr ',' intervalKeyword Expr TimeUnit ')'
		{
		$$ = buildDateIntervalExpr(functionName(yylex, $1, yyS[yypt-7].span), []ast.ExprNode{$3, $6}, syntaxIdent(yylex, $7, yyS[yypt-1].span), false, yyVAL.span)
		}
	| FunctionNameDateArith '(' Expr ',' intervalKeyword Expr TimeUnit ')'
		{
		$$ = buildDateIntervalExpr(functionName(yylex, $1, yyS[yypt-7].span), []ast.ExprNode{$3, $6}, syntaxIdent(yylex, $7, yyS[yypt-1].span), false, yyVAL.span)
		}
	| extractFunction '(' TimeUnit fromKeyword Expr ')'
		{
		$$ = buildDateIntervalExpr(functionName(yylex, $1, yyS[yypt-5].span), []ast.ExprNode{$5}, syntaxIdent(yylex, $3, yyS[yypt-3].span), false, yyVAL.span)
		}
	| getFormatKeyword '(' GetFormatSelector ',' Expr ')'
		{
		$$ = buildStringFunction(functionName(yylex, $1, yyS[yypt-5].span), []ast.ExprNode{$5}, ast.TrimBothDefault, syntaxIdent(yylex, $3, yyS[yypt-3].span), yyVAL.span)
		}
	| positionFunction '(' BitExpr inKeyword Expr ')'
		{
		$$ = buildStringFunction(functionName(yylex, $1, yyS[yypt-5].span), []ast.ExprNode{$3, $5}, ast.TrimBothDefault, lex.Ident{}, yyVAL.span)
		}
	| substringFunction '(' Expr ',' Expr ')'
		{
		$$ = buildStringFunction(functionName(yylex, $1, yyS[yypt-5].span), []ast.ExprNode{$3, $5}, ast.TrimBothDefault, lex.Ident{}, yyVAL.span)
		}
	| substringFunction '(' Expr fromKeyword Expr ')'
		{
		$$ = buildStringFunction(functionName(yylex, $1, yyS[yypt-5].span), []ast.ExprNode{$3, $5}, ast.TrimBothDefault, lex.Ident{}, yyVAL.span)
		}
	| substringFunction '(' Expr ',' Expr ',' Expr ')'
		{
		$$ = buildStringFunction(functionName(yylex, $1, yyS[yypt-7].span), []ast.ExprNode{$3, $5, $7}, ast.TrimBothDefault, lex.Ident{}, yyVAL.span)
		}
	| substringFunction '(' Expr fromKeyword Expr forKeyword Expr ')'
		{
		$$ = buildStringFunction(functionName(yylex, $1, yyS[yypt-7].span), []ast.ExprNode{$3, $5, $7}, ast.TrimBothDefault, lex.Ident{}, yyVAL.span)
		}
	| timestampaddKeyword '(' TimestampUnit ',' Expr ',' Expr ')'
		{
		$$ = buildDateIntervalExpr(functionName(yylex, $1, yyS[yypt-7].span), []ast.ExprNode{$5, $7}, syntaxIdent(yylex, $3, yyS[yypt-5].span), false, yyVAL.span)
		}
	| timestampdiffKeyword '(' TimestampUnit ',' Expr ',' Expr ')'
		{
		$$ = buildDateIntervalExpr(functionName(yylex, $1, yyS[yypt-7].span), []ast.ExprNode{$5, $7}, syntaxIdent(yylex, $3, yyS[yypt-5].span), false, yyVAL.span)
		}
	| trimFunction '(' Expr ')'
		{
		$$ = buildStringFunction(functionName(yylex, $1, yyS[yypt-3].span), []ast.ExprNode{$3}, ast.TrimBothDefault, lex.Ident{}, yyVAL.span)
		}
	| trimFunction '(' Expr fromKeyword Expr ')'
		{
		$$ = buildStringFunction(functionName(yylex, $1, yyS[yypt-5].span), []ast.ExprNode{$5, $3}, ast.TrimBothDefault, lex.Ident{}, yyVAL.span)
		}
	| trimFunction '(' TrimDirection fromKeyword Expr ')'
		{
		$$ = buildStringFunction(functionName(yylex, $1, yyS[yypt-5].span), []ast.ExprNode{$5, syntaxLiteral(yylex, pkast.LiteralNull, "null", loc.InvalidSpan())}, $3.(ast.TrimDirectionType), lex.Ident{}, yyVAL.span)
		}
	| trimFunction '(' TrimDirection Expr fromKeyword Expr ')'
		{
		$$ = buildStringFunction(functionName(yylex, $1, yyS[yypt-6].span), []ast.ExprNode{$6, $4}, $3.(ast.TrimDirectionType), lex.Ident{}, yyVAL.span)
		}
	;

OptWeightStringAs:
	/* EMPTY */
	{

		$$ = &ast.WeightStringExpr{}
		}
	| asKeyword charKeyword '(' WeightStringLength ')'
		{
		$$ = &ast.WeightStringExpr{CastType: ast.WeightStringCastChar, Length: $4.(uint64)}
		}
	| asKeyword binaryKeyword '(' WeightStringLength ')'
		{
		$$ = &ast.WeightStringExpr{CastType: ast.WeightStringCastBinary, Length: $4.(uint64)}
		}
	;

OptWeightStringLevel:
	/* EMPTY */
	{

		$$ = &ast.WeightStringExpr{}
		}
	| levelKeyword WeightStringLevelList
		{
		$$ = buildWeightStringLevels($2.([]ast.WeightStringLevel))
		}
	| levelKeyword UnsignedInteger '-' UnsignedInteger
		{
		$$ = &ast.WeightStringExpr{HasLevel: true, Level: $2.(uint64), LevelRange: &ast.WeightStringLevelRange{Start: $2.(uint64), End: $4.(uint64)}}
		}
	;

WeightStringLevelList:
	WeightStringLevelItem
		{
		$$ = []ast.WeightStringLevel{$1}
		}
	| WeightStringLevelList ',' WeightStringLevelItem
		{
		$$ = append($1.([]ast.WeightStringLevel), $3)
		}
	;

WeightStringLevelItem:
	UnsignedInteger OptWeightStringLevelFlags
		{
		$$ = buildWeightStringLevel($1.(uint64), $2.(int))
		}
	;

OptWeightStringLevelFlags:
	/* EMPTY */

	{
		$$ = 0
		}
	| ascKeyword
		{
		$$ = 1
		}
	| descKeyword
		{
		$$ = 2
		}
	| reverseKeyword
		{
		$$ = 4
		}
	| ascKeyword reverseKeyword
		{
		$$ = 1 | 4
		}
	| descKeyword reverseKeyword
		{
		$$ = 2 | 4
		}
	;

WeightStringLength:
	LengthNum
		{ if !parseWeightStringLength(yylex, $1, &$$) { return 1 } }
	| hexLiteralToken
		{ if !parseWeightStringHexLength(yylex, yyDollar[1].text, &$$) { return 1 } }
	;

UnsignedInteger:
	LengthNum
	| HexInteger
	;

HexInteger:
	hexLiteralToken
		{ if !parseHexIntegerValue(yylex, yyDollar[1].text, &$$) { return 1 } }
	;

WeightStringParam:
	NumLiteral
		{
		$$ = $1.(ast.ExprNode)
		}
	| hexLiteralToken
		{ if !buildWeightStringHexParameter(yylex, yyS[yypt].span, yyDollar[1].text, &$$) { return 1 } }
	| '+' NumLiteral
		{
		$$ = buildUnaryExpr(opcode.Plus, $2.(ast.ExprNode), yyVAL.span)
		}
	;

GetFormatSelector:
	dateKeyword
		{
		$$ = strings.ToUpper($1)
		}
	| datetimeKeyword
		{
		$$ = strings.ToUpper($1)
		}
	| timeKeyword
		{
		$$ = strings.ToUpper($1)
		}
	| timestampKeyword
		{
		$$ = strings.ToUpper($1)
		}
	;

FunctionNameDateArith:
	dateAddFunction
	| dateSubFunction
	;

FunctionNameDateArithMultiForms:
	addDateFunction
	| subtractDateFunction
	;

TrimDirection:
	bothKeyword
		{
		$$ = ast.TrimBoth
		}
	| leadingKeyword
		{
		$$ = ast.TrimLeading
		}
	| trailingKeyword
		{
		$$ = ast.TrimTrailing
		}
	;

AggregateExpr:
	avgKeyword '(' OptAggregateQuantifier Expr ')' OptOverClause
		{
		$$ = buildAggregateFunc(functionName(yylex, $1, yyS[yypt-5].span), []ast.ExprNode{$4}, aggregateFuncOptions{distinct: $3.(bool), spec: $6}, yyVAL.span)
		}
	| bitAndFunction '(' Expr ')' OptOverClause
		{
		$$ = buildAggregateFunc(functionName(yylex, $1, yyS[yypt-4].span), []ast.ExprNode{$3}, aggregateFuncOptions{spec: $5}, yyVAL.span)
		}
	| bitAndFunction '(' allKeyword Expr ')' OptOverClause
		{
		$$ = buildAggregateFunc(functionName(yylex, $1, yyS[yypt-5].span), []ast.ExprNode{$4}, aggregateFuncOptions{spec: $6}, yyVAL.span)
		}
	| bitOrFunction '(' Expr ')' OptOverClause
		{
		$$ = buildAggregateFunc(functionName(yylex, $1, yyS[yypt-4].span), []ast.ExprNode{$3}, aggregateFuncOptions{spec: $5}, yyVAL.span)
		}
	| bitOrFunction '(' allKeyword Expr ')' OptOverClause
		{
		$$ = buildAggregateFunc(functionName(yylex, $1, yyS[yypt-5].span), []ast.ExprNode{$4}, aggregateFuncOptions{spec: $6}, yyVAL.span)
		}
	| bitXorFunction '(' Expr ')' OptOverClause
		{
		$$ = buildAggregateFunc(functionName(yylex, $1, yyS[yypt-4].span), []ast.ExprNode{$3}, aggregateFuncOptions{spec: $5}, yyVAL.span)
		}
	| bitXorFunction '(' allKeyword Expr ')' OptOverClause
		{
		$$ = buildAggregateFunc(functionName(yylex, $1, yyS[yypt-5].span), []ast.ExprNode{$4}, aggregateFuncOptions{spec: $6}, yyVAL.span)
		}
	| countFunction '(' DistinctKeyword ExprList ')' OptOverClause
		{
		$$ = buildAggregateFunc(functionName(yylex, $1, yyS[yypt-5].span), $4, aggregateFuncOptions{distinct: true, spec: $6}, yyVAL.span)
		}
	| countFunction '(' allKeyword Expr ')' OptOverClause
		{
		$$ = buildAggregateFunc(functionName(yylex, $1, yyS[yypt-5].span), []ast.ExprNode{$4}, aggregateFuncOptions{spec: $6}, yyVAL.span)
		}
	| countFunction '(' Expr ')' OptOverClause
		{
		$$ = buildAggregateFunc(functionName(yylex, $1, yyS[yypt-4].span), []ast.ExprNode{$3}, aggregateFuncOptions{spec: $5}, yyVAL.span)
		}
	| countFunction '(' '*' ')' OptOverClause
		{
		$$ = buildAggregateFunc(functionName(yylex, $1, yyS[yypt-4].span), nil, aggregateFuncOptions{star: true, spec: $5}, yyVAL.span)
		}
	| groupConcatFunction '(' OptAggregateQuantifier ExprList OptOrderByClause OptGroupConcatSeparator OptQueryLimitClause ')' OptOverClause
		{
		$$ = buildAggregateFunc(functionName(yylex, $1, yyS[yypt-8].span), $4, aggregateFuncOptions{distinct: $3.(bool), spec: $9, orderBy: $5, separator: $6, limit: $7}, yyVAL.span)
		}
	| jsonArrayAggregateFunction '(' OptAggregateQuantifier Expr OptOrderByClause OptQueryLimitClause ')' OptOverClause
		{ if !buildJSONArrayAggregate(yylex, $8, $3, $5, $6, $1, $4, yyS[yypt-7].span, yyVAL.span, &$$) { return 1 } }
	| maxFunction '(' OptAggregateQuantifier Expr ')' OptOverClause
		{
		$$ = buildAggregateFunc(functionName(yylex, $1, yyS[yypt-5].span), []ast.ExprNode{$4}, aggregateFuncOptions{distinct: $3.(bool), spec: $6}, yyVAL.span)
		}
	| minFunction '(' OptAggregateQuantifier Expr ')' OptOverClause
		{
		$$ = buildAggregateFunc(functionName(yylex, $1, yyS[yypt-5].span), []ast.ExprNode{$4}, aggregateFuncOptions{distinct: $3.(bool), spec: $6}, yyVAL.span)
		}
	| sumFunction '(' OptAggregateQuantifier Expr ')' OptOverClause
		{
		$$ = buildAggregateFunc(functionName(yylex, $1, yyS[yypt-5].span), []ast.ExprNode{$4}, aggregateFuncOptions{distinct: $3.(bool), spec: $6}, yyVAL.span)
		}
	| populationStandardDeviationFunction '(' OptAggregateQuantifier Expr ')' OptOverClause
		{
		$$ = buildAggregateFunc(functionName(yylex, $1, yyS[yypt-5].span), []ast.ExprNode{$4}, aggregateFuncOptions{distinct: $3.(bool), spec: $6}, yyVAL.span)
		}
	| sampleStandardDeviationFunction '(' OptAggregateQuantifier Expr ')' OptOverClause
		{
		$$ = buildAggregateFunc(functionName(yylex, $1, yyS[yypt-5].span), []ast.ExprNode{$4}, aggregateFuncOptions{distinct: $3.(bool), spec: $6}, yyVAL.span)
		}
	| populationVarianceFunction '(' OptAggregateQuantifier Expr ')' OptOverClause
		{
		$$ = buildAggregateFunc(functionName(yylex, ast.AggFuncVarPop, yyS[yypt-5].span), []ast.ExprNode{$4}, aggregateFuncOptions{distinct: $3.(bool), spec: $6}, yyVAL.span)
		}
	| sampleVarianceFunction '(' OptAggregateQuantifier Expr ')' OptOverClause
		{
		$$ = buildAggregateFunc(functionName(yylex, $1, yyS[yypt-5].span), []ast.ExprNode{$4}, aggregateFuncOptions{distinct: $3.(bool), spec: $6}, yyVAL.span)
		}
	;

OptGroupConcatSeparator:
	/* EMPTY */

	{
		$$ = nil
		}
	| separatorKeyword stringLiteralToken
		{
		$$ = stringLiteral(yylex, $2, yyS[yypt].span)
		}
	;

FunctionCallGeneric:
	identifierToken '(' OptExprList ')' %prec belowWithinPrecedence
		{ if !buildSourceFunctionCall(yylex, $3, $1, yyS[yypt-3].span, yyDollar[1].offset, yyVAL.span, &$$) { return 1 } }
	| identifierToken '(' OptExprList ')' OverClause
		{
		$$ = buildWindowFuncExpr(functionName(yylex, $1, yyS[yypt-4].span), $3, false, false, $5.(*ast.WindowSpec), yyVAL.span)
		}
	| identifierToken '(' OptExprList ')' withinKeyword groupKeyword '(' WithinGroupOrderBy ')' OverClause
		{
		$$ = &ast.WindowFuncExpr{BaseCallExpr: pkast.BaseCallExpr{Name: functionName(yylex, $1, yyS[yypt-9].span), Args: $3}, WithinGroup: $8.(*ast.OrderByClause), Spec: *$10.(*ast.WindowSpec)}
		$$.(ast.ExprNode).SetSpan(yyVAL.span)
		}
	;

OptFuncDatetimePrec:
	/* EMPTY */

	{
		$$ = nil
		}
	| '(' ')'
		{
		$$ = nil
		}
	| '(' integerLiteralToken ')'
		{
		expr := numericLiteral(yylex, $2, yyS[yypt-1].span)
		$$ = expr
		}
	;

TimeUnit:
	microsecondKeyword
		{
		$$ = strings.ToUpper($1)
		}
	| secondKeyword
		{
		$$ = strings.ToUpper($1)
		}
	| minuteKeyword
		{
		$$ = strings.ToUpper($1)
		}
	| hourKeyword
		{
		$$ = strings.ToUpper($1)
		}
	| dayKeyword
		{
		$$ = strings.ToUpper($1)
		}
	| weekKeyword
		{
		$$ = strings.ToUpper($1)
		}
	| monthKeyword
		{
		$$ = strings.ToUpper($1)
		}
	| quarterKeyword
		{
		$$ = strings.ToUpper($1)
		}
	| yearKeyword
		{
		$$ = strings.ToUpper($1)
		}
	| secondMicrosecondKeyword
		{
		$$ = strings.ToUpper($1)
		}
	| minuteMicrosecondKeyword
		{
		$$ = strings.ToUpper($1)
		}
	| minuteSecondKeyword
		{
		$$ = strings.ToUpper($1)
		}
	| hourMicrosecondKeyword
		{
		$$ = strings.ToUpper($1)
		}
	| hourSecondKeyword
		{
		$$ = strings.ToUpper($1)
		}
	| hourMinuteKeyword
		{
		$$ = strings.ToUpper($1)
		}
	| dayMicrosecondKeyword
		{
		$$ = strings.ToUpper($1)
		}
	| daySecondKeyword
		{
		$$ = strings.ToUpper($1)
		}
	| dayMinuteKeyword
		{
		$$ = strings.ToUpper($1)
		}
	| dayHourKeyword
		{
		$$ = strings.ToUpper($1)
		}
	| yearMonthKeyword
		{
		$$ = strings.ToUpper($1)
		}
	;

TimestampUnit:
	microsecondKeyword
		{
		$$ = strings.ToUpper($1)
		}
	| secondKeyword
		{
		$$ = strings.ToUpper($1)
		}
	| minuteKeyword
		{
		$$ = strings.ToUpper($1)
		}
	| hourKeyword
		{
		$$ = strings.ToUpper($1)
		}
	| dayKeyword
		{
		$$ = strings.ToUpper($1)
		}
	| weekKeyword
		{
		$$ = strings.ToUpper($1)
		}
	| monthKeyword
		{
		$$ = strings.ToUpper($1)
		}
	| quarterKeyword
		{
		$$ = strings.ToUpper($1)
		}
	| yearKeyword
		{
		$$ = strings.ToUpper($1)
		}
	| identifierToken
		{ if !parseTimestampUnit(yylex, $1, &$$) { return 1 } }
	;

OptExpr:
	/* EMPTY */

	{
		$$ = nil
		}
	| Expr
		{
		$$ = $1
		}
	;

ExprList:
	Expr %prec belowCommaPrecedence
		{
		$$ = []ast.ExprNode{$1}
		}
	| ExprList ',' Expr
		{
		$$ = append($1, $3)
		}
	;

MaxValueOrExpressionList:
	MaxValueOrExpression
		{
		$$ = []ast.ExprNode{$1}
		}
	| MaxValueOrExpressionList ',' MaxValueOrExpression
		{
		$$ = append($1, $3)
		}
	;

OptExprList:
	/* EMPTY */

	{
		$$ = []ast.ExprNode{}
		}
	| ExprList
	;

OptFuncDatetimePrecList:
	/* EMPTY */

	{
		$$ = []ast.ExprNode{}
		}
	| FuncDatetimePrecList
		{
		$$ = $1
		}
	;

FuncDatetimePrecList:
	integerLiteralToken
		{
		expr := numericLiteral(yylex, $1, yyS[yypt].span)
		$$ = []ast.ExprNode{expr}
		}
	;

BooleanPrimaryExpr:
	BooleanPrimaryExpr IsOrNotOp nullKeyword %prec isKeyword
		{
		$$ = &ast.IsNullExpr{Expr: $1, Not: !$2.(bool)}
		$$.SetSpan(yyVAL.span)
		}
	| BooleanPrimaryExpr CompareOp PredicateExpr %prec equalToken
		{
		$$ = buildBinaryExpr($2.(opcode.Op), $1, $3, yyVAL.span)
		}
	| BooleanPrimaryExpr CompareOp AnyOrAll SubSelect %prec equalToken
		{
		$$ = &ast.CompareSubqueryExpr{R: $4.(*ast.SubqueryExpr), Op: $2.(opcode.Op), L: $1, All: $3.(bool)}
		$$.SetSpan(yyVAL.span)
		}
	| BooleanPrimaryExpr CompareOp AnyOrAll '(' ValuesStmt ')' %prec equalToken
		{
		sq := buildSubquery($5.(*ast.ValuesStmt), loc.Cover(yyS[yypt-2].span, yyS[yypt].span))
		$$ = &ast.CompareSubqueryExpr{Op: $2.(opcode.Op), L: $1, R: sq, All: $3.(bool)}
		$$.SetSpan(yyVAL.span)
		}
	| BooleanPrimaryExpr CompareOp singleAtIdentifierToken assignmentToken PredicateExpr
		{
		variable := &ast.VariableExpr{Target: syntaxAtVariableTarget(yylex, $3, yyS[yypt-2].span), Value: $5}
		variable.SetSpan(loc.Cover(yyS[yypt-2].span, yyS[yypt].span))
		$$ = buildBinaryExpr($2.(opcode.Op), $1, variable, yyVAL.span)
		}
	| PredicateExpr
	;

CompareOp:
	greaterEqualToken
		{
		$$ = opcode.GE
		}
	| '>'
		{
		$$ = opcode.GT
		}
	| lessEqualToken
		{
		$$ = opcode.LE
		}
	| '<'
		{
		$$ = opcode.LT
		}
	| notEqualToken
		{
		$$ = opcode.NE
		}
	| notEqualAngleToken
		{
		$$ = opcode.NE
		}
	| equalToken
		{
		$$ = opcode.EQ
		}
	| nullSafeEqualToken
		{
		$$ = opcode.NullEQ
		}
	;

BetweenOrNotOp:
	betweenKeyword
		{
		$$ = true
		}
	| notKeyword betweenKeyword
		{
		$$ = false
		}
	;

IsOrNotOp:
	isKeyword
		{
		$$ = true
		}
	| isKeyword notKeyword
		{
		$$ = false
		}
	;

InOrNotOp:
	inKeyword
		{
		$$ = true
		}
	| notKeyword inKeyword
		{
		$$ = false
		}
	;

LikeOrNotOp:
	likeKeyword
		{
		$$ = true
		}
	| notKeyword likeKeyword
		{
		$$ = false
		}
	;

RegexpOrNotOp:
	RegexpKeyword
		{
		$$ = true
		}
	| notKeyword RegexpKeyword
		{
		$$ = false
		}
	;

AnyOrAll:
	anyKeyword
		{
		$$ = false
		}
	| someKeyword
		{
		$$ = false
		}
	| allKeyword
		{
		$$ = true
		}
	;

PredicateExpr:
	BitExpr InOrNotOp '(' ExprList ')'
		{
		$$ = &ast.PatternInExpr{Expr: $1, List: $4, Not: !$2.(bool)}
		$$.SetSpan(yyVAL.span)
		}
	| BitExpr InOrNotOp SubSelect
		{
		$$ = &ast.PatternInExpr{Sel: $3.(*ast.SubqueryExpr), Expr: $1, Not: !$2.(bool)}
		$$.SetSpan(yyVAL.span)
		}
	| BitExpr BetweenOrNotOp BitExpr andKeyword PredicateExpr
		{
		$$ = &ast.BetweenExpr{Expr: $1, Left: $3, Right: $5, Not: !$2.(bool)}
		$$.SetSpan(yyVAL.span)
		}
	| BitExpr LikeOrNotOp Expr OptLikeEscape %prec likeKeyword
		{
		escapeExpr, _ := $4.(ast.ExprNode)
		$$ = buildLikeExpr($1, $3, !$2.(bool), escapeExpr, yyVAL.span)
		}
	| BitExpr RegexpOrNotOp Expr %prec regexpKeyword
		{
		$$ = &ast.PatternRegexpExpr{Expr: $1, Pattern: $3, Not: !$2.(bool)}
		$$.SetSpan(yyVAL.span)
		}
	/* https://dev.mysql.com/doc/refman/8.0/en/json-search-functions.html#operator_member-of */
	| BitExpr memberKeyword ofKeyword '(' SimpleExpr ')' %prec memberKeyword
		{
		$$ = &ast.MemberOfExpr{Value: $1, Array: $5}
		$$.SetSpan(yyVAL.span)
		}
	/* https://dev.mysql.com/doc/refman/8.0/en/string-functions.html#operator_sounds-like */
	| BitExpr soundsKeyword likeKeyword BitExpr %prec soundsKeyword
		{
		$$ = &ast.SoundsLikeExpr{Expr: $1, Pattern: $4}
		$$.SetSpan(yyVAL.span)
		}
	| BitExpr %prec emptyPrecedence
	;

RegexpKeyword:
	regexpKeyword
	| rlikeKeyword
	;

OptLikeEscape:
	/* EMPTY */
	%prec emptyPrecedence
		{
		$$ = (ast.ExprNode)(nil)
		}
	| escapeKeyword SimpleExpr
		{
		$$ = $2
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/fulltext-search.html */
OptMatchAgainst:
	/* EMPTY */

	{
		$$ = 0
		}
	| inKeyword naturalKeyword languageKeyword modeKeyword
		{
		$$ = 0
		}
	| inKeyword booleanKeyword modeKeyword
		{
		$$ = 1
		}
	| withKeyword queryKeyword expansionKeyword
		{
		$$ = 2
		}
	| inKeyword naturalKeyword languageKeyword modeKeyword withKeyword queryKeyword expansionKeyword
		{
		$$ = 2
		}
	;

SpatialFunctionName:
	geometryKeyword
	| pointKeyword
	| linestringKeyword
	| polygonKeyword
	| multipointKeyword
	| multilinestringKeyword
	| multipolygonKeyword
	| geometrycollectionKeyword
	;

// DDL (Table/Index/View/Type)

// Table definitions
// CREATE TABLE statement
// Example:
// CREATE TABLE Persons
// (
// P_Id int NOT NULL,
// LastName varchar(255) NOT NULL,
// FirstName varchar(255),
// Address varchar(255),
// City varchar(255),
// PRIMARY KEY (P_Id)
// )
CreateTableStmt:
	createKeyword OptOrReplace OptTablePersistence tableKeyword OptIfNotExists TableName CreateTableBody
		{
		stmt := &ast.CreateTableStmt{}
		stmt.Table, stmt.Temporary, stmt.IfNotExists, stmt.OrReplace = $6.(*ast.TableName), $3.(bool), $5.(bool), $2.(bool)
		$$ = buildCreateTableStmt(stmt, $7.(*createTableParts), yyVAL.span)
		}
	;

// Shift '(' before choosing a definition, LIKE, or a CTAS query.
CreateTableBody:
	CreateTableDefinition CreateTableTail
		{
		parts := $2.(*createTableParts)
		parts.elements = $1.([]ast.Node)
		$$ = parts
		}
	| CreateTableTail
	| LikeTableWithOrWithoutParen
		{
		$$ = &createTableParts{referTable: $1.(*ast.TableName)}
		}
	;

CreateTableTail:
	CreateTableOptionList OptPartition OptDuplicate OptAs OptCreateTableSelect
		{
		parts := $5.(*createTableParts)
		parts.options = $1.([]*ast.TableOption)
		$$ = finishCreateTableTail(parts, $2, $3)
		}
	| PartitionByClause OptDuplicate OptAs OptCreateTableSelect
		{
		$$ = finishCreateTableTail($4.(*createTableParts), $1, $2)
		}
	| ignoreKeyword OptAs OptCreateTableSelect
		{
		parts := $3.(*createTableParts)
		parts.onDuplicate = ast.OnDuplicateKeyHandlingIgnore
		$$ = parts
		}
	| replaceKeyword OptAs OptCreateTableSelect
		{
		parts := $3.(*createTableParts)
		parts.onDuplicate = ast.OnDuplicateKeyHandlingReplace
		$$ = parts
		}
	| asKeyword OptCreateTableSelect
		{
		$$ = $2
		}
	| OptCreateTableSelect
	;

OptCollationClause:
	/* EMPTY */

	{
		$$ = ""
		}
	| collateKeyword CollationName
		{
		$$ = $2.(string)
		}
	;

TableElementList:
	TableElement
		{
		$$ = appendTableElement([]ast.Node(nil), $1)
		}
	| TableElementList ',' TableElement
		{
		$$ = appendTableElement($1, $3)
		}
	;

CreateTableDefinition:
	'(' TableElementList ')'
		{
		$$ = $2
		}
	;

TableOption:
	engineKeyword StringName
		{
		$$ = &ast.TableOption{Tp: ast.TableOptionEngine, StrValue: $2.(string)}
		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| engineKeyword equalToken StringName
		{
		$$ = &ast.TableOption{Tp: ast.TableOptionEngine, StrValue: $3.(string)}
		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| OptDefault CharsetOrCharacterSet OptEq CharsetName
		{
		$$ = &ast.TableOption{Tp: ast.TableOptionCharset, StrValue: charsetName(syntaxIdentFromParts(yylex, $4, yyS[yypt].nameSpan))}
		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| OptDefault collateKeyword OptEq CollationName
		{
		$$ = &ast.TableOption{Tp: ast.TableOptionCollate, StrValue: $4.(string)}
		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| autoIncrementKeyword OptEq LengthNum
		{
		$$ = &ast.TableOption{Tp: ast.TableOptionAutoIncrement, UintValue: $3.(uint64)}
		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| commentKeyword OptEq stringLiteralToken
		{
		$$ = &ast.TableOption{Tp: ast.TableOptionComment, StrValue: $3}
		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| avgRowLengthKeyword OptEq LengthNum
		{
		$$ = &ast.TableOption{Tp: ast.TableOptionAvgRowLength, UintValue: $3.(uint64)}
		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| connectionKeyword OptEq stringLiteralToken
		{
		$$ = &ast.TableOption{Tp: ast.TableOptionConnection, StrValue: $3}
		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| checksumKeyword OptEq LengthNum
		{
		$$ = &ast.TableOption{Tp: ast.TableOptionCheckSum, UintValue: $3.(uint64)}
		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| passwordKeyword OptEq stringLiteralToken
		{
		$$ = &ast.TableOption{Tp: ast.TableOptionPassword, StrValue: $3}
		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| compressionKeyword OptEq stringLiteralToken
		{
		$$ = &ast.TableOption{Tp: ast.TableOptionCompression, StrValue: $3}
		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| keyBlockSizeKeyword OptEq LengthNum
		{
		$$ = &ast.TableOption{Tp: ast.TableOptionKeyBlockSize, UintValue: $3.(uint64)}
		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| maxRowsKeyword OptEq LengthNum
		{
		$$ = &ast.TableOption{Tp: ast.TableOptionMaxRows, UintValue: $3.(uint64)}
		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| minRowsKeyword OptEq LengthNum
		{
		$$ = &ast.TableOption{Tp: ast.TableOptionMinRows, UintValue: $3.(uint64)}
		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| delayKeyWriteKeyword OptEq LengthNum
		{
		$$ = &ast.TableOption{Tp: ast.TableOptionDelayKeyWrite, UintValue: $3.(uint64)}
		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| RowFormat
		{
		$$ = &ast.TableOption{Tp: ast.TableOptionRowFormat, UintValue: $1.(uint64)}
		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| statsPersistentKeyword OptEq StatsPersistentVal
		{
		$$ = buildMixedTableOption(ast.TableOptionStatsPersistent, $3)
		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| shardRowIdBitsKeyword OptEq LengthNum
		{
		$$ = &ast.TableOption{Tp: ast.TableOptionShardRowID, UintValue: $3.(uint64)}
		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| packKeysKeyword OptEq StatsPersistentVal
		{
		$$ = buildMixedTableOption(ast.TableOptionPackKeys, $3)
		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	;

StatsPersistentVal:
	defaultKeyword
		{
		$$ = "DEFAULT"
		}
	| LengthNum
		{
		$$ = $1
		}
	;

OptAlterTableOptionList:
	/* EMPTY */

	{
		$$ = []*ast.TableOption{}
		}
	| TableOptionList %prec aboveCommaPrecedence
	;

CreateTableOptionList:
	TableOptionList %prec belowCommaPrecedence
	;

TableOptionList:
	TableOption
		{
		$$ = []*ast.TableOption{$1.(*ast.TableOption)}
		}
	| TableOptionList TableOption
		{
		if $2.(*ast.TableOption).Tp == ast.TableOptionCollate {
			for _, option := range $1.([]*ast.TableOption) {
				if option.Tp == ast.TableOptionCollate {
					yylex.Error("duplicate COLLATE clause")
					return 1
				}
			}
		}
		$$ = append($1.([]*ast.TableOption), $2.(*ast.TableOption))
		}
	| TableOptionList ',' TableOption
		{
		if $3.(*ast.TableOption).Tp == ast.TableOptionCollate {
			for _, option := range $1.([]*ast.TableOption) {
				if option.Tp == ast.TableOptionCollate {
					yylex.Error("duplicate COLLATE clause")
					return 1
				}
			}
		}
		$$ = append($1.([]*ast.TableOption), $3.(*ast.TableOption))
		}
	;

TableElement:
	ColumnDef
		{
		$$ = $1.(*ast.ColumnDef)
		}
	| Constraint
		{
		$$ = $1.(*ast.Constraint)
		}
	| periodKeyword forKeyword Identifier '(' ColumnName ',' ColumnName ')'
		{ if !buildPeriodDefinition(yylex, $5, $7, $3, yyS[yypt-5].span, yyVAL.span, &$$) { return 1 } }
	;

ColumnDef:
	ColumnName Type OptColumnOptionList
		{ if !buildColumnDefinition(yylex, $1, $2, $3, yyVAL.span, &$$) { return 1 } }
	| ColumnName serialKeyword OptColumnOptionList
		{ if !buildSerialColumnDefinition(yylex, $3, $1, yyS[yypt-1].span, yyVAL.span, &$$) { return 1 } }
	;

OptPrimary:
	/* EMPTY */

	{

		}
	| primaryKeyword
	;

ColumnOption:
	notKeyword nullKeyword
		{
		$$ = &ast.ColumnOption{Tp: ast.ColumnOptionNotNull}
		$$.(*ast.ColumnOption).SetSpan(yyVAL.span)
		}
	| nullKeyword
		{
		$$ = &ast.ColumnOption{Tp: ast.ColumnOptionNull}
		$$.(*ast.ColumnOption).SetSpan(yyVAL.span)
		}
	| autoIncrementKeyword
		{
		$$ = &ast.ColumnOption{Tp: ast.ColumnOptionAutoIncrement}
		$$.(*ast.ColumnOption).SetSpan(yyVAL.span)
		}
	| OptPrimary keyKeyword
		{
		// KEY is normally a synonym for INDEX. The key attribute PRIMARY KEY
		// can also be specified as just KEY when given in a column definition.
		// See http://dev.mysql.com/doc/refman/5.7/en/create-table.html
		$$ = &ast.ColumnOption{Tp: ast.ColumnOptionPrimaryKey}
		$$.(*ast.ColumnOption).SetSpan(yyVAL.span)
		}
	| uniqueKeyword %prec belowKeyPrecedence
		{
		$$ = &ast.ColumnOption{Tp: ast.ColumnOptionUniqKey}
		$$.(*ast.ColumnOption).SetSpan(yyVAL.span)
		}
	| uniqueKeyword keyKeyword
		{
		$$ = &ast.ColumnOption{Tp: ast.ColumnOptionUniqKey}
		$$.(*ast.ColumnOption).SetSpan(yyVAL.span)
		}
	| defaultKeyword DefaultValueExpr
		{
		$$ = &ast.ColumnOption{Tp: ast.ColumnOptionDefaultValue, Expr: $2}
		$$.(*ast.ColumnOption).SetSpan(yyVAL.span)
		}
	| onKeyword updateKeyword CurrentTimeFunction
		{
		$$ = &ast.ColumnOption{Tp: ast.ColumnOptionOnUpdate, Expr: $3}
		$$.(*ast.ColumnOption).SetSpan(yyVAL.span)
		}
	| commentKeyword stringLiteralToken
		{
		$$ = &ast.ColumnOption{Tp: ast.ColumnOptionComment, Expr: stringLiteral(yylex, $2, yyS[yypt].span)}
		$$.(*ast.ColumnOption).SetSpan(yyVAL.span)
		}
	| checkKeyword '(' Expr ')'
		{
		$$ = &ast.ColumnOption{Tp: ast.ColumnOptionCheck, Expr: $3}
		$$.(*ast.ColumnOption).SetSpan(yyVAL.span)
		}
	| OptGeneratedAlways asKeyword '(' Expr ')' OptGeneratedColumnStorage
		{
		startOffset, endOffset := yyGetParser(yylex).startOffset(&yyS[yypt-2]), yyGetParser(yylex).endOffset(yyS[yypt-1].offset)
		$$ = &ast.ColumnOption{Tp: ast.ColumnOptionGenerated, Expr: captureGeneratedColumnExprText(yylex, startOffset, endOffset, $4), Stored: $6.(bool)}
		$$.(*ast.ColumnOption).SetSpan(yyVAL.span)
		}
	| ReferDef
		{
		$$ = &ast.ColumnOption{Tp: ast.ColumnOptionReference, Refer: $1.(*ast.ReferenceDef)}
		$$.(*ast.ColumnOption).SetSpan(yyVAL.span)
		}
	| collateKeyword CollationName
		{
		$$ = &ast.ColumnOption{Tp: ast.ColumnOptionCollate, StrValue: $2.(string)}
		$$.(*ast.ColumnOption).SetSpan(yyVAL.span)
		}
	| visibleKeyword
		{
		$$ = &ast.ColumnOption{Tp: ast.ColumnOptionVisible}
		$$.(*ast.ColumnOption).SetSpan(yyVAL.span)
		}
	| invisibleKeyword
		{
		$$ = &ast.ColumnOption{Tp: ast.ColumnOptionInvisible}
		$$.(*ast.ColumnOption).SetSpan(yyVAL.span)
		}
	| sridKeyword LengthNum
		{
		$$ = &ast.ColumnOption{Tp: ast.ColumnOptionSRID, Expr: numericLiteral(yylex, $2, yyS[yypt].span)}
		$$.(*ast.ColumnOption).SetSpan(yyVAL.span)
		}
	;

OptGeneratedAlways:
	/* EMPTY */

	| generatedKeyword alwaysKeyword
	;

OptGeneratedColumnStorage:
	/* EMPTY */

	{
		$$ = false
		}
	| virtualKeyword
		{
		$$ = false
		}
	| storedKeyword
		{
		$$ = true
		}
	;

ColumnOptionList:
	ColumnOption
		{
		$$ = []*ast.ColumnOption{$1.(*ast.ColumnOption)}
		}
	| ColumnOptionList ColumnOption
		{
		if $2.(*ast.ColumnOption).Tp == ast.ColumnOptionCollate {
			for _, option := range $1.([]*ast.ColumnOption) {
				if option.Tp == ast.ColumnOptionCollate {
					yylex.Error("duplicate COLLATE clause")
					return 1
				}
			}
		}
		$$ = append($1.([]*ast.ColumnOption), $2.(*ast.ColumnOption))
		}
	;

OptColumnOptionList:
	/* EMPTY */

	{
		$$ = []*ast.ColumnOption{}
		}
	| ColumnOptionList
		{
		$$ = $1.([]*ast.ColumnOption)
		}
	;

ConstraintElem:
	primaryKeyword keyKeyword OptIndexName OptIndexType '(' IndexColNameList ')' OptIndexOptions
		{
		constraint := &ast.Constraint{Tp: ast.ConstraintPrimaryKey, BaseConstraint: pkast.BaseConstraint{Keys: $6.([]pkast.IndexKeyPartNode)}}
		constraint.IndexName = syntaxIdentFromParts(yylex, $3, yyS[yypt-5].nameSpan)
		$$ = finishConstraintIndexOptions(constraint, $8, $4)
		}
	| fulltextKeyword OptKeyOrIndex OptIndexName '(' IndexColNameList ')' OptIndexOptions
		{
		constraint := &ast.Constraint{Tp: ast.ConstraintFulltext, BaseConstraint: pkast.BaseConstraint{Keys: $5.([]pkast.IndexKeyPartNode)}}
		constraint.IndexName = syntaxIdentFromParts(yylex, $3, yyS[yypt-4].nameSpan)
		$$ = finishConstraintIndexOptions(constraint, $7, nil)
		}
	| spatialKeyword OptKeyOrIndex OptIndexName '(' IndexColNameList ')' OptIndexOptions
		{
		constraint := &ast.Constraint{Tp: ast.ConstraintSpatial, BaseConstraint: pkast.BaseConstraint{Keys: $5.([]pkast.IndexKeyPartNode)}}
		constraint.IndexName = syntaxIdentFromParts(yylex, $3, yyS[yypt-4].nameSpan)
		$$ = finishConstraintIndexOptions(constraint, $7, nil)
		}
	| KeyOrIndex OptIndexName OptIndexType '(' IndexKeyPartList ')' OptIndexOptions
		{
		constraint := &ast.Constraint{Tp: ast.ConstraintIndex, BaseConstraint: pkast.BaseConstraint{Keys: $5.([]pkast.IndexKeyPartNode)}}
		constraint.IndexName = syntaxIdentFromParts(yylex, $2, yyS[yypt-5].nameSpan)
		$$ = finishConstraintIndexOptions(constraint, $7, $3)
		}
	| uniqueKeyword OptKeyOrIndex OptIndexName OptIndexType '(' IndexKeyPartList ')' OptIndexOptions
		{
		constraint := &ast.Constraint{Tp: ast.ConstraintUniq, BaseConstraint: pkast.BaseConstraint{Keys: $6.([]pkast.IndexKeyPartNode)}}
		constraint.IndexName = syntaxIdentFromParts(yylex, $3, yyS[yypt-5].nameSpan)
		$$ = finishConstraintIndexOptions(constraint, $8, $4)
		}
	| foreignKeyword keyKeyword OptIndexName '(' IndexColNameList ')' ReferDef
		{
		constraint := &ast.Constraint{Tp: ast.ConstraintForeignKey, BaseConstraint: pkast.BaseConstraint{Keys: $5.([]pkast.IndexKeyPartNode), Refer: $7.(*ast.ReferenceDef)}}
		constraint.IndexName = syntaxIdentFromParts(yylex, $3, yyS[yypt-4].nameSpan)
		$$ = constraint
		}
	| checkKeyword '(' Expr ')'
		{
		$3.SetSpan(yyS[yypt-1].span)
		$$ = &ast.Constraint{Tp: ast.ConstraintCheck, BaseConstraint: pkast.BaseConstraint{Expr: $3.(ast.ExprNode)}}
		}
	;

ReferDef:
	referencesKeyword TableName '(' IndexColNameList ')' OptReferentialActions
		{
		reference := $6.(*ast.ReferenceDef); reference.Table = $2.(*ast.TableName)
		reference.Columns = $4.([]pkast.IndexKeyPartNode); reference.SetSpan(yyVAL.span)
		$$ = reference
		}
	;

OptReferentialActions:
	/* EMPTY */
	%prec belowOnPrecedence
		{
		$$ = &ast.ReferenceDef{OnDelete: &ast.OnDeleteOpt{}, OnUpdate: &ast.OnUpdateOpt{}}
		}
	| onKeyword deleteKeyword ReferentialAction OptOnUpdate
		{
		onDelete := &ast.OnDeleteOpt{ReferOpt: $3.(ast.ReferOptionType)}
		onDelete.SetSpan(loc.Cover(yyS[yypt-3].span, yyS[yypt-1].span))
		$$ = &ast.ReferenceDef{OnDelete: onDelete, OnUpdate: $4.(*ast.OnUpdateOpt)}
		}
	| onKeyword updateKeyword ReferentialAction OptOnDelete
		{
		onUpdate := &ast.OnUpdateOpt{ReferOpt: $3.(ast.ReferOptionType)}
		onUpdate.SetSpan(loc.Cover(yyS[yypt-3].span, yyS[yypt-1].span))
		$$ = &ast.ReferenceDef{OnDelete: $4.(*ast.OnDeleteOpt), OnUpdate: onUpdate}
		}
	;

OptOnDelete:
	/* EMPTY */
	%prec belowOnPrecedence
		{
		$$ = &ast.OnDeleteOpt{}
		}
	| onKeyword deleteKeyword ReferentialAction
		{
		onDelete := &ast.OnDeleteOpt{ReferOpt: $3.(ast.ReferOptionType)}
		onDelete.SetSpan(yyVAL.span)
		$$ = onDelete
		}
	;

OptOnUpdate:
	/* EMPTY */
	%prec belowOnPrecedence
		{
		$$ = &ast.OnUpdateOpt{}
		}
	| onKeyword updateKeyword ReferentialAction
		{
		onUpdate := &ast.OnUpdateOpt{ReferOpt: $3.(ast.ReferOptionType)}
		onUpdate.SetSpan(yyVAL.span)
		$$ = onUpdate
		}
	;

ReferentialAction:
	restrictKeyword
		{
		$$ = ast.ReferOptionRestrict
		}
	| cascadeKeyword
		{
		$$ = ast.ReferOptionCascade
		}
	| setKeyword nullKeyword
		{
		$$ = ast.ReferOptionSetNull
		}
	| noKeyword actionKeyword
		{
		$$ = ast.ReferOptionNoAction
		}
	;

OptViewCheckOption:
	/* EMPTY */

	{
		$$ = nil
		}
	| withKeyword checkKeyword optionKeyword
		{
		$$ = model.CheckOptionCascaded
		}
	| withKeyword cascadedKeyword checkKeyword optionKeyword
		{
		$$ = model.CheckOptionCascaded
		}
	| withKeyword localKeyword checkKeyword optionKeyword
		{
		$$ = model.CheckOptionLocal
		}
	;

// Table alterations
// ALTER TABLE statement
// See https://dev.mysql.com/doc/refman/5.7/en/alter-table.html
AlterTableStmt:
	alterKeyword OptIgnore tableKeyword TableName AlterTableSpecList
		{
		stmt := &ast.AlterTableStmt{Table: $4.(*ast.TableName), Specs: $5.([]*ast.AlterTableSpec)}
		collated := false
		for _, spec := range stmt.Specs {
			for _, option := range spec.Options {
				if option.Tp == ast.TableOptionCollate {
					if collated {
						yylex.Error("duplicate COLLATE clause")
						return 1
					}
					collated = true
				}
			}
		}
		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	| alterKeyword OptIgnore tableKeyword TableName analyzeKeyword partitionKeyword PartitionNameList OptBuckets
		{
		$$ = &ast.AnalyzeTableStmt{TableNames: []*ast.TableName{$4.(*ast.TableName)}, PartitionNames: $7.([]lex.Ident), MaxNumBuckets: $8.(uint64)}
$$.SetSpan(yyVAL.span)
		}
	| alterKeyword OptIgnore tableKeyword TableName analyzeKeyword partitionKeyword PartitionNameList indexKeyword OptIndexNameList OptBuckets
		{
		$$ = &ast.AnalyzeTableStmt{TableNames: []*ast.TableName{$4.(*ast.TableName)}, PartitionNames: $7.([]lex.Ident), IndexNames: $9.([]lex.Ident), IndexFlag: true, MaxNumBuckets: $10.(uint64)}
$$.SetSpan(yyVAL.span)
		}
	;

OptBuckets:
	/* EMPTY */

	{
		$$ = uint64(0)
		}
	| withKeyword NUM bucketsKeyword
		{
		$$ = getUint64FromNUM($2)
		}
	;

OptExchangePartitionValidation:
	/* EMPTY */

	{
		$$ = false
		}
	| withoutKeyword validationKeyword
		{
		$$ = true
		}
	;

AlterTableSpec:
	OptAlterTableOptionList
		{
		spec := &ast.AlterTableSpec{Tp: ast.AlterTableOption, Options: $1.([]*ast.TableOption)}
		spec.SetSpan(yyVAL.span)
		$$ = spec
		}
	| convertKeyword toKeyword CharsetOrCharacterSet defaultKeyword OptCollationClause
		{
		spec := &ast.AlterTableSpec{Tp: ast.AlterTableOption, CharsetConvert: true, Options: []*ast.TableOption{{Tp: ast.TableOptionCharset, StrValue: "DEFAULT"}}}
		spec.Options[0].SetSpan(yyS[yypt-1].span)
		$$ = finishCharsetConversion(spec, $5, yyS[yypt].span, yyVAL.span)
		}
	| convertKeyword toKeyword CharsetOrCharacterSet CharsetName OptCollationClause
		{
		spec := &ast.AlterTableSpec{Tp: ast.AlterTableOption, CharsetConvert: true, Options: []*ast.TableOption{{Tp: ast.TableOptionCharset, StrValue: charsetName(syntaxIdentFromParts(yylex, $4, yyS[yypt-1].nameSpan))}}}
		spec.Options[0].SetSpan(yyS[yypt-1].span)
		$$ = finishCharsetConversion(spec, $5, yyS[yypt].span, yyVAL.span)
		}
	| addKeyword OptColumnKeyword ColumnDef OptColumnPosition
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableAddColumns, NewColumns: []*ast.ColumnDef{$3.(*ast.ColumnDef)}, Position: $4.(*ast.ColumnPosition)}
		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| addKeyword OptColumnKeyword '(' ColumnDefList ')'
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableAddColumns, NewColumns: $4.([]*ast.ColumnDef)}
		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| addKeyword Constraint
		{
		spec := &ast.AlterTableSpec{Tp: ast.AlterTableAddConstraint, Constraint: $2.(*ast.Constraint)}
		spec.SetSpan(yyVAL.span)
		$$ = spec
		}
	| addKeyword partitionKeyword OptPartitionDefinitionList
		{
		spec := &ast.AlterTableSpec{Tp: ast.AlterTableAddPartitions, PartDefinitions: partitionDefinitions($3)}
		spec.SetSpan(yyVAL.span)
		$$ = spec
		}
	| addKeyword partitionKeyword partitionsKeyword NUM
		{
		spec := &ast.AlterTableSpec{Tp: ast.AlterTableAddPartitions, Num: getUint64FromNUM($4)}
		spec.SetSpan(yyVAL.span)
		$$ = spec
		}
	| coalesceKeyword partitionKeyword NUM
		{
		spec := &ast.AlterTableSpec{Tp: ast.AlterTableCoalescePartitions, Num: getUint64FromNUM($3)}
		spec.SetSpan(yyVAL.span)
		$$ = spec
		}
	| dropKeyword OptColumnKeyword ColumnName OptRestrictOrCascade
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableDropColumn, OldColumnName: namePointer(syntaxName($3.([]lex.Ident)...)), ReferOpt: $4.(ast.ReferOptionType)}
		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| dropKeyword primaryKeyword keyKeyword
		{
		spec := &ast.AlterTableSpec{Tp: ast.AlterTableDropPrimaryKey}
		spec.SetSpan(yyVAL.span)
		$$ = spec
		}
	| dropKeyword partitionKeyword Identifier
		{
		spec := &ast.AlterTableSpec{Tp: ast.AlterTableDropPartition, Name: syntaxIdent(yylex, $3, yyS[yypt].span)}
		spec.SetSpan(yyVAL.span)
		$$ = spec
		}
	| truncateKeyword partitionKeyword Identifier
		{
		spec := &ast.AlterTableSpec{Tp: ast.AlterTableTruncatePartition, Name: syntaxIdent(yylex, $3, yyS[yypt].span)}
		spec.SetSpan(yyVAL.span)
		$$ = spec
		}
	| exchangeKeyword partitionKeyword Identifier withKeyword tableKeyword TableName OptExchangePartitionValidation
		{
		spec := &ast.AlterTableSpec{Tp: ast.AlterTableExchangePartition, Name: syntaxIdent(yylex, $3, yyS[yypt-4].span), NewTable: $6.(*ast.TableName), WithoutValidation: $7.(bool)}
		spec.SetSpan(yyVAL.span)
		$$ = spec
		}
	| reorganizeKeyword partitionKeyword PartitionNameList intoKeyword '(' PartitionDefinitionList ')'
		{
		spec := &ast.AlterTableSpec{Tp: ast.AlterTableReorganizePartition, PartitionNames: $3.([]lex.Ident), PartDefinitions: $6.([]*ast.PartitionDefinition)}
		spec.SetSpan(yyVAL.span)
		$$ = spec
		}
	| reorganizeKeyword partitionKeyword allKeyword intoKeyword '(' PartitionDefinitionList ')'
		{
		spec := &ast.AlterTableSpec{Tp: ast.AlterTableReorganizePartition, PartDefinitions: $6.([]*ast.PartitionDefinition)}
		spec.SetSpan(yyVAL.span)
		$$ = spec
		}
	| removeKeyword partitioningKeyword
		{
		spec := &ast.AlterTableSpec{Tp: ast.AlterTableRemovePartitioning}
		spec.SetSpan(yyVAL.span)
		$$ = spec
		}
	| PartitionByClause
		{
		spec := &ast.AlterTableSpec{Tp: ast.AlterTablePartition, Partition: $1.(*ast.PartitionOptions)}
		spec.SetSpan(yyVAL.span)
		$$ = spec
		}
	| discardKeyword tablespaceKeyword
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableDiscardTablespace}
$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| importKeyword tablespaceKeyword
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableImportTablespace}
$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| dropKeyword KeyOrIndex Identifier
		{
		spec := &ast.AlterTableSpec{Tp: ast.AlterTableDropIndex, Name: syntaxIdent(yylex, $3, yyS[yypt].span)}
		spec.SetSpan(yyVAL.span)
		$$ = spec
		}
	| dropKeyword foreignKeyword keyKeyword OptIfExists Symbol
		{
		spec := &ast.AlterTableSpec{Tp: ast.AlterTableDropForeignKey, Name: syntaxIdent(yylex, $5.(string), yyS[yypt].span), IfExists: $4.(bool)}
		spec.SetSpan(yyVAL.span)
		$$ = spec
		}
	| disableKeyword keysKeyword
		{
		spec := &ast.AlterTableSpec{Tp: ast.AlterTableDisableKeys}
		spec.SetSpan(yyVAL.span)
		$$ = spec
		}
	| enableKeyword keysKeyword
		{
		spec := &ast.AlterTableSpec{Tp: ast.AlterTableEnableKeys}
		spec.SetSpan(yyVAL.span)
		$$ = spec
		}
	| modifyKeyword OptColumnKeyword ColumnDef OptColumnPosition
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableModifyColumn, NewColumns: []*ast.ColumnDef{$3.(*ast.ColumnDef)}, Position: $4.(*ast.ColumnPosition)}
		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| changeKeyword OptColumnKeyword ColumnName ColumnDef OptColumnPosition
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableChangeColumn, OldColumnName: namePointer(syntaxName($3.([]lex.Ident)...)), NewColumns: []*ast.ColumnDef{$4.(*ast.ColumnDef)}, Position: $5.(*ast.ColumnPosition)}
		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| alterKeyword OptColumnKeyword ColumnName setKeyword defaultKeyword SignedLiteral
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableAlterColumn, OldColumnName: namePointer(syntaxName($3.([]lex.Ident)...)), Default: $6}
		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| alterKeyword OptColumnKeyword ColumnName dropKeyword defaultKeyword
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableAlterColumn, OldColumnName: namePointer(syntaxName($3.([]lex.Ident)...))}
		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| renameKeyword toKeyword TableName
		{
		spec := &ast.AlterTableSpec{Tp: ast.AlterTableRenameTable, NewTable: $3.(*ast.TableName)}
		spec.SetSpan(yyVAL.span)
		$$ = spec
		}
	| renameKeyword TableName
		{
		spec := &ast.AlterTableSpec{Tp: ast.AlterTableRenameTable, NewTable: $2.(*ast.TableName)}
		spec.SetSpan(yyVAL.span)
		$$ = spec
		}
	| renameKeyword asKeyword TableName
		{
		spec := &ast.AlterTableSpec{Tp: ast.AlterTableRenameTable, NewTable: $3.(*ast.TableName)}
		spec.SetSpan(yyVAL.span)
		$$ = spec
		}
	| renameKeyword KeyOrIndex Identifier toKeyword Identifier
		{
		spec := &ast.AlterTableSpec{Tp: ast.AlterTableRenameIndex, FromKey: syntaxIdent(yylex, $3, yyS[yypt-2].span), ToKey: syntaxIdent(yylex, $5, yyS[yypt].span)}
		spec.SetSpan(yyVAL.span)
		$$ = spec
		}
	| renameKeyword columnKeyword ColumnName toKeyword ColumnName
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableRenameColumn, OldColumnName: namePointer(syntaxName($3.([]lex.Ident)...)), NewColumnName: namePointer(syntaxName($5.([]lex.Ident)...))}
		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| LockClause
		{
		spec := &ast.AlterTableSpec{Tp: ast.AlterTableLock, LockType: $1.(ast.LockType)}
		spec.SetSpan(yyVAL.span)
		$$ = spec
		}
	| algorithmKeyword OptEq AlterAlgorithm
		{
		spec := &ast.AlterTableSpec{Tp: ast.AlterTableAlgorithm, Algorithm: $3.(ast.AlterAlgorithm)}
		spec.SetSpan(yyVAL.span)
		$$ = spec
		}
	| forceKeyword
		{
		spec := &ast.AlterTableSpec{Tp: ast.AlterTableForce}
		spec.SetSpan(yyVAL.span)
		$$ = spec
		}
	;

AlterAlgorithm:
	defaultKeyword
		{
		$$ = ast.AlterAlgorithmDefault
		}
	| copyKeyword
		{
		$$ = ast.AlterAlgorithmCopy
		}
	| inplaceKeyword
		{
		$$ = ast.AlterAlgorithmInplace
		}
	| instantKeyword
		{
		$$ = ast.AlterAlgorithmInstant
		}
	;

OptLockClause:
	/* EMPTY */

	{

		}
	| LockClause
		{

		}
	;

LockClause:
	lockKeyword equalToken noneKeyword
		{
		$$ = ast.LockTypeNone
		}
	| lockKeyword equalToken defaultKeyword
		{
		$$ = ast.LockTypeDefault
		}
	| lockKeyword equalToken sharedKeyword
		{
		$$ = ast.LockTypeShared
		}
	| lockKeyword equalToken exclusiveKeyword
		{
		$$ = ast.LockTypeExclusive
		}
	;

KeyOrIndex:
	keyKeyword
	| indexKeyword
	;

OptKeyOrIndex:
	/* EMPTY */

	{

		}
	| KeyOrIndex
	;

OptColumnKeyword:
	/* EMPTY */

	{

		}
	| columnKeyword
	;

OptColumnPosition:
	/* EMPTY */
	{

		position := &ast.ColumnPosition{}
		position.Tp = ast.ColumnPositionNone
		$$ = position
		}
	| firstKeyword
		{
		$$ = &ast.ColumnPosition{Tp: ast.ColumnPositionFirst}
		$$.(*ast.ColumnPosition).SetSpan(yyVAL.span)
		}
	| afterKeyword ColumnName
		{
		$$ = &ast.ColumnPosition{Tp: ast.ColumnPositionAfter, RelativeColumn: namePointer(syntaxName($2.([]lex.Ident)...))}
		$$.(*ast.ColumnPosition).SetSpan(yyVAL.span)
		}
	;

AlterTableSpecList:
	AlterTableSpec
		{
		$$ = []*ast.AlterTableSpec{$1.(*ast.AlterTableSpec)}
		}
	| AlterTableSpecList ',' AlterTableSpec
		{
		$$ = append($1.([]*ast.AlterTableSpec), $3.(*ast.AlterTableSpec))
		}
	;

OptConstraintKeyword:
	/* EMPTY */

	{
		$$, yyVAL.nameSpan = "", loc.InvalidSpan()
		}
	| constraintKeyword
		{
		$$, yyVAL.nameSpan = "", loc.InvalidSpan()
		}
	| constraintKeyword Symbol
		{
		$$, yyVAL.nameSpan = syntaxIdentParts(yylex, $2.(string), yyS[yypt].span)
		}
	;

// Object renames
// RenameTableStmt
// See http://dev.mysql.com/doc/refman/5.7/en/rename-table.html
RenameTableStmt:
	renameKeyword tableKeyword TableToTableList
		{
		stmt := &ast.RenameTableStmt{Renames: $3.([]*ast.TableRename)}
		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	;

TableToTableList:
	TableToTable
		{
		$$ = []*ast.TableRename{$1.(*ast.TableRename)}
		}
	| TableToTableList ',' TableToTable
		{
		$$ = append($1.([]*ast.TableRename), $3.(*ast.TableRename))
		}
	;

TableToTable:
	TableName toKeyword TableName
		{
		tableRename := &ast.TableRename{Table: $1.(*ast.TableName), NewTable: $3.(*ast.TableName)}
		tableRename.SetSpan(yyVAL.span)
		$$ = tableRename
		}
	;

DatabaseKeyword:
	databaseKeyword
	;

// Object drops
DropTableStmt:
	dropKeyword OptTablePersistence TableOrTables OptIfExists TableNameList OptRestrictOrCascade
		{
		stmt := &ast.DropTableStmt{IfExists: $4.(bool), Tables: $5.([]*ast.TableName), Temporary: $2.(bool)}
		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	;

DropViewStmt:
	dropKeyword viewKeyword OptIfExists TableNameList OptRestrictOrCascade
		{
		stmt := &ast.DropTableStmt{IfExists: $3.(bool), Tables: $4.([]*ast.TableName), IsView: true}
		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	;

DropFunctionStmt:
	dropKeyword functionKeyword OptIfExists TableName
		{
		$$ = &ast.DropFunctionStmt{IfExists: $3.(bool), Name: $4.(*ast.TableName)}
		$$.SetSpan(yyVAL.span)
		}
	;

DropProcedureStmt:
	dropKeyword procedureKeyword OptIfExists TableName
		{
		$$ = &ast.DropProcedureStmt{IfExists: $3.(bool), Name: $4.(*ast.TableName)}
		$$.SetSpan(yyVAL.span)
		}
	;

DropTriggerStmt:
	dropKeyword triggerKeyword OptIfExists TableName
		{
		$$ = &ast.DropTriggerStmt{IfExists: $3.(bool), Name: $4.(*ast.TableName)}
		$$.SetSpan(yyVAL.span)
		}
	;

DropEventStmt:
	dropKeyword eventKeyword OptIfExists TableName
		{
		$$ = &ast.DropEventStmt{IfExists: $3.(bool), Name: $4.(*ast.TableName)}
$$.SetSpan(yyVAL.span)
		}
	;

// Index definitions
CreateIndexStmt:
	createKeyword OptUnique indexKeyword Identifier OptCreateIndexType onKeyword TableName '(' IndexKeyPartList ')' OptIndexOptions OptLockClause
		{
		indexOption := selectCreateIndexOption($11, $5)
		stmt := &ast.CreateIndexStmt{Unique: $2.(bool), IndexName: syntaxIdent(yylex, $4, yyS[yypt-8].span), Table: $7.(*ast.TableName), Keys: $9.([]pkast.IndexKeyPartNode), IndexOption: indexOption}
		stmt.SetSpan(yyVAL.span); $$ = stmt
		}
	;

OptUnique:
	/* EMPTY */

	{
		$$ = false
		}
	| uniqueKeyword
		{
		$$ = true
		}
	;

IndexColName:
	ColumnName OptFieldLen OptSortDirection
		{
		indexKeyPart := &ast.IndexKeyPart{BaseIndexKeyPart: pkast.BaseIndexKeyPart{Column: syntaxName($1.([]lex.Ident)...), PrefixLength: typeLength($2.(*pkast.BaseLiteralExpr)), Desc: $3.(bool)}}
		indexKeyPart.SetSpan(yyVAL.span)
		$$ = indexKeyPart
		}
	;

IndexKeyPart:
	IndexColName
	| '(' Expr ')'
		{
		$2.SetSpan(yyS[yypt-1].span)
		indexKeyPart := &ast.IndexKeyPart{BaseIndexKeyPart: pkast.BaseIndexKeyPart{Expr: $2}}
		indexKeyPart.SetSpan(yyVAL.span); $$ = indexKeyPart
		}
	;

IndexKeyPartList:
	IndexKeyPart
		{
		$$ = []pkast.IndexKeyPartNode{$1.(*ast.IndexKeyPart)}
		}
	| IndexKeyPartList ',' IndexKeyPart
		{
		$$ = append($1.([]pkast.IndexKeyPartNode), $3.(*ast.IndexKeyPart))
		}
	;

IndexColNameList:
	IndexColName
		{
		$$ = []pkast.IndexKeyPartNode{$1.(*ast.IndexKeyPart)}
		}
	| IndexColNameList ',' IndexColName
		{
		$$ = append($1.([]pkast.IndexKeyPartNode), $3.(*ast.IndexKeyPart))
		}
	;

// View definitions
// CREATE VIEW statement
// Example:
// CREATE VIEW OR REPLACE ALGORITHM = MERGE DEFINER="root@localhost" SQL SECURITY = definer view_name (col1,col2)
// as select Col1,Col2 from table WITH LOCAL CHECK OPTION
CreateViewStmt:
	createKeyword OptOrReplace OptViewAlgorithm OptDefinerClause OptViewSQLSecurity viewKeyword ViewName OptViewFieldList asKeyword ViewSelect OptViewCheckOption
		{
		$$ = buildCreateViewStmt(yylex, $2.(bool), $3.(*model.ViewAlgorithm), $4.(*auth.UserIdentity), $5.(*model.ViewSecurity), $7.(*ast.TableName), $8, $10.(ast.QueryNode), $11, yyGetParser(yylex).startOffset(&yyS[yypt-1]), yyGetParser(yylex).startOffset(&yyS[yypt]), yyVAL.span)
		}
	;

AlterViewStmt:
	alterKeyword OptViewAlgorithm OptDefinerClause OptViewSQLSecurity viewKeyword ViewName OptViewFieldList asKeyword ViewSelect OptViewCheckOption
		{
		$$ = buildAlterViewStmt(yylex, $2.(*model.ViewAlgorithm), $3.(*auth.UserIdentity), $4.(*model.ViewSecurity), $6.(*ast.TableName), $7, $9.(ast.QueryNode), $10, yyGetParser(yylex).startOffset(&yyS[yypt-1]), yyGetParser(yylex).startOffset(&yyS[yypt]), yyVAL.span)
		}
	;

// Routine definitions
// Stored programs: CREATE/ALTER FUNCTION|PROCEDURE|TRIGGER|EVENT
CreateFunctionStmt:
	createKeyword OptOrReplace OptViewAlgorithm OptDefinerClause OptViewSQLSecurity functionKeyword OptIfNotExists RoutineName FuncParams returnsKeyword rowKeyword typeKeyword ofKeyword TableName OptRoutineCharacteristics OptSpStmt
		{ if !buildFunctionRowReturn(yylex, $3, $5, $16, $2, $4, $7, $8, $9, $14, $15, yyVAL.span, &$$) { return 1 } }
	| createKeyword OptOrReplace OptViewAlgorithm OptDefinerClause OptViewSQLSecurity functionKeyword OptIfNotExists RoutineName FuncParams returnsKeyword Type OptRoutineCharacteristics OptSpStmt
		{ if !buildFunctionReturn(yylex, $3, $5, $13, $2, $4, $7, $8, $9, $11, $12, yyVAL.span, &$$) { return 1 } }
	| createKeyword OptOrReplace OptViewAlgorithm OptDefinerClause OptViewSQLSecurity functionKeyword OptIfNotExists TableName returnsKeyword UDFReturnType sonameKeyword stringLiteralToken
		{
		$$ = &ast.CreateFunctionStmt{OrReplace: $2.(bool), IfNotExists: $7.(bool), Name: $8.(*ast.TableName), ReturnType: $10.(*ast.TypeName), Soname: $12}
		$$.SetSpan(yyVAL.span)
		}
	| createKeyword aggregateKeyword functionKeyword OptIfNotExists TableName returnsKeyword UDFReturnType sonameKeyword stringLiteralToken
		{
		$$ = &ast.CreateFunctionStmt{Aggregate: true, IfNotExists: $4.(bool), Name: $5.(*ast.TableName), ReturnType: $7.(*ast.TypeName), Soname: $9}
		$$.SetSpan(yyVAL.span)
		}
	;

UDFReturnType:
	stringKeyword
		{
		$$ = ast.NewTypeName("CHAR")
		}
	| Type
		{
		$$ = $1.(*ast.TypeName)
		}
	;

CreateProcedureStmt:
	createKeyword OptOrReplace OptViewAlgorithm OptDefinerClause OptViewSQLSecurity procedureKeyword OptIfNotExists RoutineName FuncParams OptRoutineCharacteristics OptSpStmt
		{ if !buildProcedureDeclaration(yylex, $3, $5, $11, $2, $4, $7, $8, $9, $10, yyVAL.span, &$$) { return 1 } }
	;

ReturnStmt:
	returnKeyword Expr
		{
		$$ = &ast.ReturnStmt{Expr: $2.(ast.ExprNode)}
$$.SetSpan(yyVAL.span)
		}
	;

OptOrReplace:
	/* EMPTY */

	{
		$$ = false
		}
	| orKeyword replaceKeyword
		{
		$$ = true
		}
	;

OptViewAlgorithm:
	/* EMPTY */

	{
		$$ = (*model.ViewAlgorithm)(nil)
		}
	| algorithmKeyword equalToken undefinedKeyword
		{
		v := model.AlgorithmUndefined
		$$ = &v
		}
	| algorithmKeyword equalToken mergeKeyword
		{
		v := model.AlgorithmMerge
		$$ = &v
		}
	| algorithmKeyword equalToken temptableKeyword
		{
		v := model.AlgorithmTemptable
		$$ = &v
		}
	;

OptDefinerClause:
	/* EMPTY */

	{
		$$ = &auth.UserIdentity{CurrentUser: true}
		}
	| definerKeyword equalToken Username
		{
		$$ = $3
		}
	;

OptViewSQLSecurity:
	/* EMPTY */

	{
		$$ = (*model.ViewSecurity)(nil)
		}
	| sqlKeyword securityKeyword definerKeyword
		{
		v := model.SecurityDefiner
		$$ = &v
		}
	| sqlKeyword securityKeyword invokerKeyword
		{
		v := model.SecurityInvoker
		$$ = &v
		}
	;

Constraint:
	OptConstraintKeyword ConstraintElem
		{
		$$ = finishConstraintName(yylex, $2.(*ast.Constraint), $1, yyS[yypt-1].nameSpan, yyVAL.span)
		}
	;

OptCharacterTypeModifiers:
	/* EMPTY */
	%prec emptyPrecedence
		{
		$$ = &ast.OptBinary{IsBinary: false, Charset: lex.Ident{}}
		}
	| binaryKeyword OptTypeCharsetClause
		{
		$$ = &ast.OptBinary{IsBinary: true, Charset: syntaxIdentFromParts(yylex, $2, yyS[yypt].nameSpan)}
		}
	| CharsetOrCharacterSet CharsetName OptBinaryModifier
		{
		$$ = &ast.OptBinary{IsBinary: $3.(bool), Charset: syntaxIdentFromParts(yylex, $2, yyS[yypt-1].nameSpan)}
		}
	;

OptTypeCharsetClause:
	/* EMPTY */

	{
		$$, yyVAL.nameSpan = "", loc.Span{}
		}
	| CharsetOrCharacterSet CharsetName
		{
		$$, yyVAL.nameSpan = $2, yyS[yypt].nameSpan
		}
	;

CharsetOrCharacterSet:
	characterKeyword setKeyword
	| charsetKeyword
	;

OptRestrictOrCascade:
	/* EMPTY */

	{
		$$ = ast.ReferOptionNoOption
		}
	| restrictKeyword
		{
		$$ = ast.ReferOptionRestrict
		}
	| cascadeKeyword
		{
		$$ = ast.ReferOptionCascade
		}
	;

ColumnDefList:
	ColumnDef
		{
		$$ = []*ast.ColumnDef{$1.(*ast.ColumnDef)}
		}
	| ColumnDefList ',' ColumnDef
		{
		$$ = append($1.([]*ast.ColumnDef), $3.(*ast.ColumnDef))
		}
	;

// CREATE DATABASE statement
// CREATE {DATABASE | SCHEMA} [IF NOT EXISTS] db_name
// [create_specification] ...
// create_specification:
// [DEFAULT] CHARACTER SET [=] charset_name
// | [DEFAULT] COLLATE [=] collation_name
CreateDatabaseStmt:
	createKeyword DatabaseKeyword OptIfNotExists DBName OptDatabaseOptionList
		{
		stmt := &ast.CreateDatabaseStmt{IfNotExists: $3.(bool), Name: syntaxIdent(yylex, $4.(string), yyS[yypt-1].span), Options: $5.([]*ast.DatabaseOption)}
		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	;

// AlterDatabaseStmt
// See https://dev.mysql.com/doc/refman/5.7/en/alter-database.html
// 'ALTER DATABASE ... UPGRADE DATA DIRECTORY NAME' is not supported yet.
// ALTER {DATABASE | SCHEMA} [db_name]
// alter_specification ...
// alter_specification:
// [DEFAULT] CHARACTER SET [=] charset_name
// | [DEFAULT] COLLATE [=] collation_name
AlterDatabaseStmt:
	alterKeyword DatabaseKeyword DBName DatabaseOptionList
		{
		stmt := &ast.AlterDatabaseStmt{Name: syntaxIdent(yylex, $3.(string), yyS[yypt-1].span), AlterDefaultDatabase: false, Options: $4.([]*ast.DatabaseOption)}
		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	| alterKeyword DatabaseKeyword DatabaseOptionList
		{
		stmt := &ast.AlterDatabaseStmt{Name: lex.Ident{Span: loc.InvalidSpan()}, AlterDefaultDatabase: true, Options: $3.([]*ast.DatabaseOption)}
		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	;

DropDatabaseStmt:
	dropKeyword DatabaseKeyword OptIfExists DBName
		{
		stmt := &ast.DropDatabaseStmt{IfExists: $3.(bool), Name: syntaxIdent(yylex, $4.(string), yyS[yypt].span)}
		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	;

DropIndexStmt:
	dropKeyword indexKeyword OptIfExists Identifier onKeyword TableName
		{
		$$ = &ast.DropIndexStmt{IfExists: $3.(bool), IndexName: syntaxIdent(yylex, $4, yyS[yypt-2].span), Table: $6.(*ast.TableName)}
		$$.SetSpan(yyVAL.span)
		}
	;

CreateSequenceStmt:
	createKeyword OptOrReplace OptTablePersistence sequenceKeyword OptIfNotExists TableName OptSequenceOptionList
		{
		$$ = &ast.CreateSequenceStmt{OrReplace: $2.(bool), Temporary: $3.(bool), IfNotExists: $5.(bool), Name: $6.(*ast.TableName), Options: $7.([]*ast.SequenceOption)}
		$$.SetSpan(yyVAL.span)
		}
	;

DropSequenceStmt:
	dropKeyword sequenceKeyword OptIfExists TableNameList
		{
		$$ = &ast.DropSequenceStmt{IfExists: $3.(bool), Names: $4.([]*ast.TableName)}
		$$.SetSpan(yyVAL.span)
		}
	;

OptSequenceOptionList:
	/* EMPTY */
	{

		$$ = []*ast.SequenceOption{}
		}
	| OptSequenceOptionList SequenceOption
		{
		$$ = append($1.([]*ast.SequenceOption), $2.(*ast.SequenceOption))
		}
	;

SequenceOption:
	asKeyword IntegerType OptNumericTypeOptionList
		{
		tp := applyNumericTypeOptions(newSyntaxType($2.(byte)), $3.([]*ast.TypeOpt)); tp.SetSpan(yyVAL.span)
		$$ = &ast.SequenceOption{Tp: ast.SequenceOptionAs, Type: tp}
		$$.(*ast.SequenceOption).SetSpan(yyVAL.span)
		}
	| incrementKeyword byKeyword SequenceSignedInt
		{
		option := makeSequenceOption(ast.SequenceOptionIncrement, $3)
		option.SetSpan(yyVAL.span)
		$$ = option
		}
	| incrementKeyword OptEq SequenceSignedInt
		{
		option := makeSequenceOption(ast.SequenceOptionIncrement, $3)
		option.SetSpan(yyVAL.span)
		$$ = option
		}
	| minvalueKeyword OptEq SequenceBoundValue
		{
		option := makeSequenceOption(ast.SequenceOptionMinValue, $3)
		option.SetSpan(yyVAL.span)
		$$ = option
		}
	| noKeyword minvalueKeyword
		{
		$$ = &ast.SequenceOption{Tp: ast.SequenceOptionNoMinValue}
		$$.(*ast.SequenceOption).SetSpan(yyVAL.span)
		}
	| nominvalueKeyword
		{
		$$ = &ast.SequenceOption{Tp: ast.SequenceOptionNoMinValue}
		$$.(*ast.SequenceOption).SetSpan(yyVAL.span)
		}
	| maxvalueKeyword OptEq SequenceBoundValue
		{
		option := makeSequenceOption(ast.SequenceOptionMaxValue, $3)
		option.SetSpan(yyVAL.span)
		$$ = option
		}
	| noKeyword maxvalueKeyword
		{
		$$ = &ast.SequenceOption{Tp: ast.SequenceOptionNoMaxValue}
		$$.(*ast.SequenceOption).SetSpan(yyVAL.span)
		}
	| nomaxvalueKeyword
		{
		$$ = &ast.SequenceOption{Tp: ast.SequenceOptionNoMaxValue}
		$$.(*ast.SequenceOption).SetSpan(yyVAL.span)
		}
	| startKeyword withKeyword SequenceStartValue
		{
		option := makeSequenceOption(ast.SequenceOptionStart, $3)
		option.SetSpan(yyVAL.span)
		$$ = option
		}
	| startKeyword OptEq SequenceStartValue
		{
		option := makeSequenceOption(ast.SequenceOptionStart, $3)
		option.SetSpan(yyVAL.span)
		$$ = option
		}
	| cacheKeyword OptEq SequenceSignedInt
		{
		option := makeSequenceOption(ast.SequenceOptionCache, $3)
		option.SetSpan(yyVAL.span)
		$$ = option
		}
	| nocacheKeyword
		{
		$$ = &ast.SequenceOption{Tp: ast.SequenceOptionNoCache}
		$$.(*ast.SequenceOption).SetSpan(yyVAL.span)
		}
	| cycleKeyword
		{
		$$ = &ast.SequenceOption{Tp: ast.SequenceOptionCycle}
		$$.(*ast.SequenceOption).SetSpan(yyVAL.span)
		}
	| noKeyword cycleKeyword
		{
		$$ = &ast.SequenceOption{Tp: ast.SequenceOptionNoCycle}
		$$.(*ast.SequenceOption).SetSpan(yyVAL.span)
		}
	| nocycleKeyword
		{
		$$ = &ast.SequenceOption{Tp: ast.SequenceOptionNoCycle}
		$$.(*ast.SequenceOption).SetSpan(yyVAL.span)
		}
	;

SequenceSignedInt:
	integerLiteralToken
		{ if !buildSequenceSignedLiteral(yylex, $1, false, yyS[yypt].span, &$$) { return 1 } }
	| '+' integerLiteralToken
		{ if !buildSequenceSignedLiteral(yylex, $2, false, loc.Span{Start: yyS[yypt-1].span.Start, End: yyS[yypt].span.End}, &$$) { return 1 } }
	| '-' integerLiteralToken
		{ if !buildSequenceSignedLiteral(yylex, $2, true, loc.Span{Start: yyS[yypt-1].span.Start, End: yyS[yypt].span.End}, &$$) { return 1 } }
	;

SequenceStartValue:
	integerLiteralToken
		{
		$$ = numericLiteral(yylex, $1, yyS[yypt].span)
		}
	| '+' integerLiteralToken
		{
		$$ = numericLiteral(yylex, $2, loc.Span{Start: yyS[yypt-1].span.Start, End: yyS[yypt].span.End})
		}
	| '-' integerLiteralToken
		{ if !buildSequenceSignedLiteral(yylex, $2, true, loc.Span{Start: yyS[yypt-1].span.Start, End: yyS[yypt].span.End}, &$$) { return 1 } }
	;

SequenceBoundValue:
	NumLiteral
		{
		$$ = $1.(ast.ExprNode)
		}
	| '+' NumLiteral
		{
		$$ = &ast.UnaryOperationExpr{BaseUnaryExpr: pkast.BaseUnaryExpr{Op: pkast.Operator(opcode.Plus), Expr: $2.(ast.ExprNode)}}
		$$.SetSpan(yyVAL.span)
		}
	| '-' NumLiteral
		{
		$$ = &ast.UnaryOperationExpr{BaseUnaryExpr: pkast.BaseUnaryExpr{Op: pkast.Operator(opcode.Minus), Expr: $2.(ast.ExprNode)}}
		$$.SetSpan(yyVAL.span)
		}
	;

OptIfExists:
	/* EMPTY */

	{
		$$ = false
		}
	| ifKeyword existsKeyword
		{
		$$ = true
		}
	;

OptIfNotExists:
	/* EMPTY */

	{
		$$ = false
		}
	| ifKeyword notKeyword existsKeyword
		{
		$$ = true
		}
	;

// "index name"
OptIndexOptions:
	/* EMPTY */

	{
		$$ = nil
		}
	| OptIndexOptions IndexOption
		{
		$$ = mergeIndexOptions($1, $2)
		}
	;

IndexOption:
	keyBlockSizeKeyword OptEq LengthNum
		{
		$$ = &ast.IndexOption{KeyBlockSize: $3.(uint64)}
		$$.(*ast.IndexOption).SetSpan(yyVAL.span)
		}
	| IndexType
		{
		$$ = &ast.IndexOption{Tp: $1.(model.IndexType)}
		$$.(*ast.IndexOption).SetSpan(yyVAL.span)
		}
	| typeKeyword btreeKeyword
		{
		$$ = &ast.IndexOption{Tp: model.IndexTypeBtree}
		$$.(*ast.IndexOption).SetSpan(yyVAL.span)
		}
	| typeKeyword hashKeyword
		{
		$$ = &ast.IndexOption{Tp: model.IndexTypeHash}
		$$.(*ast.IndexOption).SetSpan(yyVAL.span)
		}
	| typeKeyword rtreeKeyword
		{
		$$ = &ast.IndexOption{Tp: model.IndexTypeRtree}
		$$.(*ast.IndexOption).SetSpan(yyVAL.span)
		}
	| commentKeyword stringLiteralToken
		{
		$$ = &ast.IndexOption{Comment: $2}
		$$.(*ast.IndexOption).SetSpan(yyVAL.span)
		}
	;

IndexType:
	usingKeyword btreeKeyword
		{
		$$ = model.IndexTypeBtree
		}
	| usingKeyword hashKeyword
		{
		$$ = model.IndexTypeHash
		}
	| usingKeyword rtreeKeyword
		{
		$$ = model.IndexTypeRtree
		}
	;

OptIndexType:
	/* EMPTY */

	{
		$$ = nil
		}
	| IndexType
		{
		$$ = $1
		}
	;

OptCreateIndexType:
	/* EMPTY */

	{
		$$ = nil
		}
	| IndexType
		{
		$$ = $1
		}
	| typeKeyword btreeKeyword
		{
		$$ = model.IndexTypeBtree
		}
	| typeKeyword hashKeyword
		{
		$$ = model.IndexTypeHash
		}
	| typeKeyword rtreeKeyword
		{
		$$ = model.IndexTypeRtree
		}
	;

CastType:
	binaryKeyword OptFieldLen
		{
		typeName := ast.NewTypeName("BINARY")
		typeName.Modifiers = typeModifiers($2.(*pkast.BaseLiteralExpr))
		$$ = typeName
		}
	| charKeyword OptFieldLen OptCharacterTypeModifiers
		{
		typ := ast.NewTypeName("CHAR")
		typ.Modifiers = typeModifiers($2.(*pkast.BaseLiteralExpr))
		typ.Charset = $3.(*ast.OptBinary).Charset; typ.Binary = $3.(*ast.OptBinary).IsBinary; $$ = typ
		}
	| varcharKeyword FieldLen OptCharacterTypeModifiers
		{
		typ := ast.NewTypeName("VARCHAR")
		typ.Modifiers = typeModifiers($2.(*pkast.BaseLiteralExpr))
		typ.Charset = $3.(*ast.OptBinary).Charset; typ.Binary = $3.(*ast.OptBinary).IsBinary; $$ = typ
		}
	| dateKeyword
		{
		$$ = ast.NewTypeName("DATE")
		}
	| CastDatetimeType
	| decimalKeyword OptNumericPrecision
		{
		typeName := ast.NewTypeName("DECIMAL")
		typeName.Modifiers = typeModifiers($2.([]*pkast.BaseLiteralExpr)...)
		$$ = typeName
		}
	| FloatingPointType OptNumericPrecision
		{
		typeName := newSyntaxType($1.(byte))
		typeName.Modifiers = typeModifiers($2.([]*pkast.BaseLiteralExpr)...)
		$$ = typeName
		}
	| timeKeyword OptCastPrecision
		{
		$$ = temporalCastType(mysql.TypeDuration, $2.(*pkast.BaseLiteralExpr))
		}
	| intervalKeyword daySecondKeyword OptCastPrecision
		{
		typeName := ast.NewTypeName("INTERVAL DAY_SECOND")
		typeName.Modifiers = typeModifiers($3.(*pkast.BaseLiteralExpr))
		$$ = typeName
		}
	| intKeyword
		{
		$$ = ast.NewTypeName("INT")
		}
	| integerKeyword
		{
		$$ = ast.NewTypeName("INTEGER")
		}
	| signedKeyword OptIntegerKeyword
		{
		$$ = ast.NewTypeName("SIGNED")
		}
	| unsignedKeyword OptIntegerKeyword
		{
		$$ = ast.NewTypeName("UNSIGNED")
		}
	| jsonKeyword
		{
		$$ = ast.NewTypeName("JSON")
		}
	| yearKeyword
		{
		$$ = ast.NewTypeName("YEAR")
		}
	;

CastDatetimeType:
	datetimeKeyword OptCastPrecision
		{
		$$ = temporalCastType(mysql.TypeDatetime, $2.(*pkast.BaseLiteralExpr))
		}
	;

OptCastPrecision:
	/* EMPTY */
	%prec emptyPrecedence
		{
		$$ = (*pkast.BaseLiteralExpr)(nil)
		}
	| '(' LengthNum ')'
		{
		$$ = typeLiteral(yylex, pkast.LiteralInteger, fmt.Sprintf("%d", $2.(uint64)), yyS[yypt-1].span)
		}
	;

CastTimeZone:
	atKeyword localKeyword
		{

		castTimeZone := &ast.CastTimeZone{}
		castTimeZone.Local = true
		$$ = castTimeZone
		}
	| atKeyword timeKeyword zoneKeyword stringLiteralToken
		{

		castTimeZone := &ast.CastTimeZone{}
		castTimeZone.Expr = stringLiteral(yylex, $4, yyS[yypt].span)
		$$ = castTimeZone
		}
	| atKeyword timeKeyword zoneKeyword intervalKeyword stringLiteralToken
		{
		$$ = &ast.CastTimeZone{Expr: stringLiteral(yylex, $5, yyS[yypt].span), Interval: true}
		}
	;

// Type names
// Type Begin
Type:
	NumericType
		{
		$$ = syntaxTypeNode(yylex, $1.(*ast.TypeName), yyS[yypt].span)
		}
	| StringType
		{
		$$ = syntaxTypeNode(yylex, $1.(*ast.TypeName), yyS[yypt].span)
		}
	| DateAndTimeType
		{
		$$ = syntaxTypeNode(yylex, $1.(*ast.TypeName), yyS[yypt].span)
		}
	| SpatialType
		{
		$$ = syntaxTypeNode(yylex, $1.(*ast.TypeName), yyS[yypt].span)
		}
	;

SpatialType:
	geometryKeyword
		{
		$$ = ast.NewTypeName("GEOMETRY")
		}
	| pointKeyword
		{
		$$ = ast.NewTypeName("POINT")
		}
	| linestringKeyword
		{
		$$ = ast.NewTypeName("LINESTRING")
		}
	| polygonKeyword
		{
		$$ = ast.NewTypeName("POLYGON")
		}
	| multipointKeyword
		{
		$$ = ast.NewTypeName("MULTIPOINT")
		}
	| multilinestringKeyword
		{
		$$ = ast.NewTypeName("MULTILINESTRING")
		}
	| multipolygonKeyword
		{
		$$ = ast.NewTypeName("MULTIPOLYGON")
		}
	| geometrycollectionKeyword
		{
		$$ = ast.NewTypeName("GEOMETRYCOLLECTION")
		}
	;

NumericType:
	IntegerType OptFieldLen OptNumericTypeOptionList
		{
		typeName := newSyntaxType($1.(byte))
		typeName.Modifiers = typeModifiers($2.(*pkast.BaseLiteralExpr))
		$$ = applyNumericTypeOptions(typeName, $3.([]*ast.TypeOpt))
		}
	| BooleanType OptNumericTypeOptionList
		{
		typeName := ast.NewTypeName("BOOL")
		$$ = applyNumericTypeOptions(typeName, $2.([]*ast.TypeOpt))
		}
	| FixedPointType OptNumericPrecision OptNumericTypeOptionList
		{
		typeName := newSyntaxType($1.(byte))
		typeName.Modifiers = typeModifiers($2.([]*pkast.BaseLiteralExpr)...)
		$$ = applyNumericTypeOptions(typeName, $3.([]*ast.TypeOpt))
		}
	| FloatingPointType OptNumericPrecision OptNumericTypeOptionList
		{
		typeName := newSyntaxType($1.(byte))
		typeName.Modifiers = typeModifiers($2.([]*pkast.BaseLiteralExpr)...)
		$$ = applyNumericTypeOptions(typeName, $3.([]*ast.TypeOpt))
		}
	| BitValueType OptFieldLen
		{
		core := normalizeBitTypeLength(yylex, $2.(*pkast.BaseLiteralExpr))
		$$ = newSyntaxType($1.(byte))
		$$.(*ast.TypeName).Modifiers = typeModifiers(core)
		}
	;

IntegerType:
	tinyintKeyword
		{
		$$ = mysql.TypeTiny
		}
	| smallintKeyword
		{
		$$ = mysql.TypeShort
		}
	| mediumintKeyword
		{
		$$ = mysql.TypeInt24
		}
	| intKeyword
		{
		$$ = mysql.TypeLong
		}
	| int1Keyword
		{
		$$ = mysql.TypeTiny
		}
	| int2Keyword
		{
		$$ = mysql.TypeShort
		}
	| int3Keyword
		{
		$$ = mysql.TypeInt24
		}
	| int4Keyword
		{
		$$ = mysql.TypeLong
		}
	| int8Keyword
		{
		$$ = mysql.TypeLonglong
		}
	| integerKeyword
		{
		$$ = mysql.TypeLong
		}
	| bigintKeyword
		{
		$$ = mysql.TypeLonglong
		}
	| longKeyword
		{
		// MariaDB accepts bare LONG as a column type (BIGINT).
		$$ = mysql.TypeLonglong
		}
	;

BooleanType:
	boolKeyword
		{
		$$ = mysql.TypeTiny
		}
	| booleanKeyword
		{
		$$ = mysql.TypeTiny
		}
	;

OptIntegerKeyword:
	/* EMPTY */
	{

		}
	| integerKeyword
	| intKeyword
	;

FixedPointType:
	decimalKeyword
		{
		$$ = mysql.TypeNewDecimal
		}
	| numericKeyword
		{
		$$ = mysql.TypeNewDecimal
		}
	;

FloatingPointType:
	floatKeyword
		{
		$$ = mysql.TypeFloat
		}
	| realKeyword
		{
		$$ = realTypeCode(yylex)
		}
	| doubleKeyword
		{
		$$ = mysql.TypeDouble
		}
	| doubleKeyword precisionKeyword
		{
		$$ = mysql.TypeDouble
		}
	;

BitValueType:
	bitKeyword
		{
		$$ = mysql.TypeBit
		}
	;

StringType:
	charKeyword FieldLen OptCharacterTypeModifiers
		{
		typ := ast.NewTypeName("CHAR")
		typ.Modifiers = typeModifiers($2.(*pkast.BaseLiteralExpr))
		typ.Charset = $3.(*ast.OptBinary).Charset; typ.Binary = $3.(*ast.OptBinary).IsBinary; $$ = typ
		}
	| charKeyword OptCharacterTypeModifiers
		{
		typ := ast.NewTypeName("CHAR")
		typ.Charset = $2.(*ast.OptBinary).Charset
		typ.Binary = $2.(*ast.OptBinary).IsBinary; $$ = typ
		}
	| Varchar FieldLen OptCharacterTypeModifiers
		{
		typ := ast.NewTypeName("VARCHAR")
		typ.Modifiers = typeModifiers($2.(*pkast.BaseLiteralExpr))
		typ.Charset = $3.(*ast.OptBinary).Charset; typ.Binary = $3.(*ast.OptBinary).IsBinary; $$ = typ
		}
	| binaryKeyword OptFieldLen
		{
		typeName := ast.NewTypeName("BINARY")
		typeName.Modifiers = typeModifiers($2.(*pkast.BaseLiteralExpr))
		$$ = typeName
		}
	| varbinaryKeyword FieldLen
		{
		typeName := ast.NewTypeName("VARBINARY")
		typeName.Modifiers = typeModifiers($2.(*pkast.BaseLiteralExpr))
		$$ = typeName
		}
	| BlobType
		{
		$$ = $1.(*ast.TypeName)
		}
	| TextType OptCharacterTypeModifiers
		{
		typ := $1.(*ast.TypeName)
		typ.Charset = $2.(*ast.OptBinary).Charset
		typ.Binary = $2.(*ast.OptBinary).IsBinary; $$ = typ
		}
	| enumKeyword '(' StringList ')' OptTypeCharsetClause
		{
		$$ = ast.NewTypeName("ENUM")
		$$.(*ast.TypeName).Modifiers = typeModifiers($3.([]*pkast.BaseLiteralExpr)...)
		$$.(*ast.TypeName).Charset = syntaxIdentFromParts(yylex, $5, yyS[yypt].nameSpan)
		}
	| setKeyword '(' StringList ')' OptTypeCharsetClause
		{
		$$ = ast.NewTypeName("SET")
		$$.(*ast.TypeName).Modifiers = typeModifiers($3.([]*pkast.BaseLiteralExpr)...)
		$$.(*ast.TypeName).Charset = syntaxIdentFromParts(yylex, $5, yyS[yypt].nameSpan)
		}
	| jsonKeyword
		{
		$$ = ast.NewTypeName("JSON")
		}
	| uuidKeyword
		{
		$$ = ast.NewTypeName("UUID")
		}
	| inet4Keyword
		{
		$$ = ast.NewTypeName("INET4")
		}
	| inet6Keyword
		{
		$$ = ast.NewTypeName("INET6")
		}
	;

Varchar:
	varcharKeyword
	;

BlobType:
	tinyblobKeyword
		{
		$$ = ast.NewTypeName("TINYBLOB")
		}
	| blobKeyword OptFieldLen
		{
		typeName := ast.NewTypeName("BLOB")
		typeName.Modifiers = typeModifiers($2.(*pkast.BaseLiteralExpr))
		$$ = typeName
		}
	| mediumblobKeyword
		{
		$$ = ast.NewTypeName("MEDIUMBLOB")
		}
	| longblobKeyword
		{
		$$ = ast.NewTypeName("LONGBLOB")
		}
	;

TextType:
	tinytextKeyword
		{
		$$ = ast.NewTypeName("TINYTEXT")
		}
	| textKeyword OptFieldLen
		{
		typeName := ast.NewTypeName("TEXT")
		typeName.Modifiers = typeModifiers($2.(*pkast.BaseLiteralExpr))
		$$ = typeName
		}
	| mediumtextKeyword
		{
		$$ = ast.NewTypeName("MEDIUMTEXT")
		}
	| longtextKeyword
		{
		$$ = ast.NewTypeName("LONGTEXT")
		}
	| longKeyword varcharKeyword
		{
		$$ = ast.NewTypeName("MEDIUMTEXT")
		}
	| longKeyword byteKeyword
		{
		$$ = ast.NewTypeName("LONGTEXT")
		}
	;

DateAndTimeType:
	dateKeyword
		{
		$$ = ast.NewTypeName("DATE")
		}
	| datetimeKeyword OptFieldLen
		{
		typeName := ast.NewTypeName("DATETIME")
		typeName.Modifiers = typeModifiers($2.(*pkast.BaseLiteralExpr))
		$$ = typeName
		}
	| timestampKeyword OptFieldLen
		{
		typeName := ast.NewTypeName("TIMESTAMP")
		typeName.Modifiers = typeModifiers($2.(*pkast.BaseLiteralExpr))
		$$ = typeName
		}
	| timeKeyword OptFieldLen
		{
		typeName := ast.NewTypeName("TIME")
		typeName.Modifiers = typeModifiers($2.(*pkast.BaseLiteralExpr))
		$$ = typeName
		}
	| yearKeyword OptYearLen OptNumericTypeOptionList
		{
		typeName := ast.NewTypeName("YEAR")
		typeName.Modifiers = typeModifiers($2.(*pkast.BaseLiteralExpr))
		$$ = typeName
		}
	;

FieldLen:
	'(' LengthNum ')'
		{ if !buildFieldLength(yylex, $2, yyS[yypt-1].span, &$$) { return 1 } }
	;

OptFieldLen:
	/* EMPTY */
	%prec emptyPrecedence
		{
		$$ = (*pkast.BaseLiteralExpr)(nil)
		}
	| FieldLen
		{
		$$ = $1.(*pkast.BaseLiteralExpr)
		}
	;

/* YEAR display width tolerating overflowed numeric literals: the lexer falls
   back to a decimal literal for 20+ digit numbers, and MariaDB accepts such
   YEAR(n) forms at parse time. */
OptYearLen:
	/* EMPTY */
	%prec emptyPrecedence
		{
		$$ = (*pkast.BaseLiteralExpr)(nil)
		}
	| FieldLen
		{
		$$ = $1.(*pkast.BaseLiteralExpr)
		}
	| '(' decimalLiteralToken ')'
		{
		$$ = (*pkast.BaseLiteralExpr)(nil)
		}
	;

NumericTypeOption:
	unsignedKeyword
		{

		typeOpt := &ast.TypeOpt{}
		typeOpt.IsUnsigned = true
		$$ = typeOpt
		}
	| signedKeyword
		{

		typeOpt := &ast.TypeOpt{}
		typeOpt.IsUnsigned = false
		$$ = typeOpt
		}
	| zerofillKeyword
		{
		$$ = &ast.TypeOpt{IsZerofill: true, IsUnsigned: true}
		}
	;

OptNumericTypeOptionList:
	/* EMPTY */

	{
		$$ = []*ast.TypeOpt{}
		}
	| OptNumericTypeOptionList NumericTypeOption
		{
		options := $1.([]*ast.TypeOpt)
		option := $2.(*ast.TypeOpt)
		invalid := !option.IsUnsigned && !option.IsZerofill && len(options) > 0
		for _, previous := range options {
			if previous.IsZerofill && option.IsZerofill ||
				previous.IsUnsigned && !previous.IsZerofill && option.IsUnsigned && !option.IsZerofill ||
				!previous.IsUnsigned && !previous.IsZerofill {
				invalid = true
			}
		}
		if invalid {
			yylex.Error("invalid numeric type modifier combination")
			return 1
		}
		$$ = append(options, option)
		}
	;

OptNumericPrecision:
	/* EMPTY */
	%prec emptyPrecedence
		{
		$$ = []*pkast.BaseLiteralExpr(nil)
		}
	| FieldLen
		{
		$$ = []*pkast.BaseLiteralExpr{$1.(*pkast.BaseLiteralExpr)}
		}
	| Precision
		{
		$$ = $1.([]*pkast.BaseLiteralExpr)
		}
	;

Precision:
	'(' LengthNum ',' LengthNum ')'
		{ if !buildNumericPrecision(yylex, $2, $4, yyS[yypt-3].span, yyS[yypt-1].span, &$$) { return 1 } }
	;

OptBinaryModifier:
	/* EMPTY */

	{
		$$ = false
		}
	| binaryKeyword
		{
		$$ = true
		}
	;

RowFormat:
	rowFormatKeyword OptEq defaultKeyword
		{
		$$ = ast.RowFormatDefault
		}
	| rowFormatKeyword OptEq dynamicKeyword
		{
		$$ = ast.RowFormatDynamic
		}
	| rowFormatKeyword OptEq fixedKeyword
		{
		$$ = ast.RowFormatFixed
		}
	| rowFormatKeyword OptEq compressedKeyword
		{
		$$ = ast.RowFormatCompressed
		}
	| rowFormatKeyword OptEq redundantKeyword
		{
		$$ = ast.RowFormatRedundant
		}
	| rowFormatKeyword OptEq compactKeyword
		{
		$$ = ast.RowFormatCompact
		}
	| rowFormatKeyword OptEq tokudbDefaultKeyword
		{
		$$ = ast.TokuDBRowFormatDefault
		}
	| rowFormatKeyword OptEq tokudbFastKeyword
		{
		$$ = ast.TokuDBRowFormatFast
		}
	| rowFormatKeyword OptEq tokudbSmallKeyword
		{
		$$ = ast.TokuDBRowFormatSmall
		}
	| rowFormatKeyword OptEq tokudbZlibKeyword
		{
		$$ = ast.TokuDBRowFormatZlib
		}
	| rowFormatKeyword OptEq tokudbQuicklzKeyword
		{
		$$ = ast.TokuDBRowFormatQuickLZ
		}
	| rowFormatKeyword OptEq tokudbLzmaKeyword
		{
		$$ = ast.TokuDBRowFormatLzma
		}
	| rowFormatKeyword OptEq tokudbSnappyKeyword
		{
		$$ = ast.TokuDBRowFormatSnappy
		}
	| rowFormatKeyword OptEq tokudbUncompressedKeyword
		{
		$$ = ast.TokuDBRowFormatUncompressed
		}
	;

OptSpStmt:
	/* EMPTY */
	{

		$$ = (ast.StmtNode)(nil)
		}
	| SpStmt
		{
		$$ = $1
		}
	;

SpStmt:
	SpBeginStmt
	| SpIfStmt
	| SpCaseStmt
	| SpWhileStmt
	| SpRepeatStmt
	| SpLoopStmt
	| SpForStmt
	| SpLeaveStmt
	| SpIterateStmt
	| SpDeclareStmt
	| SpOpenStmt
	| SpCloseStmt
	| SpFetchStmt
	| SpSignalStmt
	| SpResignalStmt
	| SpStartTransactionStmt
	| AlterTableStmt
	| AlterDatabaseStmt
	| AlterUserStmt
	| AlterFunctionStmt
	| AlterProcedureStmt
	| AlterEventStmt
	| AlterViewStmt
	| AnalyzeTableStmt
	| BinlogStmt
	| CommitStmt
	| CallStmt
	| DeallocateStmt
	| DeleteStmt
	| ExecuteStmt
	| ExplainStmt
	| CreateDatabaseStmt
	| CreateIndexStmt
	| CreateTableStmt
	| CreateFunctionStmt
	| CreateProcedureStmt
	| CreateTriggerStmt
	| CreateEventStmt
	| CreateViewStmt
	| CreateUserStmt
	| CreateRoleStmt
	| DoStmt
	| DropDatabaseStmt
	| DropIndexStmt
	| DropTableStmt
	| DropViewStmt
	| DropFunctionStmt
	| DropProcedureStmt
	| DropTriggerStmt
	| DropEventStmt
	| DropUserStmt
	| DropRoleStmt
	| FlushStmt
	| GrantStmt
	| GrantRoleStmt
	| InsertStmt
	| KillStmt
	| LoadDataStmt
	| ChangeMasterStmt
	| ReplicaControlStmt
	| ResetStmt
	| ShutdownStmt
	| HandlerStmt
	| CacheIndexStmt
	| LoadIndexStmt
	| LoadXMLStmt
	| RenameUserStmt
	| ImportTableStmt
	| InstallPluginStmt
	| UninstallPluginStmt
	| InstallComponentStmt
	| UninstallComponentStmt
	| CloneStmt
	| GetDiagnosticsStmt
	| PrepareStmt
	| RollbackStmt
	| SavepointStmt
	| ReleaseSavepointStmt
	| ValuesStmt
	| ValuesSetOpStmt
	| TableStmt
	| WithSelectStmt
	| WithUpdateStmt
	| WithDeleteStmt
	| CreateSequenceStmt
	| DropSequenceStmt
	| XAStmt
	| RenameTableStmt
	| ReplaceStmt
	| RevokeStmt
	| RevokeRoleStmt
	| SelectStmt
	| SetOpStmt
	| SetStmt
	| SetStatementStmt
	| SetRoleStmt
	| SetDefaultRoleStmt
	| ShowStmt
	| TruncateTableStmt
	| UpdateStmt
	| UseStmt
	| UnlockTablesStmt
	| LockTablesStmt
	| ReturnStmt
	| PurgeStmt
	;

OptSpStmtList:
	/* EMPTY */
	{

		$$ = []ast.StmtNode{}
		}
	| SpStmtList
		{
		$$ = $1
		}
	;

SpStmtList:
	SpStmt ';'
		{
		$$ = []ast.StmtNode{$1.(ast.StmtNode)}
		}
	| SpStmtList SpStmt ';'
		{
		$$ = append($1.([]ast.StmtNode), $2.(ast.StmtNode))
		}
	;

OptSpLabelPrefix:
	/* EMPTY */
	{

		$$, yyVAL.nameSpan = "", loc.InvalidSpan()
		}
	| SpLabelName ':'
		{
		$$, yyVAL.nameSpan = $1, yyS[yypt-1].nameSpan
		}
	;

OptSpLabelSuffix:
	/* EMPTY */
	{

		$$, yyVAL.nameSpan = "", loc.InvalidSpan()
		}
	| SpLabelName
		{
		$$, yyVAL.nameSpan = $1, yyS[yypt].nameSpan
		}
	;

OptSpAtomic:
	/* EMPTY */
	{

		$$ = false
		}
	| notKeyword atomicKeyword
		{
		$$ = true
		}
	;

SpBeginStmt:
	OptSpLabelPrefix beginKeyword OptSpAtomic OptSpStmtList endKeyword OptSpLabelSuffix
		{ if !buildLabelledBlock(yylex, $6, $1, $3, $4, yyS[yypt].nameSpan, yyS[yypt-5].nameSpan, yyVAL.span, &$$) { return 1 } }
	;

SpIfStmt:
	ifKeyword Expr thenKeyword OptSpStmtList OptSpElseIfClauseList OptSpElse endKeyword ifKeyword
		{
		conditions := make([]*ast.IfClause, 0, 1+len($5.([]*ast.IfClause)))
$$ = &ast.IfStmt{Conditions: prependSpIfClause(conditions, &ast.IfClause{Condition: $2.(ast.ExprNode), List: $4.([]ast.StmtNode)}, loc.Cover(yyS[yypt-7].span, loc.Cover(yyS[yypt-5].span, yyS[yypt-4].span)), $5), ElseList: $6.([]ast.StmtNode)}
$$.SetSpan(yyVAL.span)
		}
	;

OptSpElseIfClauseList:
	/* EMPTY */
	{

		$$ = []*ast.IfClause(nil)
		}
	| OptSpElseIfClauseList elseifKeyword Expr thenKeyword OptSpStmtList
		{
		clause := &ast.IfClause{Condition: $3.(ast.ExprNode), List: $5.([]ast.StmtNode), ElseIf: true}
clause.SetSpan(loc.Cover(yyS[yypt-3].span, loc.Cover(yyS[yypt-1].span, yyS[yypt].span)))
$$ = append($1.([]*ast.IfClause), clause)
		}
	;

OptSpElse:
	/* EMPTY */
	{

		$$ = []ast.StmtNode(nil)
		}
	| elseKeyword OptSpStmtList
		{
		$$ = $2
		}
	;

SpCaseStmt:
	caseKeyword OptExpr SpWhenClauseList OptSpCaseElse endKeyword caseKeyword
		{
		stmt := &ast.CaseStmt{Whens: $3.([]*ast.CaseWhenClause), ElseList: $4.([]ast.StmtNode)}
$$ = finishSpCaseValue(stmt, $2, yyVAL.span)
		}
	;

SpWhenClauseList:
	SpWhenClause
		{
		$$ = []*ast.CaseWhenClause{$1.(*ast.CaseWhenClause)}
		}
	| SpWhenClauseList SpWhenClause
		{
		$$ = append($1.([]*ast.CaseWhenClause), $2.(*ast.CaseWhenClause))
		}
	;

SpWhenClause:
	whenKeyword Expr thenKeyword OptSpStmtList
		{
		$$ = &ast.CaseWhenClause{Expr: $2.(ast.ExprNode), List: $4.([]ast.StmtNode)}
$$.(*ast.CaseWhenClause).SetSpan(yyVAL.span)
		}
	;

OptSpCaseElse:
	/* EMPTY */
	{

		$$ = []ast.StmtNode(nil)
		}
	| elseKeyword OptSpStmtList
		{
		$$ = $2
		}
	;

SpWhileStmt:
	OptSpLabelPrefix whileKeyword Expr doKeyword OptSpStmtList endKeyword whileKeyword OptSpLabelSuffix
		{ if !buildLabelledWhile(yylex, $8, $1, $3, $5, yyS[yypt].nameSpan, yyS[yypt-7].nameSpan, yyVAL.span, &$$) { return 1 } }
	;

SpRepeatStmt:
	OptSpLabelPrefix repeatKeyword OptSpStmtList untilKeyword Expr endKeyword repeatKeyword OptSpLabelSuffix
		{ if !buildLabelledRepeat(yylex, $8, $1, $5, $3, yyS[yypt].nameSpan, yyS[yypt-7].nameSpan, yyVAL.span, &$$) { return 1 } }
	;

SpLoopStmt:
	OptSpLabelPrefix loopKeyword OptSpStmtList endKeyword loopKeyword OptSpLabelSuffix
		{ if !buildLabelledLoop(yylex, $6, $1, $3, yyS[yypt].nameSpan, yyS[yypt-5].nameSpan, yyVAL.span, &$$) { return 1 } }
	;

SpForStmt:
	OptSpLabelPrefix SpForBody OptSpLabelSuffix
		{ if !buildLabelledFor(yylex, $3, $1, $2, yyS[yypt].nameSpan, yyS[yypt-2].nameSpan, yyVAL.span, &$$) { return 1 } }
	;

TopLevelForStmt:
	SpForBody
	;

SpForBody:
	forKeyword identifierToken inKeyword Expr rangeDotsToken Expr doKeyword OptSpStmtList endKeyword forKeyword
		{
		$$ = &ast.ForStmt{Variable: syntaxIdent(yylex, $2, yyS[yypt-8].span), LowerBound: $4, UpperBound: $6, List: $8.([]ast.StmtNode)}
$$.SetSpan(yyVAL.span)
		}
	| forKeyword identifierToken inKeyword '(' SelectStmt ')' doKeyword OptSpStmtList endKeyword forKeyword
		{
		$$ = &ast.ForStmt{Variable: syntaxIdent(yylex, $2, yyS[yypt-8].span), Query: $5.(ast.QueryNode), List: $8.([]ast.StmtNode)}
$$.SetSpan(yyVAL.span)
		}
	;

SpLeaveStmt:
	leaveKeyword SpLabelName
		{
		$$ = &ast.LeaveStmt{Label: syntaxIdentFromParts(yylex, $2, yyS[yypt].nameSpan)}
$$.SetSpan(yyVAL.span)
		}
	;

SpIterateStmt:
	iterateKeyword SpLabelName
		{
		$$ = &ast.IterateStmt{Label: syntaxIdentFromParts(yylex, $2, yyS[yypt].nameSpan)}
$$.SetSpan(yyVAL.span)
		}
	;

SpOpenStmt:
	openKeyword identifierToken
		{
		$$ = &ast.OpenStmt{Name: syntaxIdent(yylex, $2, yyS[yypt].span)}
$$.SetSpan(yyVAL.span)
		}
	;

SpCloseStmt:
	closeKeyword identifierToken
		{
		$$ = &ast.CloseStmt{Name: syntaxIdent(yylex, $2, yyS[yypt].span)}
$$.SetSpan(yyVAL.span)
		}
	;

SpFetchStmt:
	fetchKeyword Identifier intoKeyword SpLocalNameList
		{
		targets := $4.([]*ast.VariableTarget)
$$ = &ast.FetchStmt{Name: syntaxIdent(yylex, $2, yyS[yypt-2].span), Targets: targets}
$$.SetSpan(yyVAL.span)
		}
	| fetchKeyword fromKeyword Identifier intoKeyword SpLocalNameList
		{
		targets := $5.([]*ast.VariableTarget)
$$ = &ast.FetchStmt{Name: syntaxIdent(yylex, $3, yyS[yypt-2].span), HasFrom: true, Targets: targets}
$$.SetSpan(yyVAL.span)
		}
	| fetchKeyword nextKeyword fromKeyword Identifier intoKeyword SpLocalNameList
		{
		targets := $6.([]*ast.VariableTarget)
$$ = &ast.FetchStmt{Name: syntaxIdent(yylex, $4, yyS[yypt-2].span), HasNext: true, HasFrom: true, Targets: targets}
$$.SetSpan(yyVAL.span)
		}
	;

SpNameList:
	SpName
		{
		$$ = []*ast.VariableTarget{$1.(*ast.VariableTarget)}
		}
	| SpNameList ',' SpName
		{
		$$ = append($1.([]*ast.VariableTarget), $3.(*ast.VariableTarget))
		}
	;

SpName:
	SpLocalName
	| singleAtIdentifierToken
		{
		$$ = syntaxAtVariableTarget(yylex, $1, yyS[yypt].span)
		}
	;

SpLocalName:
	Identifier
		{
		$$ = syntaxSpLocalTarget(yylex, $1, yyS[yypt].span)
		}
	| Identifier '.' Identifier
		{
		target := &ast.VariableTarget{Name: syntaxName(syntaxIdent(yylex, $1, yyS[yypt-2].span), syntaxIdent(yylex, $3, yyS[yypt].span)), Kind: ast.VariableTargetRowField}
target.SetSpan(yyVAL.span)
$$ = target
		}
	;

SpLocalNameList:
	Identifier
		{
		$$ = []*ast.VariableTarget{syntaxSpLocalTarget(yylex, $1, yyS[yypt].span)}
		}
	| SpLocalNameList ',' Identifier
		{
		names := $1.([]*ast.VariableTarget)
$$ = append(names, syntaxSpLocalTarget(yylex, $3, yyS[yypt].span))
		}
	;

SpDeclareStmt:
	declareKeyword SpVarNameList Type OptSpDeclareDefault
		{
		stmt := &ast.DeclareStmt{Names: $2.([]lex.Ident), Type: $3.(*ast.TypeName)}
$$ = finishSpDeclareDefault(stmt, $4, yyVAL.span)
		}
	| declareKeyword SpVarNameList SpRowType OptSpDeclareDefault
		{
		stmt := &ast.DeclareStmt{Names: $2.([]lex.Ident), RowType: $3.([]*ast.ColumnDef)}
$$ = finishSpDeclareDefault(stmt, $4, yyVAL.span)
		}
	| declareKeyword SpVarNameList typeKeyword ofKeyword ColumnName OptSpDeclareDefault
		{
		stmt := &ast.DeclareStmt{Names: $2.([]lex.Ident), TypeRef: namePointer(syntaxName($5.([]lex.Ident)...))}
$$ = finishSpDeclareDefault(stmt, $6, yyVAL.span)
		}
	| declareKeyword SpVarNameList rowKeyword typeKeyword ofKeyword ColumnName OptSpDeclareDefault
		{
		stmt := &ast.DeclareStmt{Names: $2.([]lex.Ident), TypeRef: namePointer(syntaxName($6.([]lex.Ident)...)), RowTypeRef: true}
$$ = finishSpDeclareDefault(stmt, $7, yyVAL.span)
		}
	| declareKeyword identifierToken conditionKeyword forKeyword SpConditionValue
		{
		$$ = &ast.DeclareConditionStmt{Name: syntaxIdent(yylex, $2, yyS[yypt-3].span), Condition: $5.(*ast.HandlerCondition)}
$$.SetSpan(yyVAL.span)
		}
	| declareKeyword identifierToken cursorKeyword forKeyword SelectStmt
		{
		$$ = &ast.DeclareCursorStmt{Name: syntaxIdent(yylex, $2, yyS[yypt-3].span), Select: $5.(ast.QueryNode)}
$$.SetSpan(yyVAL.span)
		}
	| declareKeyword identifierToken cursorKeyword forKeyword ProcedureAnalyseStmt
		{
		$$ = &ast.DeclareCursorStmt{Name: syntaxIdent(yylex, $2, yyS[yypt-3].span), Select: $5.(ast.QueryNode)}
$$.SetSpan(yyVAL.span)
		}
	| declareKeyword SpHandlerAction handlerKeyword forKeyword SpConditionValueList SpStmt
		{
		$$ = &ast.DeclareHandlerStmt{Action: $2.(ast.HandlerType), Conditions: $5.([]*ast.HandlerCondition), Stmt: $6.(ast.StmtNode)}
$$.SetSpan(yyVAL.span)
		}
	;

SpRowType:
	rowKeyword '(' SpRowFieldList ')'
		{
		$$ = $3
		}
	;

SpRowFieldList:
	SpRowField
		{
		$$ = []*ast.ColumnDef{$1.(*ast.ColumnDef)}
		}
	| SpRowFieldList ',' SpRowField
		{
		$$ = append($1.([]*ast.ColumnDef), $3.(*ast.ColumnDef))
		}
	;

SpRowField:
	Identifier Type
		{
		column := &ast.ColumnDef{BaseColumnDef: pkast.BaseColumnDef{Name: syntaxName(syntaxIdent(yylex, $1, yyS[yypt-1].span)), Type: $2.(*ast.TypeName)}}
column.SetSpan(yyVAL.span)
$$ = column
		}
	;

OptSpDeclareDefault:
	/* EMPTY */
	{

		$$ = (ast.ExprNode)(nil)
		}
	| defaultKeyword Expr
		{
		$$ = $2
		}
	;

SpHandlerAction:
	continueKeyword
		{
		$$ = ast.HandlerContinue
		}
	| exitKeyword
		{
		$$ = ast.HandlerExit
		}
	| undoKeyword
		{
		$$ = ast.HandlerUndo
		}
	;

SpConditionValueList:
	SpConditionValue
		{
		$$ = []*ast.HandlerCondition{$1.(*ast.HandlerCondition)}
		}
	| SpConditionValueList ',' SpConditionValue
		{
		$$ = append($1.([]*ast.HandlerCondition), $3.(*ast.HandlerCondition))
		}
	;

SpConditionValue:
	sqlStateKeyword valueKeyword stringLiteralToken
		{
		$$ = &ast.HandlerCondition{Type: ast.HandlerConditionSQLState, SQLState: $3}
		}
	| sqlStateKeyword stringLiteralToken
		{
		$$ = &ast.HandlerCondition{Type: ast.HandlerConditionSQLState, SQLState: $2}
		}
	| integerLiteralToken
		{
		$$ = ast.NewErrnoHandlerCondition($1)
		}
	| identifierToken
		{
		$$ = &ast.HandlerCondition{Type: ast.HandlerConditionName, Value: syntaxIdent(yylex, $1, yyS[yypt].span)}
		}
	| sqlwarningKeyword
		{

		handlerCondition := &ast.HandlerCondition{}
		handlerCondition.Type = ast.HandlerConditionSQLWarning
		$$ = handlerCondition
		}
	| notKeyword foundKeyword
		{

		handlerCondition := &ast.HandlerCondition{}
		handlerCondition.Type = ast.HandlerConditionNotFound
		$$ = handlerCondition
		}
	| sqlexceptionKeyword
		{

		handlerCondition := &ast.HandlerCondition{}
		handlerCondition.Type = ast.HandlerConditionSQLException
		$$ = handlerCondition
		}
	;

OptSpConditionValue:
	/* EMPTY */
	{

		$$ = (*ast.HandlerCondition)(nil)
		}
	| SpConditionValue
		{
		$$ = $1
		}
	;

OptSpSignalInfoItemList:
	/* EMPTY */
	{

		$$ = []*ast.SignalInfoItem(nil)
		}
	| setKeyword SpSignalInfoItemList
		{
		$$ = $2
		}
	;

SpSignalInfoItemList:
	SpSignalInfoItem
		{
		$$ = []*ast.SignalInfoItem{$1.(*ast.SignalInfoItem)}
		}
	| SpSignalInfoItemList ',' SpSignalInfoItem
		{
		$$ = append($1.([]*ast.SignalInfoItem), $3.(*ast.SignalInfoItem))
		}
	;

SpSignalInfoItem:
	identifierToken equalToken Expr
		{
		$$ = &ast.SignalInfoItem{Name: syntaxIdent(yylex, $1, yyS[yypt-2].span), Value: $3.(ast.ExprNode)}
		}
	;

SpSignalStmt:
	signalKeyword SpConditionValue OptSpSignalInfoItemList
		{
		$$ = &ast.SignalStmt{Condition: $2.(*ast.HandlerCondition), InfoItems: $3.([]*ast.SignalInfoItem)}
$$.SetSpan(yyVAL.span)
		}
	;

SpResignalStmt:
	resignalKeyword OptSpConditionValue OptSpSignalInfoItemList
		{
		$$ = &ast.ResignalStmt{Condition: $2.(*ast.HandlerCondition), InfoItems: $3.([]*ast.SignalInfoItem)}
$$.SetSpan(yyVAL.span)
		}
	;

SpStartTransactionStmt:
	startKeyword transactionKeyword
		{
		$$ = &ast.BeginStmt{}
		$$.SetSpan(yyVAL.span)
		}
	| startKeyword transactionKeyword withKeyword consistentKeyword snapshotKeyword
		{
		$$ = &ast.BeginStmt{}
		$$.SetSpan(yyVAL.span)
		}
	;

OptEq:
	/* EMPTY */

	{

		}
	| equalToken
	;

AlterFunctionStmt:
	alterKeyword functionKeyword TableName OptRoutineCharacteristics
		{ if !buildAlterFunction(yylex, $4, $3, yyVAL.span, &$$) { return 1 } }
	;

AlterProcedureStmt:
	alterKeyword procedureKeyword TableName OptRoutineCharacteristics
		{ if !buildAlterProcedure(yylex, $4, $3, yyVAL.span, &$$) { return 1 } }
	;

CreateTriggerStmt:
	createKeyword OptOrReplace OptViewAlgorithm OptDefinerClause OptViewSQLSecurity triggerKeyword OptIfNotExists TableName TriggerTime TriggerEvent OptTriggerUpdateColumns onKeyword TableName forKeyword eachKeyword rowKeyword OptTriggerOrder OptSpStmt
		{ if !buildCreateTrigger(yylex, $3, $5, $18, $2, $4, $7, $8, $9, $10, $13, $11, $17, yyVAL.span, &$$) { return 1 } }
	;

CreateEventStmt:
	createKeyword OptOrReplace OptViewAlgorithm OptDefinerClause OptViewSQLSecurity eventKeyword OptIfNotExists TableName EventSchedule OptEventOnCompletion OptEventStatus OptEventComment doKeyword OptSpStmt
		{ if !buildCreateEvent(yylex, $3, $5, $14, $4, $7, $8, $9, $11, $10, $12, yyVAL.span, &$$) { return 1 } }
	;

AlterEventStmt:
	alterKeyword OptViewAlgorithm OptDefinerClause OptViewSQLSecurity eventKeyword TableName OptAlterEventClauses OptEventDo
		{ if !finishAlterEvent(yylex, $2, $4, $7, $3, $6, $8, yyVAL.span, &$$) { return 1 } }
	;

AlterEventClause:
	EventSchedule
		{
		$$ = &ast.AlterEventStmt{Schedule: $1.(*ast.EventSchedule)}
$$.(ast.Node).SetSpan(yyVAL.span)
		}
	| onKeyword completionKeyword preserveKeyword
		{
		$$ = &ast.AlterEventStmt{OnCompletion: true, Preserve: true}
$$.(ast.Node).SetSpan(yyVAL.span)
		}
	| onKeyword completionKeyword notKeyword preserveKeyword
		{
		$$ = &ast.AlterEventStmt{OnCompletion: true, Preserve: false}
$$.(ast.Node).SetSpan(yyVAL.span)
		}
	| enableKeyword
		{
		$$ = &ast.AlterEventStmt{Status: ast.EventStatusEnable}
$$.(ast.Node).SetSpan(yyVAL.span)
		}
	| disableKeyword %prec emptyPrecedence
		{
		$$ = &ast.AlterEventStmt{Status: ast.EventStatusDisable}
$$.(ast.Node).SetSpan(yyVAL.span)
		}
	| disableKeyword onKeyword slaveKeyword
		{
		$$ = &ast.AlterEventStmt{Status: ast.EventStatusDisableOnSlave}
$$.(ast.Node).SetSpan(yyVAL.span)
		}
	| commentKeyword stringLiteralToken
		{
		$$ = &ast.AlterEventStmt{Comment: $2, CommentSpecified: true}
$$.(ast.Node).SetSpan(yyVAL.span)
		}
	| renameKeyword toKeyword TableName
		{
		$$ = &ast.AlterEventStmt{RenameName: $3.(*ast.TableName)}
$$.(ast.Node).SetSpan(yyVAL.span)
		}
	;

OptAlterEventClauses:
	/* EMPTY */
	{

		$$ = &ast.AlterEventStmt{}
		$$.(ast.Node).SetSpan(yyVAL.span)
		}
	| OptAlterEventClauses AlterEventClause
		{
		$$ = mergeAlterEventClauses($1.(*ast.AlterEventStmt), $2.(*ast.AlterEventStmt))
$$.(ast.Node).SetSpan(yyVAL.span)
		}
	;

OptEventDo:
	/* EMPTY */
	{

		$$ = (ast.StmtNode)(nil)
		}
	| doKeyword OptSpStmt
		{
		$$ = $2.(ast.StmtNode)
		}
	;

FuncParams:
	'(' ')'
		{
		$$ = []*ast.FuncParam{}
		}
	| '(' FuncParamList ')'
		{
		$$ = $2.([]*ast.FuncParam)
		}
	;

FuncParamList:
	FuncParam
		{
		$$ = []*ast.FuncParam{$1.(*ast.FuncParam)}
		}
	| FuncParamList ',' FuncParam
		{
		$$ = append($1.([]*ast.FuncParam), $3.(*ast.FuncParam))
		}
	;

FuncParam:
	Identifier Type
		{
		$$ = &ast.FuncParam{Name: syntaxIdent(yylex, $1, yyS[yypt-1].span), Type: $2.(*ast.TypeName), Dir: ast.FuncParamDirIn}
		}
	| inKeyword Identifier Type
		{
		$$ = &ast.FuncParam{Name: syntaxIdent(yylex, $2, yyS[yypt-1].span), Type: $3.(*ast.TypeName), Dir: ast.FuncParamDirIn}
		}
	| outKeyword Identifier Type
		{
		$$ = &ast.FuncParam{Name: syntaxIdent(yylex, $2, yyS[yypt-1].span), Type: $3.(*ast.TypeName), Dir: ast.FuncParamDirOut}
		}
	| inoutKeyword Identifier Type
		{
		$$ = &ast.FuncParam{Name: syntaxIdent(yylex, $2, yyS[yypt-1].span), Type: $3.(*ast.TypeName), Dir: ast.FuncParamDirInOut}
		}
	;

OptRoutineCharacteristics:
	/* EMPTY */
	{

		$$ = &ast.RoutineCharacteristics{}
		}
	| OptRoutineCharacteristics RoutineCharacteristic
		{
		$$ = mergeRoutineCharacteristics($1.(*ast.RoutineCharacteristics), $2.(*ast.RoutineCharacteristics))
		}
	;

RoutineCharacteristic:
	languageKeyword sqlKeyword
		{
		$$ = &ast.RoutineCharacteristics{Language: "SQL", LanguageSpecified: true}
		}
	| deterministicKeyword
		{
		$$ = &ast.RoutineCharacteristics{Deterministic: true, DeterministicSpecified: true}
		}
	| notKeyword deterministicKeyword
		{
		$$ = &ast.RoutineCharacteristics{Deterministic: false, DeterministicSpecified: true}
		}
	| containsKeyword sqlKeyword
		{
		$$ = &ast.RoutineCharacteristics{DataAccess: ast.RoutineDataAccessContainsSQL, DataAccessSpecified: true}
		}
	| noKeyword sqlKeyword
		{
		$$ = &ast.RoutineCharacteristics{DataAccess: ast.RoutineDataAccessNoSQL, DataAccessSpecified: true}
		}
	| readsKeyword sqlKeyword dataKeyword
		{
		$$ = &ast.RoutineCharacteristics{DataAccess: ast.RoutineDataAccessReadsSQLData, DataAccessSpecified: true}
		}
	| modifiesKeyword sqlKeyword dataKeyword
		{
		$$ = &ast.RoutineCharacteristics{DataAccess: ast.RoutineDataAccessModifiesSQLData, DataAccessSpecified: true}
		}
	| sqlKeyword securityKeyword definerKeyword
		{
		$$ = &ast.RoutineCharacteristics{Security: model.SecurityDefiner, SecuritySpecified: true}
		}
	| sqlKeyword securityKeyword invokerKeyword
		{
		$$ = &ast.RoutineCharacteristics{Security: model.SecurityInvoker, SecuritySpecified: true}
		}
	| commentKeyword stringLiteralToken
		{
		$$ = &ast.RoutineCharacteristics{Comment: $2, CommentSpecified: true}
		}
	;

TriggerTime:
	beforeKeyword
		{
		$$ = "BEFORE"
		}
	| afterKeyword
		{
		$$ = "AFTER"
		}
	;

TriggerEvent:
	insertKeyword
		{
		$$ = "INSERT"
		}
	| updateKeyword
		{
		$$ = "UPDATE"
		}
	| deleteKeyword
		{
		$$ = "DELETE"
		}
	;

OptTriggerUpdateColumns:
	/* EMPTY */
	{

		$$ = ([]ast.QualifiedName)(nil)
		}
	| ofKeyword ColumnNameList
		{
		$$ = $2.([]ast.QualifiedName)
		}
	;

OptTriggerOrder:
	/* EMPTY */
	{

		$$ = nil
		}
	| followsKeyword Identifier
		{
		$$ = &triggerOrderParts{order: "FOLLOWS", other: syntaxIdent(yylex, $2, yyS[yypt].span)}
		}
	| precedesKeyword Identifier
		{
		$$ = &triggerOrderParts{order: "PRECEDES", other: syntaxIdent(yylex, $2, yyS[yypt].span)}
		}
	;

EventSchedule:
	onKeyword scheduleKeyword atKeyword Expr
		{

		schedule := &ast.EventSchedule{}
		schedule.At = $4.(ast.ExprNode)
		$$ = schedule
		}
	| onKeyword scheduleKeyword everyKeyword Expr TimeUnit OptEventStarts OptEventEnds
		{
		starts, _ := $6.(ast.ExprNode)
ends, _ := $7.(ast.ExprNode)
$$ = &ast.EventSchedule{Every: $4.(ast.ExprNode), Interval: $5, Starts: starts, Ends: ends}
		}
	;

OptEventStarts:
	/* EMPTY */
	{

		$$ = (ast.ExprNode)(nil)
		}
	| startsKeyword Expr
		{
		$$ = $2.(ast.ExprNode)
		}
	;

OptEventEnds:
	/* EMPTY */
	{

		$$ = (ast.ExprNode)(nil)
		}
	| endsKeyword Expr
		{
		$$ = $2.(ast.ExprNode)
		}
	;

OptEventStatus:
	/* EMPTY */
	{

		$$ = ast.EventStatusDefault
		}
	| enableKeyword
		{
		$$ = ast.EventStatusEnable
		}
	| disableKeyword
		{
		$$ = ast.EventStatusDisable
		}
	| disableKeyword onKeyword slaveKeyword
		{
		$$ = ast.EventStatusDisableOnSlave
		}
	;

OptEventOnCompletion:
	/* EMPTY */
	{

		$$ = (*bool)(nil)
		}
	| onKeyword completionKeyword preserveKeyword
		{
		b := true
		$$ = &b
		}
	| onKeyword completionKeyword notKeyword preserveKeyword
		{
		b := false
		$$ = &b
		}
	;

OptEventComment:
	/* EMPTY */
	{

		$$ = (*string)(nil)
		}
	| commentKeyword stringLiteralToken
		{
		s := $2
		$$ = &s
		}
	;

DatabaseOption:
	OptDefault CharsetOrCharacterSet OptEq CharsetName
		{
		$$ = &ast.DatabaseOption{Tp: ast.DatabaseOptionCharset, Value: charsetName(syntaxIdentFromParts(yylex, $4, yyS[yypt].nameSpan))}
		}
	| OptDefault collateKeyword OptEq CollationName
		{
		$$ = &ast.DatabaseOption{Tp: ast.DatabaseOptionCollate, Value: $4.(string)}
		}
	;

OptDatabaseOptionList:
	/* EMPTY */

	{
		$$ = []*ast.DatabaseOption{}
		}
	| DatabaseOptionList
	;

DatabaseOptionList:
	DatabaseOption
		{
		$$ = []*ast.DatabaseOption{$1.(*ast.DatabaseOption)}
		}
	| DatabaseOptionList DatabaseOption
		{
		if $2.(*ast.DatabaseOption).Tp == ast.DatabaseOptionCollate {
			for _, option := range $1.([]*ast.DatabaseOption) {
				if option.Tp == ast.DatabaseOptionCollate {
					yylex.Error("duplicate COLLATE clause")
					return 1
				}
			}
		}
		$$ = append($1.([]*ast.DatabaseOption), $2.(*ast.DatabaseOption))
		}
	;

OptTablePersistence:
	/* EMPTY */

	{
		$$ = false
		}
	| temporaryKeyword
		{
		$$ = true
		}
	;

OptDefault:
	/* EMPTY */
	%prec belowCharsetPrecedence
		{

		}
	| defaultKeyword
	;

OptPartition:
	/* EMPTY */

	{
		$$ = nil
		}
	| PartitionByClause
		{
		$$ = $1
		}
	;

PartitionByClause:
	partitionKeyword byKeyword OptLinear keyKeyword '(' OptColumnNameList ')' OptPartitionNum OptPartitionDefinitionList
		{ if !buildKeyPartitionOptions(yylex, $6, $3, $8, $9, yyVAL.span, &$$) { return 1 } }
	| partitionKeyword byKeyword OptLinear hashKeyword '(' Expr ')' OptPartitionNum
		{
		partition := &ast.PartitionOptions{Tp: model.PartitionTypeHash, Expr: $6.(ast.ExprNode), Num: 1, HasNum: true, Linear: $3 != ""}
		$$ = finishHashPartitionOptions(partition, $8, yyVAL.span)
		}
	| partitionKeyword byKeyword rangeKeyword '(' Expr ')' OptPartitionNum OptSubPartition OptPartitionDefinitionList
		{
		defs := partitionDefinitions($9)
		partition := &ast.PartitionOptions{Tp: model.PartitionTypeRange, Expr: $5.(ast.ExprNode), Definitions: defs}
		$$ = finishPartitionOptions(partition, $7, $8, yyVAL.span)
		}
	| partitionKeyword byKeyword rangeKeyword columnsKeyword '(' ColumnNameList ')' OptPartitionNum OptSubPartition OptPartitionDefinitionList
		{
		defs := partitionDefinitions($10)
		partition := &ast.PartitionOptions{Tp: model.PartitionTypeRange, ColumnNames: $6.([]ast.QualifiedName), Definitions: defs}
		$$ = finishPartitionOptions(partition, $8, $9, yyVAL.span)
		}
	;

OptLinear:
	/* EMPTY */

	{
		$$ = ""
		}
	| linearKeyword
		{
		$$ = $1
		}
	;

OptSubPartition:
	/* EMPTY */

	{
		$$ = nil
		}
	| subpartitionKeyword byKeyword OptLinear hashKeyword '(' Expr ')' OptSubPartitionNum
		{
		partition := &ast.PartitionOptions{Tp: model.PartitionTypeHash, Expr: $6.(ast.ExprNode), Linear: $3 != "", IsSubPartition: true}
		$$ = finishPartitionOptions(partition, $8, nil, yyVAL.span)
		}
	| subpartitionKeyword byKeyword OptLinear keyKeyword '(' OptColumnNameList ')' OptSubPartitionNum
		{
		partition := &ast.PartitionOptions{Tp: model.PartitionTypeKey, ColumnNames: $6.([]ast.QualifiedName), Linear: $3 != "", IsSubPartition: true}
		$$ = finishPartitionOptions(partition, $8, nil, yyVAL.span)
		}
	;

OptSubPartitionNum:
	/* EMPTY */

	{
		$$ = nil
		}
	| subpartitionsKeyword NUM
		{
		$$ = $2
		}
	;

OptPartitionNum:
	/* EMPTY */

	{
		$$ = nil
		}
	| partitionsKeyword NUM
		{
		$$ = $2
		}
	;

OptPartitionDefinitionList:
	/* EMPTY */
	%prec belowCreateTableSelectPrecedence
		{
		$$ = nil
		}
	| '(' PartitionDefinitionList ')'
		{
		$$ = $2.([]*ast.PartitionDefinition)
		}
	;

PartitionDefinitionList:
	PartitionDefinition
		{
		$$ = []*ast.PartitionDefinition{$1.(*ast.PartitionDefinition)}
		}
	| PartitionDefinitionList ',' PartitionDefinition
		{
		$$ = append($1.([]*ast.PartitionDefinition), $3.(*ast.PartitionDefinition))
		}
	;

PartitionDefinition:
	OptPartitionKeyword Identifier OptPartDefValues OptPartDefOptions
		{
		partitionDef := &ast.PartitionDefinition{Name: syntaxIdent(yylex, $2, yyS[yypt-2].span), OmitPartitionKeyword: $1.(bool)}
		partitionDef.SetSpan(yyVAL.span)
		$$ = finishPartitionDefinition(partitionDef, $3, $4)
		}
	;

OptPartitionKeyword:
	/* EMPTY */

	{
		$$ = true
		}
	| partitionKeyword
		{
		$$ = false
		}
	;

OptPartDefOptions:
	/* EMPTY */

	{
		$$ = nil
		}
	| PartDefOptionList
		{
		$$ = $1
		}
	;

PartDefOptionList:
	PartDefOption
		{
		$$ = []*ast.TableOption{$1.(*ast.TableOption)}
		}
	| PartDefOptionList PartDefOption
		{
		$$ = append($1.([]*ast.TableOption), $2.(*ast.TableOption))
		}
	;

PartDefOption:
	commentKeyword OptEq stringLiteralToken
		{
		$$ = &ast.TableOption{Tp: ast.TableOptionComment, StrValue: $3}
		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| engineKeyword OptEq Identifier
		{
		$$ = &ast.TableOption{Tp: ast.TableOptionEngine, StrValue: $3}
		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| tablespaceKeyword OptEq Identifier
		{
		$$ = &ast.TableOption{Tp: ast.TableOptionTablespace, StrValue: $3}
		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	;

OptPartDefValues:
	/* EMPTY */

	{
		$$ = nil
		}
	| valuesKeyword lessKeyword thanKeyword maxvalueKeyword
		{
		expr := &ast.MaxValueExpr{}
		expr.SetSpan(yyS[yypt].span)
		$$ = expr
		}
	| valuesKeyword lessKeyword thanKeyword '(' MaxValueOrExpressionList ')'
		{
		$$ = $5
		}
	;

OptDuplicate:
	/* EMPTY */

	{
		$$ = ast.OnDuplicateKeyHandlingError
		}
	| ignoreKeyword
		{
		$$ = ast.OnDuplicateKeyHandlingIgnore
		}
	| replaceKeyword
		{
		$$ = ast.OnDuplicateKeyHandlingReplace
		}
	;

OptAs:
	/* EMPTY */

	{

		}
	| asKeyword
		{

		}
	;

OptCreateTableSelect:
	/* EMPTY */

	{
		$$ = &createTableParts{}
		}
	| SelectStmt
		{
		$$ = &createTableParts{query: $1.(*ast.SelectStmt)}
		}
	| SetOpStmt
		{
		$$ = &createTableParts{query: $1.(*ast.SetOprStmt)}
		}
	| WithSelectStmt
		{
		$$ = &createTableParts{query: $1.(ast.QueryNode)}
		}
	| SubSelect %prec createTableSelectPrecedence
		{
		$$ = &createTableParts{query: setOprQueryFromSubSelect($1.(*ast.SubqueryExpr))}
		}
	;

LikeTableWithOrWithoutParen:
	likeKeyword TableName
		{
		$$ = $2
		}
	| '(' likeKeyword TableName ')'
		{
		$$ = $3
		}
	;

// Utility / Management

// Use statement
// See https://dev.mysql.com/doc/refman/5.7/en/update.html
UseStmt:
	useKeyword DBName
		{
		$$ = &ast.UseStmt{Database: syntaxIdent(yylex, $2.(string), yyS[yypt].span)}
		$$.SetSpan(yyVAL.span)
		}
	;

PurgeStmt:
	purgeKeyword BinaryOrMaster logsKeyword
		{
		$$ = &ast.PurgeStmt{Binary: $2.(bool)}
$$.SetSpan(yyVAL.span)
		}
	;

BinaryOrMaster:
	binaryKeyword
		{
		$$ = true
		}
	| masterKeyword
		{
		$$ = false
		}
	;

DropUserStmt:
	dropKeyword userKeyword OptIfExists UsernameList
		{
		$$ = &ast.DropUserStmt{IsDropRole: false, IfExists: $3.(bool), UserList: $4.([]*auth.UserIdentity)}
$$.SetSpan(yyVAL.span)
		}
	;

// Transactions
BeginTransactionStmt:
	beginKeyword
		{
		$$ = &ast.BeginStmt{}
		$$.SetSpan(yyVAL.span)
		}
	| beginKeyword notKeyword atomicKeyword OptSpStmtList endKeyword
		{
		$$ = &ast.BeginEndStmt{NotAtomic: true, List: $4.([]ast.StmtNode)}
$$.SetSpan(yyVAL.span)
		}
	| startKeyword transactionKeyword
		{
		$$ = &ast.BeginStmt{}
		$$.SetSpan(yyVAL.span)
		}
	| startKeyword transactionKeyword withKeyword consistentKeyword snapshotKeyword
		{
		$$ = &ast.BeginStmt{}
		$$.SetSpan(yyVAL.span)
		}
	;

CommitStmt:
	commitKeyword OptTransactionWork OptTransactionChainRelease
		{
		$$ = &ast.CommitStmt{TransactionOptions: $3}
$$.SetSpan(yyVAL.span)
		}
	;

OptTransactionWork:
	/* EMPTY */

	| workKeyword
	;

OptTransactionChain:
	/* EMPTY */

	{
		$$ = nil
		}
	| andKeyword chainKeyword
		{
		value := true
		$$ = &value
		}
	| andKeyword noKeyword chainKeyword
		{
		value := false
		$$ = &value
		}
	;

OptTransactionRelease:
	/* EMPTY */

	{
		$$ = nil
		}
	| releaseKeyword
		{
		value := true
		$$ = &value
		}
	| noKeyword releaseKeyword
		{
		value := false
		$$ = &value
		}
	;

OptTransactionChainRelease:
	OptTransactionChain OptTransactionRelease
		{ if !buildTransactionOptions(yylex, $1, $2, &$$) { return 1 } }
	;

RollbackStmt:
	rollbackKeyword OptTransactionWork OptTransactionChainRelease
		{
		stmt := &ast.RollbackStmt{TransactionOptions: $3}
stmt.SetSpan(yyVAL.span)
$$ = stmt
		}
	| rollbackKeyword OptTransactionWork toKeyword OptSavepoint identifierToken
		{
		stmt := &ast.RollbackStmt{SavepointName: syntaxIdent(yylex, $5, yyS[yypt].span)}
stmt.SetSpan(yyVAL.span)
$$ = stmt
		}
	;

OptSavepoint:
	/* EMPTY */

	| savepointKeyword
	;

SavepointStmt:
	savepointKeyword identifierToken
		{
		stmt := &ast.SavepointStmt{Name: syntaxIdent(yylex, $2, yyS[yypt].span)}
stmt.SetSpan(yyVAL.span)
$$ = stmt
		}
	;

ReleaseSavepointStmt:
	releaseKeyword savepointKeyword identifierToken
		{
		stmt := &ast.ReleaseSavepointStmt{Name: syntaxIdent(yylex, $3, yyS[yypt].span)}
stmt.SetSpan(yyVAL.span)
$$ = stmt
		}
	;

XAStmt:
	xaKeyword startKeyword XAIdent OptXAStartExtra
		{
		$$ = &ast.XAStmt{Command: "START", XID: $3.(string), Extra: $4.(string)}
$$.(*ast.XAStmt).SetSpan(yyVAL.span)
		}
	| xaKeyword beginKeyword XAIdent OptXAStartExtra
		{
		$$ = &ast.XAStmt{Command: "BEGIN", XID: $3.(string), Extra: $4.(string)}
$$.(*ast.XAStmt).SetSpan(yyVAL.span)
		}
	| xaKeyword endKeyword XAIdent OptXAEndExtra
		{
		$$ = &ast.XAStmt{Command: "END", XID: $3.(string), Extra: $4.(string)}
$$.(*ast.XAStmt).SetSpan(yyVAL.span)
		}
	| xaKeyword prepareKeyword XAIdent
		{
		$$ = &ast.XAStmt{Command: "PREPARE", XID: $3.(string)}
$$.(*ast.XAStmt).SetSpan(yyVAL.span)
		}
	| xaKeyword commitKeyword XAIdent OptXACommitExtra
		{
		$$ = &ast.XAStmt{Command: "COMMIT", XID: $3.(string), Extra: $4.(string)}
$$.(*ast.XAStmt).SetSpan(yyVAL.span)
		}
	| xaKeyword rollbackKeyword XAIdent
		{
		$$ = &ast.XAStmt{Command: "ROLLBACK", XID: $3.(string)}
$$.(*ast.XAStmt).SetSpan(yyVAL.span)
		}
	| xaKeyword recoverKeyword
		{
		$$ = &ast.XAStmt{Command: "RECOVER"}
$$.(*ast.XAStmt).SetSpan(yyVAL.span)
		}
	;

XAIdent:
	stringLiteralToken
		{
		$$ = $1
		}
	;

OptXAStartExtra:
	/* EMPTY */
	{

		$$ = ""
		}
	| joinKeyword
		{
		$$ = "JOIN"
		}
	| resumeKeyword
		{
		$$ = "RESUME"
		}
	;

OptXAEndExtra:
	/* EMPTY */
	{

		$$ = ""
		}
	| suspendKeyword
		{
		$$ = "SUSPEND"
		}
	| suspendKeyword forKeyword migrateKeyword
		{
		$$ = "SUSPEND FOR MIGRATE"
		}
	;

OptXACommitExtra:
	/* EMPTY */
	{

		$$ = ""
		}
	| oneKeyword phaseKeyword
		{
		$$ = "ONE PHASE"
		}
	;

ExplainKeyword:
	explainKeyword
	| describeKeyword
	| descKeyword
	;

// Statement inspection
ExplainStmt:
	ExplainKeyword TableName
		{
		explainStmt := &ast.ExplainStmt{Schema: lex.Ident{Span: loc.InvalidSpan()}}; showStmt := &ast.ShowStmt{Tp: ast.ShowColumns, Table: $2.(*ast.TableName)}; explainStmt.Stmt = showStmt; $$ = explainStmt
$$.(*ast.ExplainStmt).Stmt.SetSpan(yyS[yypt].span)
$$.SetSpan(yyVAL.span)
		}
	| ExplainKeyword TableName ColumnName
		{
		explainStmt := &ast.ExplainStmt{Schema: lex.Ident{Span: loc.InvalidSpan()}}; showStmt := &ast.ShowStmt{Tp: ast.ShowColumns, Table: $2.(*ast.TableName), Column: namePointer(syntaxName($3.([]lex.Ident)...))}; explainStmt.Stmt = showStmt; $$ = explainStmt
$$.(*ast.ExplainStmt).Stmt.SetSpan(loc.Cover(yyS[yypt-1].span, yyS[yypt].span))
$$.SetSpan(yyVAL.span)
		}
	| ExplainKeyword ExplainTarget
		{
		explain := $2.(*ast.ExplainStmt)
$$ = explain
explain.SetSpan(yyVAL.span)
		}
	| ExplainKeyword extendedKeyword ExplainableStmt
		{
		$$ = &ast.ExplainStmt{Stmt: $3, Extended: true, Schema: lex.Ident{Span: loc.InvalidSpan()}}
$$.SetSpan(yyVAL.span)
		}
	| ExplainKeyword partitionsKeyword ExplainableStmt
		{
		$$ = &ast.ExplainStmt{Stmt: $3, Partitions: true, Schema: lex.Ident{Span: loc.InvalidSpan()}}
$$.SetSpan(yyVAL.span)
		}
	| ExplainKeyword forKeyword connectionKeyword NUM
		{
		$$ = &ast.ExplainForStmt{ConnectionID: getUint64FromNUM($4)}
$$.SetSpan(yyVAL.span)
		}
	| ExplainKeyword formatKeyword equalToken ExplainFormat forKeyword connectionKeyword NUM
		{
		$$ = &ast.ExplainForStmt{Format: $4, FormatExplicit: true, ConnectionID: getUint64FromNUM($7)}
$$.SetSpan(yyVAL.span)
		}
	| ExplainKeyword formatKeyword equalToken ExplainFormat ExplainTarget
		{
		explain := $5.(*ast.ExplainStmt); explain.Format = $4; explain.FormatExplicit = true
$$ = explain
explain.SetSpan(yyVAL.span)
		}
	| ExplainKeyword analyzeKeyword ExplainTargetNoInto
		{
		explain := $3.(*ast.ExplainStmt); explain.Analyze = true
$$ = explain
explain.SetSpan(yyVAL.span)
		}
	| ExplainKeyword analyzeKeyword formatKeyword equalToken ExplainFormat ExplainTargetNoInto
		{
		explain := $6.(*ast.ExplainStmt); explain.Format = $5; explain.FormatExplicit = true; explain.Analyze = true
$$ = explain
explain.SetSpan(yyVAL.span)
		}
	| analyzeKeyword ExplainableStmt
		{
		$$ = &ast.ExplainStmt{Stmt: $2, Analyze: true, AnalyzeOnly: true, Schema: lex.Ident{Span: loc.InvalidSpan()}}
$$.SetSpan(yyVAL.span)
		}
	| analyzeKeyword formatKeyword equalToken ExplainFormat ExplainableStmt
		{
		$$ = &ast.ExplainStmt{Stmt: $5, Format: $4, FormatExplicit: true, Analyze: true, AnalyzeOnly: true, Schema: lex.Ident{Span: loc.InvalidSpan()}}
$$.SetSpan(yyVAL.span)
		}
	;

/* INTO targets and FOR SCHEMA follow FORMAT and precede the explained statement. */
ExplainTarget:
	ExplainableStmt
		{
		$$ = &ast.ExplainStmt{Stmt: $1, Schema: lex.Ident{Span: loc.InvalidSpan()}}
		}
	| intoKeyword SpName ExplainableStmt
		{
		stmt := &ast.ExplainStmt{Stmt: $3}; target := $2.(*ast.VariableTarget); tokenSpan := loc.Cover(yyS[yypt-2].span, yyS[yypt-1].span)
stmt.Into = buildSelectInto(ast.SelectIntoVarList, "", []*ast.VariableTarget{target}, tokenSpan); stmt.Schema = lex.Ident{Span: loc.InvalidSpan()}
$$ = stmt
		}
	| forKeyword databaseKeyword Identifier ExplainableStmt
		{
		$$ = &ast.ExplainStmt{Stmt: $4, Schema: syntaxIdent(yylex, $3, yyS[yypt-1].span)}
		}
	| intoKeyword SpName forKeyword databaseKeyword Identifier ExplainableStmt
		{
		stmt := &ast.ExplainStmt{Stmt: $6}; target := $2.(*ast.VariableTarget); tokenSpan := loc.Cover(yyS[yypt-5].span, yyS[yypt-4].span)
stmt.Into = buildSelectInto(ast.SelectIntoVarList, "", []*ast.VariableTarget{target}, tokenSpan); stmt.Schema = syntaxIdent(yylex, $5, yyS[yypt-1].span)
$$ = stmt
		}
	;

/* EXPLAIN ANALYZE rejects INTO, so it keeps a separate target list. */
ExplainTargetNoInto:
	ExplainableStmt
		{
		$$ = &ast.ExplainStmt{Stmt: $1, Schema: lex.Ident{Span: loc.InvalidSpan()}}
		}
	| forKeyword databaseKeyword Identifier ExplainableStmt
		{
		$$ = &ast.ExplainStmt{Stmt: $4, Schema: syntaxIdent(yylex, $3, yyS[yypt-1].span)}
		}
	;

ExplainFormat:
	stringLiteralToken
		{
		$$ = $1
		}
	| jsonKeyword
		{
		$$ = strings.ToLower($1)
		}
	| traditionalKeyword
		{
		$$ = strings.ToLower($1)
		}
	| treeKeyword
		{
		$$ = strings.ToLower($1)
		}
	;

AnalyzeTableStmt:
	analyzeKeyword OptNoWriteToBinLogAlias tableKeyword TableNameList OptAnalyzePersistent
		{
		analysis := $5.(*ast.AnalyzeTableStmt); analysis.TableNames = $4.([]*ast.TableName)
analysis.NoWriteToBinLog = $2.(bool); $$ = analysis
$$.SetSpan(yyVAL.span)
		}
	| analyzeKeyword OptNoWriteToBinLogAlias tablesKeyword TableNameList OptAnalyzePersistent
		{
		analysis := $5.(*ast.AnalyzeTableStmt); analysis.TableNames = $4.([]*ast.TableName)
analysis.NoWriteToBinLog = $2.(bool); $$ = analysis
$$.SetSpan(yyVAL.span)
		}
	| analyzeKeyword OptNoWriteToBinLogAlias tableKeyword TableName indexKeyword OptIndexNameList
		{
		$$ = &ast.AnalyzeTableStmt{TableNames: []*ast.TableName{$4.(*ast.TableName)}, IndexNames: $6.([]lex.Ident), IndexFlag: true, NoWriteToBinLog: $2.(bool)}
$$.SetSpan(yyVAL.span)
		}
	| analyzeKeyword OptNoWriteToBinLogAlias tableKeyword TableName partitionKeyword PartitionNameList OptBuckets
		{
		$$ = &ast.AnalyzeTableStmt{TableNames: []*ast.TableName{$4.(*ast.TableName)}, PartitionNames: $6.([]lex.Ident), MaxNumBuckets: $7.(uint64), NoWriteToBinLog: $2.(bool)}
$$.SetSpan(yyVAL.span)
		}
	| analyzeKeyword OptNoWriteToBinLogAlias tableKeyword TableName partitionKeyword PartitionNameList indexKeyword OptIndexNameList OptBuckets
		{
		$$ = &ast.AnalyzeTableStmt{TableNames: []*ast.TableName{$4.(*ast.TableName)}, PartitionNames: $6.([]lex.Ident), IndexNames: $8.([]lex.Ident), IndexFlag: true, MaxNumBuckets: $9.(uint64), NoWriteToBinLog: $2.(bool)}
$$.SetSpan(yyVAL.span)
		}
	;

BackupStmt:
	backupKeyword lockKeyword TableName
		{
		$$ = &ast.BackupStmt{Table: $3.(*ast.TableName)}
$$.SetSpan(yyVAL.span)
		}
	| backupKeyword unlockKeyword
		{
		$$ = &ast.BackupStmt{Unlock: true}
$$.SetSpan(yyVAL.span)
		}
	;

OptAnalyzePersistent:
	/* EMPTY */

	{
		$$ = &ast.AnalyzeTableStmt{}
		}
	| persistentKeyword forKeyword allKeyword
		{
		$$ = &ast.AnalyzeTableStmt{Persistent: true, PersistentAll: true}
		}
	| persistentKeyword forKeyword columnsKeyword AnalyzeColumnList indexesKeyword AnalyzeIndexList
		{
		$$ = &ast.AnalyzeTableStmt{Persistent: true, Columns: $4.([]lex.Ident), IndexNames: $6.([]lex.Ident)}
$$.(ast.Node).SetSpan(yyVAL.span)
		}
	;

AnalyzeColumnList:
	allKeyword
		{
		$$ = []lex.Ident(nil)
		}
	| '(' ')'
		{
		$$ = []lex.Ident{}
		}
	| '(' ColumnList ')'
		{
		$$ = $2
		}
	;

AnalyzeIndexList:
	allKeyword
		{
		$$ = []lex.Ident(nil)
		}
	| '(' OptIndexNameList ')'
		{
		$$ = normalizeAnalyzeIndexNames($2.([]lex.Ident))
		}
	;

CheckTableStmt:
	checkKeyword tableKeyword TableNameList OptTableMaintenanceOptionList
		{
		$$ = &ast.TableMaintenanceStmt{Tp: ast.TableMaintenanceCheck, Tables: $3.([]*ast.TableName), Options: $4.([]string)}
$$.SetSpan(yyVAL.span)
		}
	;

RepairTableStmt:
	repairKeyword OptLocal tableKeyword TableNameList OptTableMaintenanceOptionList
		{
		$$ = &ast.TableMaintenanceStmt{Tp: ast.TableMaintenanceRepair, Tables: $4.([]*ast.TableName), Options: $5.([]string)}
$$.SetSpan(yyVAL.span)
		}
	;

OptimizeTableStmt:
	optimizeKeyword OptLocal tableKeyword TableNameList
		{
		$$ = &ast.TableMaintenanceStmt{Tp: ast.TableMaintenanceOptimize, Tables: $4.([]*ast.TableName)}
$$.SetSpan(yyVAL.span)
		}
	;

ChecksumTableStmt:
	checksumKeyword tableKeyword TableNameList OptTableMaintenanceOptionList
		{
		$$ = &ast.TableMaintenanceStmt{Tp: ast.TableMaintenanceChecksum, Tables: $3.([]*ast.TableName), Options: $4.([]string)}
$$.SetSpan(yyVAL.span)
		}
	;

OptTableMaintenanceOptionList:
	/* EMPTY */
	{

		$$ = []string{}
		}
	| OptTableMaintenanceOptionList TableMaintenanceOption
		{
		$$ = append($1.([]string), $2.(string))
		}
	;

TableMaintenanceOption:
	Identifier
		{
		$$ = strings.ToUpper($1)
		}
	| forKeyword upgradeKeyword
		{
		$$ = "FOR UPGRADE"
		}
	;

ExplainableStmt:
	SelectStmt
	| ParenthesizedQueryStmt
	| ProcedureAnalyseStmt
	| WithSelectStmt
	| WithUpdateStmt
	| WithDeleteStmt
	| DeleteStmt
	| UpdateStmt
	| InsertStmt
	| ReplaceStmt
	| SetOpStmt
	;

// Access control
// Grant statement
// See https://dev.mysql.com/doc/refman/5.7/en/grant.html
GrantStmt:
	grantKeyword PrivElemList onKeyword OptObjectType PrivLevel toKeyword UserSpecList OptWithGrantOption
		{
		$$ = &ast.GrantStmt{Privs: $2.([]*ast.PrivElem), ObjectType: $4.(ast.ObjectTypeType), Object: $5.(*ast.GrantObject), Users: $7.([]*ast.UserSpec), WithGrant: $8.(bool)}
$$.SetSpan(yyVAL.span)
		}
	;

// RevokeStmt
// See https://dev.mysql.com/doc/refman/5.7/en/revoke.html
RevokeStmt:
	revokeKeyword PrivElemList onKeyword OptObjectType PrivLevel fromKeyword UserSpecList
		{
		$$ = &ast.RevokeStmt{Privs: $2.([]*ast.PrivElem), ObjectType: $4.(ast.ObjectTypeType), Object: $5.(*ast.GrantObject), Users: $7.([]*ast.UserSpec)}
$$.SetSpan(yyVAL.span)
		}
	;

RoleSpec:
	Rolename
		{
		role := $1.(*auth.RoleIdentity)
$$ = &ast.UserSpec{User: &auth.UserIdentity{Username: role.Username, Hostname: role.Hostname}, IsRole: true}
		}
	;

RoleSpecList:
	RoleSpec
		{
		$$ = []*ast.UserSpec{$1.(*ast.UserSpec)}
		}
	| RoleSpecList ',' RoleSpec
		{
		$$ = append($1.([]*ast.UserSpec), $3.(*ast.UserSpec))
		}
	;

GrantRoleStmt:
	grantKeyword RolenameList toKeyword UsernameList
		{
		$$ = &ast.GrantRoleStmt{Roles: $2.([]*auth.RoleIdentity), Users: $4.([]*auth.UserIdentity)}
$$.SetSpan(yyVAL.span)
		}
	;

OptWithGrantOption:
	/* EMPTY */

	{
		$$ = false
		}
	| withKeyword grantKeyword optionKeyword
		{
		$$ = true
		}
	| withKeyword maxQueriesPerHourKeyword NUM
		{
		$$ = false
		}
	| withKeyword maxUpdatesPerHourKeyword NUM
		{
		$$ = false
		}
	| withKeyword maxConnectionsPerHourKeyword NUM
		{
		$$ = false
		}
	| withKeyword maxUserConnectionsKeyword NUM
		{
		$$ = false
		}
	;

PrivElem:
	PrivType
		{
		$$ = &ast.PrivElem{Priv: $1.(mysql.PrivilegeType)}
$$.(*ast.PrivElem).SetSpan(yyVAL.span)
		}
	| PrivType '(' ColumnNameList ')'
		{
		$$ = &ast.PrivElem{Priv: $1.(mysql.PrivilegeType), Cols: $3.([]ast.QualifiedName)}
$$.(*ast.PrivElem).SetSpan(yyVAL.span)
		}
	;

PrivElemList:
	PrivElem
		{
		$$ = []*ast.PrivElem{$1.(*ast.PrivElem)}
		}
	| PrivElemList ',' PrivElem
		{
		$$ = append($1.([]*ast.PrivElem), $3.(*ast.PrivElem))
		}
	;

PrivType:
	allKeyword
		{
		$$ = mysql.AllPriv
		}
	| allKeyword privilegesKeyword
		{
		$$ = mysql.AllPriv
		}
	| alterKeyword
		{
		$$ = mysql.AlterPriv
		}
	| createKeyword
		{
		$$ = mysql.CreatePriv
		}
	| createKeyword userKeyword
		{
		$$ = mysql.CreateUserPriv
		}
	| triggerKeyword
		{
		$$ = mysql.TriggerPriv
		}
	| deleteKeyword
		{
		$$ = mysql.DeletePriv
		}
	| dropKeyword
		{
		$$ = mysql.DropPriv
		}
	| processKeyword
		{
		$$ = mysql.ProcessPriv
		}
	| executeKeyword
		{
		$$ = mysql.ExecutePriv
		}
	| indexKeyword
		{
		$$ = mysql.IndexPriv
		}
	| insertKeyword
		{
		$$ = mysql.InsertPriv
		}
	| selectKeyword
		{
		$$ = mysql.SelectPriv
		}
	| superKeyword
		{
		$$ = mysql.SuperPriv
		}
	| showKeyword databasesKeyword
		{
		$$ = mysql.ShowDBPriv
		}
	| updateKeyword
		{
		$$ = mysql.UpdatePriv
		}
	| grantKeyword optionKeyword
		{
		$$ = mysql.GrantPriv
		}
	| referencesKeyword
		{
		$$ = mysql.ReferencesPriv
		}
	| replicationKeyword slaveKeyword
		{
		$$ = mysql.PrivilegeType(0)
		}
	| replicationKeyword clientKeyword
		{
		$$ = mysql.PrivilegeType(0)
		}
	| usageKeyword
		{
		$$ = mysql.PrivilegeType(0)
		}
	| reloadKeyword
		{
		$$ = mysql.PrivilegeType(0)
		}
	| createKeyword temporaryKeyword tablesKeyword
		{
		$$ = mysql.PrivilegeType(0)
		}
	| lockKeyword tablesKeyword
		{
		$$ = mysql.PrivilegeType(0)
		}
	| createKeyword viewKeyword
		{
		$$ = mysql.CreateViewPriv
		}
	| showKeyword viewKeyword
		{
		$$ = mysql.ShowViewPriv
		}
	| createKeyword roleKeyword
		{
		$$ = mysql.CreateRolePriv
		}
	| dropKeyword roleKeyword
		{
		$$ = mysql.DropRolePriv
		}
	| createKeyword routineKeyword
		{
		$$ = mysql.PrivilegeType(0)
		}
	| alterKeyword routineKeyword
		{
		$$ = mysql.PrivilegeType(0)
		}
	| eventKeyword
		{
		$$ = mysql.PrivilegeType(0)
		}
	;

OptObjectType:
	/* EMPTY */

	{
		$$ = ast.ObjectTypeNone
		}
	| tableKeyword
		{
		$$ = ast.ObjectTypeTable
		}
	;

PrivLevel:
	'*'
		{
		$$ = &ast.GrantObject{Parts: []ast.GrantObjectPart{{Name: lex.Ident{Span: loc.InvalidSpan()}, Wildcard: true, WildcardSpan: yyS[yypt].span}}}
$$.(*ast.GrantObject).SetSpan(yyVAL.span)
		}
	| '*' '.' '*'
		{
		$$ = &ast.GrantObject{Parts: []ast.GrantObjectPart{{Name: lex.Ident{Span: loc.InvalidSpan()}, Wildcard: true, WildcardSpan: yyS[yypt-2].span}, {Name: lex.Ident{Span: loc.InvalidSpan()}, Wildcard: true, WildcardSpan: yyS[yypt].span}}}
$$.(*ast.GrantObject).SetSpan(yyVAL.span)
		}
	| Identifier '.' '*'
		{
		$$ = &ast.GrantObject{Parts: []ast.GrantObjectPart{{Name: syntaxIdent(yylex, $1, yyS[yypt-2].span), WildcardSpan: loc.InvalidSpan()}, {Name: lex.Ident{Span: loc.InvalidSpan()}, Wildcard: true, WildcardSpan: yyS[yypt].span}}}
$$.(*ast.GrantObject).SetSpan(yyVAL.span)
		}
	| Identifier '.' Identifier
		{
		$$ = &ast.GrantObject{Parts: []ast.GrantObjectPart{{Name: syntaxIdent(yylex, $1, yyS[yypt-2].span), WildcardSpan: loc.InvalidSpan()}, {Name: syntaxIdent(yylex, $3, yyS[yypt].span), WildcardSpan: loc.InvalidSpan()}}}
$$.(*ast.GrantObject).SetSpan(yyVAL.span)
		}
	| Identifier
		{
		$$ = &ast.GrantObject{Parts: []ast.GrantObjectPart{{Name: syntaxIdent(yylex, $1, yyS[yypt].span), WildcardSpan: loc.InvalidSpan()}}}
$$.(*ast.GrantObject).SetSpan(yyVAL.span)
		}
	;

RevokeRoleStmt:
	revokeKeyword RolenameList fromKeyword UsernameList
		{
		$$ = &ast.RevokeRoleStmt{Roles: $2.([]*auth.RoleIdentity), Users: $4.([]*auth.UserIdentity)}
$$.SetSpan(yyVAL.span)
		}
	;

// LoadDataStmt
// See https://dev.mysql.com/doc/refman/5.7/en/load-data.html
LoadDataStmt:
	loadKeyword dataKeyword OptLocal infileKeyword stringLiteralToken OptDuplicate intoKeyword tableKeyword TableName OptFileCharsetClause OptFields OptLines OptIgnoreLines OptParenthesizedColumnNameOrUserVariableList OptLoadDataSetSpec
		{
		$$ = buildLoadDataStmt($5, $6.(ast.OnDuplicateKeyHandlingType), $9.(*ast.TableName), $14.([]*ast.ColumnNameOrUserVar), $13.(uint64), $3, $11, $12, $15, yyVAL.span)
		}
	;

OptIgnoreLines:
	/* EMPTY */

	{
		$$ = uint64(0)
		}
	| ignoreKeyword NUM linesKeyword
		{
		$$ = getUint64FromNUM($2)
		}
	;

OptFileCharsetClause:
	/* EMPTY */

	{
		$$, yyVAL.nameSpan = "", loc.Span{}
		}
	| CharsetOrCharacterSet CharsetName
		{
		$$, yyVAL.nameSpan = $2, yyS[yypt].nameSpan
		}
	;

OptLocal:
	/* EMPTY */

	{
		$$ = nil
		}
	| localKeyword
		{
		$$ = $1
		}
	;

OptFields:
	/* EMPTY */

	{
		$$ = buildLoadDataFields(nil)
		}
	| FieldsOrColumns FieldItemList
		{
		$$ = buildLoadDataFields($2.([]*ast.FieldItem))
		}
	;

FieldsOrColumns:
	fieldsKeyword
	| columnsKeyword
	;

FieldItemList:
	FieldItemList FieldItem
		{
		fieldItems := $1.([]*ast.FieldItem)
		$$ = append(fieldItems, $2.(*ast.FieldItem))
		}
	| FieldItem
		{
		fieldItems := make([]*ast.FieldItem, 1, 1)
		fieldItems[0] = $1.(*ast.FieldItem)
		$$ = fieldItems
		}
	;

FieldItem:
	terminatedKeyword byKeyword stringLiteralToken
		{
		$$ = &ast.FieldItem{Type: ast.Terminated, Value: $3}
		}
	| optionallyKeyword enclosedKeyword byKeyword stringLiteralToken
		{ if !buildDelimitedFieldItem(yylex, ast.Enclosed, $4, &$$) { return 1 } }
	| enclosedKeyword byKeyword stringLiteralToken
		{ if !buildDelimitedFieldItem(yylex, ast.Enclosed, $3, &$$) { return 1 } }
	| escapedKeyword byKeyword stringLiteralToken
		{ if !buildDelimitedFieldItem(yylex, ast.Escaped, $3, &$$) { return 1 } }
	;

OptLines:
	/* EMPTY */

	{

		lines := &ast.LinesClause{}
		lines.Terminated = "\n"
		$$ = lines
		}
	| linesKeyword OptStarting OptLinesTerminated
		{
		$$ = &ast.LinesClause{Starting: $2.(string), Terminated: $3.(string)}
		}
	;

OptStarting:
	/* EMPTY */

	{
		$$ = ""
		}
	| startingKeyword byKeyword stringLiteralToken
		{
		$$ = $3
		}
	;

OptLinesTerminated:
	/* EMPTY */

	{
		$$ = "\n"
		}
	| terminatedKeyword byKeyword stringLiteralToken
		{
		$$ = $3
		}
	;

OptLoadDataSetSpec:
	/* EMPTY */

	{
		$$ = nil
		}
	| setKeyword LoadDataSetList
		{
		$$ = $2
		}
	;

LoadDataSetList:
	LoadDataSetList ',' LoadDataSetItem
		{
		l := $1.([]*ast.Assignment)
		$$ = append(l, $3.(*ast.Assignment))
		}
	| LoadDataSetItem
		{
		$$ = []*ast.Assignment{$1.(*ast.Assignment)}
		}
	;

LoadDataSetItem:
	ColumnRef equalToken ExprOrDefault
		{
		$$ = &ast.Assignment{Target: $1.(*ast.ColumnRef), Expr: $3}
		yyVAL.node.SetSpan(yyVAL.span)
		}
	;

// Lock/Unlock Tables
// See http://dev.mysql.com/doc/refman/5.7/en/lock-tables.html
// All the statement leaves empty. This is used to prevent mysqldump error.
UnlockTablesStmt:
	unlockKeyword TableKeyword
		{
		$$ = &ast.UnlockTableStmt{}
		$$.SetSpan(yyVAL.span)
		}
	;

LockTablesStmt:
	lockKeyword TableKeyword TableLockList
		{
		$$ = &ast.LockTableStmt{}
		$$.SetSpan(yyVAL.span)
		}
	;

TableKeyword:
	tablesKeyword
	| tableKeyword
	;

TableLock:
	TableName LockType
	;

CreateRoleStmt:
	createKeyword roleKeyword OptIfNotExists RoleSpecList
		{
		// See https://dev.mysql.com/doc/refman/8.0/en/create-role.html
$$ = &ast.CreateUserStmt{IsCreateRole: true, IfNotExists: $3.(bool), Specs: $4.([]*ast.UserSpec)}
$$.SetSpan(yyVAL.span)
		}
	;

/* See http://dev.mysql.com/doc/refman/5.7/en/alter-user.html */
AlterUserStmt:
	alterKeyword userKeyword OptIfExists UserSpecList
		{
		$$ = &ast.AlterUserStmt{IfExists: $3.(bool), Specs: $4.([]*ast.UserSpec)}
$$.SetSpan(yyVAL.span)
		}
	| alterKeyword userKeyword OptIfExists userKeyword '(' ')' identifiedKeyword byKeyword AuthString
		{
		auth := &ast.AuthOption{AuthString: $9.(string), ByAuthString: true}
$$ = &ast.AlterUserStmt{IfExists: $3.(bool), CurrentAuth: auth}
$$.SetSpan(yyVAL.span)
		}
	;

UserSpec:
	Username OptAuthOption
		{
		userSpec := &ast.UserSpec{User: $1.(*auth.UserIdentity)}
userSpec.AuthOpt = optionalUserAuth($2)
$$ = userSpec
		}
	;

UserSpecList:
	UserSpec
		{
		$$ = []*ast.UserSpec{$1.(*ast.UserSpec)}
		}
	| UserSpecList ',' UserSpec
		{
		$$ = append($1.([]*ast.UserSpec), $3.(*ast.UserSpec))
		}
	;

OptConnectionOptions:
	/* EMPTY */
	{

		l := []*ast.ResourceOption{}
		$$ = l
		}
	| withKeyword ConnectionOptionList
		{
		$$ = $2
		}
	;

ConnectionOptionList:
	ConnectionOption
		{
		$$ = []*ast.ResourceOption{$1.(*ast.ResourceOption)}
		}
	| ConnectionOptionList ConnectionOption
		{
		l := $1.([]*ast.ResourceOption)
		l = append(l, $2.(*ast.ResourceOption))
		$$ = l
		}
	;

ConnectionOption:
	maxQueriesPerHourKeyword NUM
		{
		$$ = &ast.ResourceOption{Type: ast.MaxQueriesPerHour, Count: $2.(int64)}
		}
	| maxUpdatesPerHourKeyword NUM
		{
		$$ = &ast.ResourceOption{Type: ast.MaxUpdatesPerHour, Count: $2.(int64)}
		}
	| maxConnectionsPerHourKeyword NUM
		{
		$$ = &ast.ResourceOption{Type: ast.MaxConnectionsPerHour, Count: $2.(int64)}
		}
	| maxUserConnectionsKeyword NUM
		{
		$$ = &ast.ResourceOption{Type: ast.MaxUserConnections, Count: $2.(int64)}
		}
	;

OptRequireClause:
	/* EMPTY */
	{

		l := []*ast.TslOption{}
		$$ = l
		}
	| requireKeyword noneKeyword
		{

		tlsOption := &ast.TslOption{}
		tlsOption.Type = ast.TslNone

		$$ = []*ast.TslOption{tlsOption}
		}
	| requireKeyword sslKeyword
		{

		tlsOption := &ast.TslOption{}
		tlsOption.Type = ast.Ssl

		$$ = []*ast.TslOption{tlsOption}
		}
	| requireKeyword x509Keyword
		{

		tlsOption := &ast.TslOption{}
		tlsOption.Type = ast.X509

		$$ = []*ast.TslOption{tlsOption}
		}
	| requireKeyword RequireList
		{
		$$ = $2
		}
	;

RequireList:
	RequireListElement
		{
		$$ = []*ast.TslOption{$1.(*ast.TslOption)}
		}
	| RequireList andKeyword RequireListElement
		{
		l := $1.([]*ast.TslOption)
		l = append(l, $3.(*ast.TslOption))
		$$ = l
		}
	;

RequireListElement:
	issuerKeyword stringLiteralToken
		{
		$$ = &ast.TslOption{Type: ast.Issuer, Value: $2}
		}
	| subjectKeyword stringLiteralToken
		{
		$$ = &ast.TslOption{Type: ast.Subject, Value: $2}
		}
	| cipherKeyword stringLiteralToken
		{
		$$ = &ast.TslOption{Type: ast.Cipher, Value: $2}
		}
	;

OptPasswordOrLockOptionList:
	/* EMPTY */
	{

		l := []*ast.PasswordOrLockOption{}
		$$ = l
		}
	| PasswordOrLockOptionList
		{
		$$ = $1
		}
	;

PasswordOrLockOptionList:
	PasswordOrLockOption
		{
		$$ = []*ast.PasswordOrLockOption{$1.(*ast.PasswordOrLockOption)}
		}
	| PasswordOrLockOptionList PasswordOrLockOption
		{
		l := $1.([]*ast.PasswordOrLockOption)
		l = append(l, $2.(*ast.PasswordOrLockOption))
		$$ = l
		}
	;

PasswordOrLockOption:
	accountKeyword unlockKeyword
		{

		passwordOrLockOption := &ast.PasswordOrLockOption{}
		passwordOrLockOption.Type = ast.Unlock
		$$ = passwordOrLockOption
		}
	| accountKeyword lockKeyword
		{

		passwordOrLockOption := &ast.PasswordOrLockOption{}
		passwordOrLockOption.Type = ast.Lock
		$$ = passwordOrLockOption
		}
	| PasswordExpire
		{

		passwordOrLockOption := &ast.PasswordOrLockOption{}
		passwordOrLockOption.Type = ast.PasswordExpire
		$$ = passwordOrLockOption
		}
	| PasswordExpire intervalKeyword NUM dayKeyword
		{
		$$ = &ast.PasswordOrLockOption{Type: ast.PasswordExpireInterval, Count: $3.(int64)}
		}
	| PasswordExpire neverKeyword
		{

		passwordOrLockOption := &ast.PasswordOrLockOption{}
		passwordOrLockOption.Type = ast.PasswordExpireNever
		$$ = passwordOrLockOption
		}
	| PasswordExpire defaultKeyword
		{

		passwordOrLockOption := &ast.PasswordOrLockOption{}
		passwordOrLockOption.Type = ast.PasswordExpireDefault
		$$ = passwordOrLockOption
		}
	;

PasswordExpire:
	passwordKeyword expireKeyword ClearPasswordExpireOptions
		{
		$$ = nil
		}
	;

ClearPasswordExpireOptions:
	/* EMPTY */

	{
		$$ = nil
		}
	;

OptAuthOption:
	/* EMPTY */

	{
		$$ = nil
		}
	| identifiedKeyword byKeyword AuthString
		{
		$$ = &ast.AuthOption{AuthString: $3.(string), ByAuthString: true}
		}
	| identifiedKeyword withKeyword StringName
		{

		authOption := &ast.AuthOption{}
		authOption.AuthPlugin = $3.(string)
		$$ = authOption
		}
	| identifiedKeyword withKeyword StringName byKeyword AuthString
		{
		$$ = &ast.AuthOption{AuthPlugin: $3.(string), AuthString: $5.(string), ByAuthString: true}
		}
	| identifiedKeyword withKeyword StringName asKeyword HashString
		{
		$$ = &ast.AuthOption{AuthPlugin: $3.(string), HashString: $5.(string), HashStringPresent: true}
		}
	| identifiedKeyword byKeyword passwordKeyword HashString
		{

		authOption := &ast.AuthOption{}
		authOption.HashString = $4.(string)
		$$ = authOption
		}
	;

// Account Management Statements
// https://dev.mysql.com/doc/refman/5.7/en/account-management-sql.html
CreateUserStmt:
	createKeyword userKeyword OptIfNotExists UserSpecList OptRequireClause OptConnectionOptions OptPasswordOrLockOptionList
		{
		// See https://dev.mysql.com/doc/refman/5.7/en/create-user.html
$$ = &ast.CreateUserStmt{IsCreateRole: false, IfNotExists: $3.(bool), Specs: $4.([]*ast.UserSpec), TslOptions: $5.([]*ast.TslOption), ResourceOptions: $6.([]*ast.ResourceOption), PasswordOrLockOptions: $7.([]*ast.PasswordOrLockOption)}
$$.SetSpan(yyVAL.span)
		}
	;

DropRoleStmt:
	dropKeyword roleKeyword OptIfExists RolenameList
		{
		users := make([]*auth.UserIdentity, 0, 10); users = appendRoleUsers(users, $4.([]*auth.RoleIdentity))
$$ = &ast.DropUserStmt{IsDropRole: true, IfExists: $3.(bool), UserList: users}
$$.SetSpan(yyVAL.span)
		}
	;

TableOrTables:
	tableKeyword
	| tablesKeyword
	;

BinlogStmt:
	binlogKeyword stringLiteralToken
		{
		$$ = &ast.BinlogStmt{Str: $2}
$$.SetSpan(yyVAL.span)
		}
	;

OptUndo:
	/* EMPTY */

	{
		$$ = false
		}
	| undoKeyword
		{
		$$ = true
		}
	;

// Set Statement
SetStmt:
	setKeyword OptVariableAssignmentList
		{
		$$ = &ast.SetStmt{Variables: $2.([]*ast.VariableAssignment)}
$$.SetSpan(yyVAL.span)
		}
	/* https://dev.mysql.com/doc/refman/8.0/en/set-variable.html */
	| setKeyword persistKeyword OptVariableAssignmentList
		{
		$$ = &ast.SetStmt{Variables: scopeVariableAssignments($3.([]*ast.VariableAssignment), ast.VariableScopePersist, true)}
$$.SetSpan(yyVAL.span)
		}
	/* https://dev.mysql.com/doc/refman/8.0/en/set-variable.html */
	| setKeyword persistOnlyKeyword OptVariableAssignmentList
		{
		$$ = &ast.SetStmt{Variables: scopeVariableAssignments($3.([]*ast.VariableAssignment), ast.VariableScopePersistOnly, true)}
$$.SetSpan(yyVAL.span)
		}
	| setKeyword passwordKeyword equalToken PasswordValue
		{
		$$ = &ast.SetPwdStmt{Password: $4.(string)}
$$.SetSpan(yyVAL.span)
		}
	| setKeyword passwordKeyword forKeyword Username equalToken PasswordValue
		{
		$$ = &ast.SetPwdStmt{User: $4.(*auth.UserIdentity), Password: $6.(string)}
$$.SetSpan(yyVAL.span)
		}
	| setKeyword globalKeyword transactionKeyword TransactionCharacteristicList
		{
		$$ = &ast.SetStmt{Variables: scopeVariableAssignments($4.([]*ast.VariableAssignment), ast.VariableScopeGlobal, false)}
$$.SetSpan(yyVAL.span)
		}
	| setKeyword sessionKeyword transactionKeyword TransactionCharacteristicList
		{
		$$ = &ast.SetStmt{Variables: scopeVariableAssignments($4.([]*ast.VariableAssignment), ast.VariableScopeSession, false)}
$$.SetSpan(yyVAL.span)
		}
	| setKeyword transactionKeyword TransactionCharacteristicList
		{
		$$ = &ast.SetStmt{Variables: oneShotTransactionAssignments($3.([]*ast.VariableAssignment))}
$$.SetSpan(yyVAL.span)
		}
	;

SetStatementStmt:
	setKeyword statementKeyword StatementAssignmentList forKeyword Statement
		{ if !buildSetStatement(yylex, $5, $3, yyVAL.span, &$$) { return 1 } }
	;

StatementAssignment:
	Identifier equalToken SetExpr
		{
		target := syntaxVariableTarget(yylex, $1, yyS[yypt-2].span, ast.VariableTargetSystem, ast.VariablePrefixNone)
$$ = &ast.VariableAssignment{Target: target, Value: $3}
$$.(*ast.VariableAssignment).SetSpan(yyVAL.span)
		}
	;

StatementAssignmentList:
	StatementAssignment
		{
		$$ = []*ast.VariableAssignment{$1.(*ast.VariableAssignment)}
		}
	| StatementAssignmentList ',' StatementAssignment
		{
		$$ = append($1.([]*ast.VariableAssignment), $3.(*ast.VariableAssignment))
		}
	;

SetRoleStmt:
	setKeyword roleKeyword SetRoleOption
		{
		$$ = $3.(*ast.SetRoleStmt)
		$$.SetSpan(yyVAL.span)
		}
	;

SetDefaultRoleStmt:
	setKeyword defaultKeyword roleKeyword SetDefaultRoleOption toKeyword UsernameList
		{
		setRoleStmt := $4.(*ast.SetRoleStmt); setDefaultRoleStmt := &ast.SetDefaultRoleStmt{SetRoleOpt: setRoleStmt.SetRoleOpt, RoleList: setRoleStmt.RoleList}
setDefaultRoleStmt.UserList = $6.([]*auth.UserIdentity); $$ = setDefaultRoleStmt
$$.SetSpan(yyVAL.span)
		}
	;

SetDefaultRoleOption:
	noneKeyword
		{
		$$ = &ast.SetRoleStmt{SetRoleOpt: ast.SetRoleNone, RoleList: nil}
		}
	| allKeyword
		{
		$$ = &ast.SetRoleStmt{SetRoleOpt: ast.SetRoleAll, RoleList: nil}
		}
	| RolenameList
		{
		$$ = &ast.SetRoleStmt{SetRoleOpt: ast.SetRoleRegular, RoleList: $1.([]*auth.RoleIdentity)}
		}
	;

SetRoleOption:
	allKeyword exceptKeyword RolenameList
		{
		$$ = &ast.SetRoleStmt{SetRoleOpt: ast.SetRoleAllExcept, RoleList: $3.([]*auth.RoleIdentity)}
		}
	| SetDefaultRoleOption
		{
		$$ = $1
		}
	| defaultKeyword
		{
		$$ = &ast.SetRoleStmt{SetRoleOpt: ast.SetRoleDefault, RoleList: nil}
		}
	;

TransactionCharacteristicList:
	TransactionCharacteristic
		{
		$$ = firstTransactionCharacteristics($1)
		}
	| TransactionCharacteristicList ',' TransactionCharacteristic
		{
		$$ = appendTransactionCharacteristics($1, $3)
		}
	;

TransactionCharacteristic:
	isolationKeyword levelKeyword IsolationLevel
		{
		expr := stringLiteral(yylex, $3, yyS[yypt].span)
target := syntaxVariableTarget(yylex, "tx_isolation", loc.InvalidSpan(), ast.VariableTargetSystem, ast.VariablePrefixNone)
$$ = []*ast.VariableAssignment{{Target: target, Value: expr}}
		}
	| readKeyword writeKeyword
		{
		expr := syntaxLiteral(yylex, pkast.LiteralString, "0", yyVAL.span)
target := syntaxVariableTarget(yylex, "tx_read_only", loc.InvalidSpan(), ast.VariableTargetSystem, ast.VariablePrefixNone)
$$ = []*ast.VariableAssignment{{Target: target, Value: expr}}
		}
	| readKeyword onlyKeyword
		{
		expr := syntaxLiteral(yylex, pkast.LiteralString, "1", yyVAL.span)
target := syntaxVariableTarget(yylex, "tx_read_only", loc.InvalidSpan(), ast.VariableTargetSystem, ast.VariablePrefixNone)
$$ = []*ast.VariableAssignment{{Target: target, Value: expr}}
		}
	;

IsolationLevel:
	repeatableKeyword readKeyword
		{
		$$ = ast.RepeatableRead
		}
	| readKeyword committedKeyword
		{
		$$ = ast.ReadCommitted
		}
	| readKeyword uncommittedKeyword
		{
		$$ = ast.ReadUncommitted
		}
	| serializableKeyword
		{
		$$ = ast.Serializable
		}
	;

SetExpr:
	onKeyword
		{
		$$ = stringLiteral(yylex, "ON", yyS[yypt].span)
		}
	| ExprOrDefault
	;

SetAssignmentEq:
	equalToken
	| assignmentToken
	;

VariableAssignment:
	Identifier SetAssignmentEq SetExpr
		{ if !buildSystemVariableAssignment(yylex, $1, $3, yyS[yypt-2].span, yyVAL.span, &$$) { return 1 } }
	| Identifier '.' Identifier SetAssignmentEq SetExpr
		{
		tokenSpan := loc.Cover(yyS[yypt-4].span, yyS[yypt-2].span); target := &ast.VariableTarget{Name: syntaxName(syntaxIdent(yylex, $1, loc.Span{Start: tokenSpan.Start, End: yyS[yypt-2].span.Start - 1}), syntaxIdent(yylex, $3, yyS[yypt-2].span)), Kind: ast.VariableTargetRowField}
target.SetSpan(tokenSpan); $$ = &ast.VariableAssignment{Target: target, Value: $5}
$$.(*ast.VariableAssignment).SetSpan(yyVAL.span)
		}
	| globalKeyword Identifier SetAssignmentEq SetExpr
		{
		target := syntaxVariableTarget(yylex, $2, yyS[yypt-2].span, ast.VariableTargetSystem, ast.VariablePrefixNone)
target.Scope, target.ScopeExplicit = ast.VariableScopeGlobal, true; target.SetSpan(loc.Cover(yyS[yypt-3].span, yyS[yypt-2].span)); $$ = &ast.VariableAssignment{Target: target, Value: $4}
$$.(*ast.VariableAssignment).SetSpan(yyVAL.span)
		}
	| sessionKeyword Identifier SetAssignmentEq SetExpr
		{
		target := syntaxVariableTarget(yylex, $2, yyS[yypt-2].span, ast.VariableTargetSystem, ast.VariablePrefixNone)
target.Scope, target.ScopeExplicit = ast.VariableScopeSession, true; target.SetSpan(loc.Cover(yyS[yypt-3].span, yyS[yypt-2].span)); $$ = &ast.VariableAssignment{Target: target, Value: $4}
$$.(*ast.VariableAssignment).SetSpan(yyVAL.span)
		}
	| localKeyword Identifier SetAssignmentEq SetExpr
		{
		target := syntaxVariableTarget(yylex, $2, yyS[yypt-2].span, ast.VariableTargetSystem, ast.VariablePrefixNone)
target.Scope, target.ScopeExplicit = ast.VariableScopeSession, true; target.SetSpan(loc.Cover(yyS[yypt-3].span, yyS[yypt-2].span)); $$ = &ast.VariableAssignment{Target: target, Value: $4}
$$.(*ast.VariableAssignment).SetSpan(yyVAL.span)
		}
	/* https://dev.mysql.com/doc/refman/8.0/en/set-variable.html */
	| doubleAtIdentifierToken SetAssignmentEq SetExpr
		{
		target := defaultSetSystemScope(syntaxSystemVariableTarget(yylex, $1, yyS[yypt-2].span))
$$ = &ast.VariableAssignment{Target: target, Value: $3}
$$.(*ast.VariableAssignment).SetSpan(yyVAL.span)
		}
	| singleAtIdentifierToken equalToken Expr
		{
		$$ = &ast.VariableAssignment{Target: syntaxAtVariableTarget(yylex, $1, yyS[yypt-2].span), Value: $3}
$$.(*ast.VariableAssignment).SetSpan(yyVAL.span)
		}
	| singleAtIdentifierToken assignmentToken Expr
		{
		$$ = &ast.VariableAssignment{Target: syntaxAtVariableTarget(yylex, $1, yyS[yypt-2].span), Value: $3}
$$.(*ast.VariableAssignment).SetSpan(yyVAL.span)
		}
	| namesKeyword CharsetName
		{
		$$ = &ast.VariableAssignment{Kind: ast.VariableAssignmentNames, Value: stringLiteral(yylex, charsetName(syntaxIdentFromParts(yylex, $2, yyS[yypt].nameSpan)), yyS[yypt].span)}
$$.(*ast.VariableAssignment).SetSpan(yyVAL.span)
		}
	| namesKeyword defaultKeyword
		{
		$$ = &ast.VariableAssignment{Kind: ast.VariableAssignmentNames, Value: &ast.DefaultExpr{}}
$$.(*ast.VariableAssignment).Value.SetSpan(yyS[yypt].span)
$$.(*ast.VariableAssignment).SetSpan(yyVAL.span)
		}
	| namesKeyword CharsetName collateKeyword defaultKeyword
		{
		$$ = &ast.VariableAssignment{Kind: ast.VariableAssignmentNames, Value: stringLiteral(yylex, charsetName(syntaxIdentFromParts(yylex, $2, yyS[yypt-2].nameSpan)), yyS[yypt-2].span)}
$$.(*ast.VariableAssignment).SetSpan(yyVAL.span)
		}
	| namesKeyword CharsetName collateKeyword StringName
		{
		$$ = &ast.VariableAssignment{Kind: ast.VariableAssignmentNames, Value: stringLiteral(yylex, charsetName(syntaxIdentFromParts(yylex, $2, yyS[yypt-2].nameSpan)), yyS[yypt-2].span), ExtendValue: stringLiteral(yylex, $4.(string), yyS[yypt].span)}
$$.(*ast.VariableAssignment).SetSpan(yyVAL.span)
		}
	| CharsetOrCharacterSet SetCharsetName
		{
		$$ = &ast.VariableAssignment{Kind: ast.VariableAssignmentCharset, Value: stringLiteral(yylex, $2.(string), yyS[yypt].span)}
$$.(*ast.VariableAssignment).SetSpan(yyVAL.span)
		}
	| CharsetOrCharacterSet defaultKeyword
		{
		$$ = &ast.VariableAssignment{Kind: ast.VariableAssignmentCharset, Value: &ast.DefaultExpr{}}
$$.(*ast.VariableAssignment).Value.SetSpan(yyS[yypt].span)
$$.(*ast.VariableAssignment).SetSpan(yyVAL.span)
		}
	;

SetCharsetName:
	StringName
		{ if !parseSetCharsetName(yylex, $1, &$$) { return 1 } }
	| binaryKeyword
		{
		$$ = charset.CharsetBin
		}
	;

OptVariableAssignmentList:
	/* EMPTY */

	{
		$$ = []*ast.VariableAssignment{}
		}
	| VariableAssignment
		{
		$$ = []*ast.VariableAssignment{$1.(*ast.VariableAssignment)}
		}
	| OptVariableAssignmentList ',' VariableAssignment
		{
		$$ = append($1.([]*ast.VariableAssignment), $3.(*ast.VariableAssignment))
		}
	;

PasswordValue:
	stringLiteralToken
		{
		$$ = $1
		}
	| passwordKeyword '(' AuthString ')'
		{
		$$ = $3.(string)
		}
	;

AuthString:
	stringLiteralToken
		{
		$$ = $1
		}
	;

// Show Statement
ShowStmt:
	showKeyword ShowTargetFilterable OptShowLikeOrWhere
		{
		stmt := attachShowFilter($2.(*ast.ShowStmt), $3)
stmt.SetSpan(yyVAL.span)
$$ = stmt
		}
	| showKeyword createKeyword viewKeyword TableName
		{
		$$ = &ast.ShowStmt{Tp: ast.ShowCreateView, Table: $4.(*ast.TableName)}
$$.SetSpan(yyVAL.span)
		}
	| showKeyword createKeyword databaseKeyword OptIfNotExists DBName
		{
		stmt := &ast.ShowStmt{Tp: ast.ShowCreateDatabase, IfNotExists: $4.(bool)}
stmt.Database = syntaxIdent(yylex, $5.(string), yyS[yypt].span)
$$ = stmt; $$.SetSpan(yyVAL.span)
		}
	| showKeyword createKeyword tableKeyword TableName
		{
		$$ = &ast.ShowStmt{Tp: ast.ShowCreateTable, Table: $4.(*ast.TableName)}
$$.SetSpan(yyVAL.span)
		}
	| showKeyword createKeyword procedureKeyword TableName
		{
		$$ = &ast.ShowStmt{Tp: ast.ShowCreateProcedure, Table: $4.(*ast.TableName)}
$$.SetSpan(yyVAL.span)
		}
	| showKeyword createKeyword functionKeyword TableName
		{
		$$ = &ast.ShowStmt{Tp: ast.ShowCreateFunction, Table: $4.(*ast.TableName)}
$$.SetSpan(yyVAL.span)
		}
	| showKeyword createKeyword triggerKeyword TableName
		{
		$$ = &ast.ShowStmt{Tp: ast.ShowCreateTrigger, Table: $4.(*ast.TableName)}
$$.SetSpan(yyVAL.span)
		}
	| showKeyword createKeyword eventKeyword TableName
		{
		$$ = &ast.ShowStmt{Tp: ast.ShowCreateEvent, Table: $4.(*ast.TableName)}
$$.SetSpan(yyVAL.span)
		}
	| showKeyword createKeyword userKeyword Username
		{
		$$ = &ast.ShowStmt{Tp: ast.ShowCreateUser, User: $4.(*auth.UserIdentity)}
$$.SetSpan(yyVAL.span)
		}
	| showKeyword grantsKeyword
		{
		$$ = &ast.ShowStmt{Tp: ast.ShowGrants}
$$.SetSpan(yyVAL.span)
		}
	| showKeyword grantsKeyword forKeyword Username OptUsingRoles
		{
		stmt := &ast.ShowStmt{Tp: ast.ShowGrants, User: $4.(*auth.UserIdentity)}
stmt.Roles = showOptionalRoles($5)
$$ = stmt; $$.SetSpan(yyVAL.span)
		}
	| showKeyword masterKeyword statusKeyword
		{
		$$ = &ast.ShowStmt{Tp: ast.ShowMasterStatus}
$$.SetSpan(yyVAL.span)
		}
	| showKeyword replicaKeyword statusKeyword
		{
		$$ = &ast.ShowStmt{Tp: ast.ShowReplicaStatus}
$$.SetSpan(yyVAL.span)
		}
	| showKeyword replicasKeyword
		{
		$$ = &ast.ShowStmt{Tp: ast.ShowReplicas}
$$.SetSpan(yyVAL.span)
		}
	| showKeyword binaryKeyword logKeyword statusKeyword
		{
		$$ = &ast.ShowStmt{Tp: ast.ShowBinaryLogStatus}
$$.SetSpan(yyVAL.span)
		}
	| showKeyword binaryKeyword logsKeyword
		{
		$$ = &ast.ShowStmt{Tp: ast.ShowBinaryLogs}
$$.SetSpan(yyVAL.span)
		}
	| showKeyword OptFull processlistKeyword
		{
		$$ = &ast.ShowStmt{Tp: ast.ShowProcessList, Full: $2.(bool)}
$$.SetSpan(yyVAL.span)
		}
	| showKeyword profilesKeyword
		{
		$$ = &ast.ShowStmt{Tp: ast.ShowProfiles}
$$.SetSpan(yyVAL.span)
		}
	| showKeyword profileKeyword OptShowProfileTypeList OptShowProfileArgs OptQueryLimitClause
		{
		stmt := &ast.ShowStmt{Tp: ast.ShowProfile}
stmt.ShowProfileTypes, stmt.ShowProfileArgs, stmt.ShowProfileLimit = showProfileParts($3, $4, $5)
stmt.SetSpan(yyVAL.span); $$ = stmt
		}
	| showKeyword privilegesKeyword
		{
		$$ = &ast.ShowStmt{Tp: ast.ShowPrivileges}
$$.SetSpan(yyVAL.span)
		}
	| showKeyword warningsKeyword OptQueryLimitClause
		{
		stmt := &ast.ShowStmt{Tp: ast.ShowWarnings, Limit: showOptionalLimit($3)}
stmt.SetSpan(yyVAL.span)
$$ = stmt
		}
	| showKeyword errorsKeyword OptQueryLimitClause
		{
		stmt := &ast.ShowStmt{Tp: ast.ShowErrors, Limit: showOptionalLimit($3)}
stmt.SetSpan(yyVAL.span)
$$ = stmt
		}
	;

OptShowProfileTypeList:
	/* EMPTY */

	{
		$$ = nil
		}
	| ShowProfileTypeList
		{
		$$ = $1
		}
	;

ShowProfileTypeList:
	ShowProfileType
		{
		$$ = []int{$1.(int)}
		}
	| ShowProfileTypeList ',' ShowProfileType
		{
		l := $1.([]int)
		l = append(l, $3.(int))
		$$ = l
		}
	;

ShowProfileType:
	cpuKeyword
		{
		$$ = ast.ProfileTypeCPU
		}
	| memoryKeyword
		{
		$$ = ast.ProfileTypeMemory
		}
	| blockKeyword ioKeyword
		{
		$$ = ast.ProfileTypeBlockIo
		}
	| contextKeyword switchesKeyword
		{
		$$ = ast.ProfileTypeContextSwitch
		}
	| pageKeyword faultsKeyword
		{
		$$ = ast.ProfileTypePageFaults
		}
	| ipcKeyword
		{
		$$ = ast.ProfileTypeIpc
		}
	| swapsKeyword
		{
		$$ = ast.ProfileTypeSwaps
		}
	| sourceKeyword
		{
		$$ = ast.ProfileTypeSource
		}
	| allKeyword
		{
		$$ = ast.ProfileTypeAll
		}
	;

OptShowProfileArgs:
	/* EMPTY */

	{
		$$ = nil
		}
	| forKeyword queryKeyword NUM
		{
		v := $3.(int64)
		$$ = &v
		}
	;

OptUsingRoles:
	/* EMPTY */

	{
		$$ = nil
		}
	| usingKeyword RolenameList
		{
		$$ = $2.([]*auth.RoleIdentity)
		}
	;

ShowIndexKeyword:
	indexKeyword
	| indexesKeyword
	| keysKeyword
	;

FromOrIn:
	fromKeyword
	| inKeyword
	;

ShowTargetFilterable:
	enginesKeyword
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowEngines
		$$ = stmt
		}
	| databasesKeyword
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowDatabases
		$$ = stmt
		}
	| CharsetOrCharacterSet
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowCharset
		$$ = stmt
		}
	| collationKeyword
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowCollation
		$$ = stmt
		}
	| procedureKeyword statusKeyword
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowProcedureStatus
		$$ = stmt
		}
	| OptFull tablesKeyword OptShowDatabaseName
		{
		stmt := &ast.ShowStmt{Tp: ast.ShowTables, Database: syntaxIdentFromParts(yylex, $3, yyS[yypt].nameSpan)}
stmt.Full = $1.(bool)
$$ = stmt
		}
	| openKeyword tablesKeyword OptShowDatabaseName
		{
		$$ = &ast.ShowStmt{Tp: ast.ShowOpenTables, Database: syntaxIdentFromParts(yylex, $3, yyS[yypt].nameSpan)}
		}
	| tableKeyword statusKeyword OptShowDatabaseName
		{
		$$ = &ast.ShowStmt{Tp: ast.ShowTableStatus, Database: syntaxIdentFromParts(yylex, $3, yyS[yypt].nameSpan)}
		}
	| ShowIndexKeyword FromOrIn TableName
		{
		$$ = &ast.ShowStmt{Tp: ast.ShowIndex, Table: $3.(*ast.TableName)}
		}
	| ShowIndexKeyword FromOrIn Identifier FromOrIn Identifier
		{
		stmt := &ast.ShowStmt{Tp: ast.ShowIndex}; name := syntaxName(syntaxIdent(yylex, $5, yyS[yypt].span), syntaxIdent(yylex, $3, yyS[yypt-2].span))
table := &ast.TableName{BaseTableRef: pkast.BaseTableRef{Name: name}}; table.SetSpan(name.Span)
stmt.Table = table; $$ = stmt
		}
	| OptFull columnsKeyword ShowTableTarget OptShowDatabaseName
		{
		stmt := &ast.ShowStmt{Tp: ast.ShowColumns, Table: $3.(*ast.TableName)}
stmt.Database = syntaxIdentFromParts(yylex, $4, yyS[yypt].nameSpan)
stmt.Full = $1.(bool); $$ = stmt
		}
	| OptFull fieldsKeyword ShowTableTarget OptShowDatabaseName
		{
		stmt := &ast.ShowStmt{Tp: ast.ShowColumns, Table: $3.(*ast.TableName)}
stmt.Database = syntaxIdentFromParts(yylex, $4, yyS[yypt].nameSpan)
stmt.Full = $1.(bool); $$ = stmt
		}
	| OptShowScope variablesKeyword
		{
		$$ = &ast.ShowStmt{Tp: ast.ShowVariables, GlobalScope: $1.(bool)}
		}
	| OptShowScope statusKeyword
		{
		$$ = &ast.ShowStmt{Tp: ast.ShowStatus, GlobalScope: $1.(bool)}
		}
	| triggersKeyword OptShowDatabaseName
		{
		$$ = &ast.ShowStmt{Tp: ast.ShowTriggers, Database: syntaxIdentFromParts(yylex, $2, yyS[yypt].nameSpan)}
		}
	| functionKeyword statusKeyword
		{

		// This statement is similar to SHOW PROCEDURE STATUS but for stored functions.
		// See http://dev.mysql.com/doc/refman/5.7/en/show-function-status.html
		// We do not support neither stored functions nor stored procedures.
		// So we reuse show procedure status process logic.
		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowProcedureStatus
		$$ = stmt
		}
	| eventsKeyword OptShowDatabaseName
		{
		$$ = &ast.ShowStmt{Tp: ast.ShowEvents, Database: syntaxIdentFromParts(yylex, $2, yyS[yypt].nameSpan)}
		}
	| pluginsKeyword
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowPlugins
		$$ = stmt
		}
	;

OptShowLikeOrWhere:
	/* EMPTY */

	{
		$$ = nil
		}
	| likeKeyword SimpleExpr
		{
		$$ = &ast.PatternLikeExpr{Pattern: $2, Escape: '\\'}
$$.(*ast.PatternLikeExpr).SetSpan(yyVAL.span)
		}
	| whereKeyword Expr
		{
		$$ = $2
		}
	;

OptShowScope:
	/* EMPTY */

	{
		$$ = false
		}
	| globalKeyword
		{
		$$ = true
		}
	| sessionKeyword
		{
		$$ = false
		}
	| localKeyword
		{
		$$ = false
		}
	;

// Prepared statements
// Prepared Statement Start
// See https://dev.mysql.com/doc/refman/5.7/en/prepare.html
// Example:
// PREPARE stmt_name FROM 'SELECT SQRT(POW(?,2) + POW(?,2)) AS hypotenuse';
// OR
// SET @s = 'SELECT SQRT(POW(?,2) + POW(?,2)) AS hypotenuse';
// PREPARE stmt_name FROM @s;
PrepareStmt:
	prepareKeyword Identifier fromKeyword PrepareSQL
		{
		text, present, variable := prepareSQLParts($4)
stmt := &ast.PrepareStmt{Name: syntaxIdent(yylex, $2, yyS[yypt-2].span), SQLText: text, SQLTextPresent: present, SQLVar: variable}
stmt.SetSpan(yyVAL.span); $$ = stmt
		}
	;

PrepareSQL:
	stringLiteralToken
		{
		$$ = $1
		}
	| UserVariable
		{
		$$ = $1.(interface{})
		}
	;

/*
 * See https://dev.mysql.com/doc/refman/5.7/en/execute.html
 * Example:
 * EXECUTE stmt1 USING @a, @b;
 * OR
 * EXECUTE stmt1;
 */
ExecuteStmt:
	executeKeyword Identifier OptExecuteUsing
		{
		stmt := &ast.ExecuteStmt{Name: syntaxIdent(yylex, $2, yyS[yypt-1].span)}
stmt.UsingVars = $3.([]ast.ExprNode)
stmt.SetSpan(yyVAL.span); $$ = stmt
		}
	| executeKeyword immediateKeyword Expr OptExecuteUsing
		{
		stmt := &ast.ExecuteStmt{Name: lex.Ident{Span: loc.InvalidSpan()}, SQLExpr: $3}
stmt.UsingVars = $4.([]ast.ExprNode)
stmt.SetSpan(yyVAL.span); $$ = stmt
		}
	;

OptExecuteUsing:
	/* EMPTY */

	{
		$$ = []ast.ExprNode(nil)
		}
	| usingKeyword ExecuteUsingList
		{
		$$ = $2
		}
	;

ExecuteUsingList:
	ExprOrDefault
		{
		$$ = []ast.ExprNode{$1}
		}
	| ExecuteUsingList ',' ExprOrDefault
		{
		$$ = append($1.([]ast.ExprNode), $3)
		}
	;

/*
 * See https://dev.mysql.com/doc/refman/5.0/en/deallocate-prepare.html
 */
DeallocateStmt:
	DeallocateKeyword prepareKeyword Identifier
		{
		stmt := &ast.DeallocateStmt{Name: syntaxIdent(yylex, $3, yyS[yypt].span)}
stmt.SetSpan(yyVAL.span)
$$ = stmt
		}
	;

DeallocateKeyword:
	deallocateKeyword
	| dropKeyword
	;

// Table maintenance
TruncateTableStmt:
	truncateKeyword OptTable TableName
		{
		$$ = &ast.TruncateTableStmt{Table: $3.(*ast.TableName)}
$$.SetSpan(yyVAL.span)
		}
	;

OptTable:
	/* EMPTY */

	{

		}
	| tableKeyword
	;

LockType:
	readKeyword
	| readKeyword localKeyword
	| writeKeyword
	;

TableLockList:
	TableLock
	| TableLockList ',' TableLock
	;

// Kill Statement
// See https://dev.mysql.com/doc/refman/5.7/en/kill.html
KillStmt:
	killKeyword OptKillTarget Expr
		{
		query, expr := $2.(bool), $3
stmt := foldKillLiteral(&ast.KillStmt{Query: query, Expr: expr})
stmt.SetSpan(yyVAL.span); $$ = stmt
		}
	;

OptKillTarget:
	/* EMPTY */
	%prec emptyPrecedence
		{
		$$ = false
		}
	| connectionKeyword
		{
		$$ = false
		}
	| queryKeyword
		{
		$$ = true
		}
	;

// Replication and administration statements.
// Each production follows the syntax documented by MySQL 8.0/8.4 and
// MariaDB; the corresponding manual page is linked above the rule.
/* https://dev.mysql.com/doc/refman/8.0/en/start-slave.html */
ReplicaControlStmt:
	startKeyword slaveKeyword ReplicaStartSuffix
		{
		suffix := $3.(*ast.ReplicaSuffix)
$$ = &ast.ReplicaControlStmt{Start: true, Replica: false, All: false, Threads: suffix.Threads, UntilOptions: suffix.UntilOptions, UntilAfterGaps: suffix.UntilAfterGaps, ConnectionOptions: suffix.ConnectionOptions, ConnectionName: suffix.ConnectionName, HasConnectionName: suffix.HasConnectionName, Channel: suffix.Channel, HasChannel: suffix.HasChannel, ChannelBeforeUntil: suffix.ChannelBeforeUntil}
$$.SetSpan(yyVAL.span)
		}
	/* https://dev.mysql.com/doc/refman/8.4/en/start-replica.html */
	| startKeyword replicaKeyword ReplicaStartSuffix
		{
		suffix := $3.(*ast.ReplicaSuffix)
$$ = &ast.ReplicaControlStmt{Start: true, Replica: true, All: false, Threads: suffix.Threads, UntilOptions: suffix.UntilOptions, UntilAfterGaps: suffix.UntilAfterGaps, ConnectionOptions: suffix.ConnectionOptions, ConnectionName: suffix.ConnectionName, HasConnectionName: suffix.HasConnectionName, Channel: suffix.Channel, HasChannel: suffix.HasChannel, ChannelBeforeUntil: suffix.ChannelBeforeUntil}
$$.SetSpan(yyVAL.span)
		}
	/* https://dev.mysql.com/doc/refman/8.0/en/stop-slave.html */
	| stopKeyword slaveKeyword ReplicaStopSuffix
		{
		suffix := $3.(*ast.ReplicaSuffix)
$$ = &ast.ReplicaControlStmt{Start: false, Replica: false, All: false, Threads: suffix.Threads, UntilOptions: suffix.UntilOptions, UntilAfterGaps: suffix.UntilAfterGaps, ConnectionOptions: suffix.ConnectionOptions, ConnectionName: suffix.ConnectionName, HasConnectionName: suffix.HasConnectionName, Channel: suffix.Channel, HasChannel: suffix.HasChannel, ChannelBeforeUntil: suffix.ChannelBeforeUntil}
$$.SetSpan(yyVAL.span)
		}
	/* https://dev.mysql.com/doc/refman/8.4/en/stop-replica.html */
	| stopKeyword replicaKeyword ReplicaStopSuffix
		{
		suffix := $3.(*ast.ReplicaSuffix)
$$ = &ast.ReplicaControlStmt{Start: false, Replica: true, All: false, Threads: suffix.Threads, UntilOptions: suffix.UntilOptions, UntilAfterGaps: suffix.UntilAfterGaps, ConnectionOptions: suffix.ConnectionOptions, ConnectionName: suffix.ConnectionName, HasConnectionName: suffix.HasConnectionName, Channel: suffix.Channel, HasChannel: suffix.HasChannel, ChannelBeforeUntil: suffix.ChannelBeforeUntil}
$$.SetSpan(yyVAL.span)
		}
	/* https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/replication-statements/start-replica */
	| startKeyword allKeyword slavesKeyword OptReplicaThread
		{
		$$ = &ast.ReplicaControlStmt{Start: true, Replica: false, All: true, Threads: $4.([]string)}
$$.SetSpan(yyVAL.span)
		}
	/* https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/replication-statements/start-replica */
	| startKeyword allKeyword replicasKeyword OptReplicaThread
		{
		$$ = &ast.ReplicaControlStmt{Start: true, Replica: true, All: true, Threads: $4.([]string)}
$$.SetSpan(yyVAL.span)
		}
	/* https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/replication-statements/stop-replica */
	| stopKeyword allKeyword slavesKeyword OptReplicaThread
		{
		$$ = &ast.ReplicaControlStmt{Start: false, Replica: false, All: true, Threads: $4.([]string)}
$$.SetSpan(yyVAL.span)
		}
	/* https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/replication-statements/stop-replica */
	| stopKeyword allKeyword replicasKeyword OptReplicaThread
		{
		$$ = &ast.ReplicaControlStmt{Start: false, Replica: true, All: true, Threads: $4.([]string)}
$$.SetSpan(yyVAL.span)
		}
	;

/* https://dev.mysql.com/doc/refman/8.4/en/start-replica.html */
/* https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/replication-statements/start-replica */
ReplicaStartSuffix:
	ReplicationLiteralMode OptReplicaConnectionName OptReplicaThread OptReplicaStartTail
		{ if !finishReplicaStartSuffix(yylex, $2, $4, $3, &$$) { return 1 } }
	;

/* https://dev.mysql.com/doc/refman/8.4/en/start-replica.html */
OptReplicaStartTail:
	/* EMPTY */

	{
		$$ = &ast.ReplicaSuffix{}
		}
	| ReplicaUntil OptReplicaConnectionOptions OptReplicaChannel
		{
		$$ = mergeReplicaStartTail($1, $3, $2, false)
		}
	| ReplicaConnectionOptions OptReplicaChannel
		{
		suffix := $2.(*ast.ReplicaSuffix)
		suffix.ConnectionOptions = $1.([]*ast.ReplicationOption)
		$$ = suffix
		}
	/* MariaDB places FOR CHANNEL before UNTIL.
   https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/replication-statements/start-replica */
	| ReplicaChannel OptReplicaUntil
		{
		$$ = mergeReplicaStartTail($1, $2, nil, true)
		}
	;

/* https://dev.mysql.com/doc/refman/8.4/en/stop-replica.html */
/* https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/replication-statements/stop-replica */
ReplicaStopSuffix:
	OptReplicaConnectionName OptReplicaThread OptReplicaChannel
		{ if !finishReplicaStopSuffix(yylex, $1, $3, $2, &$$) { return 1 } }
	;

/* https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/replication-statements/change-master-to */
OptReplicaConnectionName:
	/* EMPTY */

	{
		$$ = &ast.ReplicaSuffix{}
		}
	| stringLiteralToken
		{
		$$ = &ast.ReplicaSuffix{ConnectionName: $1, HasConnectionName: true}
		}
	;

/* https://dev.mysql.com/doc/refman/8.4/en/start-replica.html */
OptReplicaThread:
	/* EMPTY */

	{
		$$ = []string{}
		}
	| ReplicaThreadList
	;

/* https://dev.mysql.com/doc/refman/8.4/en/start-replica.html */
ReplicaThreadList:
	ReplicaThread
		{
		$$ = []string{$1}
		}
	| ReplicaThreadList ',' ReplicaThread
		{
		$$ = append($1.([]string), $3)
		}
	;

/* https://dev.mysql.com/doc/refman/8.4/en/start-replica.html */
ReplicaThread:
	ioThreadKeyword
		{
		$$ = "IO_THREAD"
		}
	| sqlThreadKeyword
		{
		$$ = "SQL_THREAD"
		}
	;

/* https://dev.mysql.com/doc/refman/8.4/en/start-replica.html */
OptReplicaUntil:
	/* EMPTY */

	{
		$$ = &ast.ReplicaSuffix{}
		}
	| ReplicaUntil
	;

/* https://dev.mysql.com/doc/refman/8.4/en/start-replica.html */
/* https://dev.mysql.com/doc/refman/8.0/en/start-replica.html */
ReplicaUntil:
	untilKeyword ReplicaUntilFileOptionList
		{ if !buildReplicaUntil(yylex, $2, &$$) { return 1 } }
	| untilKeyword sqlBeforeGtidsKeyword equalToken stringLiteralToken
		{
		opt := &ast.ReplicationOption{Name: syntaxIdent(yylex, $2, yyS[yypt-2].span), Expr: stringLiteral(yylex, $4, yyS[yypt].span)}
opt.SetSpan(loc.Cover(yyS[yypt-2].span, yyS[yypt].span))
$$ = &ast.ReplicaSuffix{UntilOptions: []*ast.ReplicationOption{opt}}
		}
	| untilKeyword sqlAfterGtidsKeyword equalToken stringLiteralToken
		{
		opt := &ast.ReplicationOption{Name: syntaxIdent(yylex, $2, yyS[yypt-2].span), Expr: stringLiteral(yylex, $4, yyS[yypt].span)}
opt.SetSpan(loc.Cover(yyS[yypt-2].span, yyS[yypt].span))
$$ = &ast.ReplicaSuffix{UntilOptions: []*ast.ReplicationOption{opt}}
		}
	| untilKeyword sqlAfterMtsGapsKeyword
		{

		suffix := &ast.ReplicaSuffix{}
		suffix.UntilAfterGaps = true
		$$ = suffix
		}
	/* https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/replication-statements/start-replica */
	| untilKeyword masterGTIDPosKeyword equalToken stringLiteralToken
		{
		opt := &ast.ReplicationOption{Name: syntaxIdent(yylex, $2, yyS[yypt-2].span), Expr: stringLiteral(yylex, $4, yyS[yypt].span)}
opt.SetSpan(loc.Cover(yyS[yypt-2].span, yyS[yypt].span))
$$ = &ast.ReplicaSuffix{UntilOptions: []*ast.ReplicationOption{opt}}
		}
	;

/* https://dev.mysql.com/doc/refman/8.4/en/start-replica.html */
ReplicaUntilFileOptionList:
	ReplicationFileOption
		{
		$$ = []*ast.ReplicationOption{$1.(*ast.ReplicationOption)}
		}
	| ReplicaUntilFileOptionList ',' ReplicationFileOption
		{
		$$ = append($1.([]*ast.ReplicationOption), $3.(*ast.ReplicationOption))
		}
	;

/* https://dev.mysql.com/doc/refman/8.4/en/start-replica.html */
OptReplicaConnectionOptions:
	/* EMPTY */

	{
		$$ = []*ast.ReplicationOption(nil)
		}
	| ReplicaConnectionOptions
	;

/* https://dev.mysql.com/doc/refman/8.4/en/start-replica.html */
ReplicaConnectionOptions:
	userKeyword equalToken stringLiteralToken OptReplicaPassword OptReplicaDefaultAuth OptReplicaPluginDir
		{
		head := &ast.ReplicationOption{Name: syntaxIdent(yylex, $1, yyS[yypt-5].span), Expr: stringLiteral(yylex, $3, yyS[yypt-3].span)}
head.SetSpan(loc.Cover(yyS[yypt-5].span, yyS[yypt-3].span))
$$ = appendReplicaConnectionOptions(head, $4, $5, $6)
		}
	| passwordKeyword equalToken stringLiteralToken OptReplicaDefaultAuth OptReplicaPluginDir
		{
		head := &ast.ReplicationOption{Name: syntaxIdent(yylex, $1, yyS[yypt-4].span), Expr: stringLiteral(yylex, $3, yyS[yypt-2].span)}
head.SetSpan(loc.Cover(yyS[yypt-4].span, yyS[yypt-2].span))
$$ = appendReplicaConnectionOptions(head, $4, $5)
		}
	| defaultAuthKeyword equalToken stringLiteralToken OptReplicaPluginDir
		{
		head := &ast.ReplicationOption{Name: syntaxIdent(yylex, $1, yyS[yypt-3].span), Expr: stringLiteral(yylex, $3, yyS[yypt-1].span)}
head.SetSpan(loc.Cover(yyS[yypt-3].span, yyS[yypt-1].span))
$$ = append([]*ast.ReplicationOption{head}, $4.([]*ast.ReplicationOption)...)
		}
	| pluginDirKeyword equalToken stringLiteralToken
		{
		opt := &ast.ReplicationOption{Name: syntaxIdent(yylex, $1, yyS[yypt-2].span), Expr: stringLiteral(yylex, $3, yyS[yypt].span)}
opt.SetSpan(yyVAL.span)
$$ = []*ast.ReplicationOption{opt}
		}
	;

/* https://dev.mysql.com/doc/refman/8.4/en/start-replica.html */
OptReplicaPassword:
	/* EMPTY */

	{
		$$ = []*ast.ReplicationOption(nil)
		}
	| passwordKeyword equalToken stringLiteralToken
		{
		opt := &ast.ReplicationOption{Name: syntaxIdent(yylex, $1, yyS[yypt-2].span), Expr: stringLiteral(yylex, $3, yyS[yypt].span)}
opt.SetSpan(yyVAL.span)
$$ = []*ast.ReplicationOption{opt}
		}
	;

/* https://dev.mysql.com/doc/refman/8.4/en/start-replica.html */
OptReplicaDefaultAuth:
	/* EMPTY */

	{
		$$ = []*ast.ReplicationOption(nil)
		}
	| defaultAuthKeyword equalToken stringLiteralToken
		{
		opt := &ast.ReplicationOption{Name: syntaxIdent(yylex, $1, yyS[yypt-2].span), Expr: stringLiteral(yylex, $3, yyS[yypt].span)}
opt.SetSpan(yyVAL.span)
$$ = []*ast.ReplicationOption{opt}
		}
	;

/* https://dev.mysql.com/doc/refman/8.4/en/start-replica.html */
OptReplicaPluginDir:
	/* EMPTY */

	{
		$$ = []*ast.ReplicationOption(nil)
		}
	| pluginDirKeyword equalToken stringLiteralToken
		{
		opt := &ast.ReplicationOption{Name: syntaxIdent(yylex, $1, yyS[yypt-2].span), Expr: stringLiteral(yylex, $3, yyS[yypt].span)}
opt.SetSpan(yyVAL.span)
$$ = []*ast.ReplicationOption{opt}
		}
	;

/* https://dev.mysql.com/doc/refman/8.4/en/start-replica.html */
OptReplicaChannel:
	/* EMPTY */

	{
		$$ = &ast.ReplicaSuffix{}
		}
	| ReplicaChannel
	;

/* https://dev.mysql.com/doc/refman/8.4/en/start-replica.html */
ReplicaChannel:
	forKeyword channelKeyword stringLiteralToken
		{
		$$ = &ast.ReplicaSuffix{Channel: $3, HasChannel: true}
		}
	;

/* https://dev.mysql.com/doc/refman/8.4/en/reset-replica.html */
OptChannel:
	/* EMPTY */

	{
		$$ = &ast.ResetSuffix{}
		}
	| forKeyword channelKeyword stringLiteralToken
		{
		$$ = &ast.ResetSuffix{Channel: $3, HasChannel: true}
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/change-master-to.html */
/* https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/replication-statements/change-master-to */
ChangeMasterStmt:
	changeKeyword masterKeyword ReplicationLiteralMode OptReplicaConnectionName toKeyword ReplicationOptionList OptReplicaChannel
		{ if !buildChangeMaster(yylex, $4, $7, $6, yyVAL.span, &$$) { return 1 } }
	/* https://dev.mysql.com/doc/refman/8.4/en/change-replication-source-to.html */ /* MySQL 8.0 also accepts MASTER_* aliases with this spelling.
   https://dev.mysql.com/doc/refman/8.0/en/change-replication-source-to.html */
	| changeKeyword replicationKeyword sourceKeyword ReplicationLiteralMode toKeyword ReplicationOptionList OptReplicaChannel
		{ if !buildChangeSource(yylex, $7, $6, yyVAL.span, &$$) { return 1 } }
	;

/* Integer replication options convert token text using my_strtoll10 rather than
   NUM_literal's decimal/float evaluation; heartbeat periods are the exception.
   https://dev.mysql.com/doc/refman/8.4/en/change-replication-source-to.html
   https://github.com/mysql/mysql-server/blob/8.4/sql/sql_yacc.yy
   https://github.com/MariaDB/server/blob/12.3/sql/sql_yacc.yy */
ReplicationLiteralMode:
	/* EMPTY */
	{

		yylex.(*scanner).replicationNumbers = true
		$$ = nil
		}
	;

/* https://dev.mysql.com/doc/refman/8.4/en/change-replication-source-to.html */
/* https://dev.mysql.com/doc/refman/8.0/en/change-master-to.html */
/* https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/replication-statements/change-master-to */
ReplicationOptionList:
	ReplicationOption
		{
		$$ = []*ast.ReplicationOption{$1.(*ast.ReplicationOption)}
		}
	| ReplicationOptionList ',' ReplicationOption
		{
		$$ = append($1.([]*ast.ReplicationOption), $3.(*ast.ReplicationOption))
		}
	;

/* https://dev.mysql.com/doc/refman/8.4/en/change-replication-source-to.html */
/* https://dev.mysql.com/doc/refman/8.0/en/change-master-to.html */
ReplicationOption:
	ReplicationStringOptionName equalToken stringLiteralToken
		{
		$$ = &ast.ReplicationOption{Name: syntaxIdent(yylex, $1, yyS[yypt-2].span), Expr: stringLiteral(yylex, $3, yyS[yypt].span)}
$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| ReplicationTLSCipherSuitesOptionName equalToken ReplicationStringOrNullValue
		{
		$$ = &ast.ReplicationOption{Name: syntaxIdent(yylex, $1, yyS[yypt-2].span), Expr: $3}
$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| ReplicationNumericOptionName equalToken ReplicationUnsignedValue
		{
		$$ = &ast.ReplicationOption{Name: syntaxIdent(yylex, $1, yyS[yypt-2].span), Expr: $3}
$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| sourceHeartbeatPeriodKeyword equalToken ReplicationNumber
		{
		$$ = &ast.ReplicationOption{Name: syntaxIdent(yylex, $1, yyS[yypt-2].span), Expr: $3}
$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| ReplicationBooleanOptionName equalToken ReplicationUnsignedValue
		{
		$$ = &ast.ReplicationOption{Name: syntaxIdent(yylex, $1, yyS[yypt-2].span), Expr: $3}
$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| requireRowFormatKeyword equalToken ReplicationBinaryValue
		{
		$$ = &ast.ReplicationOption{Name: syntaxIdent(yylex, $1, yyS[yypt-2].span), Expr: $3}
$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| ReplicationStrictBinaryOptionName equalToken ReplicationStrictBinaryValue
		{
		$$ = &ast.ReplicationOption{Name: syntaxIdent(yylex, $1, yyS[yypt-2].span), Expr: $3}
$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| ReplicationIDListOptionName equalToken '(' OptReplicationIDList ')'
		{
		name := syntaxIdent(yylex, $1, yyS[yypt-4].span)
$$ = &ast.ReplicationOption{Name: name, Expr: &ast.ReplicationOptionValue{Values: $4.([]ast.ExprNode)}}
$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| requireTablePrimaryKeyCheckKeyword equalToken ReplicationPrimaryKeyCheckValue
		{
		$$ = &ast.ReplicationOption{Name: syntaxIdent(yylex, $1, yyS[yypt-2].span), Expr: $3}
$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| assignGtidsToAnonymousTransactionsKeyword equalToken ReplicationAssignGTIDValue
		{
		$$ = &ast.ReplicationOption{Name: syntaxIdent(yylex, $1, yyS[yypt-2].span), Expr: $3}
$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| privilegeChecksUserKeyword equalToken ReplicationPrivilegeValue
		{
		$$ = &ast.ReplicationOption{Name: syntaxIdent(yylex, $1, yyS[yypt-2].span), Expr: $3}
$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| ReplicationFileOption /* https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/replication-statements/change-master-to */
	| ReplicationStringDefaultOptionName equalToken ReplicationStringOrDefaultValue
		{
		$$ = &ast.ReplicationOption{Name: syntaxIdent(yylex, $1, yyS[yypt-2].span), Expr: $3}
$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| ReplicationNumericDefaultOptionName equalToken ReplicationUnsignedOrDefaultValue
		{
		$$ = &ast.ReplicationOption{Name: syntaxIdent(yylex, $1, yyS[yypt-2].span), Expr: $3}
$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| masterHeartbeatPeriodKeyword equalToken ReplicationNumberOrDefaultValue
		{
		$$ = &ast.ReplicationOption{Name: syntaxIdent(yylex, $1, yyS[yypt-2].span), Expr: $3}
$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| ReplicationMariaBooleanDefaultOptionName equalToken ReplicationBoolOrDefaultValue
		{
		$$ = &ast.ReplicationOption{Name: syntaxIdent(yylex, $1, yyS[yypt-2].span), Expr: $3}
$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| ReplicationMariaBooleanOptionName equalToken ReplicationBoolValue
		{
		$$ = &ast.ReplicationOption{Name: syntaxIdent(yylex, $1, yyS[yypt-2].span), Expr: $3}
$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| masterUseGTIDKeyword equalToken ReplicationUseGTIDValue
		{
		$$ = &ast.ReplicationOption{Name: syntaxIdent(yylex, $1, yyS[yypt-2].span), Expr: $3}
$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	;

/* https://dev.mysql.com/doc/refman/8.4/en/change-replication-source-to.html */
/* https://dev.mysql.com/doc/refman/8.0/en/change-master-to.html */
ReplicationStringOptionName:
	masterHostKeyword
	| sourceHostKeyword
	| masterBindKeyword
	| sourceBindKeyword
	| masterUserKeyword
	| sourceUserKeyword
	| masterPasswordKeyword
	| sourcePasswordKeyword
	| sourceSSLCaKeyword
	| sourceSSLCapathKeyword
	| sourceSSLCertKeyword
	| sourceSSLCipherKeyword
	| sourceSSLKeyKeyword
	| sourceSSLCrlKeyword
	| sourceSSLCrlpathKeyword
	| masterTLSVersionKeyword
	| sourceTLSVersionKeyword
	| masterPublicKeyPathKeyword
	| sourcePublicKeyPathKeyword
	| networkNamespaceKeyword
	| masterCompressionAlgorithmsKeyword
	| sourceCompressionAlgorithmsKeyword
	;

/* https://dev.mysql.com/doc/refman/8.0/en/change-master-to.html */
/* https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/replication-statements/change-master-to */
ReplicationStringDefaultOptionName:
	masterSSLCaKeyword
	| masterSSLCapathKeyword
	| masterSSLCertKeyword
	| masterSSLCipherKeyword
	| masterSSLKeyKeyword
	| masterSSLCrlKeyword
	| masterSSLCrlpathKeyword
	;

/* https://dev.mysql.com/doc/refman/8.4/en/change-replication-source-to.html */
/* https://dev.mysql.com/doc/refman/8.0/en/change-master-to.html */
ReplicationTLSCipherSuitesOptionName:
	masterTLSCiphersuitesKeyword
	| sourceTLSCiphersuitesKeyword
	;

/* https://dev.mysql.com/doc/refman/8.4/en/change-replication-source-to.html */
/* https://dev.mysql.com/doc/refman/8.0/en/change-master-to.html */
ReplicationNumericOptionName:
	masterPortKeyword
	| sourcePortKeyword
	| sourceConnectRetryKeyword
	| sourceRetryCountKeyword
	| masterDelayKeyword
	| sourceDelayKeyword
	| masterZstdCompressionLevelKeyword
	| sourceZstdCompressionLevelKeyword
	;

/* https://dev.mysql.com/doc/refman/8.0/en/change-master-to.html */
/* https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/replication-statements/change-master-to */
ReplicationNumericDefaultOptionName:
	masterConnectRetryKeyword
	| masterRetryCountKeyword
	;

/* https://dev.mysql.com/doc/refman/8.4/en/change-replication-source-to.html */
/* https://dev.mysql.com/doc/refman/8.0/en/change-master-to.html */
ReplicationBooleanOptionName:
	sourceSSLKeyword
	| sourceSSLVerifyServerCertKeyword
	| masterAutoPositionKeyword
	| sourceAutoPositionKeyword
	| getMasterPublicKeyKeyword
	| getSourcePublicKeyKeyword
	;

/* https://dev.mysql.com/doc/refman/8.0/en/change-master-to.html */
/* https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/replication-statements/change-master-to */
ReplicationMariaBooleanDefaultOptionName:
	masterSSLKeyword
	| masterSSLVerifyServerCertKeyword
	;

/* https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/replication-statements/change-master-to */
/* https://github.com/MariaDB/server/blob/12.3/sql/lex.h */
ReplicationMariaBooleanOptionName:
	masterDemoteToSlaveKeyword
	| masterDemoteToReplicaKeyword
	;

/* https://dev.mysql.com/doc/refman/8.4/en/change-replication-source-to.html */
ReplicationStrictBinaryOptionName:
	gtidOnlyKeyword
	| sourceConnectionAutoFailoverKeyword
	;

/* https://dev.mysql.com/doc/refman/8.4/en/change-replication-source-to.html */
/* https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/replication-statements/change-master-to */
ReplicationIDListOptionName:
	ignoreServerIdsKeyword
	| doDomainIdsKeyword
	| ignoreDomainIdsKeyword
	;

/* https://dev.mysql.com/doc/refman/8.4/en/change-replication-source-to.html */
ReplicationStringOrNullValue:
	stringLiteralToken
		{
		$$ = stringLiteral(yylex, $1, yyS[yypt].span)
		}
	| nullKeyword
		{
		$$ = syntaxLiteral(yylex, pkast.LiteralNull, "null", yyS[yypt].span)
		}
	;

/* https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/replication-statements/change-master-to */
ReplicationStringOrDefaultValue:
	stringLiteralToken
		{
		$$ = stringLiteral(yylex, $1, yyS[yypt].span)
		}
	| defaultKeyword
		{
		$$ = &ast.DefaultExpr{}
		}
	;

/* https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/replication-statements/change-master-to */
ReplicationNumberOrDefaultValue:
	ReplicationNumber
	| defaultKeyword
		{
		$$ = &ast.DefaultExpr{}
		}
	;

/* https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/replication-statements/change-master-to */
ReplicationUnsignedOrDefaultValue:
	ReplicationUnsignedValue
	| defaultKeyword
		{
		$$ = &ast.DefaultExpr{}
		}
	;

/* https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/replication-statements/change-master-to */
ReplicationBoolOrDefaultValue:
	ReplicationBoolValue
	| defaultKeyword
		{
		$$ = &ast.DefaultExpr{}
		}
	;

/* https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/replication-statements/change-master-to */
ReplicationBoolValue:
	ReplicationUnsignedValue
	| trueKeyword
		{
		$$ = syntaxLiteral(yylex, pkast.LiteralBoolean, "true", yyS[yypt].span)
		}
	| falseKeyword
		{
		$$ = syntaxLiteral(yylex, pkast.LiteralBoolean, "false", yyS[yypt].span)
		}
	;

/* https://dev.mysql.com/doc/refman/8.4/en/change-replication-source-to.html */
ReplicationBinaryValue:
	ReplicationUnsignedValue
		{ if !buildReplicationBoolean(yylex, $1, &$$) { return 1 } }
	;

/* https://dev.mysql.com/doc/refman/8.4/en/change-replication-source-to.html */
ReplicationStrictBinaryValue:
	NUM
		{ if !buildStrictNumericReplicationBoolean(yylex, $1, yyS[yypt].span, &$$) { return 1 } }
	| ReplicationHexNumber
		{ if !buildStrictReplicationBoolean(yylex, $1, &$$) { return 1 } }
	;

/* ulong_num/ulonglong_num convert unsigned numeric tokens using their integer prefix.
   https://github.com/mysql/mysql-server/blob/8.4/sql/sql_yacc.yy
   https://dev.mysql.com/doc/refman/8.4/en/change-replication-source-to.html */
ReplicationUnsignedNumber:
	NumLiteral
		{
		$$ = replicationUnsignedNumber(yyDollar[1].text, yyS[yypt].span)
		}
	/* MariaDB additionally accepts a leading '+'.
   https://github.com/MariaDB/server/blob/12.3/sql/sql_yacc.yy
   https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/replication-statements/change-master-to */
	| '+' NumLiteral
		{
		$$ = &ast.UnaryOperationExpr{BaseUnaryExpr: pkast.BaseUnaryExpr{Op: pkast.Operator(opcode.Plus), Expr: replicationUnsignedNumber(yyDollar[2].text, yyS[yypt].span)}}
		}
	;

/* Heartbeat periods use NUM_literal rather than ulong_num/ulonglong_num.
   https://dev.mysql.com/doc/refman/8.4/en/change-replication-source-to.html */
ReplicationNumber:
	NumLiteral
		{
		$$ = $1.(ast.ExprNode)
		}
	/* https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/replication-statements/change-master-to */
	| '+' NumLiteral
		{
		$$ = &ast.UnaryOperationExpr{BaseUnaryExpr: pkast.BaseUnaryExpr{Op: pkast.Operator(opcode.Plus), Expr: $2.(ast.ExprNode)}}
		}
	;

/* https://github.com/mysql/mysql-server/blob/8.4/sql/sql_yacc.yy */
/* https://dev.mysql.com/doc/refman/8.4/en/change-replication-source-to.html */
ReplicationUnsignedValue:
	ReplicationUnsignedNumber
	| ReplicationHexNumber
	;

/* https://github.com/mysql/mysql-server/blob/8.4/sql/sql_yacc.yy */
/* https://dev.mysql.com/doc/refman/8.4/en/hexadecimal-literals.html */
ReplicationHexNumber:
	hexLiteralToken
		{ if !buildReplicationHexNumber(yylex, $1, yyS[yypt].span, yyDollar[1].text, &$$) { return 1 } }
	;

/* https://dev.mysql.com/doc/refman/8.4/en/change-replication-source-to.html */
OptReplicationIDList:
	/* EMPTY */

	{
		$$ = []ast.ExprNode{}
		}
	| ReplicationIDList
	;

/* https://dev.mysql.com/doc/refman/8.4/en/change-replication-source-to.html */
ReplicationIDList:
	ReplicationUnsignedValue
		{
		$$ = []ast.ExprNode{$1}
		}
	| ReplicationIDList ',' ReplicationUnsignedValue
		{
		$$ = append($1.([]ast.ExprNode), $3)
		}
	;

/* https://dev.mysql.com/doc/refman/8.4/en/change-replication-source-to.html */
ReplicationPrimaryKeyCheckValue:
	streamKeyword
		{
		$$ = &ast.ReplicationOptionValue{Keyword: "STREAM"}
$$.(*ast.ReplicationOptionValue).SetSpan(yyVAL.span)
		}
	| onKeyword
		{
		$$ = &ast.ReplicationOptionValue{Keyword: "ON"}
$$.(*ast.ReplicationOptionValue).SetSpan(yyVAL.span)
		}
	| offKeyword
		{
		$$ = &ast.ReplicationOptionValue{Keyword: "OFF"}
$$.(*ast.ReplicationOptionValue).SetSpan(yyVAL.span)
		}
	| generateKeyword
		{
		$$ = &ast.ReplicationOptionValue{Keyword: "GENERATE"}
$$.(*ast.ReplicationOptionValue).SetSpan(yyVAL.span)
		}
	;

/* https://dev.mysql.com/doc/refman/8.4/en/change-replication-source-to.html */
ReplicationAssignGTIDValue:
	offKeyword
		{
		$$ = &ast.ReplicationOptionValue{Keyword: "OFF"}
$$.(*ast.ReplicationOptionValue).SetSpan(yyVAL.span)
		}
	| localKeyword
		{
		$$ = &ast.ReplicationOptionValue{Keyword: "LOCAL"}
$$.(*ast.ReplicationOptionValue).SetSpan(yyVAL.span)
		}
	| stringLiteralToken
		{ if !buildAssignGTIDUUID(yylex, $1, yyS[yypt].span, &$$) { return 1 } }
	;

/* https://dev.mysql.com/doc/refman/8.4/en/change-replication-source-to.html */
ReplicationPrivilegeValue:
	Username
		{ if !buildReplicationPrivilege(yylex, $1, yyVAL.span, &$$) { return 1 } }
	| nullKeyword
		{
		$$ = syntaxLiteral(yylex, pkast.LiteralNull, "null", yyS[yypt].span)
		}
	;

/* https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/replication-statements/change-master-to */
ReplicationUseGTIDValue:
	noKeyword
		{
		$$ = &ast.ReplicationOptionValue{Keyword: "NO"}
$$.(*ast.ReplicationOptionValue).SetSpan(yyVAL.span)
		}
	| currentPosKeyword
		{
		$$ = &ast.ReplicationOptionValue{Keyword: "CURRENT_POS"}
$$.(*ast.ReplicationOptionValue).SetSpan(yyVAL.span)
		}
	| slavePosKeyword
		{
		$$ = &ast.ReplicationOptionValue{Keyword: "SLAVE_POS"}
$$.(*ast.ReplicationOptionValue).SetSpan(yyVAL.span)
		}
	/* https://github.com/MariaDB/server/blob/12.3/sql/lex.h */ /* https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/replication-statements/change-master-to */
	| replicaPosKeyword
		{
		$$ = &ast.ReplicationOptionValue{Keyword: "REPLICA_POS"}
$$.(*ast.ReplicationOptionValue).SetSpan(yyVAL.span)
		}
	| defaultKeyword
		{
		$$ = &ast.DefaultExpr{}
		}
	;

/* https://dev.mysql.com/doc/refman/8.4/en/change-replication-source-to.html */
/* https://dev.mysql.com/doc/refman/8.0/en/change-master-to.html */
ReplicationFileOption:
	ReplicationLogFileOptionName equalToken stringLiteralToken
		{
		$$ = &ast.ReplicationOption{Name: syntaxIdent(yylex, $1, yyS[yypt-2].span), Expr: stringLiteral(yylex, $3, yyS[yypt].span)}
$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| masterLogPosKeyword equalToken ReplicationUnsignedNumber
		{
		$$ = &ast.ReplicationOption{Name: syntaxIdent(yylex, $1, yyS[yypt-2].span), Expr: $3}
$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| sourceLogPosKeyword equalToken ReplicationUnsignedNumber
		{
		$$ = &ast.ReplicationOption{Name: syntaxIdent(yylex, $1, yyS[yypt-2].span), Expr: $3}
$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| relayLogPosKeyword equalToken ReplicationUnsignedValue
		{
		$$ = &ast.ReplicationOption{Name: syntaxIdent(yylex, $1, yyS[yypt-2].span), Expr: $3}
$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	;

/* https://dev.mysql.com/doc/refman/8.4/en/change-replication-source-to.html */
/* https://dev.mysql.com/doc/refman/8.0/en/change-master-to.html */
ReplicationLogFileOptionName:
	masterLogFileKeyword
	| sourceLogFileKeyword
	| relayLogFileKeyword
	;

/* https://dev.mysql.com/doc/refman/8.0/en/reset.html */
ResetStmt:
	resetKeyword ResetOptionList
		{
		$$ = selectResetOptions($2.([]*ast.ResetStmt))
$$.SetSpan(yyVAL.span)
		}
	/* https://dev.mysql.com/doc/refman/8.0/en/reset-persist.html */
	| resetKeyword persistKeyword
		{
		$$ = &ast.ResetStmt{Tp: ast.ResetPersist}
$$.SetSpan(yyVAL.span)
		}
	| resetKeyword persistKeyword OptIfExists ResetPersistName
		{
		$$ = &ast.ResetStmt{Tp: ast.ResetPersist, IfExists: $3.(bool), PersistName: syntaxName($4.([]lex.Ident)...)}
$$.SetSpan(yyVAL.span)
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/reset.html */
ResetOptionList:
	ResetOption
		{
		$$ = []*ast.ResetStmt{$1.(*ast.ResetStmt)}
		}
	| ResetOptionList ',' ResetOption
		{
		$$ = append($1.([]*ast.ResetStmt), $3.(*ast.ResetStmt))
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/reset-master.html */
ResetOption:
	masterKeyword
		{
		$$ = &ast.ResetStmt{Tp: ast.ResetMaster}
$$.(*ast.ResetStmt).SetSpan(yyVAL.span)
		}
	| masterKeyword toKeyword NUM
		{
		$$ = &ast.ResetStmt{Tp: ast.ResetMaster, Args: []ast.ExprNode{numericLiteral(yylex, $3, yyS[yypt].span)}}
$$.(*ast.ResetStmt).SetSpan(yyVAL.span)
		}
	/* https://dev.mysql.com/doc/refman/8.0/en/reset-slave.html */
	| slaveKeyword OptResetAll OptChannel
		{
		channel := $3.(*ast.ResetSuffix)
$$ = &ast.ResetStmt{Tp: ast.ResetSlave, All: $2.(bool), Channel: channel.Channel, HasChannel: channel.HasChannel}
$$.(*ast.ResetStmt).SetSpan(yyVAL.span)
		}
	/* https://dev.mysql.com/doc/refman/8.0/en/reset-replica.html */
	| replicaKeyword OptResetAll OptChannel
		{
		channel := $3.(*ast.ResetSuffix)
$$ = &ast.ResetStmt{Tp: ast.ResetReplica, All: $2.(bool), Channel: channel.Channel, HasChannel: channel.HasChannel}
$$.(*ast.ResetStmt).SetSpan(yyVAL.span)
		}
	/* RESET BINARY LOGS AND GTIDS was added in MySQL 8.4.
   https://dev.mysql.com/doc/refman/8.4/en/reset-binary-logs-and-gtids.html */
	| binaryKeyword logsKeyword andKeyword gtidsKeyword
		{
		$$ = &ast.ResetStmt{Tp: ast.ResetBinaryLogsAndGTIDs}
$$.(*ast.ResetStmt).SetSpan(yyVAL.span)
		}
	| binaryKeyword logsKeyword andKeyword gtidsKeyword toKeyword NUM
		{
		$$ = &ast.ResetStmt{Tp: ast.ResetBinaryLogsAndGTIDs, Args: []ast.ExprNode{numericLiteral(yylex, $6, yyS[yypt].span)}}
$$.(*ast.ResetStmt).SetSpan(yyVAL.span)
		}
	/* https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/reset */
	| queryKeyword cacheKeyword
		{
		$$ = &ast.ResetStmt{Tp: ast.ResetQueryCache}
$$.(*ast.ResetStmt).SetSpan(yyVAL.span)
		}
	;

/* https://dev.mysql.com/doc/refman/8.4/en/reset-replica.html */
OptResetAll:
	/* EMPTY */

	{
		$$ = false
		}
	| allKeyword
		{
		$$ = true
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/reset-persist.html */
ResetPersistName:
	Identifier
		{
		$$ = syntaxName(syntaxIdent(yylex, $1, yyS[yypt].span)).Parts
		}
	| Identifier '.' Identifier
		{
		$$ = syntaxName(syntaxIdent(yylex, $1, yyS[yypt-2].span), syntaxIdent(yylex, $3, yyS[yypt].span)).Parts
		}
	| defaultKeyword '.' Identifier
		{
		$$ = syntaxName(syntaxIdent(yylex, "default", yyS[yypt-2].span), syntaxIdent(yylex, $3, yyS[yypt].span)).Parts
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/shutdown.html */
ShutdownStmt:
	shutdownKeyword
		{
		$$ = &ast.ShutdownStmt{}
		$$.SetSpan(yyVAL.span)
		}
	/* https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/shutdown */
	| shutdownKeyword waitKeyword forKeyword allKeyword slavesKeyword
		{
		$$ = &ast.ShutdownStmt{WaitForAllSlaves: true}
$$.SetSpan(yyVAL.span)
		}
	| shutdownKeyword waitKeyword forKeyword allKeyword replicasKeyword
		{
		$$ = &ast.ShutdownStmt{WaitForAllSlaves: true}
$$.SetSpan(yyVAL.span)
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/handler.html */
HandlerStmt:
	handlerKeyword TableName openKeyword OptHandlerAlias
		{
		$$ = &ast.HandlerStmt{Tp: ast.HandlerOpen, Table: $2.(*ast.TableName), Alias: syntaxIdentFromParts(yylex, $4, yyS[yypt].nameSpan), Index: lex.Ident{Span: loc.InvalidSpan()}}
$$.SetSpan(yyVAL.span)
		}
	| handlerKeyword Identifier closeKeyword
		{
		$$ = &ast.HandlerStmt{Tp: ast.HandlerClose, Table: handlerAliasTable(yylex, $2, yyS[yypt-1].span), Alias: lex.Ident{Span: loc.InvalidSpan()}, Index: lex.Ident{Span: loc.InvalidSpan()}}
$$.SetSpan(yyVAL.span)
		}
	| handlerKeyword Identifier readKeyword HandlerDirection OptHandlerWhere OptHandlerLimit
		{
		stmt := &ast.HandlerStmt{Tp: ast.HandlerRead, Table: handlerAliasTable(yylex, $2, yyS[yypt-4].span), Direction: $4.(ast.HandlerReadDirection), Limit: $6.(*ast.Limit), Where: handlerWhereExpr($5), Alias: lex.Ident{Span: loc.InvalidSpan()}, Index: lex.Ident{Span: loc.InvalidSpan()}}
stmt.SetSpan(yyVAL.span)
$$ = stmt
		}
	| handlerKeyword Identifier readKeyword Identifier HandlerRKeyFunction OptHandlerWhere OptHandlerLimit
		{
		stmt := &ast.HandlerStmt{Tp: ast.HandlerRead, Table: handlerAliasTable(yylex, $2, yyS[yypt-5].span), Alias: lex.Ident{Span: loc.InvalidSpan()}, Index: syntaxIdent(yylex, $4, yyS[yypt-3].span), Direction: $5.(ast.HandlerReadDirection), Limit: $7.(*ast.Limit), Where: handlerWhereExpr($6)}
stmt.SetSpan(yyVAL.span)
$$ = stmt
		}
	| handlerKeyword Identifier readKeyword Identifier HandlerRKeyMode '(' ExprList ')' OptHandlerWhere OptHandlerLimit
		{
		stmt := &ast.HandlerStmt{Tp: ast.HandlerRead, Table: handlerAliasTable(yylex, $2, yyS[yypt-8].span), Alias: lex.Ident{Span: loc.InvalidSpan()}, Index: syntaxIdent(yylex, $4, yyS[yypt-6].span), Op: $5.(pkast.Operator), Values: $7, Limit: $10.(*ast.Limit), Where: handlerWhereExpr($9)}
stmt.SetSpan(yyVAL.span)
$$ = stmt
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/handler.html */
OptHandlerAlias:
	/* EMPTY */

	{
		$$, yyVAL.nameSpan = "", loc.InvalidSpan()
		}
	| Identifier
		{
		$$, yyVAL.nameSpan = syntaxIdentParts(yylex, $1, yyS[yypt].span)
		}
	| asKeyword Identifier
		{
		$$, yyVAL.nameSpan = syntaxIdentParts(yylex, $2, yyS[yypt].span)
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/handler.html */
HandlerDirection:
	firstKeyword
		{
		$$ = ast.HandlerReadFirst
		}
	| nextKeyword
		{
		$$ = ast.HandlerReadNext
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/handler.html */
HandlerRKeyFunction:
	firstKeyword
		{
		$$ = ast.HandlerReadFirst
		}
	| nextKeyword
		{
		$$ = ast.HandlerReadNext
		}
	| prevKeyword
		{
		$$ = ast.HandlerReadPrev
		}
	| lastKeyword
		{
		$$ = ast.HandlerReadLast
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/handler.html */
HandlerRKeyMode:
	equalToken
		{
		$$ = pkast.OperatorEQ
		}
	| greaterEqualToken
		{
		$$ = pkast.OperatorGE
		}
	| lessEqualToken
		{
		$$ = pkast.OperatorLE
		}
	| '>'
		{
		$$ = pkast.OperatorGT
		}
	| '<'
		{
		$$ = pkast.OperatorLT
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/handler.html */
OptHandlerLimit:
	/* EMPTY */

	{
		$$ = (*ast.Limit)(nil)
		}
	| limitKeyword LimitOption
		{
		limit := &ast.Limit{BaseLimit: pkast.BaseLimit{Count: $2.(ast.ExprNode)}}
limit.SetSpan(yyVAL.span)
$$ = limit
		}
	| limitKeyword LimitOption ',' LimitOption
		{
		limit := &ast.Limit{BaseLimit: pkast.BaseLimit{Offset: $2.(ast.ExprNode), Count: $4.(ast.ExprNode)}}
limit.SetSpan(yyVAL.span)
$$ = limit
		}
	| limitKeyword LimitOption offsetKeyword LimitOption
		{
		limit := &ast.Limit{BaseLimit: pkast.BaseLimit{Offset: $4.(ast.ExprNode), Count: $2.(ast.ExprNode)}}
limit.SetSpan(yyVAL.span)
$$ = limit
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/handler.html */
OptHandlerWhere:
	/* EMPTY */

	{
		$$ = nil
		}
	| whereKeyword Expr
		{
		$$ = $2
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/cache-index.html */
CacheIndexStmt:
	cacheKeyword indexKeyword CacheIndexTableList inKeyword CacheIndexName
		{
		stmt := &ast.CacheIndexStmt{Tables: $3.([]*ast.CacheIndexTable), Target: $5.(*ast.CacheIndexTarget)}
stmt.SetSpan(yyVAL.span)
$$ = stmt
		}
	/* https://dev.mysql.com/doc/refman/8.0/en/cache-index.html */
	| cacheKeyword indexKeyword TableName AdminPartition OptCacheIndexList inKeyword CacheIndexName
		{
		stmt := &ast.CacheIndexStmt{Tables: []*ast.CacheIndexTable{cachePartitionEntry($3, $4, $5, yyS[yypt-3].span, yyS[yypt-2].span)}, Target: $7.(*ast.CacheIndexTarget)}
stmt.SetSpan(yyVAL.span)
$$ = stmt
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/cache-index.html */
CacheIndexTableList:
	CacheIndexTable
		{
		$$ = []*ast.CacheIndexTable{$1.(*ast.CacheIndexTable)}
		}
	| CacheIndexTableList ',' CacheIndexTable
		{
		$$ = append($1.([]*ast.CacheIndexTable), $3.(*ast.CacheIndexTable))
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/cache-index.html */
CacheIndexTable:
	TableName OptCacheIndexList
		{
		entry := &ast.CacheIndexTable{Table: $1.(*ast.TableName), IndexNames: $2.([]lex.Ident)}
entry.SetSpan(yyVAL.span)
$$ = entry
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/cache-index.html */
/* https://dev.mysql.com/doc/refman/8.0/en/load-index.html */
OptCacheIndexList:
	/* EMPTY */

	{
		$$ = []lex.Ident(nil)
		}
	| KeyOrIndex '(' ')'
		{
		$$ = []lex.Ident{}
		}
	| KeyOrIndex '(' LoadIndexNameList ')'
		{
		$$ = $3.([]lex.Ident)
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/cache-index.html */
/* https://dev.mysql.com/doc/refman/8.0/en/load-index.html */
AdminPartition:
	partitionKeyword '(' PartitionNameList ')'
		{
		$$ = $3.([]lex.Ident)
		}
	| partitionKeyword '(' allKeyword ')'
		{
		$$ = []lex.Ident{}
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/cache-index.html */
CacheIndexName:
	defaultKeyword
		{
		target := &ast.CacheIndexTarget{Kind: ast.CacheIndexDefaultTarget, Name: lex.Ident{Span: loc.InvalidSpan()}}
target.SetSpan(yyVAL.span)
$$ = target
		}
	| Identifier
		{
		target := &ast.CacheIndexTarget{Kind: ast.CacheIndexIdentifierTarget, Name: syntaxIdent(yylex, $1, yyS[yypt].span)}
target.SetSpan(yyVAL.span)
$$ = target
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/load-index.html */
LoadIndexStmt:
	loadKeyword indexKeyword intoKeyword cacheKeyword LoadIndexTableList
		{
		$$ = &ast.LoadIndexStmt{Tables: $5.([]*ast.LoadIndexTable)}
$$.SetSpan(yyVAL.span)
		}
	/* https://dev.mysql.com/doc/refman/8.0/en/load-index.html */
	| loadKeyword indexKeyword intoKeyword cacheKeyword TableName AdminPartition OptCacheIndexList OptLoadIndexIgnoreLeaves
		{
		$$ = &ast.LoadIndexStmt{Tables: []*ast.LoadIndexTable{loadPartitionEntry($5, $6, $7, $8, yyS[yypt-2].span, yyVAL.span)}}
$$.SetSpan(yyVAL.span)
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/load-index.html */
LoadIndexTableList:
	LoadIndexTable
		{
		$$ = []*ast.LoadIndexTable{$1.(*ast.LoadIndexTable)}
		}
	| LoadIndexTableList ',' LoadIndexTable
		{
		$$ = append($1.([]*ast.LoadIndexTable), $3.(*ast.LoadIndexTable))
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/load-index.html */
LoadIndexTable:
	TableName OptCacheIndexList OptLoadIndexIgnoreLeaves
		{
		$$ = &ast.LoadIndexTable{Table: $1.(*ast.TableName), IndexNames: $2.([]lex.Ident), IgnoreLeaves: $3.(bool)}
$$.(*ast.LoadIndexTable).SetSpan(yyVAL.span)
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/load-index.html */
OptLoadIndexIgnoreLeaves:
	/* EMPTY */

	{
		$$ = false
		}
	| ignoreKeyword leavesKeyword
		{
		$$ = true
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/load-index.html */
LoadIndexNameList:
	LoadIndexName
		{
		$$ = []lex.Ident{syntaxIdent(yylex, $1, yyS[yypt].span)}
		}
	| LoadIndexNameList ',' LoadIndexName
		{
		$$ = append($1.([]lex.Ident), syntaxIdent(yylex, $3, yyS[yypt].span))
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/load-xml.html */
LoadXMLStmt:
	loadKeyword xmlKeyword OptLoadXMLPriority OptLocal infileKeyword stringLiteralToken OptDuplicate intoKeyword tableKeyword TableName OptPartitionNameList OptFileCharsetClause OptLoadXMLRowTag OptLoadXMLIgnoreLines OptParenthesizedColumnNameOrUserVariableList OptLoadDataSetSpec
		{
		stmt := $14.(*ast.LoadXMLStmt)
stmt.Priority = $3; stmt.Path = $6; stmt.OnDuplicate = $7.(ast.OnDuplicateKeyHandlingType); stmt.Table = $10.(*ast.TableName)
$$ = finishLoadXMLTail(yylex, stmt, $11, $12, yyS[yypt-4].nameSpan, $15, $16, $4, $13, yyVAL.span)
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/load-xml.html */
OptLoadXMLPriority:
	/* EMPTY */

	{
		$$ = ""
		}
	| lowPriorityKeyword
		{
		$$ = "LOW_PRIORITY"
		}
	| concurrentKeyword
		{
		$$ = "CONCURRENT"
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/load-xml.html */
OptLoadXMLIgnoreLines:
	/* EMPTY */

	{
		$$ = &ast.LoadXMLStmt{}
		}
	| ignoreKeyword NUM linesKeyword
		{
		$$ = &ast.LoadXMLStmt{LoadDataStmt: ast.LoadDataStmt{IgnoreLines: getUint64FromNUM($2)}, HasIgnoreLines: true}
		}
	| ignoreKeyword NUM rowsKeyword
		{
		$$ = &ast.LoadXMLStmt{LoadDataStmt: ast.LoadDataStmt{IgnoreLines: getUint64FromNUM($2)}, HasIgnoreLines: true, IgnoreRows: true}
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/load-xml.html */
OptLoadXMLRowTag:
	/* EMPTY */

	{
		$$ = (*ast.LoadXMLTagInfo)(nil)
		}
	| rowsKeyword identifiedKeyword byKeyword stringLiteralToken
		{
		$$ = &ast.LoadXMLTagInfo{RowTag: $4, HasRowTag: true}
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/rename-user.html */
RenameUserStmt:
	renameKeyword userKeyword RenameUserPairList
		{
		$$ = &ast.RenameUserStmt{Pairs: $3.([]*ast.RenameUserPair)}
$$.SetSpan(yyVAL.span)
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/rename-user.html */
RenameUserPairList:
	RenameUserPair
		{
		$$ = []*ast.RenameUserPair{$1.(*ast.RenameUserPair)}
		}
	| RenameUserPairList ',' RenameUserPair
		{
		$$ = append($1.([]*ast.RenameUserPair), $3.(*ast.RenameUserPair))
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/rename-user.html */
RenameUserPair:
	Username toKeyword Username
		{
		$$ = &ast.RenameUserPair{From: $1.(*auth.UserIdentity), To: $3.(*auth.UserIdentity)}
$$.(*ast.RenameUserPair).SetSpan(yyVAL.span)
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/import-table.html */
ImportTableStmt:
	importKeyword tableKeyword fromKeyword StringList
		{
		$$ = &ast.ImportTableStmt{Paths: typeStringValues($4.([]*pkast.BaseLiteralExpr))}
$$.SetSpan(yyVAL.span)
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/install-plugin.html */
InstallPluginStmt:
	installKeyword pluginKeyword Identifier sonameKeyword stringLiteralToken
		{
		$$ = &ast.InstallPluginStmt{Name: syntaxIdent(yylex, $3, yyS[yypt-2].span), Soname: $5}
$$.SetSpan(yyVAL.span)
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/uninstall-plugin.html */
UninstallPluginStmt:
	uninstallKeyword pluginKeyword Identifier
		{
		$$ = &ast.UninstallPluginStmt{Name: syntaxIdent(yylex, $3, yyS[yypt].span)}
$$.SetSpan(yyVAL.span)
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/install-component.html */
InstallComponentStmt:
	installKeyword componentKeyword StringList
		{
		$$ = &ast.InstallComponentStmt{URIs: typeStringValues($3.([]*pkast.BaseLiteralExpr))}
$$.SetSpan(yyVAL.span)
		}
	| installKeyword componentKeyword StringList setKeyword ComponentSetValueList
		{
		$$ = &ast.InstallComponentStmt{URIs: typeStringValues($3.([]*pkast.BaseLiteralExpr)), SetValues: $5.([]*ast.ComponentSetValue)}
$$.SetSpan(yyVAL.span)
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/uninstall-component.html */
UninstallComponentStmt:
	uninstallKeyword componentKeyword StringList
		{
		$$ = &ast.UninstallComponentStmt{URIs: typeStringValues($3.([]*pkast.BaseLiteralExpr))}
$$.SetSpan(yyVAL.span)
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/install-component.html */
ComponentSetValueList:
	ComponentSetValue
		{
		$$ = []*ast.ComponentSetValue{$1.(*ast.ComponentSetValue)}
		}
	| ComponentSetValueList ',' ComponentSetValue
		{
		$$ = append($1.([]*ast.ComponentSetValue), $3.(*ast.ComponentSetValue))
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/install-component.html */
ComponentSetValue:
	globalKeyword Identifier equalToken SetExpr
		{
		$$ = &ast.ComponentSetValue{Scope: "GLOBAL", Name: $2, Value: $4}
$$.(*ast.ComponentSetValue).SetSpan(yyVAL.span)
		}
	| persistKeyword Identifier equalToken SetExpr
		{
		$$ = &ast.ComponentSetValue{Scope: "PERSIST", Name: $2, Value: $4}
$$.(*ast.ComponentSetValue).SetSpan(yyVAL.span)
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/clone.html */
CloneStmt:
	cloneKeyword localKeyword dataKeyword directoryKeyword OptEq stringLiteralToken
		{
		$$ = &ast.CloneStmt{Local: true, DataDir: $6}
$$.SetSpan(yyVAL.span)
		}
	| cloneKeyword instanceKeyword fromKeyword Username ':' NUM identifiedKeyword byKeyword stringLiteralToken OptCloneSSL
		{
		$$ = &ast.CloneStmt{User: $4.(*auth.UserIdentity), Port: getUint64FromNUM($6), Password: $9, SSL: $10.(string)}
$$.SetSpan(yyVAL.span)
		}
	| cloneKeyword instanceKeyword fromKeyword Username ':' NUM identifiedKeyword byKeyword stringLiteralToken dataKeyword directoryKeyword OptEq stringLiteralToken OptCloneSSL
		{
		$$ = &ast.CloneStmt{User: $4.(*auth.UserIdentity), Port: getUint64FromNUM($6), Password: $9, DataDir: $13, SSL: $14.(string)}
$$.SetSpan(yyVAL.span)
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/clone.html */
OptCloneSSL:
	/* EMPTY */

	{
		$$ = ""
		}
	| requireKeyword sslKeyword
		{
		$$ = "REQUIRE SSL"
		}
	| requireKeyword noKeyword sslKeyword
		{
		$$ = "REQUIRE NO SSL"
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/get-diagnostics.html */
GetDiagnosticsStmt:
	getKeyword OptDiagnosticsArea diagnosticsKeyword DiagnosticsInfo
		{
		diagnostics := $4.(*ast.GetDiagnosticsStmt)
diagnostics.Stacked = $2.(bool)
diagnostics.SetSpan(yyVAL.span); $$ = diagnostics
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/get-diagnostics.html */
OptDiagnosticsArea:
	/* EMPTY */

	{
		$$ = false
		}
	| currentKeyword
		{
		$$ = false
		}
	| stackedKeyword
		{
		$$ = true
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/get-diagnostics.html */
DiagnosticsInfo:
	DiagnosticsStatementItemList
		{

		stmt := &ast.GetDiagnosticsStmt{}
		stmt.Items = $1.([]*ast.DiagnosticsItem)
		$$ = stmt
		}
	| conditionKeyword DiagnosticsConditionNumber DiagnosticsConditionItemList
		{
		$$ = &ast.GetDiagnosticsStmt{Condition: $2, Items: $3.([]*ast.DiagnosticsItem)}
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/get-diagnostics.html */
/* https://mariadb.com/docs/server/reference/sql-statements/programmatic-compound-statements/programmatic-compound-statements-diagnostics/get-diagnostics */
DiagnosticsConditionNumber:
	Literal
	| ColumnRef
	| Variable
	;

/* https://dev.mysql.com/doc/refman/8.0/en/get-diagnostics.html */
DiagnosticsStatementItemList:
	DiagnosticsStatementItem
		{
		$$ = []*ast.DiagnosticsItem{$1.(*ast.DiagnosticsItem)}
		}
	| DiagnosticsStatementItemList ',' DiagnosticsStatementItem
		{
		$$ = append($1.([]*ast.DiagnosticsItem), $3.(*ast.DiagnosticsItem))
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/get-diagnostics.html */
DiagnosticsConditionItemList:
	DiagnosticsConditionItem
		{
		$$ = []*ast.DiagnosticsItem{$1.(*ast.DiagnosticsItem)}
		}
	| DiagnosticsConditionItemList ',' DiagnosticsConditionItem
		{
		$$ = append($1.([]*ast.DiagnosticsItem), $3.(*ast.DiagnosticsItem))
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/get-diagnostics.html */
DiagnosticsStatementItem:
	DiagnosticsTarget equalToken Identifier
		{ if !buildStatementDiagnosticsItem(yylex, $1, $3, yyVAL.span, &$$) { return 1 } }
	;

/* https://dev.mysql.com/doc/refman/8.0/en/get-diagnostics.html */
DiagnosticsConditionItem:
	DiagnosticsTarget equalToken DiagnosticsConditionItemName
		{ if !buildConditionDiagnosticsItem(yylex, $1, $3, yyVAL.span, &$$) { return 1 } }
	;

/* https://mariadb.com/docs/server/reference/sql-statements/programmatic-compound-statements/programmatic-compound-statements-diagnostics/get-diagnostics */
DiagnosticsConditionItemName:
	Identifier
	| rowNumberKeyword
		{
		$$ = "ROW_NUMBER"
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/get-diagnostics.html */
DiagnosticsTarget:
	Identifier
		{
		$$ = &ast.DiagnosticsItem{Target: syntaxSpLocalTarget(yylex, $1, yyS[yypt].span)}
		}
	| singleAtIdentifierToken
		{

		diagnosticsItem := &ast.DiagnosticsItem{}
		diagnosticsItem.Target = syntaxAtVariableTarget(yylex, $1, yyS[yypt].span)
		$$ = diagnosticsItem
		}
	;

OptFull:
	/* EMPTY */

	{
		$$ = false
		}
	| fullKeyword
		{
		$$ = true
		}
	;

OptShowDatabaseName:
	/* EMPTY */

	{
		$$, yyVAL.nameSpan = "", loc.InvalidSpan()
		}
	| FromOrIn DBName
		{
		$$, yyVAL.nameSpan = syntaxIdentParts(yylex, $2.(string), yyS[yypt].span)
		}
	;

ShowTableTarget:
	FromOrIn TableName
		{
		$$ = $2.(*ast.TableName)
		}
	;

// https://dev.mysql.com/doc/refman/5.7/en/flush.html
FlushStmt:
	flushKeyword OptNoWriteToBinLogAlias FlushOption
		{
		flush := $3.(*ast.FlushStmt); flush.NoWriteToBinLog = $2.(bool)
$$ = flush
$$.SetSpan(yyVAL.span)
		}
	;

FlushOption:
	privilegesKeyword
		{
		$$ = &ast.FlushStmt{Tp: ast.FlushPrivileges}
$$.(ast.Node).SetSpan(yyVAL.span)
		}
	| statusKeyword
		{
		$$ = &ast.FlushStmt{Tp: ast.FlushStatus}
$$.(ast.Node).SetSpan(yyVAL.span)
		}
	| TableOrTables OptTableNameList OptWithReadLock
		{
		$$ = &ast.FlushStmt{Tp: ast.FlushTables, Tables: $2.([]*ast.TableName), ReadLock: $3.(bool)}
$$.(ast.Node).SetSpan(yyVAL.span)
		}
	;

OptNoWriteToBinLogAlias:
	/* EMPTY */

	{
		$$ = false
		}
	| noWriteToBinlogKeyword
		{
		$$ = true
		}
	| localKeyword
		{
		$$ = true
		}
	;

OptWithReadLock:
	/* EMPTY */

	{
		$$ = false
		}
	| withKeyword readKeyword lockKeyword
		{
		$$ = true
		}
	;

// Routine invocation
CallStmt:
	callKeyword RoutineName
		{
		$$ = &ast.CallStmt{Name: $2.(*ast.TableName), Args: []ast.ExprNode{}}
$$.SetSpan(yyVAL.span)
		}
	| callKeyword RoutineName '(' OptExprList ')'
		{
		$$ = &ast.CallStmt{Name: $2.(*ast.TableName), Args: $4}
$$.SetSpan(yyVAL.span)
		}
	;

// Do statement
// See https://dev.mysql.com/doc/refman/5.7/en/do.html
DoStmt:
	doKeyword ExprList
		{
		$$ = &ast.DoStmt{Exprs: $2}
$$.SetSpan(yyVAL.span)
		}
	;

CreateTablespaceStmt:
	createKeyword OptUndo tablespaceKeyword Identifier OptTablespaceOptionList
		{
		$$ = &ast.CreateTablespaceStmt{Undo: $2.(bool), Name: syntaxIdent(yylex, $4, yyS[yypt-1].span), Options: $5.([]*ast.TablespaceOption)}
$$.SetSpan(yyVAL.span)
		}
	;

DropServerStmt:
	dropKeyword serverKeyword OptIfExists Identifier
		{
		$$ = &ast.DropServerStmt{IfExists: $3.(bool), Name: syntaxIdent(yylex, $4, yyS[yypt].span)}
$$.SetSpan(yyVAL.span)
		}
	;

OptServerOptionList:
	/* EMPTY */
	{

		$$ = []*ast.ServerOption{}
		}
	| optionsKeyword '(' ServerOptionList ')'
		{
		$$ = $3.([]*ast.ServerOption)
		}
	;

ServerOptionList:
	ServerOption
		{
		$$ = []*ast.ServerOption{$1.(*ast.ServerOption)}
		}
	| ServerOptionList ',' ServerOption
		{
		$$ = append($1.([]*ast.ServerOption), $3.(*ast.ServerOption))
		}
	;

ServerOption:
	ServerOptionName stringLiteralToken
		{
		$$ = &ast.ServerOption{Name: syntaxIdent(yylex, $1, yyS[yypt-1].span), Value: $2}
$$.(*ast.ServerOption).SetSpan(yyVAL.span)
		}
	;

ServerOptionName:
	Identifier
		{
		$$ = $1
		}
	| databaseKeyword
		{
		$$ = "DATABASE"
		}
	;

DropTablespaceStmt:
	dropKeyword OptUndo tablespaceKeyword Identifier
		{
		$$ = &ast.DropTablespaceStmt{Undo: $2.(bool), Name: syntaxIdent(yylex, $4, yyS[yypt].span)}
$$.SetSpan(yyVAL.span)
		}
	| dropKeyword OptUndo tablespaceKeyword Identifier TablespaceOption
		{
		$$ = &ast.DropTablespaceStmt{Undo: $2.(bool), Name: syntaxIdent(yylex, $4, yyS[yypt-1].span), Option: $5.(*ast.TablespaceOption)}
$$.SetSpan(yyVAL.span)
		}
	;

OptTablespaceOptionList:
	/* EMPTY */
	{

		$$ = []*ast.TablespaceOption{}
		}
	| OptTablespaceOptionList TablespaceOption
		{
		$$ = append($1.([]*ast.TablespaceOption), $2.(*ast.TablespaceOption))
		}
	;

TablespaceOption:
	addKeyword datafileKeyword stringLiteralToken
		{
		$$ = &ast.TablespaceOption{Tp: ast.TablespaceOptionDataFile, Str: $3, Engine: lex.Ident{Span: loc.InvalidSpan()}}
$$.(*ast.TablespaceOption).SetSpan(yyVAL.span)
		}
	| fileBlockSizeKeyword OptEq LengthNum
		{
		$$ = &ast.TablespaceOption{Tp: ast.TablespaceOptionFileBlockSize, Val: $3.(uint64), Engine: lex.Ident{Span: loc.InvalidSpan()}}
$$.(*ast.TablespaceOption).SetSpan(yyVAL.span)
		}
	| extentSizeKeyword OptEq LengthNum
		{
		$$ = &ast.TablespaceOption{Tp: ast.TablespaceOptionExtentSize, Val: $3.(uint64), Engine: lex.Ident{Span: loc.InvalidSpan()}}
$$.(*ast.TablespaceOption).SetSpan(yyVAL.span)
		}
	| initialSizeKeyword OptEq LengthNum
		{
		$$ = &ast.TablespaceOption{Tp: ast.TablespaceOptionInitialSize, Val: $3.(uint64), Engine: lex.Ident{Span: loc.InvalidSpan()}}
$$.(*ast.TablespaceOption).SetSpan(yyVAL.span)
		}
	| autoextendSizeKeyword OptEq LengthNum
		{
		$$ = &ast.TablespaceOption{Tp: ast.TablespaceOptionAutoextendSize, Val: $3.(uint64), Engine: lex.Ident{Span: loc.InvalidSpan()}}
$$.(*ast.TablespaceOption).SetSpan(yyVAL.span)
		}
	| maxSizeKeyword OptEq LengthNum
		{
		$$ = &ast.TablespaceOption{Tp: ast.TablespaceOptionMaxSize, Val: $3.(uint64), Engine: lex.Ident{Span: loc.InvalidSpan()}}
$$.(*ast.TablespaceOption).SetSpan(yyVAL.span)
		}
	| nodegroupKeyword OptEq LengthNum
		{
		$$ = &ast.TablespaceOption{Tp: ast.TablespaceOptionNodegroup, Val: $3.(uint64), Engine: lex.Ident{Span: loc.InvalidSpan()}}
$$.(*ast.TablespaceOption).SetSpan(yyVAL.span)
		}
	| waitKeyword
		{
		$$ = &ast.TablespaceOption{Tp: ast.TablespaceOptionWait, Engine: lex.Ident{Span: loc.InvalidSpan()}}
$$.(*ast.TablespaceOption).SetSpan(yyVAL.span)
		}
	| noKeyword waitKeyword
		{
		$$ = &ast.TablespaceOption{Tp: ast.TablespaceOptionNoWait, Engine: lex.Ident{Span: loc.InvalidSpan()}}
$$.(*ast.TablespaceOption).SetSpan(yyVAL.span)
		}
	| commentKeyword OptEq stringLiteralToken
		{
		$$ = &ast.TablespaceOption{Tp: ast.TablespaceOptionComment, Str: $3, Engine: lex.Ident{Span: loc.InvalidSpan()}}
$$.(*ast.TablespaceOption).SetSpan(yyVAL.span)
		}
	| engineKeyword OptEq Identifier
		{
		$$ = &ast.TablespaceOption{Tp: ast.TablespaceOptionEngine, Engine: syntaxIdent(yylex, $3, yyS[yypt].span)}
$$.(*ast.TablespaceOption).SetSpan(yyVAL.span)
		}
	;

CreateServerStmt:
	createKeyword serverKeyword Identifier foreignKeyword dataKeyword wrapperKeyword stringLiteralToken OptServerOptionList
		{
		$$ = &ast.CreateServerStmt{Name: syntaxIdent(yylex, $3, yyS[yypt-5].span), Wrapper: $7, Options: $8.([]*ast.ServerOption)}
$$.SetSpan(yyVAL.span)
		}
	;

AlterServerStmt:
	alterKeyword serverKeyword Identifier OptServerOptionList
		{
		$$ = &ast.AlterServerStmt{Name: syntaxIdent(yylex, $3, yyS[yypt-1].span), Options: $4.([]*ast.ServerOption)}
$$.SetSpan(yyVAL.span)
		}
	;

AlterTablespaceStmt:
	alterKeyword OptUndo tablespaceKeyword Identifier OptTablespaceOptionList
		{
		$$ = &ast.AlterTablespaceStmt{Undo: $2.(bool), Name: syntaxIdent(yylex, $4, yyS[yypt-1].span), RenameTo: lex.Ident{Span: loc.InvalidSpan()}, Options: $5.([]*ast.TablespaceOption)}
$$.SetSpan(yyVAL.span)
		}
	| alterKeyword OptUndo tablespaceKeyword Identifier renameKeyword toKeyword Identifier
		{
		$$ = &ast.AlterTablespaceStmt{Undo: $2.(bool), Name: syntaxIdent(yylex, $4, yyS[yypt-3].span), RenameTo: syntaxIdent(yylex, $7, yyS[yypt].span)}
$$.SetSpan(yyVAL.span)
		}
	;

ResourceGroupType:
	Identifier
		{
		$$, yyVAL.nameSpan = syntaxIdentParts(yylex, $1, yyS[yypt].span)
		}
	;

OptVCPUList:
	/* EMPTY */
	{

		$$ = []*ast.ResourceGroupVCPU{}
		}
	| vcpuKeyword OptEq VCPUList
		{
		$$ = $3.([]*ast.ResourceGroupVCPU)
		}
	;

VCPUList:
	ResourceGroupVCPU
		{
		$$ = []*ast.ResourceGroupVCPU{$1.(*ast.ResourceGroupVCPU)}
		}
	| VCPUList ',' ResourceGroupVCPU
		{
		$$ = append($1.([]*ast.ResourceGroupVCPU), $3.(*ast.ResourceGroupVCPU))
		}
	;

ResourceGroupVCPU:
	NUM
		{
		$$ = &ast.ResourceGroupVCPU{From: getUint64FromNUM($1), To: getUint64FromNUM($1)}
$$.(*ast.ResourceGroupVCPU).SetSpan(yyVAL.span)
		}
	| NUM '-' NUM
		{
		$$ = &ast.ResourceGroupVCPU{From: getUint64FromNUM($1), To: getUint64FromNUM($3)}
$$.(*ast.ResourceGroupVCPU).SetSpan(yyVAL.span)
		}
	;

OptThreadPriority:
	/* EMPTY */
	{

		$$ = (*int)(nil)
		}
	| threadPriorityKeyword OptEq integerLiteralToken
		{ if !parseThreadPriority(yylex, $3, &$$) { return 1 } }
	;

OptResourceGroupState:
	/* EMPTY */

	{
		$$ = ast.ResourceGroupStateNone
		}
	| enableKeyword
		{
		$$ = ast.ResourceGroupStateEnable
		}
	| disableKeyword
		{
		$$ = ast.ResourceGroupStateDisable
		}
	;

CreateResourceGroupStmt:
	createKeyword resourceKeyword groupKeyword Identifier typeKeyword OptEq ResourceGroupType OptVCPUList OptThreadPriority OptResourceGroupState
		{
		tp := resourceGroupThreadPriority($9)
$$ = &ast.CreateResourceGroupStmt{Name: syntaxIdent(yylex, $4, yyS[yypt-6].span), Type: syntaxIdentFromParts(yylex, $7, yyS[yypt-3].nameSpan), VCPU: $8.([]*ast.ResourceGroupVCPU), ThreadPriority: tp, State: $10.(int)}
$$.SetSpan(yyVAL.span)
		}
	;

AlterResourceGroupStmt:
	alterKeyword resourceKeyword groupKeyword Identifier OptVCPUList OptThreadPriority OptResourceGroupState
		{
		tp := resourceGroupThreadPriority($6)
$$ = &ast.AlterResourceGroupStmt{Name: syntaxIdent(yylex, $4, yyS[yypt-3].span), VCPU: $5.([]*ast.ResourceGroupVCPU), ThreadPriority: tp, State: $7.(int)}
$$.SetSpan(yyVAL.span)
		}
	;

OptForce:
	/* EMPTY */

	{
		$$ = false
		}
	| forceKeyword
		{
		$$ = true
		}
	;

DropResourceGroupStmt:
	dropKeyword resourceKeyword groupKeyword Identifier OptForce
		{
		$$ = &ast.DropResourceGroupStmt{Name: syntaxIdent(yylex, $4, yyS[yypt-1].span), Force: $5.(bool)}
$$.SetSpan(yyVAL.span)
		}
	;

OptLogfileGroupOptionList:
	/* EMPTY */
	{

		$$ = []*ast.LogfileGroupOption{}
		}
	| OptLogfileGroupOptionList LogfileGroupOption
		{
		$$ = append($1.([]*ast.LogfileGroupOption), $2.(*ast.LogfileGroupOption))
		}
	;

LogfileGroupOption:
	initialSizeKeyword OptEq LengthNum
		{
		$$ = &ast.LogfileGroupOption{Tp: ast.LogfileGroupOptionInitialSize, Val: $3.(uint64), Engine: lex.Ident{Span: loc.InvalidSpan()}}
$$.(*ast.LogfileGroupOption).SetSpan(yyVAL.span)
		}
	| undoBufferSizeKeyword OptEq LengthNum
		{
		$$ = &ast.LogfileGroupOption{Tp: ast.LogfileGroupOptionUndoBufferSize, Val: $3.(uint64), Engine: lex.Ident{Span: loc.InvalidSpan()}}
$$.(*ast.LogfileGroupOption).SetSpan(yyVAL.span)
		}
	| redoBufferSizeKeyword OptEq LengthNum
		{
		$$ = &ast.LogfileGroupOption{Tp: ast.LogfileGroupOptionRedoBufferSize, Val: $3.(uint64), Engine: lex.Ident{Span: loc.InvalidSpan()}}
$$.(*ast.LogfileGroupOption).SetSpan(yyVAL.span)
		}
	| nodegroupKeyword OptEq LengthNum
		{
		$$ = &ast.LogfileGroupOption{Tp: ast.LogfileGroupOptionNodegroup, Val: $3.(uint64), Engine: lex.Ident{Span: loc.InvalidSpan()}}
$$.(*ast.LogfileGroupOption).SetSpan(yyVAL.span)
		}
	| waitKeyword
		{
		$$ = &ast.LogfileGroupOption{Tp: ast.LogfileGroupOptionWait, Engine: lex.Ident{Span: loc.InvalidSpan()}}
$$.(*ast.LogfileGroupOption).SetSpan(yyVAL.span)
		}
	| commentKeyword OptEq stringLiteralToken
		{
		$$ = &ast.LogfileGroupOption{Tp: ast.LogfileGroupOptionComment, Str: $3, Engine: lex.Ident{Span: loc.InvalidSpan()}}
$$.(*ast.LogfileGroupOption).SetSpan(yyVAL.span)
		}
	| engineKeyword OptEq Identifier
		{
		$$ = &ast.LogfileGroupOption{Tp: ast.LogfileGroupOptionEngine, Engine: syntaxIdent(yylex, $3, yyS[yypt].span)}
$$.(*ast.LogfileGroupOption).SetSpan(yyVAL.span)
		}
	;

CreateLogfileGroupStmt:
	createKeyword logfileKeyword groupKeyword Identifier addKeyword undofileKeyword stringLiteralToken OptLogfileGroupOptionList
		{
		$$ = &ast.CreateLogfileGroupStmt{Name: syntaxIdent(yylex, $4, yyS[yypt-4].span), UndoFile: $7, Options: $8.([]*ast.LogfileGroupOption)}
$$.SetSpan(yyVAL.span)
		}
	;

AlterLogfileGroupStmt:
	alterKeyword logfileKeyword groupKeyword Identifier addKeyword undofileKeyword stringLiteralToken OptLogfileGroupOptionList
		{
		$$ = &ast.AlterLogfileGroupStmt{Name: syntaxIdent(yylex, $4, yyS[yypt-4].span), UndoFile: $7, Options: $8.([]*ast.LogfileGroupOption)}
$$.SetSpan(yyVAL.span)
		}
	;

DropLogfileGroupStmt:
	dropKeyword logfileKeyword groupKeyword Identifier OptLogfileGroupOptionList
		{
		$$ = &ast.DropLogfileGroupStmt{Name: syntaxIdent(yylex, $4, yyS[yypt-1].span), Options: $5.([]*ast.LogfileGroupOption)}
$$.SetSpan(yyVAL.span)
		}
	;

// Identifiers & Keyword Classes

OptPartitionNameList:
	/* EMPTY */

	{
		$$ = []lex.Ident{}
		}
	| partitionKeyword '(' PartitionNameList ')'
		{
		$$ = $3
		}
	;

StringName:
	stringLiteralToken
		{
		$$ = $1
		}
	| Identifier
		{
		$$ = $1
		}
	;

ColumnName:
	Identifier
		{
		$$ = syntaxName(syntaxIdent(yylex, $1, yyS[yypt].span)).Parts
		}
	| windowKeyword
		{
		$$ = syntaxName(syntaxIdent(yylex, $1, yyS[yypt].span)).Parts
		}
	| rankKeyword
		{
		$$ = syntaxName(syntaxIdent(yylex, $1, yyS[yypt].span)).Parts
		}
	| Identifier '.' Identifier
		{
		$$ = syntaxName(syntaxIdent(yylex, $1, yyS[yypt-2].span), syntaxIdent(yylex, $3, yyS[yypt].span)).Parts
		}
	| Identifier '.' Identifier '.' Identifier
		{
		$$ = syntaxName(syntaxIdent(yylex, $1, yyS[yypt-4].span), syntaxIdent(yylex, $3, yyS[yypt-2].span), syntaxIdent(yylex, $5, yyS[yypt].span)).Parts
		}
	;

ColumnNameList:
	ColumnName
		{
		$$ = []ast.QualifiedName{syntaxName($1.([]lex.Ident)...)}
		}
	| ColumnNameList ',' ColumnName
		{
		$$ = append($1.([]ast.QualifiedName), syntaxName($3.([]lex.Ident)...))
		}
	;

OptColumnNameList:
	/* EMPTY */

	{
		$$ = []ast.QualifiedName{}
		}
	| ColumnNameList
		{
		$$ = $1.([]ast.QualifiedName)
		}
	;

ColumnList:
	Identifier
		{
		$$ = []lex.Ident{syntaxIdent(yylex, $1, yyS[yypt].span)}
		}
	| ColumnList ',' Identifier
		{
		$$ = append($1.([]lex.Ident), syntaxIdent(yylex, $3, yyS[yypt].span))
		}
	;

PartitionNameList:
	Identifier
		{
		$$ = []lex.Ident{syntaxIdent(yylex, $1, yyS[yypt].span)}
		}
	| PartitionNameList ',' Identifier
		{
		$$ = append($1.([]lex.Ident), syntaxIdent(yylex, $3, yyS[yypt].span))
		}
	;

Symbol:
	Identifier
		{
		$$ = $1
		}
	;

ViewName:
	TableName
		{
		$$ = $1.(*ast.TableName)
		}
	;

OptViewFieldList:
	/* EMPTY */

	{
		$$ = nil
		}
	| '(' ColumnList ')'
		{
		$$ = $2.([]lex.Ident)
		}
	;

OptParenthesizedColumnList:
	/* EMPTY */
	{

		$$ = []lex.Ident{}
		}
	| '(' ColumnList ')'
		{
		$$ = $2.([]lex.Ident)
		}
	;

/* Window function keywords are non-reserved in MariaDB and may name aliases. */
WindowFuncAliasName:
	leadKeyword
		{
		$$ = $1
		}
	| rankKeyword
		{
		$$ = $1
		}
	| lagKeyword
		{
		$$ = $1
		}
	| ntileKeyword
		{
		$$ = $1
		}
	| firstValueKeyword
		{
		$$ = $1
		}
	| lastValueKeyword
		{
		$$ = $1
		}
	| rowNumberKeyword
		{
		$$ = $1
		}
	| denseRankKeyword
		{
		$$ = $1
		}
	| cumeDistKeyword
		{
		$$ = $1
		}
	| percentRankKeyword
		{
		$$ = $1
		}
	| nthValueKeyword
		{
		$$ = $1
		}
	;

TableName:
	Identifier
		{
		var name ast.QualifiedName = syntaxName(syntaxIdent(yylex, $1, yyS[yypt].span)); tableName := &ast.TableName{}; tableName.BaseTableRef.Name = name
		tableName.SetSpan(name.Span); $$ = (*ast.TableName)(tableName)
		}
	| FunctionNameIdentifier
		{
		var name ast.QualifiedName = syntaxName(syntaxIdent(yylex, $1, yyS[yypt].span)); tableName := &ast.TableName{}; tableName.BaseTableRef.Name = name
		tableName.SetSpan(name.Span); $$ = (*ast.TableName)(tableName)
		}
	| Identifier '.' Identifier
		{
		var name ast.QualifiedName = syntaxName(syntaxIdent(yylex, $1, yyS[yypt-2].span), syntaxIdent(yylex, $3, yyS[yypt].span)); tableName := &ast.TableName{}; tableName.BaseTableRef.Name = name
		tableName.SetSpan(name.Span); $$ = (*ast.TableName)(tableName)
		}
	| Identifier '.' '*'
		{
		var name ast.QualifiedName = syntaxName(syntaxIdent(yylex, $1, yyS[yypt-2].span)); tableName := &ast.TableName{}; tableName.BaseTableRef.Name = name
		tableName.SetSpan(name.Span); $$ = (*ast.TableName)(tableName)
		}
	;

/* Only these function tokens remain table names before '('; SYSDATE is rejected. */
FunctionNameIdentifier:
	addDateFunction
	| subtractDateFunction
	| userFunction
	;

/* Stored routine names may shadow a built-in function token, unlike table names. */
RoutineName:
	TableName
	| sysDateFunction
		{
		var name ast.QualifiedName = syntaxName(syntaxIdent(yylex, $1, yyS[yypt].span)); tableName := &ast.TableName{}; tableName.BaseTableRef.Name = name
		tableName.SetSpan(name.Span); $$ = (*ast.TableName)(tableName)
		}
	;

TableNameList:
	TableName
		{
		tbl := []*ast.TableName{$1.(*ast.TableName)}
		$$ = tbl
		}
	| TableNameList ',' TableName
		{
		$$ = append($1.([]*ast.TableName), $3.(*ast.TableName))
		}
	;

OptIndexNameList:
	/* EMPTY */

	{
		var nameList []lex.Ident
		$$ = nameList
		}
	| Identifier
		{
		$$ = []lex.Ident{syntaxIdent(yylex, $1, yyS[yypt].span)}
		}
	| OptIndexNameList ',' Identifier
		{
		$$ = append($1.([]lex.Ident), syntaxIdent(yylex, $3, yyS[yypt].span))
		}
	| primaryKeyword
		{
		$$ = []lex.Ident{syntaxIdent(yylex, $1, yyS[yypt].span)}
		}
	;

OptIndexName:
	/* EMPTY */

	{
		$$, yyVAL.nameSpan = "", loc.InvalidSpan()
		}
	| Identifier
		{
		$$, yyVAL.nameSpan = syntaxIdentParts(yylex, $1, yyS[yypt].span)
		}
	;

CharsetName:
	StringName
		{ if !parseCharsetName(yylex, $1, yyS[yypt].span, &$$, &yyVAL.nameSpan) { return 1 } }
	| binaryKeyword
		{
		$$, yyVAL.nameSpan = syntaxIdentParts(yylex, charset.CharsetBin, yyS[yypt].span)
		}
	;

CollationName:
	StringName
		{ if !parseCollationName(yylex, $1, &$$) { return 1 } }
	;

Username:
	StringName
		{
		$$ = &auth.UserIdentity{Username: $1.(string), Hostname: "%"}
		}
	| StringName '@' StringName
		{
		$$ = &auth.UserIdentity{Username: $1.(string), Hostname: $3.(string)}
		}
	| StringName singleAtIdentifierToken
		{
		$$ = &auth.UserIdentity{Username: $1.(string), Hostname: strings.TrimPrefix($2, "@")}
		}
	| currentUserKeyword OptEmptyParens
		{
		$$ = &auth.UserIdentity{CurrentUser: true}
		}
	;

UsernameList:
	Username
		{
		$$ = []*auth.UserIdentity{$1.(*auth.UserIdentity)}
		}
	| UsernameList ',' Username
		{
		$$ = append($1.([]*auth.UserIdentity), $3.(*auth.UserIdentity))
		}
	;

RoleNameString:
	stringLiteralToken
		{
		$$ = $1
		}
	| identifierToken
		{ if !parseRoleName(yylex, $1, yyS[yypt].offset, &$$) { return 1 } }
	;

Rolename:
	RoleNameString
		{
		$$ = &auth.RoleIdentity{Username: $1.(string), Hostname: "%"}
		}
	| StringName '@' StringName
		{
		$$ = &auth.RoleIdentity{Username: $1.(string), Hostname: $3.(string)}
		}
	| StringName singleAtIdentifierToken
		{
		$$ = &auth.RoleIdentity{Username: $1.(string), Hostname: strings.TrimPrefix($2, "@")}
		}
	;

RolenameList:
	Rolename
		{
		$$ = []*auth.RoleIdentity{$1.(*auth.RoleIdentity)}
		}
	| RolenameList ',' Rolename
		{
		$$ = append($1.([]*auth.RoleIdentity), $3.(*auth.RoleIdentity))
		}
	;

WindowName:
	Identifier
		{
		$$ = $1
		}
	;

// Names and keywords
// Identifier
Identifier:
	identifierToken
	| UnreservedKeyword
	| NotKeywordToken
	;

/* https://dev.mysql.com/doc/refman/8.0/en/load-index.html */
LoadIndexName:
	Identifier
	| primaryKeyword
		{
		$$ = "PRIMARY"
		}
	;

OptTableNameList:
	/* EMPTY */
	%prec emptyPrecedence
		{
		$$ = []*ast.TableName{}
		}
	| TableNameList
		{
		$$ = $1
		}
	;

SpLabelName:
	identifierToken
		{
		$$, yyVAL.nameSpan = syntaxIdentParts(yylex, $1, yyS[yypt].span)
		}
	| accountKeyword
		{
		$$, yyVAL.nameSpan = syntaxIdentParts(yylex, $1, yyS[yypt].span)
		}
	| alwaysKeyword
		{
		$$, yyVAL.nameSpan = syntaxIdentParts(yylex, $1, yyS[yypt].span)
		}
	| backupKeyword
		{
		$$, yyVAL.nameSpan = syntaxIdentParts(yylex, $1, yyS[yypt].span)
		}
	| closeKeyword
		{
		$$, yyVAL.nameSpan = syntaxIdentParts(yylex, $1, yyS[yypt].span)
		}
	| formatKeyword
		{
		$$, yyVAL.nameSpan = syntaxIdentParts(yylex, $1, yyS[yypt].span)
		}
	| invisibleKeyword
		{
		$$, yyVAL.nameSpan = syntaxIdentParts(yylex, $1, yyS[yypt].span)
		}
	| openKeyword
		{
		$$, yyVAL.nameSpan = syntaxIdentParts(yylex, $1, yyS[yypt].span)
		}
	| optionsKeyword
		{
		$$, yyVAL.nameSpan = syntaxIdentParts(yylex, $1, yyS[yypt].span)
		}
	| removeKeyword
		{
		$$, yyVAL.nameSpan = syntaxIdentParts(yylex, $1, yyS[yypt].span)
		}
	| roleKeyword
		{
		$$, yyVAL.nameSpan = syntaxIdentParts(yylex, $1, yyS[yypt].span)
		}
	| queryKeyword
		{
		$$, yyVAL.nameSpan = syntaxIdentParts(yylex, $1, yyS[yypt].span)
		}
	| namesKeyword
		{
		$$, yyVAL.nameSpan = syntaxIdentParts(yylex, $1, yyS[yypt].span)
		}
	| passwordKeyword
		{
		$$, yyVAL.nameSpan = syntaxIdentParts(yylex, $1, yyS[yypt].span)
		}
	| securityKeyword
		{
		$$, yyVAL.nameSpan = syntaxIdentParts(yylex, $1, yyS[yypt].span)
		}
	| serverKeyword
		{
		$$, yyVAL.nameSpan = syntaxIdentParts(yylex, $1, yyS[yypt].span)
		}
	| sonameKeyword
		{
		$$, yyVAL.nameSpan = syntaxIdentParts(yylex, $1, yyS[yypt].span)
		}
	| upgradeKeyword
		{
		$$, yyVAL.nameSpan = syntaxIdentParts(yylex, $1, yyS[yypt].span)
		}
	| visibleKeyword
		{
		$$, yyVAL.nameSpan = syntaxIdentParts(yylex, $1, yyS[yypt].span)
		}
	| wrapperKeyword
		{
		$$, yyVAL.nameSpan = syntaxIdentParts(yylex, $1, yyS[yypt].span)
		}
	;

SpVarNameList:
	SpVarName
		{
		$$ = []lex.Ident{syntaxIdentFromParts(yylex, $1, yyS[yypt].nameSpan)}
		}
	| SpVarNameList ',' SpVarName
		{
		$$ = append($1.([]lex.Ident), syntaxIdentFromParts(yylex, $3, yyS[yypt].nameSpan))
		}
	;

SpVarName:
	identifierToken
		{
		$$, yyVAL.nameSpan = syntaxIdentParts(yylex, $1, yyS[yypt].span)
		}
	| queryKeyword
		{
		$$, yyVAL.nameSpan = syntaxIdentParts(yylex, $1, yyS[yypt].span)
		}
	| namesKeyword
		{
		$$, yyVAL.nameSpan = syntaxIdentParts(yylex, $1, yyS[yypt].span)
		}
	| roleKeyword
		{
		$$, yyVAL.nameSpan = syntaxIdentParts(yylex, $1, yyS[yypt].span)
		}
	| passwordKeyword
		{
		$$, yyVAL.nameSpan = syntaxIdentParts(yylex, $1, yyS[yypt].span)
		}
	| countKeyword
		{
		$$, yyVAL.nameSpan = syntaxIdentParts(yylex, $1, yyS[yypt].span)
		}
	;

DBName:
	Identifier
		{
		$$ = $1
		}
	;

UnreservedKeyword:
	actionKeyword
	| asciiKeyword
	| autoIncrementKeyword
	| afterKeyword
	| alwaysKeyword
	| avgKeyword
	| backupKeyword
	| beginKeyword
	| bitKeyword
	| boolKeyword
	| booleanKeyword
	| btreeKeyword
	| rtreeKeyword
	| byteKeyword
	| cleanupKeyword
	| charsetKeyword
	| columnsKeyword
	| commitKeyword
	| compactKeyword
	| compressedKeyword
	| consistentKeyword
	| currentKeyword
	| dataKeyword
	| dateKeyword %prec belowStringLiteralPrecedence
	| datetimeKeyword
	| dayKeyword
	| deallocateKeyword
	| doKeyword
	| duplicateKeyword
	| dynamicKeyword
	| endKeyword
	| engineKeyword
	| enginesKeyword
	| enumKeyword
	| errorsKeyword
	| escapeKeyword
	| executeKeyword
	| fieldsKeyword
	| firstKeyword
	| fixedKeyword
	| flushKeyword
	| followingKeyword
	| formatKeyword
	| fullKeyword
	| globalKeyword
	| hashKeyword
	| hourKeyword
	| lessKeyword
	| localKeyword
	| lastKeyword
	| namesKeyword
	| offsetKeyword
	| passwordKeyword %prec belowEqualPrecedence
	| prepareKeyword
	| quickKeyword
	| redundantKeyword
	| roleKeyword
	| rollbackKeyword
	| sessionKeyword
	| signedKeyword
	| snapshotKeyword
	| startKeyword
	| statusKeyword
	| openKeyword
	| subpartitionsKeyword
	| subpartitionKeyword
	| tablesKeyword
	| tablespaceKeyword
	| textKeyword
	| thanKeyword
	| timeKeyword %prec belowStringLiteralPrecedence
	| timestampKeyword %prec belowStringLiteralPrecedence
	| transactionKeyword
	| truncateKeyword
	| unboundedKeyword
	| unknownKeyword
	| valueKeyword
	| warningsKeyword
	| yearKeyword
	| modeKeyword
	| weekKeyword
	| anyKeyword
	| someKeyword
	| userKeyword
	| identifiedKeyword
	| uuidKeyword
	| inet4Keyword
	| inet6Keyword
	| collationKeyword
	| commentKeyword
	| avgRowLengthKeyword
	| connectionKeyword
	| checksumKeyword
	| chainKeyword
	| compressionKeyword
	| keyBlockSizeKeyword
	| masterKeyword
	| maxRowsKeyword
	| minRowsKeyword
	| nationalKeyword
	| rowFormatKeyword
	| quarterKeyword
	| grantsKeyword
	| triggersKeyword
	| delayKeyWriteKeyword
	| isolationKeyword
	| jsonKeyword
	| serialKeyword
	| repeatableKeyword
	| respectKeyword
	| committedKeyword
	| uncommittedKeyword
	| onlyKeyword
	| serializableKeyword
	| levelKeyword
	| variablesKeyword
	| sqlCacheKeyword
	| indexesKeyword
	| processlistKeyword
	| sqlNoCacheKeyword
	| disableKeyword
	| enableKeyword
	| reverseKeyword
	| privilegesKeyword
	| noKeyword
	| binlogKeyword
	| functionKeyword
	| viewKeyword
	| modifyKeyword
	| eventsKeyword
	| partitionsKeyword
	| noneKeyword
	| nullsKeyword
	| superKeyword
	| exclusiveKeyword
	| statsPersistentKeyword
	| rowCountKeyword
	| coalesceKeyword
	| monthKeyword
	| processKeyword
	| profileKeyword
	| profilesKeyword
	| microsecondKeyword
	| minuteKeyword
	| pluginsKeyword
	| precedingKeyword
	| queryKeyword
	| queriesKeyword
	| secondKeyword
	| separatorKeyword
	| shareKeyword
	| sharedKeyword
	| slowKeyword
	| maxConnectionsPerHourKeyword
	| maxQueriesPerHourKeyword
	| maxUpdatesPerHourKeyword
	| maxUserConnectionsKeyword
	| replicationKeyword
	| clientKeyword
	| slaveKeyword
	| reloadKeyword
	| temporaryKeyword
	| routineKeyword
	| eventKeyword
	| algorithmKeyword
	| definerKeyword
	| invokerKeyword
	| mergeKeyword
	| temptableKeyword
	| undefinedKeyword
	| securityKeyword
	| cascadedKeyword
	| recoverKeyword
	| cipherKeyword
	| subjectKeyword
	| issuerKeyword
	| x509Keyword
	| neverKeyword
	| expireKeyword
	| accountKeyword
	| cpuKeyword
	| memoryKeyword
	| blockKeyword
	| ioKeyword
	| contextKeyword
	| switchesKeyword
	| pageKeyword
	| faultsKeyword
	| ipcKeyword
	| swapsKeyword
	| sourceKeyword
	| sqlBufferResultKeyword
	| beforeKeyword
	| logsKeyword
	| logKeyword
	| purgeKeyword
	| bucketsKeyword
	| atKeyword
	| completionKeyword
	| containsKeyword
	| deterministicKeyword
	| eachKeyword
	| endsKeyword
	| everyKeyword
	| followsKeyword
	| languageKeyword
	| modifiesKeyword
	| ofKeyword
	| precedesKeyword
	| preserveKeyword
	| readsKeyword
	| returnsKeyword
	| returnKeyword
	| scheduleKeyword
	| startsKeyword
	| atomicKeyword
	| closeKeyword
	| conditionKeyword
	| continueKeyword
	| cursorKeyword
	| declareKeyword
	| elseifKeyword
	| exitKeyword
	| fetchKeyword
	| foundKeyword
	| handlerKeyword
	| iterateKeyword
	| leaveKeyword
	| loopKeyword
	| resignalKeyword
	| signalKeyword
	| sqlexceptionKeyword
	| sqlStateKeyword
	| sqlwarningKeyword
	| undoKeyword
	| untilKeyword
	| whileKeyword
	| nowaitKeyword
	| skipKeyword
	| lockedKeyword
	| rollupKeyword
	| workKeyword
	| releaseKeyword
	| savepointKeyword
	| sequenceKeyword
	| incrementKeyword
	| minvalueKeyword
	| cacheKeyword
	| cycleKeyword
	| nomaxvalueKeyword
	| nominvalueKeyword
	| nocycleKeyword
	| nocacheKeyword
	| aggregateKeyword
	| sonameKeyword
	| stringKeyword
	| xaKeyword
	| resumeKeyword
	| migrateKeyword
	| suspendKeyword
	| oneKeyword
	| phaseKeyword
	| cubeKeyword
	| serverKeyword
	| datafileKeyword
	| wrapperKeyword
	| optionsKeyword
	| fileBlockSizeKeyword
	| extentSizeKeyword
	| initialSizeKeyword
	| autoextendSizeKeyword
	| maxSizeKeyword
	| nodegroupKeyword
	| waitKeyword
	| resourceKeyword
	| logfileKeyword
	| vcpuKeyword
	| undoBufferSizeKeyword
	| redoBufferSizeKeyword
	| threadPriorityKeyword
	| undofileKeyword
	| typeKeyword
	| systemKeyword
	| reorganizeKeyword
	| exchangeKeyword
	| discardKeyword
	| importKeyword
	| validationKeyword
	| withoutKeyword
	| removeKeyword
	| partitioningKeyword
	| outfileKeyword
	| dumpfileKeyword
	| repairKeyword
	| optimizeKeyword
	| upgradeKeyword
	| visibleKeyword
	| invisibleKeyword
	| traditionalKeyword
	| treeKeyword
	| pathKeyword
	| nestedKeyword
	| ordinalityKeyword
	| emptyKeyword
	| extendedKeyword
	| immediateKeyword
	| persistentKeyword
	| statementKeyword
	| withinKeyword
	| persistKeyword
	| persistOnlyKeyword
	| channelKeyword
	| directoryKeyword
	| ioThreadKeyword
	| leavesKeyword
	| memberKeyword
	| nextKeyword
	| pluginKeyword
	| prevKeyword
	| replicasKeyword
	| slavesKeyword
	| sqlThreadKeyword
	| xmlKeyword
	| arrayKeyword
	| objectKeyword
	| scalarKeyword
	| concurrentKeyword
	| excludeKeyword
	| tiesKeyword
	| othersKeyword
	| masterHostKeyword
	| sourceHostKeyword
	| masterBindKeyword
	| sourceBindKeyword
	| masterUserKeyword
	| sourceUserKeyword
	| masterPasswordKeyword
	| sourcePasswordKeyword
	| masterPortKeyword
	| sourcePortKeyword
	| masterConnectRetryKeyword
	| sourceConnectRetryKeyword
	| masterRetryCountKeyword
	| sourceRetryCountKeyword
	| masterDelayKeyword
	| sourceDelayKeyword
	| masterSSLKeyword
	| sourceSSLKeyword
	| masterSSLCaKeyword
	| sourceSSLCaKeyword
	| masterSSLCapathKeyword
	| sourceSSLCapathKeyword
	| masterSSLCertKeyword
	| sourceSSLCertKeyword
	| masterSSLCipherKeyword
	| sourceSSLCipherKeyword
	| masterSSLKeyKeyword
	| sourceSSLKeyKeyword
	| masterSSLVerifyServerCertKeyword
	| sourceSSLVerifyServerCertKeyword
	| masterSSLCrlKeyword
	| sourceSSLCrlKeyword
	| masterSSLCrlpathKeyword
	| sourceSSLCrlpathKeyword
	| masterTLSVersionKeyword
	| sourceTLSVersionKeyword
	| masterTLSCiphersuitesKeyword
	| sourceTLSCiphersuitesKeyword
	| masterPublicKeyPathKeyword
	| sourcePublicKeyPathKeyword
	| getMasterPublicKeyKeyword
	| getSourcePublicKeyKeyword
	| masterHeartbeatPeriodKeyword
	| sourceHeartbeatPeriodKeyword
	| masterCompressionAlgorithmsKeyword
	| sourceCompressionAlgorithmsKeyword
	| masterZstdCompressionLevelKeyword
	| sourceZstdCompressionLevelKeyword
	| masterAutoPositionKeyword
	| sourceAutoPositionKeyword
	| sourceConnectionAutoFailoverKeyword
	| requireRowFormatKeyword
	| requireTablePrimaryKeyCheckKeyword
	| assignGtidsToAnonymousTransactionsKeyword
	| privilegeChecksUserKeyword
	| gtidOnlyKeyword
	| networkNamespaceKeyword
	| ignoreServerIdsKeyword
	| doDomainIdsKeyword
	| ignoreDomainIdsKeyword
	| masterUseGTIDKeyword
	| masterDemoteToSlaveKeyword
	| masterDemoteToReplicaKeyword
	| masterLogFileKeyword
	| sourceLogFileKeyword
	| masterLogPosKeyword
	| sourceLogPosKeyword
	| relayLogFileKeyword
	| relayLogPosKeyword
	| masterGTIDPosKeyword
	| sqlBeforeGtidsKeyword
	| sqlAfterGtidsKeyword
	| sqlAfterMtsGapsKeyword
	| defaultAuthKeyword
	| pluginDirKeyword
	| currentPosKeyword
	| slavePosKeyword
	| replicaPosKeyword
	| streamKeyword
	| generateKeyword
	| offKeyword
	| analyseKeyword
	| geometryKeyword
	| pointKeyword
	| linestringKeyword
	| polygonKeyword
	| multipointKeyword
	| multilinestringKeyword
	| multipolygonKeyword
	| geometrycollectionKeyword
	| sridKeyword
	| zoneKeyword
	| periodKeyword
	;

NotKeywordToken:
	adddateKeyword
	| bitAndKeyword
	| bitOrKeyword
	| bitXorKeyword
	| castKeyword
	| copyKeyword
	| countKeyword
	| curtimeKeyword
	| dateAddKeyword
	| dateSubKeyword
	| extractKeyword
	| getFormatKeyword
	| groupConcatKeyword
	| inplaceKeyword
	| instantKeyword
	| internalKeyword
	| minKeyword
	| maxKeyword
	| maxExecutionTimeKeyword
	| nowKeyword
	| recentKeyword
	| positionKeyword
	| subdateKeyword
	| substringKeyword
	| sumKeyword
	| stdKeyword
	| stddevKeyword
	| stddevPopKeyword
	| stddevSampKeyword
	| varianceKeyword
	| varPopKeyword
	| varSampKeyword
	| timestampaddKeyword
	| timestampdiffKeyword
	| tokudbDefaultKeyword
	| tokudbFastKeyword
	| tokudbLzmaKeyword
	| tokudbQuicklzKeyword
	| tokudbSnappyKeyword
	| tokudbSmallKeyword
	| tokudbUncompressedKeyword
	| tokudbZlibKeyword
	| topKeyword
	| trimKeyword
	| nextRowIdKeyword
	| weightStringKeyword
	;

%%
