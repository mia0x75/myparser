// MySQL and MariaDB grammar for Go.
// This grammar is compatible with goyacc (golang.org/x/tools/cmd/goyacc).
//
// To generate the parser and preserve spans:
//   make generate

%{
package parser

import (
	"fmt"
	"math"
	"strconv"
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

type createTableParts struct {
	elements    []ast.Node
	options     []*ast.TableOption
	query       ast.QueryNode
	referTable  *ast.TableName
	partition   *ast.PartitionOptions
	onDuplicate ast.OnDuplicateKeyHandlingType
}

%}

// Semantic values
%union {
	// Shared values.
	span                     loc.Span
	text                     string
	expression               ast.ExprNode
	expressions              []ast.ExprNode
	selectItems              []*ast.SelectItem
	statements               []ast.StmtNode

	// Dialect-specific values.
	offset                   int
	selectItem               *ast.SelectItem
	statement                ast.StmtNode
	value                    interface{}
}

// Literal and operator tokens
%token <text>
	charsetIntroducerToken                     57347 /* "UNDERSCORE_CHARSET" */
	concatenationToken                         57355 /* "||" */
	doubleAtIdentifierToken                    57350 /* "identifier with double leading at" */
	hintBeginToken                             57352 /* "hintBegin is a virtual token for optimizer hint grammar" */
	hintEndToken                               57353 /* "hintEnd is a virtual token for optimizer hint grammar" */
	identifierToken                            57346 /* "identifier" */
	invalidToken                               57351 /* "a special token never used by parser, used by lexer to indicate error" */
	logicalAndToken                            57354 /* "&&" */
	logicalOrToken                             57709
	singleAtIdentifierToken                    57349 /* "identifier with single leading at" */
	stringLiteralToken                         57348 /* "string literal" */
%token <value>
	assignmentToken                            58089 /* ":=" */
	bitClearToken                              58088 /* "&^" */
	bitLiteralToken                            58087 /* "bit literal" */
	decimalLiteralToken                        58084 /* "decimal literal" */
	equalToken                                 58090 /* "=" */
	floatLiteralToken                          58083 /* "floating-point literal" */
	greaterEqualToken                          58091 /* ">=" */
	hexLiteralToken                            58086 /* "hexadecimal literal" */
	integerLiteralToken                        58085 /* "integer literal" */
	jsonExtractToken                           58093 /* "->" */
	jsonUnquoteExtractToken                    58094 /* "->>" */
	lessEqualToken                             58092 /* "<=" */
	notEqualAngleToken                         58097 /* "<>" */
	notEqualToken                              58096 /* "!=" */
	nullSafeEqualToken                         58098 /* "<=>" */
	parameterToken                             58099 /* "?" */
	rangeDotsToken                             58101 /* ".." */
	shiftLeftToken                             58095 /* "<<" */
	shiftRightToken                            58100 /* ">>" */

// Keyword tokens
%token <text>
	accountKeyword                             57586 /* "ACCOUNT" */
	actionKeyword                              57587 /* "ACTION" */
	addKeyword                                 57356 /* "ADD" */
	adddateKeyword                             58010 /* "ADDDATE" */
	afterKeyword                               57588 /* "AFTER" */
	againstKeyword                             57568 /* "AGAINST" */
	aggregateKeyword                           57851 /* "AGGREGATE" */
	algorithmKeyword                           57590 /* "ALGORITHM" */
	allKeyword                                 57357 /* "ALL" */
	alterKeyword                               57358 /* "ALTER" */
	alwaysKeyword                              57589 /* "ALWAYS" */
	analyseKeyword                             57999 /* "ANALYSE" */
	analyzeKeyword                             57359 /* "ANALYZE" */
	andKeyword                                 57360 /* "AND" */
	anyKeyword                                 57591 /* "ANY" */
	arrayKeyword                               57914 /* "ARRAY" */
	asKeyword                                  57361 /* "AS" */
	ascKeyword                                 57362 /* "ASC" */
	asciiKeyword                               57592 /* "ASCII" */
	assignGtidsToAnonymousTransactionsKeyword  57971 /* "ASSIGN_GTIDS_TO_ANONYMOUS_TRANSACTIONS" */
	atKeyword                                  57795 /* "AT" */
	atomicKeyword                              57813 /* "ATOMIC" */
	autoIncrementKeyword                       57593 /* "AUTO_INCREMENT" */
	autoextendSizeKeyword                      57868 /* "AUTOEXTEND_SIZE" */
	avgKeyword                                 57595 /* "AVG" */
	avgRowLengthKeyword                        57594 /* "AVG_ROW_LENGTH" */
	backupKeyword                              57596 /* "BACKUP" */
	beforeKeyword                              57793 /* "BEFORE" */
	beginKeyword                               57597 /* "BEGIN" */
	betweenKeyword                             57363 /* "BETWEEN" */
	bigintKeyword                              57364 /* "BIGINT" */
	binaryKeyword                              57365 /* "BINARY" */
	binlogKeyword                              57598 /* "BINLOG" */
	bitAndKeyword                              58011 /* "BIT_AND" */
	bitKeyword                                 57599 /* "BIT" */
	bitOrKeyword                               58012 /* "BIT_OR" */
	bitXorKeyword                              58013 /* "BIT_XOR" */
	blobKeyword                                57366 /* "BLOB" */
	blockKeyword                               57600 /* "BLOCK" */
	boolKeyword                                57602 /* "BOOL" */
	booleanKeyword                             57601 /* "BOOLEAN" */
	bothKeyword                                57367 /* "BOTH" */
	btreeKeyword                               57603 /* "BTREE" */
	bucketsKeyword                             57794 /* "BUCKETS" */
	byKeyword                                  57368 /* "BY" */
	byteKeyword                                57605 /* "BYTE" */
	cacheKeyword                               57845 /* "CACHE" */
	callKeyword                                57369 /* "CALL" */
	cascadeKeyword                             57370 /* "CASCADE" */
	cascadedKeyword                            57606 /* "CASCADED" */
	caseKeyword                                57371 /* "CASE" */
	castKeyword                                58014 /* "CAST" */
	chainKeyword                               57607 /* "CHAIN" */
	changeKeyword                              57372 /* "CHANGE" */
	channelKeyword                             57902 /* "CHANNEL" */
	charKeyword                                57374 /* "CHAR" */
	characterKeyword                           57373 /* "CHARACTER" */
	charsetKeyword                             57608 /* "CHARSET" */
	checkKeyword                               57375 /* "CHECK" */
	checksumKeyword                            57609 /* "CHECKSUM" */
	cipherKeyword                              57610 /* "CIPHER" */
	cleanupKeyword                             57611 /* "CLEANUP" */
	clientKeyword                              57612 /* "CLIENT" */
	cloneKeyword                               57569 /* "CLONE" */
	closeKeyword                               57814 /* "CLOSE" */
	coalesceKeyword                            57613 /* "COALESCE" */
	collateKeyword                             57376 /* "COLLATE" */
	collationKeyword                           57614 /* "COLLATION" */
	columnKeyword                              57377 /* "COLUMN" */
	columnsKeyword                             57615 /* "COLUMNS" */
	commentKeyword                             57616 /* "COMMENT" */
	commitKeyword                              57617 /* "COMMIT" */
	committedKeyword                           57618 /* "COMMITTED" */
	compactKeyword                             57619 /* "COMPACT" */
	completionKeyword                          57796 /* "COMPLETION" */
	componentKeyword                           57570 /* "COMPONENT" */
	compressedKeyword                          57620 /* "COMPRESSED" */
	compressionKeyword                         57621 /* "COMPRESSION" */
	concurrentKeyword                          57917 /* "CONCURRENT" */
	conditionKeyword                           57815 /* "CONDITION" */
	connectionKeyword                          57622 /* "CONNECTION" */
	consistentKeyword                          57623 /* "CONSISTENT" */
	constraintKeyword                          57378 /* "CONSTRAINT" */
	containsKeyword                            57797 /* "CONTAINS" */
	contextKeyword                             57624 /* "CONTEXT" */
	continueKeyword                            57816 /* "CONTINUE" */
	convertKeyword                             57379 /* "CONVERT" */
	copyKeyword                                58015 /* "COPY" */
	countKeyword                               58016 /* "COUNT" */
	cpuKeyword                                 57625 /* "CPU" */
	createKeyword                              57380 /* "CREATE" */
	crossKeyword                               57381 /* "CROSS" */
	cubeKeyword                                57860 /* "CUBE" */
	cumeDistKeyword                            57382 /* "CUME_DIST" */
	currentDateKeyword                         57383 /* "CURRENT_DATE" */
	currentKeyword                             57626 /* "CURRENT" */
	currentPosKeyword                          57993 /* "CURRENT_POS" */
	currentRoleKeyword                         57387 /* "CURRENT_ROLE" */
	currentTimeKeyword                         57384 /* "CURRENT_TIME" */
	currentTimestampKeyword                    57385 /* "CURRENT_TIMESTAMP" */
	currentUserKeyword                         57386 /* "CURRENT_USER" */
	cursorKeyword                              57817 /* "CURSOR" */
	curtimeKeyword                             58017 /* "CURTIME" */
	cycleKeyword                               57846 /* "CYCLE" */
	dataKeyword                                57628 /* "DATA" */
	databaseKeyword                            57388 /* "DATABASE" */
	databasesKeyword                           57389 /* "DATABASES" */
	datafileKeyword                            57862 /* "DATAFILE" */
	dateAddKeyword                             58018 /* "DATE_ADD" */
	dateKeyword                                57629 /* "DATE" */
	dateSubKeyword                             58019 /* "DATE_SUB" */
	datetimeKeyword                            57630 /* "DATETIME" */
	dayHourKeyword                             57390 /* "DAY_HOUR" */
	dayKeyword                                 57627 /* "DAY" */
	dayMicrosecondKeyword                      57391 /* "DAY_MICROSECOND" */
	dayMinuteKeyword                           57392 /* "DAY_MINUTE" */
	daySecondKeyword                           57393 /* "DAY_SECOND" */
	deallocateKeyword                          57631 /* "DEALLOCATE" */
	decimalKeyword                             57394 /* "DECIMAL" */
	declareKeyword                             57818 /* "DECLARE" */
	defaultAuthKeyword                         57991 /* "DEFAULT_AUTH" */
	defaultKeyword                             57395 /* "DEFAULT" */
	definerKeyword                             57632 /* "DEFINER" */
	delayKeyWriteKeyword                       57633 /* "DELAY_KEY_WRITE" */
	delayedKeyword                             57396 /* "DELAYED" */
	deleteKeyword                              57397 /* "DELETE" */
	denseRankKeyword                           57398 /* "DENSE_RANK" */
	descKeyword                                57399 /* "DESC" */
	describeKeyword                            57400 /* "DESCRIBE" */
	deterministicKeyword                       57798 /* "DETERMINISTIC" */
	diagnosticsKeyword                         57571 /* "DIAGNOSTICS" */
	directoryKeyword                           57903 /* "DIRECTORY" */
	disableKeyword                             57634 /* "DISABLE" */
	discardKeyword                             57883 /* "DISCARD" */
	distinctKeyword                            57401 /* "DISTINCT" */
	distinctrowKeyword                         57402 /* "DISTINCTROW" */
	divKeyword                                 57403 /* "DIV" */
	doDomainIdsKeyword                         57976 /* "DO_DOMAIN_IDS" */
	doKeyword                                  57635 /* "DO" */
	doubleKeyword                              57404 /* "DOUBLE" */
	dropKeyword                                57405 /* "DROP" */
	dualKeyword                                57406 /* "DUAL" */
	dumpfileKeyword                            57890 /* "DUMPFILE" */
	duplicateKeyword                           57636 /* "DUPLICATE" */
	dynamicKeyword                             57637 /* "DYNAMIC" */
	eachKeyword                                57799 /* "EACH" */
	elseKeyword                                57407 /* "ELSE" */
	elseifKeyword                              57819 /* "ELSEIF" */
	emptyKeyword                               57901 /* "EMPTY" */
	enableKeyword                              57638 /* "ENABLE" */
	enclosedKeyword                            57408 /* "ENCLOSED" */
	endKeyword                                 57639 /* "END" */
	endsKeyword                                57800 /* "ENDS" */
	engineKeyword                              57640 /* "ENGINE" */
	enginesKeyword                             57641 /* "ENGINES" */
	enumKeyword                                57642 /* "ENUM" */
	errorKeyword                               57566 /* "ERROR" */
	errorsKeyword                              57783 /* "ERRORS" */
	escapeKeyword                              57645 /* "ESCAPE" */
	escapedKeyword                             57409 /* "ESCAPED" */
	eventKeyword                               57643 /* "EVENT" */
	eventsKeyword                              57644 /* "EVENTS" */
	everyKeyword                               57801 /* "EVERY" */
	exceptKeyword                              57412 /* "EXCEPT" */
	exchangeKeyword                            57882 /* "EXCHANGE" */
	excludeKeyword                             57646 /* "EXCLUDE" */
	exclusiveKeyword                           57647 /* "EXCLUSIVE" */
	executeKeyword                             57648 /* "EXECUTE" */
	existsKeyword                              57410 /* "EXISTS" */
	exitKeyword                                57820 /* "EXIT" */
	expansionKeyword                           57572 /* "EXPANSION" */
	expireKeyword                              57649 /* "EXPIRE" */
	explainKeyword                             57411 /* "EXPLAIN" */
	extendedKeyword                            57650 /* "EXTENDED" */
	extentSizeKeyword                          57866 /* "EXTENT_SIZE" */
	extractKeyword                             58020 /* "EXTRACT" */
	falseKeyword                               57414 /* "FALSE" */
	faultsKeyword                              57656 /* "FAULTS" */
	fetchKeyword                               57821 /* "FETCH" */
	fieldsKeyword                              57657 /* "FIELDS" */
	fileBlockSizeKeyword                       57865 /* "FILE_BLOCK_SIZE" */
	firstKeyword                               57658 /* "FIRST" */
	firstValueKeyword                          57415 /* "FIRST_VALUE" */
	fixedKeyword                               57659 /* "FIXED" */
	floatKeyword                               57416 /* "FLOAT" */
	flushKeyword                               57660 /* "FLUSH" */
	followingKeyword                           57661 /* "FOLLOWING" */
	followsKeyword                             57802 /* "FOLLOWS" */
	forKeyword                                 57417 /* "FOR" */
	forceKeyword                               57418 /* "FORCE" */
	foreignKeyword                             57419 /* "FOREIGN" */
	formatKeyword                              57662 /* "FORMAT" */
	foundKeyword                               57822 /* "FOUND" */
	fromKeyword                                57420 /* "FROM" */
	fullKeyword                                57663 /* "FULL" */
	fulltextKeyword                            57421 /* "FULLTEXT" */
	functionKeyword                            57664 /* "FUNCTION" */
	generateKeyword                            57997 /* "GENERATE" */
	generatedKeyword                           57422 /* "GENERATED" */
	geometryKeyword                            58000 /* "GEOMETRY" */
	geometrycollectionKeyword                  58007 /* "GEOMETRYCOLLECTION" */
	getFormatKeyword                           58021 /* "GET_FORMAT" */
	getKeyword                                 57573 /* "GET" */
	getMasterPublicKeyKeyword                  57958 /* "GET_MASTER_PUBLIC_KEY" */
	getSourcePublicKeyKeyword                  57959 /* "GET_SOURCE_PUBLIC_KEY" */
	globalKeyword                              57760 /* "GLOBAL" */
	grantKeyword                               57423 /* "GRANT" */
	grantsKeyword                              57665 /* "GRANTS" */
	groupConcatKeyword                         58022 /* "GROUP_CONCAT" */
	groupKeyword                               57424 /* "GROUP" */
	groupsKeyword                              57425 /* "GROUPS" */
	gtidOnlyKeyword                            57973 /* "GTID_ONLY" */
	gtidsKeyword                               57574 /* "GTIDS" */
	handlerKeyword                             57823 /* "HANDLER" */
	hashKeyword                                57666 /* "HASH" */
	havingKeyword                              57426 /* "HAVING" */
	highPriorityKeyword                        57427 /* "HIGH_PRIORITY" */
	hourKeyword                                57667 /* "HOUR" */
	hourMicrosecondKeyword                     57428 /* "HOUR_MICROSECOND" */
	hourMinuteKeyword                          57429 /* "HOUR_MINUTE" */
	hourSecondKeyword                          57430 /* "HOUR_SECOND" */
	identifiedKeyword                          57668 /* "IDENTIFIED" */
	ifKeyword                                  57431 /* "IF" */
	ignoreDomainIdsKeyword                     57977 /* "IGNORE_DOMAIN_IDS" */
	ignoreKeyword                              57432 /* "IGNORE" */
	ignoreServerIdsKeyword                     57975 /* "IGNORE_SERVER_IDS" */
	immediateKeyword                           57651 /* "IMMEDIATE" */
	importKeyword                              57884 /* "IMPORT" */
	inKeyword                                  57433 /* "IN" */
	incrementKeyword                           57843 /* "INCREMENT" */
	indexKeyword                               57434 /* "INDEX" */
	indexesKeyword                             57671 /* "INDEXES" */
	inet4Keyword                               57788 /* "INET4" */
	inet6Keyword                               57789 /* "INET6" */
	infileKeyword                              57435 /* "INFILE" */
	initialSizeKeyword                         57867 /* "INITIAL_SIZE" */
	innerKeyword                               57436 /* "INNER" */
	inoutKeyword                               57488 /* "INOUT" */
	inplaceKeyword                             58024 /* "INPLACE" */
	insertKeyword                              57441 /* "INSERT" */
	installKeyword                             57575 /* "INSTALL" */
	instanceKeyword                            57576 /* "INSTANCE" */
	instantKeyword                             58025 /* "INSTANT" */
	int1Keyword                                57443 /* "INT1" */
	int2Keyword                                57444 /* "INT2" */
	int3Keyword                                57445 /* "INT3" */
	int4Keyword                                57446 /* "INT4" */
	int8Keyword                                57447 /* "INT8" */
	intKeyword                                 57442 /* "INT" */
	integerKeyword                             57437 /* "INTEGER" */
	internalKeyword                            58026 /* "INTERNAL" */
	intersectKeyword                           57413 /* "INTERSECT" */
	intervalKeyword                            57438 /* "INTERVAL" */
	intoKeyword                                57439 /* "INTO" */
	invisibleKeyword                           57895 /* "INVISIBLE" */
	invokerKeyword                             57672 /* "INVOKER" */
	ioKeyword                                  57673 /* "IO" */
	ioThreadKeyword                            57904 /* "IO_THREAD" */
	ipcKeyword                                 57674 /* "IPC" */
	isKeyword                                  57440 /* "IS" */
	isolationKeyword                           57669 /* "ISOLATION" */
	issuerKeyword                              57670 /* "ISSUER" */
	iterateKeyword                             57824 /* "ITERATE" */
	joinKeyword                                57448 /* "JOIN" */
	jsonKeyword                                57675 /* "JSON" */
	jsonTableKeyword                           57565 /* "JSON_TABLE" */
	keyBlockSizeKeyword                        57677 /* "KEY_BLOCK_SIZE" */
	keyKeyword                                 57449 /* "KEY" */
	keysKeyword                                57450 /* "KEYS" */
	killKeyword                                57451 /* "KILL" */
	lagKeyword                                 57452 /* "LAG" */
	languageKeyword                            57803 /* "LANGUAGE" */
	lastKeyword                                57679 /* "LAST" */
	lastValueKeyword                           57453 /* "LAST_VALUE" */
	lateralKeyword                             57564 /* "LATERAL" */
	leadKeyword                                57454 /* "LEAD" */
	leadingKeyword                             57455 /* "LEADING" */
	leaveKeyword                               57825 /* "LEAVE" */
	leavesKeyword                              57905 /* "LEAVES" */
	leftKeyword                                57456 /* "LEFT" */
	lessKeyword                                57680 /* "LESS" */
	levelKeyword                               57681 /* "LEVEL" */
	likeKeyword                                57457 /* "LIKE" */
	limitKeyword                               57458 /* "LIMIT" */
	linearKeyword                              57460 /* "LINEAR" */
	linesKeyword                               57459 /* "LINES" */
	linestringKeyword                          58002 /* "LINESTRING" */
	loadKeyword                                57461 /* "LOAD" */
	localKeyword                               57678 /* "LOCAL" */
	localtimeKeyword                           57462 /* "LOCALTIME" */
	localtimestampKeyword                      57463 /* "LOCALTIMESTAMP" */
	lockKeyword                                57464 /* "LOCK" */
	lockedKeyword                              57837 /* "LOCKED" */
	logKeyword                                 57792 /* "LOG" */
	logfileKeyword                             57873 /* "LOGFILE" */
	logsKeyword                                57791 /* "LOGS" */
	longKeyword                                57552 /* "LONG" */
	longblobKeyword                            57465 /* "LONGBLOB" */
	longtextKeyword                            57466 /* "LONGTEXT" */
	loopKeyword                                57826 /* "LOOP" */
	lowPriorityKeyword                         57467 /* "LOW_PRIORITY" */
	masterAutoPositionKeyword                  57966 /* "MASTER_AUTO_POSITION" */
	masterBindKeyword                          57920 /* "MASTER_BIND" */
	masterCompressionAlgorithmsKeyword         57962 /* "MASTER_COMPRESSION_ALGORITHMS" */
	masterConnectRetryKeyword                  57928 /* "MASTER_CONNECT_RETRY" */
	masterDelayKeyword                         57932 /* "MASTER_DELAY" */
	masterDemoteToReplicaKeyword               57980 /* "MASTER_DEMOTE_TO_REPLICA" */
	masterDemoteToSlaveKeyword                 57979 /* "MASTER_DEMOTE_TO_SLAVE" */
	masterGTIDPosKeyword                       57987 /* "MASTER_GTID_POS" */
	masterHeartbeatPeriodKeyword               57960 /* "MASTER_HEARTBEAT_PERIOD" */
	masterHostKeyword                          57918 /* "MASTER_HOST" */
	masterKeyword                              57682 /* "MASTER" */
	masterLogFileKeyword                       57981 /* "MASTER_LOG_FILE" */
	masterLogPosKeyword                        57983 /* "MASTER_LOG_POS" */
	masterPasswordKeyword                      57924 /* "MASTER_PASSWORD" */
	masterPortKeyword                          57926 /* "MASTER_PORT" */
	masterPublicKeyPathKeyword                 57956 /* "MASTER_PUBLIC_KEY_PATH" */
	masterRetryCountKeyword                    57930 /* "MASTER_RETRY_COUNT" */
	masterSSLCaKeyword                         57936 /* "MASTER_SSL_CA" */
	masterSSLCapathKeyword                     57938 /* "MASTER_SSL_CAPATH" */
	masterSSLCertKeyword                       57940 /* "MASTER_SSL_CERT" */
	masterSSLCipherKeyword                     57942 /* "MASTER_SSL_CIPHER" */
	masterSSLCrlKeyword                        57948 /* "MASTER_SSL_CRL" */
	masterSSLCrlpathKeyword                    57950 /* "MASTER_SSL_CRLPATH" */
	masterSSLKeyKeyword                        57944 /* "MASTER_SSL_KEY" */
	masterSSLKeyword                           57934 /* "MASTER_SSL" */
	masterSSLVerifyServerCertKeyword           57946 /* "MASTER_SSL_VERIFY_SERVER_CERT" */
	masterTLSCiphersuitesKeyword               57954 /* "MASTER_TLS_CIPHERSUITES" */
	masterTLSVersionKeyword                    57952 /* "MASTER_TLS_VERSION" */
	masterUseGTIDKeyword                       57978 /* "MASTER_USE_GTID" */
	masterUserKeyword                          57922 /* "MASTER_USER" */
	masterZstdCompressionLevelKeyword          57964 /* "MASTER_ZSTD_COMPRESSION_LEVEL" */
	matchKeyword                               57577 /* "MATCH" */
	maxConnectionsPerHourKeyword               57689 /* "MAX_CONNECTIONS_PER_HOUR" */
	maxExecutionTimeKeyword                    58029 /* "MAX_EXECUTION_TIME" */
	maxKeyword                                 58028 /* "MAX" */
	maxQueriesPerHourKeyword                   57690 /* "MAX_QUERIES_PER_HOUR" */
	maxRowsKeyword                             57688 /* "MAX_ROWS" */
	maxSizeKeyword                             57869 /* "MAX_SIZE" */
	maxUpdatesPerHourKeyword                   57691 /* "MAX_UPDATES_PER_HOUR" */
	maxUserConnectionsKeyword                  57692 /* "MAX_USER_CONNECTIONS" */
	maxvalueKeyword                            57468 /* "MAXVALUE" */
	mediumblobKeyword                          57469 /* "MEDIUMBLOB" */
	mediumintKeyword                           57470 /* "MEDIUMINT" */
	mediumtextKeyword                          57471 /* "MEDIUMTEXT" */
	memberKeyword                              57906 /* "MEMBER" */
	memoryKeyword                              57693 /* "MEMORY" */
	mergeKeyword                               57694 /* "MERGE" */
	microsecondKeyword                         57683 /* "MICROSECOND" */
	migrateKeyword                             57856 /* "MIGRATE" */
	minKeyword                                 58027 /* "MIN" */
	minRowsKeyword                             57695 /* "MIN_ROWS" */
	minuteKeyword                              57684 /* "MINUTE" */
	minuteMicrosecondKeyword                   57472 /* "MINUTE_MICROSECOND" */
	minuteSecondKeyword                        57473 /* "MINUTE_SECOND" */
	minvalueKeyword                            57844 /* "MINVALUE" */
	modKeyword                                 57474 /* "MOD" */
	modeKeyword                                57685 /* "MODE" */
	modifiesKeyword                            57804 /* "MODIFIES" */
	modifyKeyword                              57686 /* "MODIFY" */
	monthKeyword                               57687 /* "MONTH" */
	multilinestringKeyword                     58005 /* "MULTILINESTRING" */
	multipointKeyword                          58004 /* "MULTIPOINT" */
	multipolygonKeyword                        58006 /* "MULTIPOLYGON" */
	namesKeyword                               57696 /* "NAMES" */
	nationalKeyword                            57697 /* "NATIONAL" */
	naturalKeyword                             57567 /* "NATURAL" */
	nestedKeyword                              57899 /* "NESTED" */
	networkNamespaceKeyword                    57974 /* "NETWORK_NAMESPACE" */
	neverKeyword                               57698 /* "NEVER" */
	nextKeyword                                57907 /* "NEXT" */
	nextRowIdKeyword                           58023 /* "NEXT_ROW_ID" */
	noKeyword                                  57699 /* "NO" */
	noWriteToBinlogKeyword                     57476 /* "NO_WRITE_TO_BINLOG" */
	nocacheKeyword                             57850 /* "NOCACHE" */
	nocycleKeyword                             57849 /* "NOCYCLE" */
	nodegroupKeyword                           57870 /* "NODEGROUP" */
	nomaxvalueKeyword                          57847 /* "NOMAXVALUE" */
	nominvalueKeyword                          57848 /* "NOMINVALUE" */
	noneKeyword                                57700 /* "NONE" */
	notKeyword                                 57475 /* "NOT" */
	nowKeyword                                 58030 /* "NOW" */
	nowaitKeyword                              57835 /* "NOWAIT" */
	nthValueKeyword                            57477 /* "NTH_VALUE" */
	ntileKeyword                               57478 /* "NTILE" */
	nullKeyword                                57479 /* "NULL" */
	nullsKeyword                               57701 /* "NULLS" */
	numericKeyword                             57480 /* "NUMERIC" */
	nvarcharKeyword                            57481 /* "NVARCHAR" */
	objectKeyword                              57915 /* "OBJECT" */
	ofKeyword                                  57805 /* "OF" */
	offKeyword                                 57998 /* "OFF" */
	offsetKeyword                              57702 /* "OFFSET" */
	onKeyword                                  57482 /* "ON" */
	oneKeyword                                 57858 /* "ONE" */
	onlyKeyword                                57703 /* "ONLY" */
	openKeyword                                57753 /* "OPEN" */
	optimizeKeyword                            57892 /* "OPTIMIZE" */
	optionKeyword                              57483 /* "OPTION" */
	optionallyKeyword                          57484 /* "OPTIONALLY" */
	optionsKeyword                             57864 /* "OPTIONS" */
	orKeyword                                  57485 /* "OR" */
	orderKeyword                               57486 /* "ORDER" */
	ordinalityKeyword                          57900 /* "ORDINALITY" */
	othersKeyword                              57704 /* "OTHERS" */
	outKeyword                                 57489 /* "OUT" */
	outerKeyword                               57487 /* "OUTER" */
	outfileKeyword                             57889 /* "OUTFILE" */
	overKeyword                                57490 /* "OVER" */
	packKeysKeyword                            57491 /* "PACK_KEYS" */
	pageKeyword                                57705 /* "PAGE" */
	partitionKeyword                           57492 /* "PARTITION" */
	partitioningKeyword                        57888 /* "PARTITIONING" */
	partitionsKeyword                          57707 /* "PARTITIONS" */
	passwordKeyword                            57706 /* "PASSWORD" */
	pathKeyword                                57898 /* "PATH" */
	percentRankKeyword                         57493 /* "PERCENT_RANK" */
	periodKeyword                              57708 /* "PERIOD" */
	persistKeyword                             57652 /* "PERSIST" */
	persistOnlyKeyword                         57653 /* "PERSIST_ONLY" */
	persistentKeyword                          57654 /* "PERSISTENT" */
	phaseKeyword                               57859 /* "PHASE" */
	pluginDirKeyword                           57992 /* "PLUGIN_DIR" */
	pluginKeyword                              57908 /* "PLUGIN" */
	pluginsKeyword                             57710 /* "PLUGINS" */
	pointKeyword                               58001 /* "POINT" */
	polygonKeyword                             58003 /* "POLYGON" */
	positionKeyword                            58031 /* "POSITION" */
	precedesKeyword                            57806 /* "PRECEDES" */
	precedingKeyword                           57711 /* "PRECEDING" */
	precisionKeyword                           57494 /* "PRECISION" */
	prepareKeyword                             57712 /* "PREPARE" */
	preserveKeyword                            57807 /* "PRESERVE" */
	prevKeyword                                57909 /* "PREV" */
	primaryKeyword                             57495 /* "PRIMARY" */
	privilegeChecksUserKeyword                 57972 /* "PRIVILEGE_CHECKS_USER" */
	privilegesKeyword                          57713 /* "PRIVILEGES" */
	procedureKeyword                           57496 /* "PROCEDURE" */
	processKeyword                             57714 /* "PROCESS" */
	processlistKeyword                         57715 /* "PROCESSLIST" */
	profileKeyword                             57716 /* "PROFILE" */
	profilesKeyword                            57717 /* "PROFILES" */
	purgeKeyword                               57790 /* "PURGE" */
	quarterKeyword                             57718 /* "QUARTER" */
	queriesKeyword                             57720 /* "QUERIES" */
	queryKeyword                               57719 /* "QUERY" */
	quickKeyword                               57721 /* "QUICK" */
	rangeKeyword                               57498 /* "RANGE" */
	rankKeyword                                57499 /* "RANK" */
	readKeyword                                57500 /* "READ" */
	readsKeyword                               57808 /* "READS" */
	realKeyword                                57501 /* "REAL" */
	recentKeyword                              58032 /* "RECENT" */
	recoverKeyword                             57722 /* "RECOVER" */
	recursiveKeyword                           57509 /* "RECURSIVE" */
	redoBufferSizeKeyword                      57876 /* "REDO_BUFFER_SIZE" */
	redundantKeyword                           57723 /* "REDUNDANT" */
	referencesKeyword                          57502 /* "REFERENCES" */
	regexpKeyword                              57503 /* "REGEXP" */
	relayLogFileKeyword                        57985 /* "RELAY_LOG_FILE" */
	relayLogPosKeyword                         57986 /* "RELAY_LOG_POS" */
	releaseKeyword                             57840 /* "RELEASE" */
	reloadKeyword                              57724 /* "RELOAD" */
	removeKeyword                              57887 /* "REMOVE" */
	renameKeyword                              57504 /* "RENAME" */
	reorganizeKeyword                          57881 /* "REORGANIZE" */
	repairKeyword                              57891 /* "REPAIR" */
	repeatKeyword                              57505 /* "REPEAT" */
	repeatableKeyword                          57725 /* "REPEATABLE" */
	replaceKeyword                             57506 /* "REPLACE" */
	replicaKeyword                             57578 /* "REPLICA" */
	replicaPosKeyword                          57995 /* "REPLICA_POS" */
	replicasKeyword                            57910 /* "REPLICAS" */
	replicationKeyword                         57727 /* "REPLICATION" */
	requireKeyword                             57507 /* "REQUIRE" */
	requireRowFormatKeyword                    57969 /* "REQUIRE_ROW_FORMAT" */
	requireTablePrimaryKeyCheckKeyword         57970 /* "REQUIRE_TABLE_PRIMARY_KEY_CHECK" */
	resetKeyword                               57579 /* "RESET" */
	resignalKeyword                            57827 /* "RESIGNAL" */
	resourceKeyword                            57872 /* "RESOURCE" */
	respectKeyword                             57726 /* "RESPECT" */
	restrictKeyword                            57508 /* "RESTRICT" */
	resumeKeyword                              57855 /* "RESUME" */
	returnKeyword                              57810 /* "RETURN" */
	returningKeyword                           57511 /* "RETURNING" */
	returnsKeyword                             57809 /* "RETURNS" */
	reverseKeyword                             57728 /* "REVERSE" */
	revokeKeyword                              57510 /* "REVOKE" */
	rightKeyword                               57512 /* "RIGHT" */
	rlikeKeyword                               57513 /* "RLIKE" */
	roleKeyword                                57729 /* "ROLE" */
	rollbackKeyword                            57730 /* "ROLLBACK" */
	rollupKeyword                              57838 /* "ROLLUP" */
	routineKeyword                             57731 /* "ROUTINE" */
	rowCountKeyword                            57732 /* "ROW_COUNT" */
	rowFormatKeyword                           57733 /* "ROW_FORMAT" */
	rowKeyword                                 57514 /* "ROW" */
	rowNumberKeyword                           57516 /* "ROW_NUMBER" */
	rowsKeyword                                57515 /* "ROWS" */
	rtreeKeyword                               57604 /* "RTREE" */
	savepointKeyword                           57841 /* "SAVEPOINT" */
	scalarKeyword                              57916 /* "SCALAR" */
	scheduleKeyword                            57811 /* "SCHEDULE" */
	secondKeyword                              57734 /* "SECOND" */
	secondMicrosecondKeyword                   57517 /* "SECOND_MICROSECOND" */
	securityKeyword                            57735 /* "SECURITY" */
	selectKeyword                              57518 /* "SELECT" */
	separatorKeyword                           57736 /* "SEPARATOR" */
	sequenceKeyword                            57842 /* "SEQUENCE" */
	serialKeyword                              57676 /* "SERIAL" */
	serializableKeyword                        57737 /* "SERIALIZABLE" */
	serverKeyword                              57861 /* "SERVER" */
	sessionKeyword                             57738 /* "SESSION" */
	setKeyword                                 57519 /* "SET" */
	shardRowIdBitsKeyword                      57497 /* "SHARD_ROW_ID_BITS" */
	shareKeyword                               57739 /* "SHARE" */
	sharedKeyword                              57740 /* "SHARED" */
	showKeyword                                57520 /* "SHOW" */
	shutdownKeyword                            57580 /* "SHUTDOWN" */
	signalKeyword                              57828 /* "SIGNAL" */
	signedKeyword                              57741 /* "SIGNED" */
	skipKeyword                                57836 /* "SKIP" */
	slaveKeyword                               57742 /* "SLAVE" */
	slavePosKeyword                            57994 /* "SLAVE_POS" */
	slavesKeyword                              57911 /* "SLAVES" */
	slowKeyword                                57743 /* "SLOW" */
	smallintKeyword                            57521 /* "SMALLINT" */
	snapshotKeyword                            57744 /* "SNAPSHOT" */
	someKeyword                                57759 /* "SOME" */
	sonameKeyword                              57852 /* "SONAME" */
	soundsKeyword                              57581 /* "SOUNDS" */
	sourceAutoPositionKeyword                  57967 /* "SOURCE_AUTO_POSITION" */
	sourceBindKeyword                          57921 /* "SOURCE_BIND" */
	sourceCompressionAlgorithmsKeyword         57963 /* "SOURCE_COMPRESSION_ALGORITHMS" */
	sourceConnectRetryKeyword                  57929 /* "SOURCE_CONNECT_RETRY" */
	sourceConnectionAutoFailoverKeyword        57968 /* "SOURCE_CONNECTION_AUTO_FAILOVER" */
	sourceDelayKeyword                         57933 /* "SOURCE_DELAY" */
	sourceHeartbeatPeriodKeyword               57961 /* "SOURCE_HEARTBEAT_PERIOD" */
	sourceHostKeyword                          57919 /* "SOURCE_HOST" */
	sourceKeyword                              57754 /* "SOURCE" */
	sourceLogFileKeyword                       57982 /* "SOURCE_LOG_FILE" */
	sourceLogPosKeyword                        57984 /* "SOURCE_LOG_POS" */
	sourcePasswordKeyword                      57925 /* "SOURCE_PASSWORD" */
	sourcePortKeyword                          57927 /* "SOURCE_PORT" */
	sourcePublicKeyPathKeyword                 57957 /* "SOURCE_PUBLIC_KEY_PATH" */
	sourceRetryCountKeyword                    57931 /* "SOURCE_RETRY_COUNT" */
	sourceSSLCaKeyword                         57937 /* "SOURCE_SSL_CA" */
	sourceSSLCapathKeyword                     57939 /* "SOURCE_SSL_CAPATH" */
	sourceSSLCertKeyword                       57941 /* "SOURCE_SSL_CERT" */
	sourceSSLCipherKeyword                     57943 /* "SOURCE_SSL_CIPHER" */
	sourceSSLCrlKeyword                        57949 /* "SOURCE_SSL_CRL" */
	sourceSSLCrlpathKeyword                    57951 /* "SOURCE_SSL_CRLPATH" */
	sourceSSLKeyKeyword                        57945 /* "SOURCE_SSL_KEY" */
	sourceSSLKeyword                           57935 /* "SOURCE_SSL" */
	sourceSSLVerifyServerCertKeyword           57947 /* "SOURCE_SSL_VERIFY_SERVER_CERT" */
	sourceTLSCiphersuitesKeyword               57955 /* "SOURCE_TLS_CIPHERSUITES" */
	sourceTLSVersionKeyword                    57953 /* "SOURCE_TLS_VERSION" */
	sourceUserKeyword                          57923 /* "SOURCE_USER" */
	sourceZstdCompressionLevelKeyword          57965 /* "SOURCE_ZSTD_COMPRESSION_LEVEL" */
	spatialKeyword                             57585 /* "SPATIAL" */
	sqlAfterGtidsKeyword                       57989 /* "SQL_AFTER_GTIDS" */
	sqlAfterMtsGapsKeyword                     57990 /* "SQL_AFTER_MTS_GAPS" */
	sqlBeforeGtidsKeyword                      57988 /* "SQL_BEFORE_GTIDS" */
	sqlBigResultKeyword                        57523 /* "SQL_BIG_RESULT" */
	sqlBufferResultKeyword                     57745 /* "SQL_BUFFER_RESULT" */
	sqlCacheKeyword                            57746 /* "SQL_CACHE" */
	sqlCalcFoundRowsKeyword                    57524 /* "SQL_CALC_FOUND_ROWS" */
	sqlKeyword                                 57522 /* "SQL" */
	sqlNoCacheKeyword                          57747 /* "SQL_NO_CACHE" */
	sqlSmallResultKeyword                      57525 /* "SQL_SMALL_RESULT" */
	sqlStateKeyword                            57830 /* "SQLSTATE" */
	sqlThreadKeyword                           57912 /* "SQL_THREAD" */
	sqlexceptionKeyword                        57829 /* "SQLEXCEPTION" */
	sqlwarningKeyword                          57831 /* "SQLWARNING" */
	sridKeyword                                58008 /* "SRID" */
	sslKeyword                                 57526 /* "SSL" */
	stackedKeyword                             57582 /* "STACKED" */
	startKeyword                               57748 /* "START" */
	startingKeyword                            57527 /* "STARTING" */
	startsKeyword                              57812 /* "STARTS" */
	statementKeyword                           57655 /* "STATEMENT" */
	statsPersistentKeyword                     57749 /* "STATS_PERSISTENT" */
	statusKeyword                              57750 /* "STATUS" */
	stdKeyword                                 58033 /* "STD" */
	stddevKeyword                              58034 /* "STDDEV" */
	stddevPopKeyword                           58035 /* "STDDEV_POP" */
	stddevSampKeyword                          58036 /* "STDDEV_SAMP" */
	stopKeyword                                57583 /* "STOP" */
	storedKeyword                              57530 /* "STORED" */
	straightJoinKeyword                        57528 /* "STRAIGHT_JOIN" */
	streamKeyword                              57996 /* "STREAM" */
	stringKeyword                              57853 /* "STRING" */
	subdateKeyword                             58037 /* "SUBDATE" */
	subjectKeyword                             57755 /* "SUBJECT" */
	subpartitionKeyword                        57756 /* "SUBPARTITION" */
	subpartitionsKeyword                       57757 /* "SUBPARTITIONS" */
	substringKeyword                           58039 /* "SUBSTRING" */
	sumKeyword                                 58038 /* "SUM" */
	superKeyword                               57758 /* "SUPER" */
	suspendKeyword                             57857 /* "SUSPEND" */
	swapsKeyword                               57751 /* "SWAPS" */
	switchesKeyword                            57752 /* "SWITCHES" */
	systemKeyword                              57880 /* "SYSTEM" */
	tableKeyword                               57529 /* "TABLE" */
	tablesKeyword                              57761 /* "TABLES" */
	tablespaceKeyword                          57762 /* "TABLESPACE" */
	temporaryKeyword                           57763 /* "TEMPORARY" */
	temptableKeyword                           57764 /* "TEMPTABLE" */
	terminatedKeyword                          57531 /* "TERMINATED" */
	textKeyword                                57765 /* "TEXT" */
	thanKeyword                                57766 /* "THAN" */
	thenKeyword                                57532 /* "THEN" */
	threadPriorityKeyword                      57877 /* "THREAD_PRIORITY" */
	tiesKeyword                                57768 /* "TIES" */
	timeKeyword                                57767 /* "TIME" */
	timestampKeyword                           57769 /* "TIMESTAMP" */
	timestampaddKeyword                        58040 /* "TIMESTAMPADD" */
	timestampdiffKeyword                       58041 /* "TIMESTAMPDIFF" */
	tinyblobKeyword                            57533 /* "TINYBLOB" */
	tinyintKeyword                             57534 /* "TINYINT" */
	tinytextKeyword                            57535 /* "TINYTEXT" */
	toKeyword                                  57536 /* "TO" */
	tokudbDefaultKeyword                       58042 /* "TOKUDB_DEFAULT" */
	tokudbFastKeyword                          58043 /* "TOKUDB_FAST" */
	tokudbLzmaKeyword                          58044 /* "TOKUDB_LZMA" */
	tokudbQuicklzKeyword                       58045 /* "TOKUDB_QUICKLZ" */
	tokudbSmallKeyword                         58047 /* "TOKUDB_SMALL" */
	tokudbSnappyKeyword                        58046 /* "TOKUDB_SNAPPY" */
	tokudbUncompressedKeyword                  58048 /* "TOKUDB_UNCOMPRESSED" */
	tokudbZlibKeyword                          58049 /* "TOKUDB_ZLIB" */
	topKeyword                                 58050 /* "TOP" */
	traditionalKeyword                         57896 /* "TRADITIONAL" */
	trailingKeyword                            57537 /* "TRAILING" */
	transactionKeyword                         57770 /* "TRANSACTION" */
	treeKeyword                                57897 /* "TREE" */
	triggerKeyword                             57538 /* "TRIGGER" */
	triggersKeyword                            57771 /* "TRIGGERS" */
	trimKeyword                                58051 /* "TRIM" */
	trueKeyword                                57539 /* "TRUE" */
	truncateKeyword                            57772 /* "TRUNCATE" */
	typeKeyword                                57879 /* "TYPE" */
	unboundedKeyword                           57773 /* "UNBOUNDED" */
	uncommittedKeyword                         57774 /* "UNCOMMITTED" */
	undefinedKeyword                           57777 /* "UNDEFINED" */
	undoBufferSizeKeyword                      57875 /* "UNDO_BUFFER_SIZE" */
	undoKeyword                                57832 /* "UNDO" */
	undofileKeyword                            57878 /* "UNDOFILE" */
	uninstallKeyword                           57584 /* "UNINSTALL" */
	unionKeyword                               57541 /* "UNION" */
	uniqueKeyword                              57540 /* "UNIQUE" */
	unknownKeyword                             57775 /* "UNKNOWN" */
	unlockKeyword                              57542 /* "UNLOCK" */
	unsignedKeyword                            57543 /* "UNSIGNED" */
	untilKeyword                               57833 /* "UNTIL" */
	updateKeyword                              57544 /* "UPDATE" */
	upgradeKeyword                             57893 /* "UPGRADE" */
	usageKeyword                               57545 /* "USAGE" */
	useKeyword                                 57546 /* "USE" */
	userKeyword                                57776 /* "USER" */
	usingKeyword                               57547 /* "USING" */
	utcDateKeyword                             57548 /* "UTC_DATE" */
	utcTimeKeyword                             57550 /* "UTC_TIME" */
	utcTimestampKeyword                        57549 /* "UTC_TIMESTAMP" */
	uuidKeyword                                57787 /* "UUID" */
	validationKeyword                          57885 /* "VALIDATION" */
	valueKeyword                               57778 /* "VALUE" */
	valuesKeyword                              57551 /* "VALUES" */
	varPopKeyword                              58053 /* "VAR_POP" */
	varSampKeyword                             58054 /* "VAR_SAMP" */
	varbinaryKeyword                           57554 /* "VARBINARY" */
	varcharKeyword                             57553 /* "VARCHAR" */
	variablesKeyword                           57779 /* "VARIABLES" */
	varianceKeyword                            58052 /* "VARIANCE" */
	vcpuKeyword                                57874 /* "VCPU" */
	viewKeyword                                57780 /* "VIEW" */
	virtualKeyword                             57555 /* "VIRTUAL" */
	visibleKeyword                             57894 /* "VISIBLE" */
	waitKeyword                                57871 /* "WAIT" */
	warningsKeyword                            57781 /* "WARNINGS" */
	weekKeyword                                57784 /* "WEEK" */
	weightStringKeyword                        58055 /* "WEIGHT_STRING" */
	whenKeyword                                57556 /* "WHEN" */
	whereKeyword                               57557 /* "WHERE" */
	whileKeyword                               57834 /* "WHILE" */
	windowKeyword                              57559 /* "WINDOW" */
	withKeyword                                57560 /* "WITH" */
	withinKeyword                              57782 /* "WITHIN" */
	withoutKeyword                             57886 /* "WITHOUT" */
	workKeyword                                57839 /* "WORK" */
	wrapperKeyword                             57863 /* "WRAPPER" */
	writeKeyword                               57558 /* "WRITE" */
	x509Keyword                                57785 /* "X509" */
	xaKeyword                                  57854 /* "XA" */
	xmlKeyword                                 57913 /* "XML" */
	xorKeyword                                 57561 /* "XOR" */
	yearKeyword                                57786 /* "YEAR" */
	yearMonthKeyword                           57562 /* "YEAR_MONTH" */
	zerofillKeyword                            57563 /* "ZEROFILL" */
	zoneKeyword                                58009 /* "ZONE" */

// Internal tokens
%token
	aboveCommaPrecedence                       58120
	belowCharsetPrecedence                     58112
	belowCommaPrecedence                       58119
	belowCreateTableSelectPrecedence           58110
	belowEqualPrecedence                       58117
	belowInsertValuesPrecedence                58108
	belowKeyPrecedence                         58113
	belowOnPrecedence                          58116
	belowSetPrecedence                         58107
	belowStringLiteralPrecedence               58106
	belowWithinPrecedence                      58121
	conditionlessJoinPrecedence                58114
	createTableSelectPrecedence                58111
	emptyPrecedence                            58105
	highPrecedenceNotToken                     58102
	ignoreNullsToken                           58104
	insertValuesPrecedence                     58109
	respectNullsToken                          58103
	tableReferencePrecedence                   58115
	unaryMinusPrecedence                       58118
%token <text>
	addDateFunction                            58056
	bitAndFunction                             58057
	bitOrFunction                              58058
	bitXorFunction                             58059
	castFunction                               58060
	countFunction                              58061
	currentDateFunction                        58062
	currentTimeFunction                        58063
	dateAddFunction                            58064
	dateSubFunction                            58065
	extractFunction                            58066
	groupConcatFunction                        58067
	jsonArrayAggregateFunction                 58068
	maxFunction                                58069
	minFunction                                58070
	nowFunction                                58071
	populationStandardDeviationFunction        58077
	populationVarianceFunction                 58081
	positionFunction                           58072
	sampleStandardDeviationFunction            58078
	sampleVarianceFunction                     58082
	substringFunction                          58074
	subtractDateFunction                       58073
	sumFunction                                58075
	sysDateFunction                            58076
	trimFunction                               58079
	userFunction                               58080

// Start symbol
%start Start

// Nonterminal types
%type <value> AdminPartition
%type <value> AggregateQuantifierOpt
%type <value> AlterAlgorithm
%type <statement> AlterDatabaseStmt
%type <value> AlterEventClause
%type <value> AlterEventClausesOpt
%type <statement> AlterEventStmt
%type <statement> AlterFunctionStmt
%type <statement> AlterLogfileGroupStmt
%type <statement> AlterProcedureStmt
%type <statement> AlterResourceGroupStmt
%type <statement> AlterServerStmt
%type <value> AlterTableOptionListOpt
%type <value> AlterTableSpec
%type <value> AlterTableSpecList
%type <statement> AlterTableStmt
%type <statement> AlterTablespaceStmt
%type <statement> AlterUserStmt
%type <statement> AlterViewStmt
%type <value> AnalyzeColumnList
%type <value> AnalyzeIndexList
%type <value> AnalyzePersistentOpt
%type <statement> AnalyzeTableStmt
%type <value> AnyOrAll
%type <text> AsOpt
%type <value> Assignment
%type <value> AssignmentList
%type <value> AuthOptionOpt
%type <value> AuthString
%type <statement> BackupStmt
%type <statement> BeginTransactionStmt
%type <value> BetweenOrNotOp
%type <value> BinaryModifierOpt
%type <value> BinaryOrMaster
%type <statement> BinlogStmt
%type <expression> BitExpr
%type <value> BitValueType
%type <value> BlobType
%type <expression> BoolPri
%type <value> BooleanType
%type <value> BucketsOpt
%type <value> ByItem
%type <value> ByList
%type <value> CTEBody
%type <value> CacheIndexListOpt
%type <value> CacheIndexName
%type <statement> CacheIndexStmt
%type <value> CacheIndexTable
%type <value> CacheIndexTableList
%type <statement> CallStmt
%type <value> CastDatetimeType
%type <value> CastPrecisionOpt
%type <value> CastTimeZone
%type <value> CastType
%type <statement> ChangeMasterStmt
%type <value> ChannelOpt
%type <value> CharacterTypeModifiersOpt
%type <value> CharsetName
%type <text> CharsetOrCharacterSet
%type <statement> CheckTableStmt
%type <statement> ChecksumTableStmt
%type <value> ClearPasswordExpireOptions
%type <value> CloneSSLOpt
%type <statement> CloneStmt
%type <value> CollationClauseOpt
%type <value> CollationName
%type <value> ColumnDef
%type <value> ColumnDefList
%type <text> ColumnKeywordOpt
%type <value> ColumnList
%type <value> ColumnName
%type <value> ColumnNameList
%type <value> ColumnNameListOpt
%type <value> ColumnNameOrUserVariable
%type <value> ColumnNameOrUserVariableList
%type <value> ColumnNameOrUserVariableListOpt
%type <value> ColumnOption
%type <value> ColumnOptionList
%type <value> ColumnOptionListOpt
%type <value> ColumnPositionOpt
%type <expression> ColumnRef
%type <value> ColumnSetValue
%type <value> ColumnSetValueListOpt
%type <statement> CommitStmt
%type <value> CompareOp
%type <value> ComponentSetValue
%type <value> ComponentSetValueList
%type <value> ConnectionOption
%type <value> ConnectionOptionList
%type <value> ConnectionOptionsOpt
%type <value> Constraint
%type <value> ConstraintElem
%type <value> ConstraintKeywordOpt
%type <statement> CreateDatabaseStmt
%type <statement> CreateEventStmt
%type <statement> CreateFunctionStmt
%type <statement> CreateIndexStmt
%type <value> CreateIndexTypeOpt
%type <statement> CreateLogfileGroupStmt
%type <statement> CreateProcedureStmt
%type <statement> CreateResourceGroupStmt
%type <statement> CreateRoleStmt
%type <statement> CreateSequenceStmt
%type <statement> CreateServerStmt
%type <value> CreateTableBody
%type <value> CreateTableDefinition
%type <value> CreateTableOptionList
%type <value> CreateTableSelectOpt
%type <statement> CreateTableStmt
%type <value> CreateTableTail
%type <statement> CreateTablespaceStmt
%type <statement> CreateTriggerStmt
%type <statement> CreateUserStmt
%type <statement> CreateViewStmt
%type <expression> CurrentTimeFunction
%type <text> CurrentTimeFunctionName
%type <text> CurrentTimeKeyword
%type <value> DBName
%type <text> DatabaseKeyword
%type <value> DatabaseOption
%type <value> DatabaseOptionList
%type <value> DatabaseOptionListOpt
%type <value> DateAndTimeType
%type <text> DeallocateKeyword
%type <statement> DeallocateStmt
%type <text> DefaultOpt
%type <expression> DefaultValueExpr
%type <value> DefinerClauseOpt
%type <statement> DeleteStmt
%type <value> DiagnosticsAreaOpt
%type <value> DiagnosticsConditionItem
%type <value> DiagnosticsConditionItemList
%type <text> DiagnosticsConditionItemName
%type <expression> DiagnosticsConditionNumber
%type <value> DiagnosticsInfo
%type <value> DiagnosticsStatementItem
%type <value> DiagnosticsStatementItemList
%type <value> DiagnosticsTarget
%type <text> DistinctKeyword
%type <statement> DoStmt
%type <statement> DropDatabaseStmt
%type <statement> DropEventStmt
%type <statement> DropFunctionStmt
%type <statement> DropIndexStmt
%type <statement> DropLogfileGroupStmt
%type <statement> DropProcedureStmt
%type <statement> DropResourceGroupStmt
%type <statement> DropRoleStmt
%type <statement> DropSequenceStmt
%type <statement> DropServerStmt
%type <statement> DropTableStmt
%type <statement> DropTablespaceStmt
%type <statement> DropTriggerStmt
%type <statement> DropUserStmt
%type <statement> DropViewStmt
%type <value> DuplicateOpt
%type <value> ElseOpt
%type <value> EmptyParensOpt
%type <statement> EmptyStmt
%type <value> EqOpt
%type <value> EscapedTableRef
%type <value> EventCommentOpt
%type <value> EventDoOpt
%type <value> EventEndsOpt
%type <value> EventOnCompletionOpt
%type <value> EventSchedule
%type <value> EventStartsOpt
%type <value> EventStatusOpt
%type <value> ExchangePartitionValidationOpt
%type <statement> ExecuteStmt
%type <value> ExecuteUsingList
%type <value> ExecuteUsingOpt
%type <text> ExistingWindowNameOpt
%type <text> ExplainFormat
%type <text> ExplainKeyword
%type <statement> ExplainStmt
%type <statement> ExplainTarget
%type <statement> ExplainTargetNoInto
%type <statement> ExplainableStmt
%type <expression> ExprOrDefault
%type <expression> Expression
%type <expressions> ExpressionList
%type <expressions> ExpressionListOpt
%type <expression> ExpressionOpt
%type <selectItem> Field
%type <text> FieldAsName
%type <text> FieldAsNameOpt
%type <value> FieldItem
%type <value> FieldItemList
%type <value> FieldLen
%type <value> FieldLenOpt
%type <selectItems> FieldList
%type <value> FieldsOpt
%type <text> FieldsOrColumns
%type <value> FileCharsetClauseOpt
%type <value> FixedPointType
%type <value> FloatingPointType
%type <value> FlushOption
%type <statement> FlushStmt
%type <value> ForceOpt
%type <value> FromFirstLastOpt
%type <text> FromOrIn
%type <value> FullOpt
%type <value> FuncDatetimePrecList
%type <value> FuncDatetimePrecListOpt
%type <value> FuncDatetimePrecOpt
%type <value> FuncParam
%type <value> FuncParamList
%type <value> FuncParams
%type <expression> FunctionCallGeneric
%type <expression> FunctionCallKeyword
%type <expression> FunctionCallNonKeyword
%type <text> FunctionNameConflict
%type <text> FunctionNameDateArith
%type <text> FunctionNameDateArithMultiForms
%type <text> FunctionNameDatetimePrecision
%type <text> FunctionNameIdentifier
%type <text> FunctionNameWithOptionalParens
%type <value> GeneratedColumnStorageOpt
%type <statement> GetDiagnosticsStmt
%type <text> GetFormatSelector
%type <statement> GrantRoleStmt
%type <statement> GrantStmt
%type <value> GroupByClause
%type <value> GroupByClauseOpt
%type <value> GroupByWithOpt
%type <value> GroupConcatSeparatorOpt
%type <value> HandlerAliasOpt
%type <value> HandlerDirection
%type <value> HandlerLimitOpt
%type <value> HandlerRKeyFunction
%type <value> HandlerRKeyMode
%type <statement> HandlerStmt
%type <value> HandlerWhereOpt
%type <value> HashString
%type <value> HavingClauseOpt
%type <value> HexInteger
%type <text> Identifier
%type <value> IfExistsOpt
%type <value> IfNotExistsOpt
%type <value> IgnoreLinesOpt
%type <value> IgnoreOpt
%type <statement> ImportTableStmt
%type <value> InOrNotOp
%type <value> IndexColName
%type <value> IndexColNameList
%type <value> IndexHint
%type <value> IndexHintList
%type <value> IndexHintListOpt
%type <value> IndexHintScopeOpt
%type <value> IndexHintType
%type <value> IndexKeyPart
%type <value> IndexKeyPartList
%type <value> IndexNameListOpt
%type <value> IndexNameOpt
%type <value> IndexOption
%type <value> IndexOptionListOpt
%type <value> IndexType
%type <value> IndexTypeOpt
%type <text> InnerJoinOperator
%type <value> InsertRowAliasColumnsOpt
%type <value> InsertRowAliasOpt
%type <statement> InsertStmt
%type <value> InsertValues
%type <statement> InstallComponentStmt
%type <statement> InstallPluginStmt
%type <text> IntegerKeywordOpt
%type <value> IntegerType
%type <text> IntoOpt
%type <text> IsJSONTypeOpt
%type <text> IsJSONUniqueKeysOpt
%type <value> IsOrNotOp
%type <text> IsolationLevel
%type <value> JSONTableBehavior
%type <value> JSONTableBehaviorsOpt
%type <value> JSONTableColumn
%type <value> JSONTableColumnList
%type <value> JSONTableExpr
%type <value> JSONTableNestedPath
%type <value> JSONTableOnEmpty
%type <value> JSONTableOnError
%type <value> JSONTablePath
%type <value> JoinTable
%type <value> JoinType
%type <text> KeyOrIndex
%type <statement> KillStmt
%type <value> KillTargetOpt
%type <value> LastValueSuffixOpt
%type <value> LeadLagDefaultOpt
%type <value> LeadLagOffsetAndDefaultOpt
%type <value> LengthNum
%type <value> LikeEscapeOpt
%type <value> LikeOrNotOp
%type <value> LikeTableWithOrWithoutParen
%type <value> LimitClauseOpt
%type <value> LimitOption
%type <text> LinearOpt
%type <value> LinesOpt
%type <value> LinesTerminatedOpt
%type <expression> Literal
%type <value> LoadDataSetItem
%type <value> LoadDataSetList
%type <value> LoadDataSetSpecOpt
%type <statement> LoadDataStmt
%type <value> LoadIndexIgnoreLeavesOpt
%type <text> LoadIndexName
%type <value> LoadIndexNameList
%type <statement> LoadIndexStmt
%type <value> LoadIndexTable
%type <value> LoadIndexTableList
%type <value> LoadXMLIgnoreLinesOpt
%type <text> LoadXMLPriorityOpt
%type <value> LoadXMLRowTagOpt
%type <statement> LoadXMLStmt
%type <value> LocalOpt
%type <value> LockClause
%type <statement> LockTablesStmt
%type <text> LockType
%type <value> LockedTableListOpt
%type <text> LogAnd
%type <text> LogOr
%type <value> LogfileGroupOption
%type <value> LogfileGroupOptionListOpt
%type <value> MatchAgainstOpt
%type <expression> MaxValueOrExpression
%type <expressions> MaxValueOrExpressionList
%type <value> NUM
%type <value> NoWriteToBinLogAliasOpt
%type <text> NotKeywordToken
%type <value> NullTreatmentOpt
%type <value> NumLiteral
%type <value> NumericPrecisionOpt
%type <value> NumericType
%type <value> NumericTypeOption
%type <value> NumericTypeOptionListOpt
%type <value> ObjectTypeOpt
%type <value> OnDeleteOpt
%type <value> OnDuplicateKeyUpdateClauseOpt
%type <value> OnUpdateOpt
%type <statement> OptimizeTableStmt
%type <value> OrReplaceOpt
%type <value> OrderByClause
%type <value> OrderByClauseOpt
%type <text> OuterOpt
%type <value> OverClause
%type <value> OverClauseOpt
%type <value> ParenQueryTail
%type <value> ParenthesizedColumnListOpt
%type <value> ParenthesizedColumnNameOrUserVariableListOpt
%type <statement> ParenthesizedQueryStmt
%type <value> PartDefOption
%type <value> PartDefOptionList
%type <value> PartDefOptionsOpt
%type <value> PartDefValuesOpt
%type <value> PartitionByClause
%type <value> PartitionDefinition
%type <value> PartitionDefinitionList
%type <value> PartitionDefinitionListOpt
%type <value> PartitionKeywordOpt
%type <value> PartitionNameList
%type <value> PartitionNameListOpt
%type <value> PartitionNumOpt
%type <value> PartitionOpt
%type <value> PasswordExpire
%type <value> PasswordOrLockOption
%type <value> PasswordOrLockOptionList
%type <value> PasswordOrLockOptionListOpt
%type <value> PasswordValue
%type <value> Precision
%type <expression> PredicateExpr
%type <value> PrepareSQL
%type <statement> PrepareStmt
%type <text> PrimaryOpt
%type <value> PriorityOpt
%type <value> PrivElem
%type <value> PrivElemList
%type <value> PrivLevel
%type <value> PrivType
%type <value> ProcedureAnalyseClause
%type <statement> ProcedureAnalyseStmt
%type <statement> PurgeStmt
%type <value> QuickOpt
%type <value> ReferDef
%type <value> ReferentialAction
%type <value> ReferentialActionsOpt
%type <text> RegexpKeyword
%type <value> RegexpOrNotOp
%type <statement> ReleaseSavepointStmt
%type <statement> RenameTableStmt
%type <value> RenameUserPair
%type <value> RenameUserPairList
%type <statement> RenameUserStmt
%type <statement> RepairTableStmt
%type <statement> ReplaceStmt
%type <value> ReplicaChannel
%type <value> ReplicaChannelOpt
%type <value> ReplicaConnectionNameOpt
%type <value> ReplicaConnectionOptions
%type <value> ReplicaConnectionOptionsOpt
%type <statement> ReplicaControlStmt
%type <value> ReplicaDefaultAuthOpt
%type <value> ReplicaPasswordOpt
%type <value> ReplicaPluginDirOpt
%type <value> ReplicaStartSuffix
%type <value> ReplicaStartTailOpt
%type <value> ReplicaStopSuffix
%type <text> ReplicaThread
%type <value> ReplicaThreadList
%type <value> ReplicaThreadOpt
%type <value> ReplicaUntil
%type <value> ReplicaUntilFileOptions
%type <value> ReplicaUntilOpt
%type <expression> ReplicationAssignGTIDValue
%type <expression> ReplicationBinaryValue
%type <expression> ReplicationBoolOrDefaultValue
%type <expression> ReplicationBoolValue
%type <text> ReplicationBooleanOptionName
%type <value> ReplicationFileOption
%type <expression> ReplicationHexNumber
%type <value> ReplicationIDList
%type <value> ReplicationIDListOpt
%type <text> ReplicationIDListOptionName
%type <value> ReplicationLiteralMode
%type <text> ReplicationLogFileOptionName
%type <text> ReplicationMariaBooleanDefaultOptionName
%type <text> ReplicationMariaBooleanOptionName
%type <expression> ReplicationNumber
%type <expression> ReplicationNumberOrDefaultValue
%type <text> ReplicationNumericDefaultOptionName
%type <text> ReplicationNumericOptionName
%type <value> ReplicationOption
%type <value> ReplicationOptionList
%type <expression> ReplicationPrimaryKeyCheckValue
%type <expression> ReplicationPrivilegeValue
%type <text> ReplicationStrictBinaryOptionName
%type <expression> ReplicationStrictBinaryValue
%type <text> ReplicationStringDefaultOptionName
%type <text> ReplicationStringOptionName
%type <expression> ReplicationStringOrDefaultValue
%type <expression> ReplicationStringOrNullValue
%type <text> ReplicationTLSCipherSuitesOptionName
%type <expression> ReplicationUnsignedNumber
%type <expression> ReplicationUnsignedOrDefaultValue
%type <expression> ReplicationUnsignedValue
%type <expression> ReplicationUseGTIDValue
%type <value> RequireClauseOpt
%type <value> RequireList
%type <value> RequireListElement
%type <value> ResetAllOpt
%type <value> ResetOption
%type <value> ResetOptionList
%type <value> ResetPersistName
%type <statement> ResetStmt
%type <value> ResourceGroupStateOpt
%type <value> ResourceGroupType
%type <value> ResourceGroupVCPU
%type <value> RestrictOrCascadeOpt
%type <statement> ReturnStmt
%type <value> ReturningClauseOpt
%type <statement> RevokeRoleStmt
%type <statement> RevokeStmt
%type <value> RoleNameString
%type <value> RoleSpec
%type <value> RoleSpecList
%type <value> Rolename
%type <value> RolenameList
%type <statement> RollbackStmt
%type <value> RoutineCharacteristic
%type <value> RoutineCharacteristicListOpt
%type <value> RoutineName
%type <value> RowFormat
%type <value> RowValue
%type <value> RowValueContents
%type <value> RowValueElementList
%type <statement> SavepointStmt
%type <value> SelectIntoClause
%type <value> SelectIntoOpt
%type <value> SelectIntoOutfileOptions
%type <value> SelectLimitOpt
%type <value> SelectLockClause
%type <value> SelectLockOpt
%type <value> SelectLockWaitOpt
%type <value> SelectOption
%type <value> SelectOptionListNoCacheOpt
%type <value> SelectOptionListOpt
%type <statement> SelectStmt
%type <value> SelectStmtBasic
%type <value> SelectStmtFieldList
%type <value> SelectStmtFromDualTable
%type <value> SelectStmtFromTable
%type <value> SelectStmtOptions
%type <value> SelectStmtWithoutFrom
%type <expression> SequenceBoundValue
%type <value> SequenceOption
%type <value> SequenceOptionListOpt
%type <expression> SequenceSignedInt
%type <expression> SequenceStartValue
%type <value> ServerOption
%type <value> ServerOptionList
%type <value> ServerOptionListOpt
%type <text> ServerOptionName
%type <value> SetAssignmentEq
%type <value> SetCharsetName
%type <value> SetDefaultRoleOption
%type <statement> SetDefaultRoleStmt
%type <expression> SetExpr
%type <value> SetOpr
%type <value> SetOprClause
%type <value> SetOprClauseList
%type <value> SetOprLimit
%type <value> SetOprQuantifierOpt
%type <statement> SetOprStmt
%type <statement> SetOprStmtWithSeparateTail
%type <statement> SetOprStmtWithoutSeparateTail
%type <value> SetQuantifier
%type <value> SetQuantifierDefaultAllOpt
%type <value> SetQuantifierDefaultDistinctOpt
%type <value> SetRoleOption
%type <statement> SetRoleStmt
%type <statement> SetStatementStmt
%type <statement> SetStmt
%type <value> ShowDatabaseNameOpt
%type <text> ShowIndexKeyword
%type <value> ShowLikeOrWhereOpt
%type <value> ShowProfileArgsOpt
%type <value> ShowProfileType
%type <value> ShowProfileTypes
%type <value> ShowProfileTypesOpt
%type <value> ShowScopeOpt
%type <statement> ShowStmt
%type <value> ShowTableTarget
%type <value> ShowTargetFilterable
%type <statement> ShutdownStmt
%type <expression> SignedLiteral
%type <expression> SimpleExpr
%type <value> SortDirectionOpt
%type <value> SpAtomicOpt
%type <statement> SpBeginStmt
%type <value> SpCaseElseOpt
%type <statement> SpCaseStmt
%type <statement> SpCloseStmt
%type <value> SpConditionValue
%type <value> SpConditionValueList
%type <value> SpConditionValueOpt
%type <value> SpDeclareDefaultOpt
%type <statement> SpDeclareStmt
%type <value> SpElseIfClauseListOpt
%type <value> SpElseOpt
%type <statement> SpFetchStmt
%type <statement> SpForBody
%type <statement> SpForStmt
%type <value> SpHandlerAction
%type <statement> SpIfStmt
%type <statement> SpIterateStmt
%type <value> SpLabelName
%type <value> SpLabelPrefixOpt
%type <value> SpLabelSuffixOpt
%type <statement> SpLeaveStmt
%type <value> SpLocalName
%type <value> SpLocalNameList
%type <statement> SpLoopStmt
%type <value> SpName
%type <value> SpNameList
%type <statement> SpOpenStmt
%type <statement> SpRepeatStmt
%type <statement> SpResignalStmt
%type <value> SpRowField
%type <value> SpRowFieldList
%type <value> SpRowType
%type <value> SpSignalInfoItem
%type <value> SpSignalInfoItemList
%type <value> SpSignalInfoItemListOpt
%type <statement> SpSignalStmt
%type <statement> SpStartTransactionStmt
%type <statement> SpStmt
%type <value> SpStmtList
%type <value> SpStmtListOpt
%type <statement> SpStmtOpt
%type <value> SpVarName
%type <value> SpVarNameList
%type <value> SpWhenClause
%type <value> SpWhenClauseList
%type <statement> SpWhileStmt
%type <text> SpatialFunctionName
%type <value> SpatialType
%type <statements> Start
%type <value> StartingOpt
%type <statement> Statement
%type <value> StatementAssignment
%type <value> StatementAssignmentList
%type <statements> StatementList
%type <value> StatsPersistentVal
%type <value> StringList
%type <value> StringLiteral
%type <value> StringName
%type <value> StringType
%type <value> SubPartitionNumOpt
%type <value> SubPartitionOpt
%type <expression> SubSelect
%type <expression> SumExpr
%type <value> Symbol
%type <expression> SystemVariable
%type <value> TableAsName
%type <value> TableAsNameOpt
%type <value> TableElement
%type <value> TableElementList
%type <value> TableFactor
%type <text> TableKeyword
%type <value> TableLock
%type <value> TableLockList
%type <value> TableMaintenanceOption
%type <value> TableMaintenanceOptionListOpt
%type <value> TableName
%type <value> TableNameList
%type <value> TableNameListOpt
%type <text> TableOpt
%type <value> TableOptimizerHint
%type <value> TableOptimizerHintList
%type <value> TableOptimizerHintsOpt
%type <value> TableOption
%type <value> TableOptionList
%type <value> TablePersistenceOpt
%type <value> TableRef
%type <value> TableRefs
%type <value> TableRefsClause
%type <statement> TableStmt
%type <value> TableToTable
%type <value> TableToTableList
%type <value> TablespaceOption
%type <value> TablespaceOptionListOpt
%type <value> TextType
%type <value> ThreadPriorityOpt
%type <text> TimeUnit
%type <text> TimestampUnit
%type <statement> TopLevelForStmt
%type <value> TransactionChainOpt
%type <value> TransactionChainReleaseOpt
%type <value> TransactionChar
%type <value> TransactionChars
%type <value> TransactionReleaseOpt
%type <value> TriggerEvent
%type <value> TriggerOrderOpt
%type <value> TriggerTime
%type <value> TriggerUpdateColumnsOpt
%type <value> TrimDirection
%type <statement> TruncateTableStmt
%type <value> Type
%type <value> TypeCharsetClauseOpt
%type <value> UDFReturnType
%type <text> UnReservedKeyword
%type <value> UndoOpt
%type <statement> UninstallComponentStmt
%type <statement> UninstallPluginStmt
%type <value> UniqueOpt
%type <statement> UnlockTablesStmt
%type <value> UnsignedInteger
%type <statement> UpdateStmt
%type <statement> UseStmt
%type <value> UserSpec
%type <value> UserSpecList
%type <expression> UserVariable
%type <value> Username
%type <value> UsernameList
%type <value> UsingRolesOpt
%type <value> VCPUList
%type <value> VCPUListOpt
%type <text> ValuesKeyword
%type <value> ValuesList
%type <value> ValuesRow
%type <value> ValuesRowList
%type <value> ValuesSetOprGroup
%type <value> ValuesSetOprList
%type <value> ValuesSetOprOperand
%type <statement> ValuesSetOprStmt
%type <statement> ValuesStmt
%type <value> ValuesStmtKeyword
%type <text> Varchar
%type <expression> Variable
%type <value> VariableAssignment
%type <value> VariableAssignmentListOpt
%type <value> ViewAlgorithmOpt
%type <value> ViewCheckOptionOpt
%type <value> ViewFieldListOpt
%type <value> ViewName
%type <value> ViewSQLSecurityOpt
%type <statement> ViewSelect
%type <value> WeightStringAsOpt
%type <value> WeightStringLength
%type <value> WeightStringLevelFlagsOpt
%type <value> WeightStringLevelItem
%type <value> WeightStringLevelList
%type <value> WeightStringLevelOpt
%type <expression> WeightStringParam
%type <value> WhenClause
%type <value> WhenClauseList
%type <value> WhereClause
%type <value> WhereClauseOpt
%type <value> WindowClauseOpt
%type <value> WindowDefinition
%type <value> WindowDefinitionList
%type <value> WindowFrameBetween
%type <value> WindowFrameBound
%type <value> WindowFrameClauseOpt
%type <value> WindowFrameExclusionOpt
%type <value> WindowFrameExtent
%type <value> WindowFrameStart
%type <value> WindowFrameUnits
%type <text> WindowFuncAliasName
%type <value> WindowFuncCall
%type <text> WindowName
%type <value> WindowNameOrSpec
%type <value> WindowOrderByClauseOpt
%type <value> WindowPartitionClauseOpt
%type <value> WindowSpec
%type <value> WindowSpecDetails
%type <value> WithClause
%type <value> WithClauseItem
%type <value> WithCycleOpt
%type <statement> WithDeleteStmt
%type <value> WithGrantOptionOpt
%type <value> WithList
%type <value> WithReadLockOpt
%type <statement> WithSelectStmt
%type <statement> WithUpdateStmt
%type <value> WithinGroupOrderBy
%type <value> XACommitExtraOpt
%type <value> XAEndExtraOpt
%type <value> XAIdent
%type <value> XAStartExtraOpt
%type <statement> XAStmt
%type <value> YearLenOpt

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
%left      tableReferencePrecedence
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

%%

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
	| SetOprStmt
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
	| ValuesSetOprStmt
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

// Data manipulation statements
InsertStmt:
	insertKeyword TableOptimizerHintsOpt PriorityOpt IgnoreOpt IntoOpt TableName PartitionNameListOpt InsertValues OnDuplicateKeyUpdateClauseOpt ReturningClauseOpt
		{
		stmt := $8.(*ast.InsertStmt)
		stmt.Priority = $3.(mysql.PriorityEnum)
		stmt.IgnoreErr = $4.(bool)
		tn := $6.(*ast.TableName)
		tn.PartitionNames = $7.([]lex.Ident)
		tn.SetSpan(loc.Cover(tn.Span(), yyS[yypt-3].span))
		stmt.Table = tn
		if $9 != nil {
			stmt.OnDuplicate = $9.([]*ast.Assignment)
		}
		if $10 != nil {
			stmt.Returning = $10.(*ast.FieldList)
		}
		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	;

ReturningClauseOpt:
		{
		/* EMPTY */
		$$ = (*ast.FieldList)(nil)
		}
	| returningKeyword FieldList
		{

		fieldList := &ast.FieldList{}
		fieldList.Items = $2

		fieldList.SetSpan(yyS[yypt].span)
		$$ = fieldList
		}
	;

InsertValues:
	'(' ColumnNameListOpt ')' ValuesKeyword ValuesList InsertRowAliasOpt
		{

		stmt := &ast.InsertStmt{}
		stmt.BaseInsertStmt.Columns = syntaxInsertColumns($2.([]ast.QualifiedName))
		stmt.BaseInsertStmt.Values = $5.([][]ast.ExprNode)
		stmt.RowAlias = $6.(*ast.InsertRowAlias)
		$$ = stmt
		}
	| '(' ColumnNameListOpt ')' SelectStmt
		{

		stmt := &ast.InsertStmt{}
		stmt.BaseInsertStmt.Columns = syntaxInsertColumns($2.([]ast.QualifiedName))
		stmt.BaseInsertStmt.Query = $4.(*ast.SelectStmt)
		$$ = stmt
		}
	| '(' ColumnNameListOpt ')' '(' SelectStmt ')'
		{

		stmt := &ast.InsertStmt{}
		stmt.BaseInsertStmt.Columns = syntaxInsertColumns($2.([]ast.QualifiedName))
		stmt.BaseInsertStmt.Query = $5.(*ast.SelectStmt)
		$$ = stmt
		}
	| '(' ColumnNameListOpt ')' SetOprStmt
		{

		stmt := &ast.InsertStmt{}
		stmt.BaseInsertStmt.Columns = syntaxInsertColumns($2.([]ast.QualifiedName))
		stmt.BaseInsertStmt.Query = $4.(*ast.SetOprStmt)
		$$ = stmt
		}
	| '(' ColumnNameListOpt ')' WithSelectStmt
		{

		stmt := &ast.InsertStmt{}
		stmt.BaseInsertStmt.Columns = syntaxInsertColumns($2.([]ast.QualifiedName))
		stmt.BaseInsertStmt.Query = $4.(ast.QueryNode)
		$$ = stmt
		}
	| '(' ColumnNameListOpt ')' '(' WithSelectStmt ')'
		{

		stmt := &ast.InsertStmt{}
		stmt.BaseInsertStmt.Columns = syntaxInsertColumns($2.([]ast.QualifiedName))
		stmt.BaseInsertStmt.Query = $5.(ast.QueryNode)
		$$ = stmt
		}
	| ValuesKeyword ValuesList InsertRowAliasOpt %prec insertValuesPrecedence
		{

		stmt := &ast.InsertStmt{}
		stmt.BaseInsertStmt.Values = $2.([][]ast.ExprNode)
		stmt.RowAlias = $3.(*ast.InsertRowAlias)
		$$ = stmt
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
	| SetOprStmt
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
	| setKeyword ColumnSetValueListOpt InsertRowAliasOpt
		{

		stmt := &ast.InsertStmt{}
		stmt.Assignments = $2.([]*ast.Assignment)
		stmt.RowAlias = $3.(*ast.InsertRowAlias)
		$$ = stmt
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
	Expression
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

		name := $1.(ast.QualifiedName)
		assignment := &ast.Assignment{}
		var qualifiedName ast.QualifiedName = name
		var sourceSpan loc.Span = name.Span

		ref := &ast.ColumnRef{}
		ref.BaseColumnRef.Name = qualifiedName

		ref.SetSpan(sourceSpan)
		assignment.Target = (*ast.ColumnRef)(ref)

		assignment.Expr = $3

		assignment.SetSpan(yyVAL.span)
		$$ = assignment
		}
	;

ColumnSetValueListOpt:
	/* EMPTY */
		{
		$$ = []*ast.Assignment{}
		}
	| ColumnSetValue
		{
		$$ = []*ast.Assignment{$1.(*ast.Assignment)}
		}
	| ColumnSetValueListOpt ',' ColumnSetValue
		{
		$$ = append($1.([]*ast.Assignment), $3.(*ast.Assignment))
		}
	;

/*
 * ON DUPLICATE KEY UPDATE col_name=expr [, col_name=expr] ...
 * See https://dev.mysql.com/doc/refman/5.7/en/insert-on-duplicate.html
 */
OnDuplicateKeyUpdateClauseOpt:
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
	replaceKeyword TableOptimizerHintsOpt PriorityOpt IntoOpt TableName PartitionNameListOpt InsertValues
		{
		stmt := $7.(*ast.InsertStmt)
		if stmt.RowAlias != nil {
			yyAppendErr(yylex, yyErrorf(yylex, "REPLACE does not accept a row alias"))
			return 1
		}
		stmt.IsReplace = true
		stmt.Priority = $3.(mysql.PriorityEnum)
		tn := $5.(*ast.TableName)
		tn.PartitionNames = $6.([]lex.Ident)
		if len(tn.PartitionNames) > 0 {
			tn.SetSpan(loc.Cover(tn.Span(), yyS[yypt-1].span))
		}
		stmt.Table = tn
		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	;

// Replace Statements END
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
		{
		// See https://dev.mysql.com/doc/refman/5.7/en/charset-literal.html
		_, err := charset.GetDefaultCollation($1)
		if err != nil {
			yyAppendErr(yylex, yyErrorf(yylex, "Get collation error for charset: %s", $1))
			return 1
		}
		$$ = introduceLiteral(yylex, finalizeStringLiteral(yylex, $2.(*stringLiteralParts)), $1, yyS[yypt-1].span, yyVAL.span)
		}
	| charsetIntroducerToken hexLiteralToken
		{
		_, err := charset.GetDefaultCollation($1)
		if err != nil {
			yyAppendErr(yylex, err)
			return 1
		}
		$$ = introduceLiteral(yylex, binaryLiteral(yylex, pkast.LiteralHex, yyS[yypt].span), $1, yyS[yypt-1].span, yyVAL.span)
		}
	| charsetIntroducerToken bitLiteralToken
		{
		_, err := charset.GetDefaultCollation($1)
		if err != nil {
			yyAppendErr(yylex, err)
			return 1
		}
		$$ = introduceLiteral(yylex, binaryLiteral(yylex, pkast.LiteralBit, yyS[yypt].span), $1, yyS[yypt-1].span, yyVAL.span)
		}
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

		name := $1.(ast.QualifiedName)
		assignment := &ast.Assignment{}
		var qualifiedName ast.QualifiedName = name
		var sourceSpan loc.Span = name.Span

		ref := &ast.ColumnRef{}
		ref.BaseColumnRef.Name = qualifiedName

		ref.SetSpan(sourceSpan)
		assignment.Target = (*ast.ColumnRef)(ref)

		assignment.Expr = $3

		assignment.SetSpan(yyVAL.span)
		$$ = assignment
		}
	;

UpdateStmt:
	updateKeyword TableOptimizerHintsOpt PriorityOpt IgnoreOpt TableRef setKeyword AssignmentList WhereClauseOpt OrderByClauseOpt LimitClauseOpt ReturningClauseOpt
		{

		stmt := &ast.UpdateStmt{}
		stmt.Priority = $3.(mysql.PriorityEnum)
		stmt.BaseUpdateStmt.Table = dmlRelation($5.(ast.ResultSetNode), yyS[yypt-6].span)
		stmt.BaseUpdateStmt.Assignments = $7.([]*ast.Assignment)
		stmt.IgnoreErr = $4.(bool)

		if $2 != nil {
			stmt.TableHints = $2.([]*ast.OptimizerHint)
		}
		if $8 != nil {
			stmt.Where = $8.(ast.ExprNode)
		}
		if $9 != nil {
			stmt.OrderBy = $9.(*ast.OrderByClause)
		}
		if $10 != nil {
			stmt.Limit = $10.(*ast.Limit)
		}
		if $11 != nil {
			stmt.Returning = $11.(*ast.FieldList)
		}
		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	| updateKeyword TableOptimizerHintsOpt PriorityOpt IgnoreOpt TableRefs setKeyword AssignmentList WhereClauseOpt ReturningClauseOpt
		{

		stmt := &ast.UpdateStmt{}
		stmt.Priority = $3.(mysql.PriorityEnum)
		stmt.BaseUpdateStmt.Table = dmlRelation($5.(ast.ResultSetNode), yyS[yypt-4].span)
		stmt.BaseUpdateStmt.Assignments = $7.([]*ast.Assignment)
		stmt.IgnoreErr = $4.(bool)

		if $2 != nil {
			stmt.TableHints = $2.([]*ast.OptimizerHint)
		}
		if $8 != nil {
			stmt.Where = $8.(ast.ExprNode)
		}
		if $9 != nil {
			stmt.Returning = $9.(*ast.FieldList)
		}
		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	;

DeleteStmt:
	deleteKeyword TableOptimizerHintsOpt PriorityOpt QuickOpt IgnoreOpt fromKeyword TableName PartitionNameListOpt IndexHintListOpt WhereClauseOpt OrderByClauseOpt LimitClauseOpt ReturningClauseOpt
		{

		tn := $7.(*ast.TableName)
		tn.PartitionNames = $8.([]lex.Ident)
		if len(tn.PartitionNames) > 0 {
			tn.SetSpan(loc.Cover(tn.Span(), yyS[yypt-5].span))
		}
		var source ast.ResultSetNode = tn
		var sourceSpan loc.Span = tn.Span()

		table := &ast.TableSource{}
		table.BaseTableSource.Source = source
		table.BaseTableSource.Alias = lex.Ident{Span: loc.InvalidSpan()}

		table.SetSpan(sourceSpan)
		ts := (*ast.TableSource)(table)

		ts.IndexHints = $9.([]*ast.IndexHint)
		if len(ts.IndexHints) > 0 {
			ts.SetSpan(loc.Cover(ts.Span(), yyS[yypt-4].span))
		}
		stmt := &ast.DeleteStmt{}
		stmt.BaseDeleteStmt.Table = ts
		stmt.Priority = $3.(mysql.PriorityEnum)
		stmt.Quick = $4.(bool)
		stmt.IgnoreErr = $5.(bool)

		if $2 != nil {
			stmt.TableHints = $2.([]*ast.OptimizerHint)
		}
		if $10 != nil {
			stmt.Where = $10.(ast.ExprNode)
		}
		if $11 != nil {
			stmt.OrderBy = $11.(*ast.OrderByClause)
		}
		if $12 != nil {
			stmt.Limit = $12.(*ast.Limit)
		}
		if $13 != nil {
			stmt.Returning = $13.(*ast.FieldList)
		}
		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	| deleteKeyword TableOptimizerHintsOpt PriorityOpt QuickOpt IgnoreOpt TableNameList fromKeyword TableRefs WhereClauseOpt
		{

		stmt := &ast.DeleteStmt{}
		stmt.Priority = $3.(mysql.PriorityEnum)
		stmt.Quick = $4.(bool)
		stmt.IgnoreErr = $5.(bool)
		stmt.IsMultiTable = true
		stmt.BeforeFrom = true
		stmt.Targets = $6.([]*ast.TableName)
		stmt.BaseDeleteStmt.Using = dmlRelation($8.(ast.ResultSetNode), yyS[yypt-1].span)

		if $2 != nil {
			stmt.TableHints = $2.([]*ast.OptimizerHint)
		}
		if $9 != nil {
			stmt.Where = $9.(ast.ExprNode)
		}
		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	| deleteKeyword TableOptimizerHintsOpt PriorityOpt QuickOpt IgnoreOpt fromKeyword TableNameList usingKeyword TableRefs WhereClauseOpt OrderByClauseOpt LimitClauseOpt
		{

		stmt := &ast.DeleteStmt{}
		stmt.Priority = $3.(mysql.PriorityEnum)
		stmt.Quick = $4.(bool)
		stmt.IgnoreErr = $5.(bool)
		stmt.IsMultiTable = true
		stmt.Targets = $7.([]*ast.TableName)
		stmt.BaseDeleteStmt.Using = dmlRelation($9.(ast.ResultSetNode), yyS[yypt-3].span)

		if $2 != nil {
			stmt.TableHints = $2.([]*ast.OptimizerHint)
		}
		if $10 != nil {
			stmt.Where = $10.(ast.ExprNode)
		}
		if $11 != nil {
			stmt.OrderBy = $11.(*ast.OrderByClause)
		}
		if $12 != nil {
			stmt.Limit = $12.(*ast.Limit)
		}
		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/json-table-functions.html */
JSONTableExpr:
	jsonTableKeyword '(' Expression ',' stringLiteralToken columnsKeyword '(' JSONTableColumnList ')' ')'
		{

		jsonTable := &ast.JSONTable{}
		jsonTable.Expr = $3
		jsonTable.Path = $5
		jsonTable.Columns = $8.([]*ast.JSONTableColumn)
		$$ = jsonTable

		$$.(*ast.JSONTable).SetSpan(yyVAL.span)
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

		column := &ast.JSONTableColumn{}
		column.Name = syntaxIdent(yylex, $1, yyS[yypt-2].span)
		column.Kind = ast.JSONTableColumnOrdinality
		$$ = column

		$$.(*ast.JSONTableColumn).SetSpan(yyVAL.span)
		}
	| Identifier Type JSONTablePath JSONTableBehaviorsOpt
		{

		column := &ast.JSONTableColumn{}
		column.Name = syntaxIdent(yylex, $1, yyS[yypt-3].span)
		column.Kind = ast.JSONTableColumnPath
		column.Type = $2.(*ast.TypeName)
		column.Path = $3.(string)
		column.Behaviors = $4.([]*ast.JSONTableBehavior)

		column.SetSpan(yyVAL.span)
		$$ = column
		}
	| Identifier Type existsKeyword JSONTablePath JSONTableBehaviorsOpt
		{

		column := &ast.JSONTableColumn{}
		column.Name = syntaxIdent(yylex, $1, yyS[yypt-4].span)
		column.Kind = ast.JSONTableColumnExists
		column.Type = $2.(*ast.TypeName)
		column.Path = $4.(string)
		column.Behaviors = $5.([]*ast.JSONTableBehavior)

		column.SetSpan(yyVAL.span)
		$$ = column
		}
	| nestedKeyword JSONTableNestedPath columnsKeyword '(' JSONTableColumnList ')'
		{
		column := $2.(*ast.JSONTableColumn)
		column.Columns = $5.([]*ast.JSONTableColumn)
		column.SetSpan(yyVAL.span)
		$$ = column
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

		column := &ast.JSONTableColumn{}
		column.Name = lex.Ident{Span: loc.InvalidSpan()}
		column.Kind = ast.JSONTableColumnNested
		column.Path = $1.(string)
		column.PathKeyword = true
		$$ = column
		}
	| stringLiteralToken
		{

		column := &ast.JSONTableColumn{}
		column.Name = lex.Ident{Span: loc.InvalidSpan()}
		column.Kind = ast.JSONTableColumnNested
		column.Path = $1
		$$ = column
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/json-table-functions.html */
JSONTableBehaviorsOpt:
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
		behavior := $1.(*ast.JSONTableBehavior)
		behavior.On = ast.JSONTableBehaviorOnEmpty
		behavior.SetSpan(yyVAL.span)
		$$ = behavior
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/json-table-functions.html */
JSONTableOnError:
	JSONTableBehavior onKeyword errorKeyword
		{
		behavior := $1.(*ast.JSONTableBehavior)
		behavior.On = ast.JSONTableBehaviorOnError
		behavior.SetSpan(yyVAL.span)
		$$ = behavior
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

		behavior := &ast.JSONTableBehavior{}
		behavior.Kind = ast.JSONTableBehaviorDefault
		behavior.Value = $2
		$$ = behavior
		}
	;

PartitionNameListOpt:
	/* EMPTY */
		{
		$$ = []lex.Ident{}
		}
	| partitionKeyword '(' PartitionNameList ')'
		{
		$$ = $3
		}
	;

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
	createKeyword OrReplaceOpt TablePersistenceOpt tableKeyword IfNotExistsOpt TableName CreateTableBody
		{
		stmt := &ast.CreateTableStmt{}
		stmt.Table = $6.(*ast.TableName)
		stmt.Temporary = $3.(bool)
		stmt.IfNotExists = $5.(bool)
		stmt.OrReplace = $2.(bool)
		if parts := $7.(*createTableParts); parts != nil {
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
		stmt.SetSpan(yyVAL.span)
		$$ = stmt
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
	CreateTableOptionList PartitionOpt DuplicateOpt AsOpt CreateTableSelectOpt
		{
		parts := $5.(*createTableParts)
		parts.options = $1.([]*ast.TableOption)
		parts.partition, _ = $2.(*ast.PartitionOptions)
		parts.onDuplicate = $3.(ast.OnDuplicateKeyHandlingType)
		$$ = parts
		}
	| PartitionByClause DuplicateOpt AsOpt CreateTableSelectOpt
		{
		parts := $4.(*createTableParts)
		parts.partition, _ = $1.(*ast.PartitionOptions)
		parts.onDuplicate = $2.(ast.OnDuplicateKeyHandlingType)
		$$ = parts
		}
	| ignoreKeyword AsOpt CreateTableSelectOpt
		{
		parts := $3.(*createTableParts)
		parts.onDuplicate = ast.OnDuplicateKeyHandlingIgnore
		$$ = parts
		}
	| replaceKeyword AsOpt CreateTableSelectOpt
		{
		parts := $3.(*createTableParts)
		parts.onDuplicate = ast.OnDuplicateKeyHandlingReplace
		$$ = parts
		}
	| asKeyword CreateTableSelectOpt
		{
		$$ = $2
		}
	| CreateTableSelectOpt
	;

CollationClauseOpt:
	/* EMPTY */
		{
		$$ = ""
		}
	| collateKeyword CollationName
		{
		$$ = $2.(string)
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

// UPDATE statement
// See https://dev.mysql.com/doc/refman/5.7/en/update.html
UseStmt:
	useKeyword DBName
		{

		stmt := &ast.UseStmt{}
		stmt.Database = syntaxIdent(yylex, $2.(string), yyS[yypt].span)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

PurgeStmt:
	purgeKeyword BinaryOrMaster logsKeyword
		{

		stmt := &ast.PurgeStmt{}
		stmt.Binary = $2.(bool)
		$$ = stmt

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

TableElementList:
	TableElement
		{
		if $1 != nil {
			$$ = []ast.Node{$1.(ast.Node)}
		} else {
			$$ = []ast.Node(nil)
		}
		}
	| TableElementList ',' TableElement
		{
		if $3 != nil {
			$$ = append($1.([]ast.Node), $3.(ast.Node))
		} else {
			$$ = $1
		}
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

		option := &ast.TableOption{}
		option.Tp = ast.TableOptionEngine
		option.StrValue = $2.(string)
		$$ = option

		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| engineKeyword equalToken StringName
		{

		option := &ast.TableOption{}
		option.Tp = ast.TableOptionEngine
		option.StrValue = $3.(string)
		$$ = option

		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| DefaultOpt CharsetOrCharacterSet EqOpt CharsetName
		{

		option := &ast.TableOption{}
		option.Tp = ast.TableOptionCharset
		option.StrValue = charsetName($4.(lex.Ident))
		$$ = option

		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| DefaultOpt collateKeyword EqOpt CollationName
		{

		option := &ast.TableOption{}
		option.Tp = ast.TableOptionCollate
		option.StrValue = $4.(string)
		$$ = option

		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| autoIncrementKeyword EqOpt LengthNum
		{

		option := &ast.TableOption{}
		option.Tp = ast.TableOptionAutoIncrement
		option.UintValue = $3.(uint64)
		$$ = option

		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| commentKeyword EqOpt stringLiteralToken
		{

		option := &ast.TableOption{}
		option.Tp = ast.TableOptionComment
		option.StrValue = $3
		$$ = option

		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| avgRowLengthKeyword EqOpt LengthNum
		{

		option := &ast.TableOption{}
		option.Tp = ast.TableOptionAvgRowLength
		option.UintValue = $3.(uint64)
		$$ = option

		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| connectionKeyword EqOpt stringLiteralToken
		{

		option := &ast.TableOption{}
		option.Tp = ast.TableOptionConnection
		option.StrValue = $3
		$$ = option

		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| checksumKeyword EqOpt LengthNum
		{

		option := &ast.TableOption{}
		option.Tp = ast.TableOptionCheckSum
		option.UintValue = $3.(uint64)
		$$ = option

		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| passwordKeyword EqOpt stringLiteralToken
		{

		option := &ast.TableOption{}
		option.Tp = ast.TableOptionPassword
		option.StrValue = $3
		$$ = option

		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| compressionKeyword EqOpt stringLiteralToken
		{

		option := &ast.TableOption{}
		option.Tp = ast.TableOptionCompression
		option.StrValue = $3
		$$ = option

		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| keyBlockSizeKeyword EqOpt LengthNum
		{

		option := &ast.TableOption{}
		option.Tp = ast.TableOptionKeyBlockSize
		option.UintValue = $3.(uint64)
		$$ = option

		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| maxRowsKeyword EqOpt LengthNum
		{

		option := &ast.TableOption{}
		option.Tp = ast.TableOptionMaxRows
		option.UintValue = $3.(uint64)
		$$ = option

		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| minRowsKeyword EqOpt LengthNum
		{

		option := &ast.TableOption{}
		option.Tp = ast.TableOptionMinRows
		option.UintValue = $3.(uint64)
		$$ = option

		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| delayKeyWriteKeyword EqOpt LengthNum
		{

		option := &ast.TableOption{}
		option.Tp = ast.TableOptionDelayKeyWrite
		option.UintValue = $3.(uint64)
		$$ = option

		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| RowFormat
		{

		option := &ast.TableOption{}
		option.Tp = ast.TableOptionRowFormat
		option.UintValue = $1.(uint64)
		$$ = option

		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| statsPersistentKeyword EqOpt StatsPersistentVal
		{

		var tp ast.TableOptionType = ast.TableOptionStatsPersistent
		var value interface{} = $3

		option := &ast.TableOption{}
		option.Tp = tp

		if text, ok := value.(string); ok {
			option.StrValue = text
		} else {
			option.UintValue = value.(uint64)
		}
		$$ = (*ast.TableOption)(option)

		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| shardRowIdBitsKeyword EqOpt LengthNum
		{

		option := &ast.TableOption{}
		option.Tp = ast.TableOptionShardRowID
		option.UintValue = $3.(uint64)
		$$ = option

		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| packKeysKeyword EqOpt StatsPersistentVal
		{

		var tp ast.TableOptionType = ast.TableOptionPackKeys
		var value interface{} = $3

		option := &ast.TableOption{}
		option.Tp = tp

		if text, ok := value.(string); ok {
			option.StrValue = text
		} else {
			option.UintValue = value.(uint64)
		}
		$$ = (*ast.TableOption)(option)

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

AlterTableOptionListOpt:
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
		$$ = append($1.([]*ast.TableOption), $2.(*ast.TableOption))
		}
	| TableOptionList ',' TableOption
		{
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
		{

		start, end := $5.(ast.QualifiedName), $7.(ast.QualifiedName)
		if len(start.Parts) != 1 || len(end.Parts) != 1 {
			yyAppendErr(yylex, yyErrorf(yylex, "PERIOD FOR requires two unqualified column names"))
			return 1
		}
		period := &ast.PeriodDefinition{}
		period.Name = syntaxIdent(yylex, $3, yyS[yypt-5].span)
		period.Start = start
		period.End = end

		period.SetSpan(yyVAL.span)
		$$ = period
		}
	;

ColumnDef:
	ColumnName Type ColumnOptionListOpt
		{

		var name ast.QualifiedName = $1.(ast.QualifiedName)
		var typ pkast.TypeNode = $2.(*ast.TypeName)
		var options []*ast.ColumnOption = $3.([]*ast.ColumnOption)
		var resultSpan loc.Span = yyVAL.span

		columnDef := &ast.ColumnDef{}
		columnDef.BaseColumnDef.Name = name
		columnDef.BaseColumnDef.Type = typ
		columnDef.Options = options

		columnDef.SetSpan(resultSpan)
		column := (*ast.ColumnDef)(columnDef)

		if !column.Validate() {
			yyAppendErr(yylex, yyErrorf(yylex, "Invalid column definition"))
			return 1
		}
		$$ = column
		}
	| ColumnName serialKeyword ColumnOptionListOpt
		{

		// SERIAL is an alias for BIGINT UNSIGNED NOT NULL AUTO_INCREMENT UNIQUE.
		// Reject options that conflict with SERIAL's implied flags.
		for _, opt := range $3.([]*ast.ColumnOption) {
			if opt.Tp == ast.ColumnOptionNull || opt.Tp == ast.ColumnOptionAutoIncrement {
				yyAppendErr(yylex, yyErrorf(yylex, "Invalid use of SERIAL with a NULL or AUTO_INCREMENT option"))
				return 1
			}
		}
		tp := newSyntaxType(mysql.TypeLonglong)
		tp.Unsigned = true
		tp.SetSpan(yyS[yypt-1].span)
		notNull := &ast.ColumnOption{}
		notNull.Tp = ast.ColumnOptionNotNull
		autoIncrement := &ast.ColumnOption{}
		autoIncrement.Tp = ast.ColumnOptionAutoIncrement
		unique := &ast.ColumnOption{}
		unique.Tp = ast.ColumnOptionUniqKey
		options := []*ast.ColumnOption{notNull, autoIncrement, unique}
		var name ast.QualifiedName = $1.(ast.QualifiedName)
		var typ pkast.TypeNode = tp
		var combinedOptions []*ast.ColumnOption = append(options, $3.([]*ast.ColumnOption)...)
		var resultSpan loc.Span = yyVAL.span

		columnDef := &ast.ColumnDef{}
		columnDef.BaseColumnDef.Name = name
		columnDef.BaseColumnDef.Type = typ
		columnDef.Options = combinedOptions

		columnDef.SetSpan(resultSpan)
		column := (*ast.ColumnDef)(columnDef)

		if !column.Validate() {
			yyAppendErr(yylex, yyErrorf(yylex, "Invalid column definition"))
			return 1
		}
		$$ = column

		}
	;

ColumnName:
	Identifier
		{
		$$ = syntaxName(syntaxIdent(yylex, $1, yyS[yypt].span))
		}
	| windowKeyword
		{
		$$ = syntaxName(syntaxIdent(yylex, $1, yyS[yypt].span))
		}
	| rankKeyword
		{
		$$ = syntaxName(syntaxIdent(yylex, $1, yyS[yypt].span))
		}
	| Identifier '.' Identifier
		{
		$$ = syntaxName(syntaxIdent(yylex, $1, yyS[yypt-2].span), syntaxIdent(yylex, $3, yyS[yypt].span))
		}
	| Identifier '.' Identifier '.' Identifier
		{
		$$ = syntaxName(syntaxIdent(yylex, $1, yyS[yypt-4].span), syntaxIdent(yylex, $3, yyS[yypt-2].span), syntaxIdent(yylex, $5, yyS[yypt].span))
		}
	;

ColumnNameList:
	ColumnName
		{
		$$ = []ast.QualifiedName{$1.(ast.QualifiedName)}
		}
	| ColumnNameList ',' ColumnName
		{
		$$ = append($1.([]ast.QualifiedName), $3.(ast.QualifiedName))
		}
	;

ColumnNameListOpt:
	/* EMPTY */
		{
		$$ = []ast.QualifiedName{}
		}
	| ColumnNameList
		{
		$$ = $1.([]ast.QualifiedName)
		}
	;

ColumnNameOrUserVariableListOpt:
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
		columnNameOrUserVar.ColumnName = namePointer($1.(ast.QualifiedName))
		$$ = columnNameOrUserVar
		}
	| UserVariable
		{

		columnNameOrUserVar := &ast.ColumnNameOrUserVar{}
		columnNameOrUserVar.UserVar = $1.(*ast.VariableExpr)
		$$ = columnNameOrUserVar
		}
	;

ParenthesizedColumnNameOrUserVariableListOpt:
	/* EMPTY */
		{
		$$ = []*ast.ColumnNameOrUserVar{}
		}
	| '(' ColumnNameOrUserVariableListOpt ')'
		{
		$$ = $2.([]*ast.ColumnNameOrUserVar)
		}
	;

/* EMPTY */
PrimaryOpt:
	/* EMPTY */
		{

		}
	| primaryKeyword
	;

ColumnOption:
	notKeyword nullKeyword
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionNotNull
		$$ = option

		$$.(*ast.ColumnOption).SetSpan(yyVAL.span)
		}
	| nullKeyword
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionNull
		$$ = option

		$$.(*ast.ColumnOption).SetSpan(yyVAL.span)
		}
	| autoIncrementKeyword
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionAutoIncrement
		$$ = option

		$$.(*ast.ColumnOption).SetSpan(yyVAL.span)
		}
	| PrimaryOpt keyKeyword
		{

		// KEY is normally a synonym for INDEX. The key attribute PRIMARY KEY
		// can also be specified as just KEY when given in a column definition.
		// See http://dev.mysql.com/doc/refman/5.7/en/create-table.html
		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionPrimaryKey
		$$ = option

		$$.(*ast.ColumnOption).SetSpan(yyVAL.span)
		}
	| uniqueKeyword %prec belowKeyPrecedence
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionUniqKey
		$$ = option

		$$.(*ast.ColumnOption).SetSpan(yyVAL.span)
		}
	| uniqueKeyword keyKeyword
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionUniqKey
		$$ = option

		$$.(*ast.ColumnOption).SetSpan(yyVAL.span)
		}
	| defaultKeyword DefaultValueExpr
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionDefaultValue
		option.Expr = $2
		$$ = option

		$$.(*ast.ColumnOption).SetSpan(yyVAL.span)
		}
	| onKeyword updateKeyword CurrentTimeFunction
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionOnUpdate
		option.Expr = $3
		$$ = option

		$$.(*ast.ColumnOption).SetSpan(yyVAL.span)
		}
	| commentKeyword stringLiteralToken
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionComment
		option.Expr = stringLiteral(yylex, $2, yyS[yypt].span)
		$$ = option

		$$.(*ast.ColumnOption).SetSpan(yyVAL.span)
		}
	| checkKeyword '(' Expression ')'
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionCheck
		option.Expr = $3
		$$ = option

		$$.(*ast.ColumnOption).SetSpan(yyVAL.span)
		}
	| GeneratedAlwaysOpt asKeyword '(' Expression ')' GeneratedColumnStorageOpt
		{

		startOffset := yyGetParser(yylex).startOffset(&yyS[yypt-2])
		endOffset := yyGetParser(yylex).endOffset(&yyS[yypt-1])
		expr := $4
		expr.SetText(yyGetParser(yylex).src[startOffset:endOffset])

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionGenerated
		option.Expr = expr
		option.Stored = $6.(bool)
		$$ = option

		$$.(*ast.ColumnOption).SetSpan(yyVAL.span)
		}
	| ReferDef
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionReference
		option.Refer = $1.(*ast.ReferenceDef)
		$$ = option

		$$.(*ast.ColumnOption).SetSpan(yyVAL.span)
		}
	| collateKeyword CollationName
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionCollate
		option.StrValue = $2.(string)
		$$ = option

		$$.(*ast.ColumnOption).SetSpan(yyVAL.span)
		}
	| visibleKeyword
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionVisible
		$$ = option

		$$.(*ast.ColumnOption).SetSpan(yyVAL.span)
		}
	| invisibleKeyword
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionInvisible
		$$ = option

		$$.(*ast.ColumnOption).SetSpan(yyVAL.span)
		}
	| sridKeyword LengthNum
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionSRID
		option.Expr = numericLiteral(yylex, $2, yyS[yypt].span)
		$$ = option

		$$.(*ast.ColumnOption).SetSpan(yyVAL.span)
		}
	;

GeneratedAlwaysOpt:
	/* EMPTY */
	| generatedKeyword alwaysKeyword
	;

/* EMPTY */
GeneratedColumnStorageOpt:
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
		$$ = append($1.([]*ast.ColumnOption), $2.(*ast.ColumnOption))
		}
	;

ColumnOptionListOpt:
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
	primaryKeyword keyKeyword IndexNameOpt IndexTypeOpt '(' IndexColNameList ')' IndexOptionListOpt
		{

		constraint := &ast.Constraint{}
		constraint.Tp = ast.ConstraintPrimaryKey
		constraint.BaseConstraint.Keys = $6.([]pkast.IndexKeyPartNode)
		constraint.IndexName = $3.(lex.Ident)

		if $8 != nil {
			constraint.Option = $8.(*ast.IndexOption)
		}
		if $4 != nil {
			if constraint.Option == nil {
				constraint.Option = &ast.IndexOption{}
			}
			constraint.Option.Tp = $4.(model.IndexType)
		}
		$$ = constraint
		}
	| fulltextKeyword KeyOrIndexOpt IndexNameOpt '(' IndexColNameList ')' IndexOptionListOpt
		{

		constraint := &ast.Constraint{}
		constraint.Tp = ast.ConstraintFulltext
		constraint.BaseConstraint.Keys = $5.([]pkast.IndexKeyPartNode)
		constraint.IndexName = $3.(lex.Ident)

		if $7 != nil {
			constraint.Option = $7.(*ast.IndexOption)
		}
		$$ = constraint
		}
	| spatialKeyword KeyOrIndexOpt IndexNameOpt '(' IndexColNameList ')' IndexOptionListOpt
		{

		constraint := &ast.Constraint{}
		constraint.Tp = ast.ConstraintSpatial
		constraint.BaseConstraint.Keys = $5.([]pkast.IndexKeyPartNode)
		constraint.IndexName = $3.(lex.Ident)

		if $7 != nil {
			constraint.Option = $7.(*ast.IndexOption)
		}
		$$ = constraint
		}
	| KeyOrIndex IndexNameOpt IndexTypeOpt '(' IndexKeyPartList ')' IndexOptionListOpt
		{

		constraint := &ast.Constraint{}
		constraint.Tp = ast.ConstraintIndex
		constraint.BaseConstraint.Keys = $5.([]pkast.IndexKeyPartNode)
		constraint.IndexName = $2.(lex.Ident)

		if $7 != nil {
			constraint.Option = $7.(*ast.IndexOption)
		}
		if $3 != nil {
			if constraint.Option == nil {
				constraint.Option = &ast.IndexOption{}
			}
			constraint.Option.Tp = $3.(model.IndexType)
		}
		$$ = constraint
		}
	| uniqueKeyword KeyOrIndexOpt IndexNameOpt IndexTypeOpt '(' IndexKeyPartList ')' IndexOptionListOpt
		{

		constraint := &ast.Constraint{}
		constraint.Tp = ast.ConstraintUniq
		constraint.BaseConstraint.Keys = $6.([]pkast.IndexKeyPartNode)
		constraint.IndexName = $3.(lex.Ident)

		if $8 != nil {
			constraint.Option = $8.(*ast.IndexOption)
		}
		if $4 != nil {
			if constraint.Option == nil {
				constraint.Option = &ast.IndexOption{}
			}
			constraint.Option.Tp = $4.(model.IndexType)
		}
		$$ = constraint
		}
	| foreignKeyword keyKeyword IndexNameOpt '(' IndexColNameList ')' ReferDef
		{

		constraint := &ast.Constraint{}
		constraint.Tp = ast.ConstraintForeignKey
		constraint.BaseConstraint.Keys = $5.([]pkast.IndexKeyPartNode)
		constraint.BaseConstraint.Refer = $7.(*ast.ReferenceDef)
		constraint.IndexName = $3.(lex.Ident)
		$$ = constraint
		}
	| checkKeyword '(' Expression ')'
		{

		$3.SetSpan(yyS[yypt-1].span)
		constraint := &ast.Constraint{}
		constraint.Tp = ast.ConstraintCheck
		constraint.BaseConstraint.Expr = $3.(ast.ExprNode)
		$$ = constraint
		}
	;

ReferDef:
	referencesKeyword TableName '(' IndexColNameList ')' ReferentialActionsOpt
		{
		referenceDef := $6.(*ast.ReferenceDef)
		referenceDef.Table = $2.(*ast.TableName)
		referenceDef.Columns = $4.([]pkast.IndexKeyPartNode)
		referenceDef.SetSpan(yyVAL.span)
		$$ = referenceDef
		}
	;

ReferentialActionsOpt:
	%prec belowOnPrecedence
		{

		referenceDef := &ast.ReferenceDef{}
		referenceDef.OnDelete = &ast.OnDeleteOpt{}
		referenceDef.OnUpdate = &ast.OnUpdateOpt{}
		$$ = referenceDef
		}
	| onKeyword deleteKeyword ReferentialAction OnUpdateOpt
		{

		onDelete := &ast.OnDeleteOpt{}
		onDelete.ReferOpt = $3.(ast.ReferOptionType)

		onDelete.SetSpan(loc.Cover(yyS[yypt-3].span, yyS[yypt-1].span))
		referenceDef := &ast.ReferenceDef{}
		referenceDef.OnDelete = onDelete
		referenceDef.OnUpdate = $4.(*ast.OnUpdateOpt)
		$$ = referenceDef
		}
	| onKeyword updateKeyword ReferentialAction OnDeleteOpt
		{

		onUpdate := &ast.OnUpdateOpt{}
		onUpdate.ReferOpt = $3.(ast.ReferOptionType)

		onUpdate.SetSpan(loc.Cover(yyS[yypt-3].span, yyS[yypt-1].span))
		referenceDef := &ast.ReferenceDef{}
		referenceDef.OnDelete = $4.(*ast.OnDeleteOpt)
		referenceDef.OnUpdate = onUpdate
		$$ = referenceDef
		}
	;

OnDeleteOpt:
	%prec belowOnPrecedence
		{
		$$ = &ast.OnDeleteOpt{}
		}
	| onKeyword deleteKeyword ReferentialAction
		{

		onDelete := &ast.OnDeleteOpt{}
		onDelete.ReferOpt = $3.(ast.ReferOptionType)

		onDelete.SetSpan(yyVAL.span)
		$$ = onDelete
		}
	;

OnUpdateOpt:
	%prec belowOnPrecedence
		{
		$$ = &ast.OnUpdateOpt{}
		}
	| onKeyword updateKeyword ReferentialAction
		{

		onUpdate := &ast.OnUpdateOpt{}
		onUpdate.ReferOpt = $3.(ast.ReferOptionType)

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

// MySQL expression defaults require parentheses; MariaDB also accepts bare
// functions, column references, and variables. Bare arithmetic is not allowed.
DefaultValueExpr:
	CurrentTimeFunction
	| SignedLiteral
	| FunctionCallGeneric
	| FunctionCallNonKeyword
	| ColumnRef
		{
		expr := $1.(*ast.ColumnRef)
		if len(expr.Name.Parts) == 1 && strings.EqualFold(expr.Name.Parts[0].Name, "now") {
			yyAppendErr(yylex, yyErrorf(yylex, "DEFAULT NOW requires parentheses"))
			return 1
		}
		$$ = expr
		}
	| Variable
	| SumExpr
	| SpatialFunctionName '(' ExpressionListOpt ')'
		{

		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-3].span)
		expr.BaseCallExpr.Args = $3
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| '(' Expression ')'
		{

		expr := &ast.ParenthesesExpr{}
		expr.Expr = $2
		$$ = expr
		}
	| SubSelect
	| castKeyword '(' Expression asKeyword CastType ')'
		{

		expr := &ast.FuncCastExpr{}
		expr.Expr = $3
		expr.Type = syntaxTypeNode(yylex, $5.(*ast.TypeName), yyS[yypt-1].span)
		expr.FunctionType = ast.CastFunction
		$$ = expr
		}
	| castFunction '(' Expression asKeyword CastType ')'
		{

		expr := &ast.FuncCastExpr{}
		expr.Expr = $3
		expr.Type = syntaxTypeNode(yylex, $5.(*ast.TypeName), yyS[yypt-1].span)
		expr.FunctionType = ast.CastFunction
		$$ = expr
		}
	;

CurrentTimeFunction:
	CurrentTimeKeyword
		{

		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, "CURRENT_TIMESTAMP", yyS[yypt].span)
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| CurrentTimeFunctionName '(' ')'
		{

		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, "CURRENT_TIMESTAMP", yyS[yypt-2].span)
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| CurrentTimeFunctionName '(' NUM ')'
		{

		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, "CURRENT_TIMESTAMP", yyS[yypt-3].span)
		expr.BaseCallExpr.Args = []ast.ExprNode{numericLiteral(yylex, $3, yyS[yypt-1].span)}
		$$ = expr

		$$.SetSpan(yyVAL.span)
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

		expr := &ast.UnaryOperationExpr{}
		expr.BaseUnaryExpr.Op = pkast.Operator(opcode.Plus)
		expr.BaseUnaryExpr.Expr = $2.(ast.ExprNode)
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| '-' NumLiteral
		{

		expr := &ast.UnaryOperationExpr{}
		expr.BaseUnaryExpr.Op = pkast.Operator(opcode.Minus)
		expr.BaseUnaryExpr.Expr = $2.(ast.ExprNode)
		$$ = expr

		$$.SetSpan(yyVAL.span)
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

ViewCheckOptionOpt:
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
	alterKeyword IgnoreOpt tableKeyword TableName AlterTableSpecList
		{

		stmt := &ast.AlterTableStmt{}
		stmt.Table = $4.(*ast.TableName)
		stmt.Specs = $5.([]*ast.AlterTableSpec)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| alterKeyword IgnoreOpt tableKeyword TableName analyzeKeyword partitionKeyword PartitionNameList BucketsOpt
		{

		stmt := &ast.AnalyzeTableStmt{}
		stmt.TableNames = []*ast.TableName{$4.(*ast.TableName)}
		stmt.PartitionNames = $7.([]lex.Ident)
		stmt.MaxNumBuckets = $8.(uint64)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| alterKeyword IgnoreOpt tableKeyword TableName analyzeKeyword partitionKeyword PartitionNameList indexKeyword IndexNameListOpt BucketsOpt
		{

		stmt := &ast.AnalyzeTableStmt{}
		stmt.TableNames = []*ast.TableName{$4.(*ast.TableName)}
		stmt.PartitionNames = $7.([]lex.Ident)
		stmt.IndexNames = $9.([]lex.Ident)
		stmt.IndexFlag = true
		stmt.MaxNumBuckets = $10.(uint64)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

BucketsOpt:
	/* EMPTY */
		{
		$$ = uint64(0)
		}
	| withKeyword NUM bucketsKeyword
		{
		$$ = getUint64FromNUM($2)
		}
	;

ExchangePartitionValidationOpt:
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
	AlterTableOptionListOpt
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableOption
		spec.Options = $1.([]*ast.TableOption)
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| convertKeyword toKeyword CharsetOrCharacterSet defaultKeyword CollationClauseOpt
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableOption
		spec.CharsetConvert = true
		charsetOption := &ast.TableOption{}
		charsetOption.Tp = ast.TableOptionCharset
		charsetOption.StrValue = "DEFAULT"
		spec.Options = []*ast.TableOption{charsetOption}

		spec.Options[0].SetSpan(yyS[yypt-1].span)
		if $5 != "" {
			collation := &ast.TableOption{}
			collation.Tp = ast.TableOptionCollate
			collation.StrValue = $5.(string)

			collation.SetSpan(yyS[yypt].span)
			spec.Options = append(spec.Options, collation)
		}
		$$ = spec
		spec.SetSpan(yyVAL.span)

		}
	| convertKeyword toKeyword CharsetOrCharacterSet CharsetName CollationClauseOpt
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableOption
		spec.CharsetConvert = true
		charsetOption := &ast.TableOption{}
		charsetOption.Tp = ast.TableOptionCharset
		charsetOption.StrValue = charsetName($4.(lex.Ident))
		spec.Options = []*ast.TableOption{charsetOption}

		spec.Options[0].SetSpan(yyS[yypt-1].span)
		if $5 != "" {
			collation := &ast.TableOption{}
			collation.Tp = ast.TableOptionCollate
			collation.StrValue = $5.(string)

			collation.SetSpan(yyS[yypt].span)
			spec.Options = append(spec.Options, collation)
		}
		$$ = spec
		spec.SetSpan(yyVAL.span)

		}
	| addKeyword ColumnKeywordOpt ColumnDef ColumnPositionOpt
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableAddColumns
		spec.NewColumns = []*ast.ColumnDef{$3.(*ast.ColumnDef)}
		spec.Position = $4.(*ast.ColumnPosition)
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| addKeyword ColumnKeywordOpt '(' ColumnDefList ')'
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableAddColumns
		spec.NewColumns = $4.([]*ast.ColumnDef)
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| addKeyword Constraint
		{

		constraint := $2.(*ast.Constraint)
		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableAddConstraint
		spec.Constraint = constraint
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| addKeyword partitionKeyword PartitionDefinitionListOpt
		{

		var defs []*ast.PartitionDefinition
		if $3 != nil {
			defs = $3.([]*ast.PartitionDefinition)
		}
		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableAddPartitions
		spec.PartDefinitions = defs
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| addKeyword partitionKeyword partitionsKeyword NUM
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableAddPartitions
		spec.Num = getUint64FromNUM($4)
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| coalesceKeyword partitionKeyword NUM
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableCoalescePartitions
		spec.Num = getUint64FromNUM($3)
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| dropKeyword ColumnKeywordOpt ColumnName RestrictOrCascadeOpt
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableDropColumn
		spec.OldColumnName = namePointer($3.(ast.QualifiedName))
		spec.ReferOpt = $4.(ast.ReferOptionType)
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| dropKeyword primaryKeyword keyKeyword
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableDropPrimaryKey
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| dropKeyword partitionKeyword Identifier
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableDropPartition
		spec.Name = syntaxIdent(yylex, $3, yyS[yypt].span)
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| truncateKeyword partitionKeyword Identifier
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableTruncatePartition
		spec.Name = syntaxIdent(yylex, $3, yyS[yypt].span)
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| exchangeKeyword partitionKeyword Identifier withKeyword tableKeyword TableName ExchangePartitionValidationOpt
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableExchangePartition
		spec.Name = syntaxIdent(yylex, $3, yyS[yypt-4].span)
		spec.NewTable = $6.(*ast.TableName)
		spec.WithoutValidation = $7.(bool)
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| reorganizeKeyword partitionKeyword PartitionNameList intoKeyword '(' PartitionDefinitionList ')'
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableReorganizePartition
		spec.PartitionNames = $3.([]lex.Ident)
		spec.PartDefinitions = $6.([]*ast.PartitionDefinition)
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| reorganizeKeyword partitionKeyword allKeyword intoKeyword '(' PartitionDefinitionList ')'
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableReorganizePartition
		spec.PartDefinitions = $6.([]*ast.PartitionDefinition)
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| removeKeyword partitioningKeyword
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableRemovePartitioning
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| PartitionByClause
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTablePartition
		spec.Partition = $1.(*ast.PartitionOptions)
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| discardKeyword tablespaceKeyword
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableDiscardTablespace
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| importKeyword tablespaceKeyword
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableImportTablespace
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| dropKeyword KeyOrIndex Identifier
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableDropIndex
		spec.Name = syntaxIdent(yylex, $3, yyS[yypt].span)
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| dropKeyword foreignKeyword keyKeyword IfExistsOpt Symbol
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableDropForeignKey
		spec.Name = syntaxIdent(yylex, $5.(string), yyS[yypt].span)
		spec.IfExists = $4.(bool)
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| disableKeyword keysKeyword
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableDisableKeys
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| enableKeyword keysKeyword
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableEnableKeys
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| modifyKeyword ColumnKeywordOpt ColumnDef ColumnPositionOpt
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableModifyColumn
		spec.NewColumns = []*ast.ColumnDef{$3.(*ast.ColumnDef)}
		spec.Position = $4.(*ast.ColumnPosition)
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| changeKeyword ColumnKeywordOpt ColumnName ColumnDef ColumnPositionOpt
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableChangeColumn
		spec.OldColumnName = namePointer($3.(ast.QualifiedName))
		spec.NewColumns = []*ast.ColumnDef{$4.(*ast.ColumnDef)}
		spec.Position = $5.(*ast.ColumnPosition)
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| alterKeyword ColumnKeywordOpt ColumnName setKeyword defaultKeyword SignedLiteral
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableAlterColumn
		spec.OldColumnName = namePointer($3.(ast.QualifiedName))
		spec.Default = $6
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| alterKeyword ColumnKeywordOpt ColumnName dropKeyword defaultKeyword
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableAlterColumn
		spec.OldColumnName = namePointer($3.(ast.QualifiedName))
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| renameKeyword toKeyword TableName
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableRenameTable
		spec.NewTable = $3.(*ast.TableName)
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| renameKeyword TableName
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableRenameTable
		spec.NewTable = $2.(*ast.TableName)
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| renameKeyword asKeyword TableName
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableRenameTable
		spec.NewTable = $3.(*ast.TableName)
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| renameKeyword KeyOrIndex Identifier toKeyword Identifier
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableRenameIndex
		spec.FromKey = syntaxIdent(yylex, $3, yyS[yypt-2].span)
		spec.ToKey = syntaxIdent(yylex, $5, yyS[yypt].span)
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| renameKeyword columnKeyword ColumnName toKeyword ColumnName
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableRenameColumn
		spec.OldColumnName = namePointer($3.(ast.QualifiedName))
		spec.NewColumnName = namePointer($5.(ast.QualifiedName))
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| LockClause
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableLock
		spec.LockType = $1.(ast.LockType)
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| algorithmKeyword EqOpt AlterAlgorithm
		{

		// Parse it and ignore it. Just for compatibility.
		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableAlgorithm
		spec.Algorithm = $3.(ast.AlterAlgorithm)
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| forceKeyword
		{

		// Parse it and ignore it. Just for compatibility.
		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableForce
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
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

LockClauseOpt:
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

KeyOrIndexOpt:
	/* EMPTY */
		{

		}
	| KeyOrIndex
	;

ColumnKeywordOpt:
	/* EMPTY */
		{

		}
	| columnKeyword
	;

ColumnPositionOpt:
		{

		position := &ast.ColumnPosition{}
		position.Tp = ast.ColumnPositionNone
		$$ = position
		}
	| firstKeyword
		{

		position := &ast.ColumnPosition{}
		position.Tp = ast.ColumnPositionFirst
		$$ = position

		$$.(*ast.ColumnPosition).SetSpan(yyVAL.span)
		}
	| afterKeyword ColumnName
		{

		position := &ast.ColumnPosition{}
		position.Tp = ast.ColumnPositionAfter
		position.RelativeColumn = namePointer($2.(ast.QualifiedName))
		$$ = position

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

ConstraintKeywordOpt:
	/* EMPTY */
		{
		$$ = nil
		}
	| constraintKeyword
		{
		$$ = nil
		}
	| constraintKeyword Symbol
		{
		$$ = syntaxIdent(yylex, $2.(string), yyS[yypt].span)
		}
	;

Symbol:
	Identifier
		{
		$$ = $1
		}
	;

// Object renames
// RenameTableStmt
// See http://dev.mysql.com/doc/refman/5.7/en/rename-table.html
RenameTableStmt:
	renameKeyword tableKeyword TableToTableList
		{

		stmt := &ast.RenameTableStmt{}
		stmt.Renames = $3.([]*ast.TableRename)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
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

		tableRename := &ast.TableRename{}
		tableRename.Table = $1.(*ast.TableName)
		tableRename.NewTable = $3.(*ast.TableName)
		$$ = tableRename

		$$.(*ast.TableRename).SetSpan(yyVAL.span)
		}
	;

DatabaseKeyword:
	databaseKeyword
	;

// Object drops
DropTableStmt:
	dropKeyword TablePersistenceOpt TableOrTables TableNameList RestrictOrCascadeOpt
		{

		stmt := &ast.DropTableStmt{}
		stmt.Tables = $4.([]*ast.TableName)
		stmt.Temporary = $2.(bool)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| dropKeyword TablePersistenceOpt TableOrTables ifKeyword existsKeyword TableNameList RestrictOrCascadeOpt
		{

		stmt := &ast.DropTableStmt{}
		stmt.IfExists = true
		stmt.Tables = $6.([]*ast.TableName)
		stmt.Temporary = $2.(bool)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

DropViewStmt:
	dropKeyword viewKeyword TableNameList RestrictOrCascadeOpt
		{

		stmt := &ast.DropTableStmt{}
		stmt.Tables = $3.([]*ast.TableName)
		stmt.IsView = true
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| dropKeyword viewKeyword ifKeyword existsKeyword TableNameList RestrictOrCascadeOpt
		{

		stmt := &ast.DropTableStmt{}
		stmt.IfExists = true
		stmt.Tables = $5.([]*ast.TableName)
		stmt.IsView = true
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

DropFunctionStmt:
	dropKeyword functionKeyword IfExistsOpt TableName
		{

		stmt := &ast.DropFunctionStmt{}
		stmt.IfExists = $3.(bool)
		stmt.Name = $4.(*ast.TableName)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

DropProcedureStmt:
	dropKeyword procedureKeyword IfExistsOpt TableName
		{

		stmt := &ast.DropProcedureStmt{}
		stmt.IfExists = $3.(bool)
		stmt.Name = $4.(*ast.TableName)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

DropTriggerStmt:
	dropKeyword triggerKeyword IfExistsOpt TableName
		{

		stmt := &ast.DropTriggerStmt{}
		stmt.IfExists = $3.(bool)
		stmt.Name = $4.(*ast.TableName)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

DropEventStmt:
	dropKeyword eventKeyword IfExistsOpt TableName
		{

		stmt := &ast.DropEventStmt{}
		stmt.IfExists = $3.(bool)
		stmt.Name = $4.(*ast.TableName)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

DropUserStmt:
	dropKeyword userKeyword UsernameList
		{

		stmt := &ast.DropUserStmt{}
		stmt.IsDropRole = false
		stmt.IfExists = false
		stmt.UserList = $3.([]*auth.UserIdentity)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| dropKeyword userKeyword ifKeyword existsKeyword UsernameList
		{

		stmt := &ast.DropUserStmt{}
		stmt.IsDropRole = false
		stmt.IfExists = true
		stmt.UserList = $5.([]*auth.UserIdentity)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

// Index definitions
CreateIndexStmt:
	createKeyword UniqueOpt indexKeyword Identifier CreateIndexTypeOpt onKeyword TableName '(' IndexKeyPartList ')' IndexOptionListOpt LockClauseOpt
		{

		var indexOption *ast.IndexOption
		if $11 != nil {
			indexOption = $11.(*ast.IndexOption)
			if indexOption.Tp == model.IndexTypeInvalid {
				if $5 != nil {
					indexOption.Tp = $5.(model.IndexType)
				}
			}
		} else {
			indexOption = &ast.IndexOption{}
			if $5 != nil {
				indexOption.Tp = $5.(model.IndexType)
			}
		}
		stmt := &ast.CreateIndexStmt{}
		stmt.Unique = $2.(bool)
		stmt.IndexName = syntaxIdent(yylex, $4, yyS[yypt-8].span)
		stmt.Table = $7.(*ast.TableName)
		stmt.Keys = $9.([]pkast.IndexKeyPartNode)
		stmt.IndexOption = indexOption

		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	;

UniqueOpt:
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
	ColumnName FieldLenOpt SortDirectionOpt
		{

		indexKeyPart := &ast.IndexKeyPart{}
		indexKeyPart.BaseIndexKeyPart.Column = $1.(ast.QualifiedName)
		indexKeyPart.BaseIndexKeyPart.PrefixLength = typeLength($2.(*pkast.BaseLiteralExpr))
		indexKeyPart.BaseIndexKeyPart.Desc = $3.(bool)

		indexKeyPart.SetSpan(yyVAL.span)
		$$ = indexKeyPart
		}
	;

IndexKeyPart:
	IndexColName
	| '(' Expression ')'
		{

		$2.SetSpan(yyS[yypt-1].span)
		indexKeyPart := &ast.IndexKeyPart{}
		indexKeyPart.BaseIndexKeyPart.Expr = $2

		indexKeyPart.SetSpan(yyVAL.span)
		$$ = indexKeyPart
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
	createKeyword OrReplaceOpt ViewAlgorithmOpt DefinerClauseOpt ViewSQLSecurityOpt viewKeyword ViewName ViewFieldListOpt asKeyword ViewSelect ViewCheckOptionOpt
		{

		startOffset := yyGetParser(yylex).startOffset(&yyS[yypt-1])
		selStmt := $10.(ast.QueryNode)
		selStmt.SetText(strings.TrimSpace(yyGetParser(yylex).src[startOffset:]))
		stmt := &ast.CreateViewStmt{}
		stmt.OrReplace = $2.(bool)
		stmt.ViewName = $7.(*ast.TableName)
		stmt.Select = selStmt
		stmt.Definer = $4.(*auth.UserIdentity)

		if alg := $3.(*model.ViewAlgorithm); alg != nil {
			stmt.Algorithm = *alg
		}
		if sec := $5.(*model.ViewSecurity); sec != nil {
			stmt.Security = *sec
		}
		if $8 != nil {
			stmt.Columns = $8.([]lex.Ident)
		}
		if $11 != nil {
			stmt.HasCheckOption = true
			stmt.CheckOption = $11.(model.ViewCheckOption)
			endOffset := yyGetParser(yylex).startOffset(&yyS[yypt])
			selStmt.SetText(strings.TrimSpace(yyGetParser(yylex).src[startOffset:endOffset]))
		} else {
			stmt.CheckOption = model.CheckOptionCascaded
		}
		$$ = stmt
		$$.SetSpan(yyVAL.span)
		}
	;

AlterViewStmt:
	alterKeyword ViewAlgorithmOpt DefinerClauseOpt ViewSQLSecurityOpt viewKeyword ViewName ViewFieldListOpt asKeyword ViewSelect ViewCheckOptionOpt
		{

		startOffset := yyGetParser(yylex).startOffset(&yyS[yypt-1])
		selStmt := $9.(ast.QueryNode)
		selStmt.SetText(strings.TrimSpace(yyGetParser(yylex).src[startOffset:]))
		stmt := &ast.AlterViewStmt{}
		stmt.ViewName = $6.(*ast.TableName)
		stmt.Select = selStmt
		stmt.Definer = $3.(*auth.UserIdentity)

		if alg := $2.(*model.ViewAlgorithm); alg != nil {
			stmt.Algorithm = *alg
		}
		if sec := $4.(*model.ViewSecurity); sec != nil {
			stmt.Security = *sec
		}
		if $7 != nil {
			stmt.Columns = $7.([]lex.Ident)
		}
		if $10 != nil {
			stmt.HasCheckOption = true
			stmt.CheckOption = $10.(model.ViewCheckOption)
			endOffset := yyGetParser(yylex).startOffset(&yyS[yypt])
			selStmt.SetText(strings.TrimSpace(yyGetParser(yylex).src[startOffset:endOffset]))
		} else {
			stmt.CheckOption = model.CheckOptionCascaded
		}
		$$ = stmt
		$$.SetSpan(yyVAL.span)
		}
	;

ViewSelect:
	SelectStmt
	| SetOprStmt
	| WithSelectStmt
	| ParenthesizedQueryStmt
	;

// Routine definitions
// Stored programs: CREATE/ALTER FUNCTION|PROCEDURE|TRIGGER|EVENT
CreateFunctionStmt:
	createKeyword OrReplaceOpt ViewAlgorithmOpt DefinerClauseOpt ViewSQLSecurityOpt functionKeyword IfNotExistsOpt RoutineName FuncParams returnsKeyword rowKeyword typeKeyword ofKeyword TableName RoutineCharacteristicListOpt SpStmtOpt
		{

		if $3.(*model.ViewAlgorithm) != nil || $5.(*model.ViewSecurity) != nil {
			yyAppendErr(yylex, yyErrorf(yylex, "ALGORITHM and SQL SECURITY are not valid for a function"))
			return 1
		}
		body, _ := $16.(ast.StmtNode)
		if body == nil {
			yyAppendErr(yylex, yyErrorf(yylex, "a function body is required"))
			return 1
		}
		stmt := &ast.CreateFunctionStmt{}
		stmt.OrReplace = $2.(bool)
		stmt.Definer = $4.(*auth.UserIdentity)
		stmt.IfNotExists = $7.(bool)
		stmt.Name = $8.(*ast.TableName)
		stmt.Params = $9.([]*ast.FuncParam)
		stmt.ReturnsRowType = $14.(*ast.TableName)
		stmt.Characteristics = $15.(*ast.RoutineCharacteristics)
		stmt.Body = body
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| createKeyword OrReplaceOpt ViewAlgorithmOpt DefinerClauseOpt ViewSQLSecurityOpt functionKeyword IfNotExistsOpt RoutineName FuncParams returnsKeyword Type RoutineCharacteristicListOpt SpStmtOpt
		{

		if $3.(*model.ViewAlgorithm) != nil || $5.(*model.ViewSecurity) != nil {
			yyAppendErr(yylex, yyErrorf(yylex, "ALGORITHM and SQL SECURITY are not valid for a function"))
			return 1
		}
		body, _ := $13.(ast.StmtNode)
		if body == nil {
			yyAppendErr(yylex, yyErrorf(yylex, "a function body is required"))
			return 1
		}
		stmt := &ast.CreateFunctionStmt{}
		stmt.OrReplace = $2.(bool)
		stmt.Definer = $4.(*auth.UserIdentity)
		stmt.IfNotExists = $7.(bool)
		stmt.Name = $8.(*ast.TableName)
		stmt.Params = $9.([]*ast.FuncParam)
		stmt.ReturnType = $11.(*ast.TypeName)
		stmt.Characteristics = $12.(*ast.RoutineCharacteristics)
		stmt.Body = body
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| createKeyword OrReplaceOpt ViewAlgorithmOpt DefinerClauseOpt ViewSQLSecurityOpt functionKeyword IfNotExistsOpt TableName returnsKeyword UDFReturnType sonameKeyword stringLiteralToken
		{

		stmt := &ast.CreateFunctionStmt{}
		stmt.OrReplace = $2.(bool)
		stmt.IfNotExists = $7.(bool)
		stmt.Name = $8.(*ast.TableName)
		stmt.ReturnType = $10.(*ast.TypeName)
		stmt.Soname = $12
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| createKeyword aggregateKeyword functionKeyword IfNotExistsOpt TableName returnsKeyword UDFReturnType sonameKeyword stringLiteralToken
		{

		stmt := &ast.CreateFunctionStmt{}
		stmt.Aggregate = true
		stmt.IfNotExists = $4.(bool)
		stmt.Name = $5.(*ast.TableName)
		stmt.ReturnType = $7.(*ast.TypeName)
		stmt.Soname = $9
		$$ = stmt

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
	createKeyword OrReplaceOpt ViewAlgorithmOpt DefinerClauseOpt ViewSQLSecurityOpt procedureKeyword IfNotExistsOpt RoutineName FuncParams RoutineCharacteristicListOpt SpStmtOpt
		{

		if $3.(*model.ViewAlgorithm) != nil || $5.(*model.ViewSecurity) != nil {
			yyAppendErr(yylex, yyErrorf(yylex, "ALGORITHM and SQL SECURITY are not valid for a procedure"))
			return 1
		}
		body, _ := $11.(ast.StmtNode)
		if body == nil {
			yyAppendErr(yylex, yyErrorf(yylex, "a procedure body is required"))
			return 1
		}
		stmt := &ast.CreateProcedureStmt{}
		stmt.OrReplace = $2.(bool)
		stmt.Definer = $4.(*auth.UserIdentity)
		stmt.IfNotExists = $7.(bool)
		stmt.Name = $8.(*ast.TableName)
		stmt.Params = $9.([]*ast.FuncParam)
		stmt.Characteristics = $10.(*ast.RoutineCharacteristics)
		stmt.Body = body
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

ReturnStmt:
	returnKeyword Expression
		{

		stmt := &ast.ReturnStmt{}
		stmt.Expr = $2.(ast.ExprNode)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

OrReplaceOpt:
	/* EMPTY */
		{
		$$ = false
		}
	| orKeyword replaceKeyword
		{
		$$ = true
		}
	;

ViewAlgorithmOpt:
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

DefinerClauseOpt:
	/* EMPTY */
		{
		$$ = &auth.UserIdentity{CurrentUser: true}
		}
	| definerKeyword equalToken Username
		{
		$$ = $3
		}
	;

ViewSQLSecurityOpt:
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

ViewName:
	TableName
		{
		$$ = $1.(*ast.TableName)
		}
	;

ViewFieldListOpt:
	/* EMPTY */
		{
		$$ = nil
		}
	| '(' ColumnList ')'
		{
		$$ = $2.([]lex.Ident)
		}
	;

// Transactions
BeginTransactionStmt:
	/* EMPTY */ beginKeyword
		{
		$$ = &ast.BeginStmt{}
		$$.SetSpan(yyVAL.span)
		}
	| beginKeyword notKeyword atomicKeyword SpStmtListOpt endKeyword
		{

		stmt := &ast.BeginEndStmt{}
		stmt.NotAtomic = true
		stmt.List = $4.([]ast.StmtNode)
		$$ = stmt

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
	commitKeyword TransactionWorkOpt TransactionChainReleaseOpt
		{

		stmt := &ast.CommitStmt{}
		stmt.TransactionOptions = $3.(ast.TransactionOptions)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

TransactionWorkOpt:
	/* EMPTY */
	| workKeyword
	;

TransactionChainOpt:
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

TransactionReleaseOpt:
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

TransactionChainReleaseOpt:
	TransactionChainOpt TransactionReleaseOpt
		{
		transactionOptions := ast.TransactionOptions{}
		if $1 != nil {
			transactionOptions.Chain = $1.(*bool)
		}
		if $2 != nil {
			transactionOptions.Release = $2.(*bool)
		}
		if transactionOptions.Chain != nil && *transactionOptions.Chain && transactionOptions.Release != nil && *transactionOptions.Release {
			yyAppendErr(yylex, yyErrorf(yylex, "CHAIN and RELEASE cannot both be enabled"))
			return 1
		}
		$$ = transactionOptions
		}
	;

RollbackStmt:
	rollbackKeyword TransactionWorkOpt TransactionChainReleaseOpt
		{

		stmt := &ast.RollbackStmt{}
		stmt.TransactionOptions = $3.(ast.TransactionOptions)

		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	| rollbackKeyword TransactionWorkOpt toKeyword SavepointOpt identifierToken
		{

		stmt := &ast.RollbackStmt{}
		stmt.SavepointName = syntaxIdent(yylex, $5, yyS[yypt].span)

		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	;

SavepointOpt:
	/* EMPTY */
	| savepointKeyword
	;

SavepointStmt:
	savepointKeyword identifierToken
		{

		stmt := &ast.SavepointStmt{}
		stmt.Name = syntaxIdent(yylex, $2, yyS[yypt].span)

		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	;

ReleaseSavepointStmt:
	releaseKeyword savepointKeyword identifierToken
		{

		stmt := &ast.ReleaseSavepointStmt{}
		stmt.Name = syntaxIdent(yylex, $3, yyS[yypt].span)

		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	;

XAStmt:
	xaKeyword startKeyword XAIdent XAStartExtraOpt
		{

		stmt := &ast.XAStmt{}
		stmt.Command = "START"
		stmt.XID = $3.(string)
		stmt.Extra = $4.(string)
		$$ = stmt

		$$.(*ast.XAStmt).SetSpan(yyVAL.span)
		}
	| xaKeyword beginKeyword XAIdent XAStartExtraOpt
		{

		stmt := &ast.XAStmt{}
		stmt.Command = "BEGIN"
		stmt.XID = $3.(string)
		stmt.Extra = $4.(string)
		$$ = stmt

		$$.(*ast.XAStmt).SetSpan(yyVAL.span)
		}
	| xaKeyword endKeyword XAIdent XAEndExtraOpt
		{

		stmt := &ast.XAStmt{}
		stmt.Command = "END"
		stmt.XID = $3.(string)
		stmt.Extra = $4.(string)
		$$ = stmt

		$$.(*ast.XAStmt).SetSpan(yyVAL.span)
		}
	| xaKeyword prepareKeyword XAIdent
		{

		stmt := &ast.XAStmt{}
		stmt.Command = "PREPARE"
		stmt.XID = $3.(string)
		$$ = stmt

		$$.(*ast.XAStmt).SetSpan(yyVAL.span)
		}
	| xaKeyword commitKeyword XAIdent XACommitExtraOpt
		{

		stmt := &ast.XAStmt{}
		stmt.Command = "COMMIT"
		stmt.XID = $3.(string)
		stmt.Extra = $4.(string)
		$$ = stmt

		$$.(*ast.XAStmt).SetSpan(yyVAL.span)
		}
	| xaKeyword rollbackKeyword XAIdent
		{

		stmt := &ast.XAStmt{}
		stmt.Command = "ROLLBACK"
		stmt.XID = $3.(string)
		$$ = stmt

		$$.(*ast.XAStmt).SetSpan(yyVAL.span)
		}
	| xaKeyword recoverKeyword
		{

		stmt := &ast.XAStmt{}
		stmt.Command = "RECOVER"
		$$ = stmt

		$$.(*ast.XAStmt).SetSpan(yyVAL.span)
		}
	;

XAIdent:
	stringLiteralToken
		{
		$$ = $1
		}
	;

XAStartExtraOpt:
		{
		/* EMPTY */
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

XAEndExtraOpt:
		{
		/* EMPTY */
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

XACommitExtraOpt:
		{
		/* EMPTY */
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

		explainStmt := &ast.ExplainStmt{}
		explainStmt.Schema = lex.Ident{Span: loc.InvalidSpan()}
		showStmt := &ast.ShowStmt{}
		showStmt.Tp = ast.ShowColumns
		showStmt.Table = $2.(*ast.TableName)
		explainStmt.Stmt = showStmt
		$$ = explainStmt

		$$.(*ast.ExplainStmt).Stmt.SetSpan(yyS[yypt].span)
		$$.SetSpan(yyVAL.span)
		}
	| ExplainKeyword TableName ColumnName
		{

		explainStmt := &ast.ExplainStmt{}
		explainStmt.Schema = lex.Ident{Span: loc.InvalidSpan()}
		showStmt := &ast.ShowStmt{}
		showStmt.Tp = ast.ShowColumns
		showStmt.Table = $2.(*ast.TableName)
		showStmt.Column = namePointer($3.(ast.QualifiedName))
		explainStmt.Stmt = showStmt
		$$ = explainStmt

		$$.(*ast.ExplainStmt).Stmt.SetSpan(loc.Cover(yyS[yypt-1].span, yyS[yypt].span))
		$$.SetSpan(yyVAL.span)
		}
	| ExplainKeyword ExplainTarget
		{
		stmt := $2.(*ast.ExplainStmt)
		stmt.Format = "row"
		$$ = stmt
		stmt.SetSpan(yyVAL.span)
		}
	| ExplainKeyword extendedKeyword ExplainableStmt
		{

		stmt := &ast.ExplainStmt{}
		stmt.Stmt = $3
		stmt.Format = "row"
		stmt.Extended = true
		stmt.Schema = lex.Ident{Span: loc.InvalidSpan()}
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| ExplainKeyword partitionsKeyword ExplainableStmt
		{

		stmt := &ast.ExplainStmt{}
		stmt.Stmt = $3
		stmt.Format = "row"
		stmt.Partitions = true
		stmt.Schema = lex.Ident{Span: loc.InvalidSpan()}
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| ExplainKeyword forKeyword connectionKeyword NUM
		{

		stmt := &ast.ExplainForStmt{}
		stmt.Format = "row"
		stmt.ConnectionID = getUint64FromNUM($4)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| ExplainKeyword formatKeyword equalToken ExplainFormat forKeyword connectionKeyword NUM
		{

		stmt := &ast.ExplainForStmt{}
		stmt.Format = $4
		stmt.ConnectionID = getUint64FromNUM($7)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| ExplainKeyword formatKeyword equalToken ExplainFormat ExplainTarget
		{
		stmt := $5.(*ast.ExplainStmt)
		stmt.Format = $4
		$$ = stmt
		stmt.SetSpan(yyVAL.span)
		}
	| ExplainKeyword analyzeKeyword ExplainTargetNoInto
		{
		stmt := $3.(*ast.ExplainStmt)
		stmt.Format = "row"
		stmt.Analyze = true
		$$ = stmt
		stmt.SetSpan(yyVAL.span)
		}
	| ExplainKeyword analyzeKeyword formatKeyword equalToken ExplainFormat ExplainTargetNoInto
		{
		stmt := $6.(*ast.ExplainStmt)
		stmt.Format = $5
		stmt.Analyze = true
		$$ = stmt
		stmt.SetSpan(yyVAL.span)
		}
	| analyzeKeyword ExplainableStmt
		{

		stmt := &ast.ExplainStmt{}
		stmt.Stmt = $2
		stmt.Format = "row"
		stmt.Analyze = true
		stmt.AnalyzeOnly = true
		stmt.Schema = lex.Ident{Span: loc.InvalidSpan()}
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| analyzeKeyword formatKeyword equalToken ExplainFormat ExplainableStmt
		{

		stmt := &ast.ExplainStmt{}
		stmt.Stmt = $5
		stmt.Format = $4
		stmt.Analyze = true
		stmt.AnalyzeOnly = true
		stmt.Schema = lex.Ident{Span: loc.InvalidSpan()}
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

/* INTO targets and FOR SCHEMA follow FORMAT and precede the explained statement. */
ExplainTarget:
	ExplainableStmt
		{

		stmt := &ast.ExplainStmt{}
		stmt.Stmt = $1
		stmt.Schema = lex.Ident{Span: loc.InvalidSpan()}
		$$ = stmt
		}
	| intoKeyword SpName ExplainableStmt
		{

		stmt := &ast.ExplainStmt{}
		stmt.Stmt = $3
		var target *ast.VariableTarget = $2.(*ast.VariableTarget)
		var tokenSpan loc.Span = loc.Cover(yyS[yypt-2].span, yyS[yypt-1].span)

		intoClause := &ast.SelectIntoStatement{}
		intoClause.Tp = ast.SelectIntoVarList
		intoClause.Targets = []*ast.VariableTarget{target}

		intoClause.SetSpan(tokenSpan)
		stmt.Into = (*ast.SelectIntoStatement)(intoClause)

		stmt.Schema = lex.Ident{Span: loc.InvalidSpan()}
		$$ = stmt
		}
	| forKeyword databaseKeyword Identifier ExplainableStmt
		{

		stmt := &ast.ExplainStmt{}
		stmt.Stmt = $4
		stmt.Schema = syntaxIdent(yylex, $3, yyS[yypt-1].span)
		$$ = stmt
		}
	| intoKeyword SpName forKeyword databaseKeyword Identifier ExplainableStmt
		{

		stmt := &ast.ExplainStmt{}
		stmt.Stmt = $6
		var target *ast.VariableTarget = $2.(*ast.VariableTarget)
		var tokenSpan loc.Span = loc.Cover(yyS[yypt-5].span, yyS[yypt-4].span)

		intoClause := &ast.SelectIntoStatement{}
		intoClause.Tp = ast.SelectIntoVarList
		intoClause.Targets = []*ast.VariableTarget{target}

		intoClause.SetSpan(tokenSpan)
		stmt.Into = (*ast.SelectIntoStatement)(intoClause)

		stmt.Schema = syntaxIdent(yylex, $5, yyS[yypt-1].span)
		$$ = stmt
		}
	;

/* EXPLAIN ANALYZE rejects INTO, so it keeps a separate target list. */
ExplainTargetNoInto:
	ExplainableStmt
		{

		stmt := &ast.ExplainStmt{}
		stmt.Stmt = $1
		stmt.Schema = lex.Ident{Span: loc.InvalidSpan()}
		$$ = stmt
		}
	| forKeyword databaseKeyword Identifier ExplainableStmt
		{

		stmt := &ast.ExplainStmt{}
		stmt.Stmt = $4
		stmt.Schema = syntaxIdent(yylex, $3, yyS[yypt-1].span)
		$$ = stmt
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

LengthNum:
	NUM
		{
		$$ = getUint64FromNUM($1)
		}
	;

NUM:
	integerLiteralToken
	;

AnalyzeTableStmt:
	analyzeKeyword NoWriteToBinLogAliasOpt tableKeyword TableNameList AnalyzePersistentOpt
		{
		stmt := $5.(*ast.AnalyzeTableStmt)
		stmt.TableNames = $4.([]*ast.TableName)
		stmt.NoWriteToBinLog = $2.(bool)
		$$ = stmt
		$$.SetSpan(yyVAL.span)
		}
	| analyzeKeyword NoWriteToBinLogAliasOpt tablesKeyword TableNameList AnalyzePersistentOpt
		{
		stmt := $5.(*ast.AnalyzeTableStmt)
		stmt.TableNames = $4.([]*ast.TableName)
		stmt.NoWriteToBinLog = $2.(bool)
		$$ = stmt
		$$.SetSpan(yyVAL.span)
		}
	| analyzeKeyword NoWriteToBinLogAliasOpt tableKeyword TableName indexKeyword IndexNameListOpt
		{

		stmt := &ast.AnalyzeTableStmt{}
		stmt.TableNames = []*ast.TableName{$4.(*ast.TableName)}
		stmt.IndexNames = $6.([]lex.Ident)
		stmt.IndexFlag = true
		stmt.NoWriteToBinLog = $2.(bool)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| analyzeKeyword NoWriteToBinLogAliasOpt tableKeyword TableName partitionKeyword PartitionNameList BucketsOpt
		{

		stmt := &ast.AnalyzeTableStmt{}
		stmt.TableNames = []*ast.TableName{$4.(*ast.TableName)}
		stmt.PartitionNames = $6.([]lex.Ident)
		stmt.MaxNumBuckets = $7.(uint64)
		stmt.NoWriteToBinLog = $2.(bool)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| analyzeKeyword NoWriteToBinLogAliasOpt tableKeyword TableName partitionKeyword PartitionNameList indexKeyword IndexNameListOpt BucketsOpt
		{

		stmt := &ast.AnalyzeTableStmt{}
		stmt.TableNames = []*ast.TableName{$4.(*ast.TableName)}
		stmt.PartitionNames = $6.([]lex.Ident)
		stmt.IndexNames = $8.([]lex.Ident)
		stmt.IndexFlag = true
		stmt.MaxNumBuckets = $9.(uint64)
		stmt.NoWriteToBinLog = $2.(bool)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

BackupStmt:
	backupKeyword lockKeyword TableName
		{

		stmt := &ast.BackupStmt{}
		stmt.Table = $3.(*ast.TableName)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| backupKeyword unlockKeyword
		{

		stmt := &ast.BackupStmt{}
		stmt.Unlock = true
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

AnalyzePersistentOpt:
	/* EMPTY */
		{
		$$ = &ast.AnalyzeTableStmt{}
		}
	| persistentKeyword forKeyword allKeyword
		{

		stmt := &ast.AnalyzeTableStmt{}
		stmt.Persistent = true
		stmt.PersistentAll = true
		$$ = stmt
		}
	| persistentKeyword forKeyword columnsKeyword AnalyzeColumnList indexesKeyword AnalyzeIndexList
		{

		stmt := &ast.AnalyzeTableStmt{}
		stmt.Persistent = true
		stmt.Columns = $4.([]lex.Ident)
		stmt.IndexNames = $6.([]lex.Ident)
		$$ = stmt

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
	| '(' IndexNameListOpt ')'
		{
		names := $2.([]lex.Ident)
		if names == nil {
			names = []lex.Ident{}
		}
		$$ = names
		}
	;

CheckTableStmt:
	checkKeyword tableKeyword TableNameList TableMaintenanceOptionListOpt
		{

		stmt := &ast.TableMaintenanceStmt{}
		stmt.Tp = ast.TableMaintenanceCheck
		stmt.Tables = $3.([]*ast.TableName)
		stmt.Options = $4.([]string)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

RepairTableStmt:
	repairKeyword LocalOpt tableKeyword TableNameList TableMaintenanceOptionListOpt
		{

		stmt := &ast.TableMaintenanceStmt{}
		stmt.Tp = ast.TableMaintenanceRepair
		stmt.Tables = $4.([]*ast.TableName)
		stmt.Options = $5.([]string)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

OptimizeTableStmt:
	optimizeKeyword LocalOpt tableKeyword TableNameList
		{

		stmt := &ast.TableMaintenanceStmt{}
		stmt.Tp = ast.TableMaintenanceOptimize
		stmt.Tables = $4.([]*ast.TableName)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

ChecksumTableStmt:
	checksumKeyword tableKeyword TableNameList TableMaintenanceOptionListOpt
		{

		stmt := &ast.TableMaintenanceStmt{}
		stmt.Tp = ast.TableMaintenanceChecksum
		stmt.Tables = $3.([]*ast.TableName)
		stmt.Options = $4.([]string)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

TableMaintenanceOptionListOpt:
		{
		/* EMPTY */
		$$ = []string{}
		}
	| TableMaintenanceOptionListOpt TableMaintenanceOption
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
	| SetOprStmt
	;

Constraint:
	ConstraintKeywordOpt ConstraintElem
		{
		constraint := $2.(*ast.Constraint)
		if $1 != nil {
			constraint.Name = $1.(lex.Ident)
		}
		constraint.SetSpan(yyVAL.span)
		$$ = constraint
		}
	;

CharacterTypeModifiersOpt:
	/* EMPTY */ %prec emptyPrecedence
		{

		modifiers := &ast.OptBinary{}
		modifiers.IsBinary = false
		modifiers.Charset = lex.Ident{}
		$$ = modifiers
		}
	| binaryKeyword TypeCharsetClauseOpt
		{

		modifiers := &ast.OptBinary{}
		modifiers.IsBinary = true
		modifiers.Charset = $2.(lex.Ident)
		$$ = modifiers
		}
	| CharsetOrCharacterSet CharsetName BinaryModifierOpt
		{

		modifiers := &ast.OptBinary{}
		modifiers.IsBinary = $3.(bool)
		modifiers.Charset = $2.(lex.Ident)
		$$ = modifiers
		}
	;

TypeCharsetClauseOpt:
	/* EMPTY */
		{
		$$ = lex.Ident{}
		}
	| CharsetOrCharacterSet CharsetName
		{
		$$ = $2.(lex.Ident)
		}
	;

CharsetOrCharacterSet:
	characterKeyword setKeyword
	| charsetKeyword
	;

// Access control
// Grant statement
// See https://dev.mysql.com/doc/refman/5.7/en/grant.html
GrantStmt:
	grantKeyword PrivElemList onKeyword ObjectTypeOpt PrivLevel toKeyword UserSpecList WithGrantOptionOpt
		{

		stmt := &ast.GrantStmt{}
		stmt.Privs = $2.([]*ast.PrivElem)
		stmt.ObjectType = $4.(ast.ObjectTypeType)
		stmt.Object = $5.(*ast.GrantObject)
		stmt.Users = $7.([]*ast.UserSpec)
		stmt.WithGrant = $8.(bool)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

// RevokeStmt
// See https://dev.mysql.com/doc/refman/5.7/en/revoke.html
RevokeStmt:
	revokeKeyword PrivElemList onKeyword ObjectTypeOpt PrivLevel fromKeyword UserSpecList
		{

		stmt := &ast.RevokeStmt{}
		stmt.Privs = $2.([]*ast.PrivElem)
		stmt.ObjectType = $4.(ast.ObjectTypeType)
		stmt.Object = $5.(*ast.GrantObject)
		stmt.Users = $7.([]*ast.UserSpec)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

RoleSpec:
	Rolename
		{

		role := $1.(*auth.RoleIdentity)
		userSpec := &ast.UserSpec{}
		userSpec.User = &auth.UserIdentity{
			Username: role.Username,
			Hostname: role.Hostname,
		}
		userSpec.IsRole = true

		$$ = userSpec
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

		stmt := &ast.GrantRoleStmt{}
		stmt.Roles = $2.([]*auth.RoleIdentity)
		stmt.Users = $4.([]*auth.UserIdentity)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

WithGrantOptionOpt:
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

		privElem := &ast.PrivElem{}
		privElem.Priv = $1.(mysql.PrivilegeType)
		$$ = privElem

		$$.(*ast.PrivElem).SetSpan(yyVAL.span)
		}
	| PrivType '(' ColumnNameList ')'
		{

		privElem := &ast.PrivElem{}
		privElem.Priv = $1.(mysql.PrivilegeType)
		privElem.Cols = $3.([]ast.QualifiedName)
		$$ = privElem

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

ObjectTypeOpt:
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

		var resultSpan loc.Span = yyVAL.span
		var tokenSpan loc.Span = yyS[yypt].span

		grantObjectPart := ast.GrantObjectPart{}
		grantObjectPart.Name = lex.Ident{Span: loc.InvalidSpan()}
		grantObjectPart.Wildcard = true
		grantObjectPart.WildcardSpan = tokenSpan
		nested := (ast.GrantObjectPart)(grantObjectPart)

		var parts []ast.GrantObjectPart = []ast.GrantObjectPart{nested}

		grantObject := &ast.GrantObject{}
		grantObject.Parts = parts

		grantObject.SetSpan(resultSpan)
		$$ = (*ast.GrantObject)(grantObject)
		}
	| '*' '.' '*'
		{

		var resultSpan loc.Span = yyVAL.span
		var databaseSpan loc.Span = yyS[yypt-2].span

		databasePart := ast.GrantObjectPart{}
		databasePart.Name = lex.Ident{Span: loc.InvalidSpan()}
		databasePart.Wildcard = true
		databasePart.WildcardSpan = databaseSpan
		database := (ast.GrantObjectPart)(databasePart)

		var objectSpan loc.Span = yyS[yypt].span

		objectPart := ast.GrantObjectPart{}
		objectPart.Name = lex.Ident{Span: loc.InvalidSpan()}
		objectPart.Wildcard = true
		objectPart.WildcardSpan = objectSpan
		object := (ast.GrantObjectPart)(objectPart)

		var parts []ast.GrantObjectPart = []ast.GrantObjectPart{database, object}

		grantObject := &ast.GrantObject{}
		grantObject.Parts = parts

		grantObject.SetSpan(resultSpan)
		$$ = (*ast.GrantObject)(grantObject)
		}
	| Identifier '.' '*'
		{

		var resultSpan loc.Span = yyVAL.span
		var name lex.Ident = syntaxIdent(yylex, $1, yyS[yypt-2].span)

		databasePart := ast.GrantObjectPart{}
		databasePart.Name = name
		databasePart.WildcardSpan = loc.InvalidSpan()
		database := (ast.GrantObjectPart)(databasePart)

		var tokenSpan loc.Span = yyS[yypt].span

		objectPart := ast.GrantObjectPart{}
		objectPart.Name = lex.Ident{Span: loc.InvalidSpan()}
		objectPart.Wildcard = true
		objectPart.WildcardSpan = tokenSpan
		object := (ast.GrantObjectPart)(objectPart)

		var parts []ast.GrantObjectPart = []ast.GrantObjectPart{database, object}

		grantObject := &ast.GrantObject{}
		grantObject.Parts = parts

		grantObject.SetSpan(resultSpan)
		$$ = (*ast.GrantObject)(grantObject)
		}
	| Identifier '.' Identifier
		{

		var resultSpan loc.Span = yyVAL.span
		var databaseName lex.Ident = syntaxIdent(yylex, $1, yyS[yypt-2].span)

		databasePart := ast.GrantObjectPart{}
		databasePart.Name = databaseName
		databasePart.WildcardSpan = loc.InvalidSpan()
		database := (ast.GrantObjectPart)(databasePart)

		var objectName lex.Ident = syntaxIdent(yylex, $3, yyS[yypt].span)

		objectPart := ast.GrantObjectPart{}
		objectPart.Name = objectName
		objectPart.WildcardSpan = loc.InvalidSpan()
		object := (ast.GrantObjectPart)(objectPart)

		var parts []ast.GrantObjectPart = []ast.GrantObjectPart{database, object}

		grantObject := &ast.GrantObject{}
		grantObject.Parts = parts

		grantObject.SetSpan(resultSpan)
		$$ = (*ast.GrantObject)(grantObject)
		}
	| Identifier
		{

		var resultSpan loc.Span = yyVAL.span
		var name lex.Ident = syntaxIdent(yylex, $1, yyS[yypt].span)

		grantObjectPart := ast.GrantObjectPart{}
		grantObjectPart.Name = name
		grantObjectPart.WildcardSpan = loc.InvalidSpan()
		nested := (ast.GrantObjectPart)(grantObjectPart)

		var parts []ast.GrantObjectPart = []ast.GrantObjectPart{nested}

		grantObject := &ast.GrantObject{}
		grantObject.Parts = parts

		grantObject.SetSpan(resultSpan)
		$$ = (*ast.GrantObject)(grantObject)
		}
	;

RevokeRoleStmt:
	revokeKeyword RolenameList fromKeyword UsernameList
		{

		stmt := &ast.RevokeRoleStmt{}
		stmt.Roles = $2.([]*auth.RoleIdentity)
		stmt.Users = $4.([]*auth.UserIdentity)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

// LoadDataStmt
// See https://dev.mysql.com/doc/refman/5.7/en/load-data.html
LoadDataStmt:
	loadKeyword dataKeyword LocalOpt infileKeyword stringLiteralToken DuplicateOpt intoKeyword tableKeyword TableName FileCharsetClauseOpt FieldsOpt LinesOpt IgnoreLinesOpt ParenthesizedColumnNameOrUserVariableListOpt LoadDataSetSpecOpt
		{

		stmt := &ast.LoadDataStmt{}
		stmt.Path = $5
		stmt.OnDuplicate = $6.(ast.OnDuplicateKeyHandlingType)
		stmt.Table = $9.(*ast.TableName)
		stmt.ColumnsAndUserVars = $14.([]*ast.ColumnNameOrUserVar)
		stmt.IgnoreLines = $13.(uint64)

		if $3 != nil {
			stmt.IsLocal = true
			// See https://dev.mysql.com/doc/refman/5.7/en/load-data.html#load-data-duplicate-key-handling
			// If you do not specify IGNORE or REPLACE modifier , then we set default behavior to IGNORE when LOCAL modifier is specified
			if stmt.OnDuplicate == ast.OnDuplicateKeyHandlingError {
				stmt.OnDuplicate = ast.OnDuplicateKeyHandlingIgnore
			}
		}
		if $11 != nil {
			stmt.FieldsInfo = $11.(*ast.FieldsClause)
		}
		if $12 != nil {
			stmt.LinesInfo = $12.(*ast.LinesClause)
		}
		if $15 != nil {
			stmt.ColumnAssignments = $15.([]*ast.Assignment)
		}
		columns := []ast.QualifiedName{}
		for _, v := range stmt.ColumnsAndUserVars {
			if v.ColumnName != nil {
				columns = append(columns, *v.ColumnName)
			}
		}
		stmt.Columns = columns
		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	;

IgnoreLinesOpt:
	/* EMPTY */
		{
		$$ = uint64(0)
		}
	| ignoreKeyword NUM linesKeyword
		{
		$$ = getUint64FromNUM($2)
		}
	;

FileCharsetClauseOpt:
	/* EMPTY */
		{
		$$ = lex.Ident{}
		}
	| CharsetOrCharacterSet CharsetName
		{
		$$ = $2.(lex.Ident)
		}
	;

LocalOpt:
	/* EMPTY */
		{
		$$ = nil
		}
	| localKeyword
		{
		$$ = $1
		}
	;

FieldsOpt:
	/* EMPTY */
		{

		escape := "\\"
		fields := &ast.FieldsClause{}
		fields.Terminated = "\t"
		fields.Escaped = escape[0]
		$$ = fields
		}
	| FieldsOrColumns FieldItemList
		{

		fields := &ast.FieldsClause{}
		fields.Terminated = "\t"
		fields.Escaped = []byte("\\")[0]

		fieldItems := $2.([]*ast.FieldItem)
		for _, item := range fieldItems {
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
		$$ = fields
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

		fieldItem := &ast.FieldItem{}
		fieldItem.Type = ast.Terminated
		fieldItem.Value = $3
		$$ = fieldItem
		}
	| optionallyKeyword enclosedKeyword byKeyword stringLiteralToken
		{

		str := $4
		if str != "\\" && len(str) > 1 {
			yyAppendErr(yylex, ErrWrongFieldTerminators.GenWithStackByArgs())
			return 1
		}
		fieldItem := &ast.FieldItem{}
		fieldItem.Type = ast.Enclosed
		fieldItem.Value = str
		$$ = fieldItem
		}
	| enclosedKeyword byKeyword stringLiteralToken
		{

		str := $3
		if str != "\\" && len(str) > 1 {
			yyAppendErr(yylex, ErrWrongFieldTerminators.GenWithStackByArgs())
			return 1
		}
		fieldItem := &ast.FieldItem{}
		fieldItem.Type = ast.Enclosed
		fieldItem.Value = str
		$$ = fieldItem
		}
	| escapedKeyword byKeyword stringLiteralToken
		{

		str := $3
		if str != "\\" && len(str) > 1 {
			yyAppendErr(yylex, ErrWrongFieldTerminators.GenWithStackByArgs())
			return 1
		}
		fieldItem := &ast.FieldItem{}
		fieldItem.Type = ast.Escaped
		fieldItem.Value = str
		$$ = fieldItem
		}
	;

LinesOpt:
	/* EMPTY */
		{

		lines := &ast.LinesClause{}
		lines.Terminated = "\n"
		$$ = lines
		}
	| linesKeyword StartingOpt LinesTerminatedOpt
		{

		lines := &ast.LinesClause{}
		lines.Starting = $2.(string)
		lines.Terminated = $3.(string)
		$$ = lines
		}
	;

StartingOpt:
	/* EMPTY */
		{
		$$ = ""
		}
	| startingKeyword byKeyword stringLiteralToken
		{
		$$ = $3
		}
	;

LinesTerminatedOpt:
	/* EMPTY */
		{
		$$ = "\n"
		}
	| terminatedKeyword byKeyword stringLiteralToken
		{
		$$ = $3
		}
	;

LoadDataSetSpecOpt:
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

		assignment := &ast.Assignment{}
		assignment.Target = $1.(*ast.ColumnRef)
		assignment.Expr = $3

		assignment.SetSpan(yyVAL.span)
		$$ = assignment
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
	createKeyword roleKeyword IfNotExistsOpt RoleSpecList
		{

		// See https://dev.mysql.com/doc/refman/8.0/en/create-role.html
		stmt := &ast.CreateUserStmt{}
		stmt.IsCreateRole = true
		stmt.IfNotExists = $3.(bool)
		stmt.Specs = $4.([]*ast.UserSpec)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

/* See http://dev.mysql.com/doc/refman/5.7/en/alter-user.html */
AlterUserStmt:
	alterKeyword userKeyword IfExistsOpt UserSpecList
		{

		stmt := &ast.AlterUserStmt{}
		stmt.IfExists = $3.(bool)
		stmt.Specs = $4.([]*ast.UserSpec)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| alterKeyword userKeyword IfExistsOpt userKeyword '(' ')' identifiedKeyword byKeyword AuthString
		{

		auth := &ast.AuthOption{}
		auth.AuthString = $9.(string)
		auth.ByAuthString = true

		stmt := &ast.AlterUserStmt{}
		stmt.IfExists = $3.(bool)
		stmt.CurrentAuth = auth
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

UserSpec:
	Username AuthOptionOpt
		{

		userSpec := &ast.UserSpec{}
		userSpec.User = $1.(*auth.UserIdentity)

		if $2 != nil {
			userSpec.AuthOpt = $2.(*ast.AuthOption)
		}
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

ConnectionOptionsOpt:
		{
		/* EMPTY */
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

		resourceOption := &ast.ResourceOption{}
		resourceOption.Type = ast.MaxQueriesPerHour
		resourceOption.Count = $2.(int64)
		$$ = resourceOption
		}
	| maxUpdatesPerHourKeyword NUM
		{

		resourceOption := &ast.ResourceOption{}
		resourceOption.Type = ast.MaxUpdatesPerHour
		resourceOption.Count = $2.(int64)
		$$ = resourceOption
		}
	| maxConnectionsPerHourKeyword NUM
		{

		resourceOption := &ast.ResourceOption{}
		resourceOption.Type = ast.MaxConnectionsPerHour
		resourceOption.Count = $2.(int64)
		$$ = resourceOption
		}
	| maxUserConnectionsKeyword NUM
		{

		resourceOption := &ast.ResourceOption{}
		resourceOption.Type = ast.MaxUserConnections
		resourceOption.Count = $2.(int64)
		$$ = resourceOption
		}
	;

RequireClauseOpt:
		{
		/* EMPTY */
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
	| RequireListElement andKeyword RequireList
		{
		l := $3.([]*ast.TslOption)
		l = append(l, $1.(*ast.TslOption))
		$$ = l
		}
	;

RequireListElement:
	issuerKeyword stringLiteralToken
		{

		tlsOption := &ast.TslOption{}
		tlsOption.Type = ast.Issuer
		tlsOption.Value = $2
		$$ = tlsOption
		}
	| subjectKeyword stringLiteralToken
		{

		tlsOption := &ast.TslOption{}
		tlsOption.Type = ast.Subject
		tlsOption.Value = $2
		$$ = tlsOption
		}
	| cipherKeyword stringLiteralToken
		{

		tlsOption := &ast.TslOption{}
		tlsOption.Type = ast.Cipher
		tlsOption.Value = $2
		$$ = tlsOption
		}
	;

PasswordOrLockOptionListOpt:
		{
		/* EMPTY */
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

		passwordOrLockOption := &ast.PasswordOrLockOption{}
		passwordOrLockOption.Type = ast.PasswordExpireInterval
		passwordOrLockOption.Count = $3.(int64)
		$$ = passwordOrLockOption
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

AuthOptionOpt:
	/* EMPTY */
		{
		$$ = nil
		}
	| identifiedKeyword byKeyword AuthString
		{

		authOption := &ast.AuthOption{}
		authOption.AuthString = $3.(string)
		authOption.ByAuthString = true
		$$ = authOption
		}
	| identifiedKeyword withKeyword StringName
		{

		authOption := &ast.AuthOption{}
		authOption.AuthPlugin = $3.(string)
		$$ = authOption
		}
	| identifiedKeyword withKeyword StringName byKeyword AuthString
		{

		authOption := &ast.AuthOption{}
		authOption.AuthPlugin = $3.(string)
		authOption.AuthString = $5.(string)
		authOption.ByAuthString = true
		$$ = authOption
		}
	| identifiedKeyword withKeyword StringName asKeyword HashString
		{

		authOption := &ast.AuthOption{}
		authOption.AuthPlugin = $3.(string)
		authOption.HashString = $5.(string)
		authOption.HashStringPresent = true
		$$ = authOption
		}
	| identifiedKeyword byKeyword passwordKeyword HashString
		{

		authOption := &ast.AuthOption{}
		authOption.HashString = $4.(string)
		$$ = authOption
		}
	;

HashString:
	stringLiteralToken
		{
		$$ = $1
		}
	;

// Account Management Statements
// https://dev.mysql.com/doc/refman/5.7/en/account-management-sql.html
CreateUserStmt:
	createKeyword userKeyword IfNotExistsOpt UserSpecList RequireClauseOpt ConnectionOptionsOpt PasswordOrLockOptionListOpt
		{

		// See https://dev.mysql.com/doc/refman/5.7/en/create-user.html
		stmt := &ast.CreateUserStmt{}
		stmt.IsCreateRole = false
		stmt.IfNotExists = $3.(bool)
		stmt.Specs = $4.([]*ast.UserSpec)
		stmt.TslOptions = $5.([]*ast.TslOption)
		stmt.ResourceOptions = $6.([]*ast.ResourceOption)
		stmt.PasswordOrLockOptions = $7.([]*ast.PasswordOrLockOption)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

DropRoleStmt:
	dropKeyword roleKeyword RolenameList
		{

		users := make([]*auth.UserIdentity, 0, 10)
		roleList := $3.([]*auth.RoleIdentity)
		for _, r := range roleList {
			users = append(users, &auth.UserIdentity{Username: r.Username, Hostname: r.Hostname})
		}
		stmt := &ast.DropUserStmt{}
		stmt.IsDropRole = true
		stmt.IfExists = false
		stmt.UserList = users
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| dropKeyword roleKeyword ifKeyword existsKeyword RolenameList
		{

		users := make([]*auth.UserIdentity, 0, 10)
		roleList := $5.([]*auth.RoleIdentity)
		for _, r := range roleList {
			users = append(users, &auth.UserIdentity{Username: r.Username, Hostname: r.Hostname})
		}
		stmt := &ast.DropUserStmt{}
		stmt.IsDropRole = true
		stmt.IfExists = true
		stmt.UserList = users
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

RestrictOrCascadeOpt:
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

TableOrTables:
	tableKeyword
	| tablesKeyword
	;

BinlogStmt:
	binlogKeyword stringLiteralToken
		{

		stmt := &ast.BinlogStmt{}
		stmt.Str = $2
		$$ = stmt

		$$.SetSpan(yyVAL.span)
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
	createKeyword DatabaseKeyword IfNotExistsOpt DBName DatabaseOptionListOpt
		{

		stmt := &ast.CreateDatabaseStmt{}
		stmt.IfNotExists = $3.(bool)
		stmt.Name = syntaxIdent(yylex, $4.(string), yyS[yypt-1].span)
		stmt.Options = $5.([]*ast.DatabaseOption)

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

		stmt := &ast.AlterDatabaseStmt{}
		stmt.Name = syntaxIdent(yylex, $3.(string), yyS[yypt-1].span)
		stmt.AlterDefaultDatabase = false
		stmt.Options = $4.([]*ast.DatabaseOption)

		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	| alterKeyword DatabaseKeyword DatabaseOptionList
		{

		stmt := &ast.AlterDatabaseStmt{}
		stmt.Name = lex.Ident{Span: loc.InvalidSpan()}
		stmt.AlterDefaultDatabase = true
		stmt.Options = $3.([]*ast.DatabaseOption)

		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	;

DropDatabaseStmt:
	dropKeyword DatabaseKeyword IfExistsOpt DBName
		{

		stmt := &ast.DropDatabaseStmt{}
		stmt.IfExists = $3.(bool)
		stmt.Name = syntaxIdent(yylex, $4.(string), yyS[yypt].span)

		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	;

DropIndexStmt:
	dropKeyword indexKeyword IfExistsOpt Identifier onKeyword TableName
		{

		stmt := &ast.DropIndexStmt{}
		stmt.IfExists = $3.(bool)
		stmt.IndexName = syntaxIdent(yylex, $4, yyS[yypt-2].span)
		stmt.Table = $6.(*ast.TableName)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

CreateSequenceStmt:
	createKeyword OrReplaceOpt TablePersistenceOpt sequenceKeyword IfNotExistsOpt TableName SequenceOptionListOpt
		{

		stmt := &ast.CreateSequenceStmt{}
		stmt.OrReplace = $2.(bool)
		stmt.Temporary = $3.(bool)
		stmt.IfNotExists = $5.(bool)
		stmt.Name = $6.(*ast.TableName)
		stmt.Options = $7.([]*ast.SequenceOption)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

DropSequenceStmt:
	dropKeyword sequenceKeyword IfExistsOpt TableNameList
		{

		stmt := &ast.DropSequenceStmt{}
		stmt.IfExists = $3.(bool)
		stmt.Names = $4.([]*ast.TableName)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

SequenceOptionListOpt:
		{
		/* EMPTY */
		$$ = []*ast.SequenceOption{}
		}
	| SequenceOptionListOpt SequenceOption
		{
		$$ = append($1.([]*ast.SequenceOption), $2.(*ast.SequenceOption))
		}
	;

SequenceOption:
	asKeyword IntegerType NumericTypeOptionListOpt
		{

		tp := newSyntaxType($2.(byte))
		for _, opt := range $3.([]*ast.TypeOpt) {
			if opt.IsUnsigned {
				tp.Unsigned = true
			}
			if opt.IsZerofill {
				tp.Zerofill = true
			}
		}
		tp.SetSpan(yyVAL.span)
		option := &ast.SequenceOption{}
		option.Tp = ast.SequenceOptionAs
		option.Type = tp
		$$ = option

		$$.(*ast.SequenceOption).SetSpan(yyVAL.span)
		}
	| incrementKeyword byKeyword SequenceSignedInt
		{
		option := makeSequenceOption(ast.SequenceOptionIncrement, $3)
		option.SetSpan(yyVAL.span)
		$$ = option
		}
	| incrementKeyword EqOpt SequenceSignedInt
		{
		option := makeSequenceOption(ast.SequenceOptionIncrement, $3)
		option.SetSpan(yyVAL.span)
		$$ = option
		}
	| minvalueKeyword EqOpt SequenceBoundValue
		{
		option := makeSequenceOption(ast.SequenceOptionMinValue, $3)
		option.SetSpan(yyVAL.span)
		$$ = option
		}
	| noKeyword minvalueKeyword
		{

		option := &ast.SequenceOption{}
		option.Tp = ast.SequenceOptionNoMinValue
		$$ = option

		$$.(*ast.SequenceOption).SetSpan(yyVAL.span)
		}
	| nominvalueKeyword
		{

		option := &ast.SequenceOption{}
		option.Tp = ast.SequenceOptionNoMinValue
		$$ = option

		$$.(*ast.SequenceOption).SetSpan(yyVAL.span)
		}
	| maxvalueKeyword EqOpt SequenceBoundValue
		{
		option := makeSequenceOption(ast.SequenceOptionMaxValue, $3)
		option.SetSpan(yyVAL.span)
		$$ = option
		}
	| noKeyword maxvalueKeyword
		{

		option := &ast.SequenceOption{}
		option.Tp = ast.SequenceOptionNoMaxValue
		$$ = option

		$$.(*ast.SequenceOption).SetSpan(yyVAL.span)
		}
	| nomaxvalueKeyword
		{

		option := &ast.SequenceOption{}
		option.Tp = ast.SequenceOptionNoMaxValue
		$$ = option

		$$.(*ast.SequenceOption).SetSpan(yyVAL.span)
		}
	| startKeyword withKeyword SequenceStartValue
		{
		option := makeSequenceOption(ast.SequenceOptionStart, $3)
		option.SetSpan(yyVAL.span)
		$$ = option
		}
	| startKeyword EqOpt SequenceStartValue
		{
		option := makeSequenceOption(ast.SequenceOptionStart, $3)
		option.SetSpan(yyVAL.span)
		$$ = option
		}
	| cacheKeyword EqOpt SequenceSignedInt
		{
		option := makeSequenceOption(ast.SequenceOptionCache, $3)
		option.SetSpan(yyVAL.span)
		$$ = option
		}
	| nocacheKeyword
		{

		option := &ast.SequenceOption{}
		option.Tp = ast.SequenceOptionNoCache
		$$ = option

		$$.(*ast.SequenceOption).SetSpan(yyVAL.span)
		}
	| cycleKeyword
		{

		option := &ast.SequenceOption{}
		option.Tp = ast.SequenceOptionCycle
		$$ = option

		$$.(*ast.SequenceOption).SetSpan(yyVAL.span)
		}
	| noKeyword cycleKeyword
		{

		option := &ast.SequenceOption{}
		option.Tp = ast.SequenceOptionNoCycle
		$$ = option

		$$.(*ast.SequenceOption).SetSpan(yyVAL.span)
		}
	| nocycleKeyword
		{

		option := &ast.SequenceOption{}
		option.Tp = ast.SequenceOptionNoCycle
		$$ = option

		$$.(*ast.SequenceOption).SetSpan(yyVAL.span)
		}
	;

SequenceSignedInt:
	integerLiteralToken
		{
		value, err := sequenceSignedInt(yylex, $1, false, yyS[yypt].span)
		if err != nil {
			yyAppendErr(yylex, yyErrorf(yylex, "%v", err))
			return 1
		}
		$$ = value
		}
	| '+' integerLiteralToken
		{
		value, err := sequenceSignedInt(yylex, $2, false, loc.Span{Start: yyS[yypt-1].span.Start, End: yyS[yypt].span.End})
		if err != nil {
			yyAppendErr(yylex, yyErrorf(yylex, "%v", err))
			return 1
		}
		$$ = value
		}
	| '-' integerLiteralToken
		{
		value, err := sequenceSignedInt(yylex, $2, true, loc.Span{Start: yyS[yypt-1].span.Start, End: yyS[yypt].span.End})
		if err != nil {
			yyAppendErr(yylex, yyErrorf(yylex, "%v", err))
			return 1
		}
		$$ = value
		}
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
		{
		value, err := sequenceSignedInt(yylex, $2, true, loc.Span{Start: yyS[yypt-1].span.Start, End: yyS[yypt].span.End})
		if err != nil {
			yyAppendErr(yylex, yyErrorf(yylex, "%v", err))
			return 1
		}
		$$ = value
		}
	;

SequenceBoundValue:
	NumLiteral
		{
		$$ = $1.(ast.ExprNode)
		}
	| '+' NumLiteral
		{

		expr := &ast.UnaryOperationExpr{}
		expr.BaseUnaryExpr.Op = pkast.Operator(opcode.Plus)
		expr.BaseUnaryExpr.Expr = $2.(ast.ExprNode)
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| '-' NumLiteral
		{

		expr := &ast.UnaryOperationExpr{}
		expr.BaseUnaryExpr.Op = pkast.Operator(opcode.Minus)
		expr.BaseUnaryExpr.Expr = $2.(ast.ExprNode)
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	;

UndoOpt:
	/* EMPTY */
		{
		$$ = false
		}
	| undoKeyword
		{
		$$ = true
		}
	;

// Queries
SelectStmt:
	SelectStmtWithoutFrom OrderByClauseOpt SelectLimitOpt SelectLockOpt SelectIntoOpt
		{
		stmt := $1.(*ast.SelectStmt)
		if $4 != nil {
			lock := $4.(*ast.SelectLockInfo)
			stmt.LockTp = lock.Type
			stmt.LockedTables = lock.Tables
			stmt.LockWaitPolicy = lock.WaitPolicy
		}
		lastField := stmt.Fields.Items[len(stmt.Fields.Items)-1]
		if _, wildcard := lastField.Expr.(*ast.WildcardExpr); !wildcard && !lastField.Alias.Present() {
			src := yyGetParser(yylex).src
			var lastEnd int
			if $2 != nil {
				lastEnd = yyS[yypt-3].offset - 1
			} else if $3 != nil {
				lastEnd = yyS[yypt-2].offset - 1
			} else if $4 != nil {
				lastEnd = yyS[yypt-1].offset - 1
			} else if $5 != nil {
				lastEnd = yyS[yypt].offset - 1
			} else {
				lastEnd = len(src)
				if src[lastEnd-1] == ';' {
					lastEnd--
				}
			}
			lastField.SetText(src[int(lastField.Span().Start):lastEnd])
		}
		if $2 != nil {
			stmt.OrderBy = $2.(*ast.OrderByClause)
		}
		if $3 != nil {
			stmt.Limit = $3.(*ast.Limit)
		}
		if err := setSelectInto(stmt, $5); err != nil {
			yyAppendErr(yylex, err)
			return 1
		}
		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	| SelectStmtWithoutFrom OrderByClauseOpt SelectLimitOpt SelectIntoClause SelectLockOpt
		{
		stmt := $1.(*ast.SelectStmt)
		if $4 != nil {
			if err := setSelectInto(stmt, $4); err != nil {
				yyAppendErr(yylex, err)
				return 1
			}
		}
		if $5 != nil {
			lock := $5.(*ast.SelectLockInfo)
			stmt.LockTp = lock.Type
			stmt.LockedTables = lock.Tables
			stmt.LockWaitPolicy = lock.WaitPolicy
		}
		lastField := stmt.Fields.Items[len(stmt.Fields.Items)-1]
		if _, wildcard := lastField.Expr.(*ast.WildcardExpr); !wildcard && !lastField.Alias.Present() {
			src := yyGetParser(yylex).src
			var lastEnd int
			if $2 != nil {
				lastEnd = yyS[yypt-3].offset - 1
			} else if $3 != nil {
				lastEnd = yyS[yypt-2].offset - 1
			} else if $4 != nil {
				lastEnd = yyS[yypt-1].offset - 1
			} else {
				lastEnd = yyS[yypt].offset - 1
			}
			lastField.SetText(src[int(lastField.Span().Start):lastEnd])
		}
		if $2 != nil {
			stmt.OrderBy = $2.(*ast.OrderByClause)
		}
		if $3 != nil {
			stmt.Limit = $3.(*ast.Limit)
		}
		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	| SelectStmtFromDualTable OrderByClauseOpt SelectLimitOpt SelectLockOpt SelectIntoOpt
		{
		stmt := $1.(*ast.SelectStmt)
		if $2 != nil {
			stmt.OrderBy = $2.(*ast.OrderByClause)
		}
		if $3 != nil {
			stmt.Limit = $3.(*ast.Limit)
		}
		if $4 != nil {
			lock := $4.(*ast.SelectLockInfo)
			stmt.LockTp = lock.Type
			stmt.LockedTables = lock.Tables
			stmt.LockWaitPolicy = lock.WaitPolicy
		}
		if err := setSelectInto(stmt, $5); err != nil {
			yyAppendErr(yylex, err)
			return 1
		}
		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	| SelectStmtFromDualTable OrderByClauseOpt SelectLimitOpt SelectIntoClause SelectLockOpt
		{
		stmt := $1.(*ast.SelectStmt)
		if $2 != nil {
			stmt.OrderBy = $2.(*ast.OrderByClause)
		}
		if $3 != nil {
			stmt.Limit = $3.(*ast.Limit)
		}
		if err := setSelectInto(stmt, $4); err != nil {
			yyAppendErr(yylex, err)
			return 1
		}
		if $5 != nil {
			lock := $5.(*ast.SelectLockInfo)
			stmt.LockTp = lock.Type
			stmt.LockedTables = lock.Tables
			stmt.LockWaitPolicy = lock.WaitPolicy
		}
		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	| SelectStmtFromTable OrderByClauseOpt SelectLimitOpt SelectLockOpt SelectIntoOpt
		{
		stmt := $1.(*ast.SelectStmt)
		if $4 != nil {
			lock := $4.(*ast.SelectLockInfo)
			stmt.LockTp = lock.Type
			stmt.LockedTables = lock.Tables
			stmt.LockWaitPolicy = lock.WaitPolicy
		}
		if $2 != nil {
			stmt.OrderBy = $2.(*ast.OrderByClause)
		}
		if $3 != nil {
			stmt.Limit = $3.(*ast.Limit)
		}
		if err := setSelectInto(stmt, $5); err != nil {
			yyAppendErr(yylex, err)
			return 1
		}
		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	| SelectStmtFromTable OrderByClauseOpt SelectLimitOpt SelectIntoClause SelectLockOpt
		{
		stmt := $1.(*ast.SelectStmt)
		if $4 != nil {
			if err := setSelectInto(stmt, $4); err != nil {
				yyAppendErr(yylex, err)
				return 1
			}
		}
		if $5 != nil {
			lock := $5.(*ast.SelectLockInfo)
			stmt.LockTp = lock.Type
			stmt.LockedTables = lock.Tables
			stmt.LockWaitPolicy = lock.WaitPolicy
		}
		if $2 != nil {
			stmt.OrderBy = $2.(*ast.OrderByClause)
		}
		if $3 != nil {
			stmt.Limit = $3.(*ast.Limit)
		}
		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	;

SelectStmtWithoutFrom:
	SelectStmtBasic WhereClauseOpt GroupByClauseOpt HavingClauseOpt WindowClauseOpt
		{
		stmt := $1.(*ast.SelectStmt)
		if $2 != nil {
			stmt.Where = $2.(ast.ExprNode)
		}
		if $3 != nil {
			stmt.GroupBy = $3.(*ast.GroupByClause)
		}
		if $4 != nil {
			stmt.Having = $4.(ast.ExprNode)
		}
		if $5 != nil {
			stmt.WindowSpecs = $5.([]pkast.WindowSpecNode)
		}
		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	;

ProcedureAnalyseClause:
	procedureKeyword analyseKeyword '(' ExpressionListOpt ')'
		{

		procedureAnalyseClause := &ast.ProcedureAnalyseClause{}
		procedureAnalyseClause.Args = $4
		$$ = procedureAnalyseClause

		$$.(*ast.ProcedureAnalyseClause).SetSpan(yyVAL.span)
		}
	;

FromDual:
	fromKeyword dualKeyword
	;

WithClause:
	withKeyword WithList
		{

		withClause := &ast.WithClause{}
		withClause.BaseWithClause.CTEs = $2.([]ast.CTENode)

		withClause.SetSpan(yyVAL.span)
		$$ = withClause
		}
	| withKeyword recursiveKeyword WithList WithCycleOpt
		{

		withClause := &ast.WithClause{}
		withClause.BaseWithClause.IsRecursive = true
		withClause.BaseWithClause.CTEs = $3.([]ast.CTENode)
		withClause.CycleColumns = $4.([]lex.Ident)

		withClause.SetSpan(yyVAL.span)
		$$ = withClause
		}
	;

WithCycleOpt:
		{
		/* EMPTY */
		$$ = []lex.Ident{}
		}
	| cycleKeyword ColumnList restrictKeyword
		{
		$$ = $2.([]lex.Ident)
		}
	;

WithList:
	WithClauseItem
		{
		$$ = []ast.CTENode{$1.(ast.CTENode)}
		}
	| WithList ',' WithClauseItem
		{
		$$ = append($1.([]ast.CTENode), $3.(ast.CTENode))
		}
	;

WithClauseItem:
	Identifier ParenthesizedColumnListOpt asKeyword CTEBody
		{

		cte := &ast.CommonTableExpression{}
		cte.BaseCommonTableExpression.Name = syntaxIdent(yylex, $1, yyS[yypt-3].span)
		cte.BaseCommonTableExpression.Columns = $2.([]lex.Ident)
		cte.BaseCommonTableExpression.Query = $4.(ast.StmtNode)

		cte.SetSpan(yyVAL.span)
		$$ = cte
		}
	;

CTEBody:
	'(' SelectStmt ')'
		{
		$$ = $2.(*ast.SelectStmt)
		}
	| '(' SetOprStmt ')'
		{
		$$ = $2.(*ast.SetOprStmt)
		}
	| '(' ValuesSetOprStmt ')'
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

ParenthesizedColumnListOpt:
		{
		/* EMPTY */
		$$ = []lex.Ident{}
		}
	| '(' ColumnList ')'
		{
		$$ = $2.([]lex.Ident)
		}
	;

SelectStmtBasic:
	selectKeyword SelectStmtOptions SelectStmtFieldList SelectIntoOpt
		{

		options := $2.(*selectOptionState)
		stmt := &ast.SelectStmt{}
		stmt.BaseSelectStmt.Distinct = options.distinct
		stmt.BaseSelectStmt.Fields = $3.(*ast.FieldList)
		stmt.SelectStmtOpts = options.options

		if into, ok := $4.(*ast.SelectIntoStatement); ok && into != nil {
			into.BeforeFrom = true
		}
		if err := setSelectInto(stmt, $4); err != nil {
			yyAppendErr(yylex, err)
			return 1
		}
		$$ = stmt
		}
	;

SelectStmtFromDualTable:
	SelectStmtBasic FromDual WhereClauseOpt GroupByClauseOpt HavingClauseOpt WindowClauseOpt
		{
		stmt := $1.(*ast.SelectStmt)
		lastField := stmt.Fields.Items[len(stmt.Fields.Items)-1]
		if _, wildcard := lastField.Expr.(*ast.WildcardExpr); !wildcard && !lastField.Alias.Present() {
			lastEnd := yyS[yypt-4].offset - 1
			lastField.SetText(yyGetParser(yylex).src[int(lastField.Span().Start):lastEnd])
		}
		if $3 != nil {
			stmt.Where = $3.(ast.ExprNode)
		}
		if $4 != nil {
			stmt.GroupBy = $4.(*ast.GroupByClause)
		}
		if $5 != nil {
			stmt.Having = $5.(ast.ExprNode)
		}
		if $6 != nil {
			stmt.WindowSpecs = $6.([]pkast.WindowSpecNode)
		}
		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	;

SelectStmtFromTable:
	SelectStmtBasic fromKeyword TableRefsClause WhereClauseOpt GroupByClauseOpt HavingClauseOpt WindowClauseOpt
		{
		stmt := $1.(*ast.SelectStmt)
		stmt.From = $3.(*ast.TableRefsClause)
		lastField := stmt.Fields.Items[len(stmt.Fields.Items)-1]
		if _, wildcard := lastField.Expr.(*ast.WildcardExpr); !wildcard && !lastField.Alias.Present() {
			lastEnd := yyGetParser(yylex).endOffset(&yyS[yypt-5])
			lastField.SetText(yyGetParser(yylex).src[int(lastField.Span().Start):lastEnd])
		}
		if $4 != nil {
			stmt.Where = $4.(ast.ExprNode)
		}
		if $5 != nil {
			stmt.GroupBy = $5.(*ast.GroupByClause)
		}
		if $6 != nil {
			stmt.Having = $6.(ast.ExprNode)
		}
		if $7 != nil {
			stmt.WindowSpecs = $7.([]pkast.WindowSpecNode)
		}
		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	;

FieldList:
	Field
		{
		$$ = []*ast.SelectItem{$1}
		}
	| FieldList ',' Field
		{
		fl := $1
		last := fl[len(fl)-1]
		if _, wildcard := last.Expr.(*ast.WildcardExpr); !wildcard && !last.Alias.Present() {
			lastEnd := yyGetParser(yylex).endOffset(&yyS[yypt-1])
			last.SetText(yyGetParser(yylex).src[int(last.Span().Start):lastEnd])
		}
		$$ = append(fl, $3)
		}
	;

Field:
	'*'
		{

		var qualifier ast.QualifiedName = syntaxName()
		var wildcardSpan loc.Span = yyVAL.span

		wildcard := &ast.WildcardExpr{}
		wildcard.Qualifier = qualifier

		wildcard.SetSpan(wildcardSpan)
		var expr ast.ExprNode = (*ast.WildcardExpr)(wildcard)

		var alias lex.Ident = lex.Ident{Span: loc.InvalidSpan()}
		var itemSpan loc.Span = yyVAL.span

		selectItem := &ast.SelectItem{}
		selectItem.Expr = expr
		selectItem.Alias = alias

		selectItem.SetSpan(itemSpan)
		$$ = (*ast.SelectItem)(selectItem)
		}
	| Identifier '.' '*'
		{

		name := syntaxName(syntaxIdent(yylex, $1, yyS[yypt-2].span))
		var qualifier ast.QualifiedName = name
		var wildcardSpan loc.Span = yyVAL.span

		wildcard := &ast.WildcardExpr{}
		wildcard.Qualifier = qualifier

		wildcard.SetSpan(wildcardSpan)
		var expr ast.ExprNode = (*ast.WildcardExpr)(wildcard)

		var alias lex.Ident = lex.Ident{Span: loc.InvalidSpan()}
		var itemSpan loc.Span = yyVAL.span

		selectItem := &ast.SelectItem{}
		selectItem.Expr = expr
		selectItem.Alias = alias

		selectItem.SetSpan(itemSpan)
		$$ = (*ast.SelectItem)(selectItem)
		}
	| Identifier '.' Identifier '.' '*'
		{

		name := syntaxName(
			syntaxIdent(yylex, $1, yyS[yypt-4].span),
			syntaxIdent(yylex, $3, yyS[yypt-2].span),
		)
		var qualifier ast.QualifiedName = name
		var wildcardSpan loc.Span = yyVAL.span

		wildcard := &ast.WildcardExpr{}
		wildcard.Qualifier = qualifier

		wildcard.SetSpan(wildcardSpan)
		var expr ast.ExprNode = (*ast.WildcardExpr)(wildcard)

		var alias lex.Ident = lex.Ident{Span: loc.InvalidSpan()}
		var itemSpan loc.Span = yyVAL.span

		selectItem := &ast.SelectItem{}
		selectItem.Expr = expr
		selectItem.Alias = alias

		selectItem.SetSpan(itemSpan)
		$$ = (*ast.SelectItem)(selectItem)
		}
	| Expression FieldAsNameOpt
		{

		// Build lexical data here rather than boxing aliases in the semantic union.
		var expr ast.ExprNode = $1
		var alias lex.Ident = syntaxIdent(yylex, $2, yyS[yypt].span)
		var resultSpan loc.Span = yyVAL.span

		selectItem := &ast.SelectItem{}
		selectItem.Expr = expr
		selectItem.Alias = alias

		selectItem.SetSpan(resultSpan)
		$$ = (*ast.SelectItem)(selectItem)
		}
	;

FieldAsNameOpt:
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

TableRefsClause:
	TableRefs
		{

		fromClause := &ast.TableRefsClause{}
		fromClause.BaseFromClause.Table = $1.(*ast.JoinExpr)

		fromClause.SetSpan(yyVAL.span)
		$$ = fromClause
		}
	;

TableRefs:
	EscapedTableRef
		{

		if join, ok := $1.(*ast.JoinExpr); ok {
			$$ = join
		} else {
			var resultSpan loc.Span = yyVAL.span
			expr := pkast.BaseJoinExpr{}
			expr.Left = $1.(ast.ResultSetNode)
			var base pkast.BaseJoinExpr = expr

			join := &ast.JoinExpr{}
			join.BaseJoinExpr = base

			join.SetSpan(resultSpan)
			$$ = (*ast.JoinExpr)(join)

		}
		}
	| TableRefs ',' EscapedTableRef
		{

		var resultSpan loc.Span = yyVAL.span
		expr := pkast.BaseJoinExpr{}
		expr.Left = $1.(ast.ResultSetNode)
		expr.Right = $3.(ast.ResultSetNode)
		expr.Type = pkast.JoinTypeInner
		var base pkast.BaseJoinExpr = expr

		join := &ast.JoinExpr{}
		join.BaseJoinExpr = base

		join.SetSpan(resultSpan)
		$$ = (*ast.JoinExpr)(join)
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
	TableName PartitionNameListOpt TableAsNameOpt IndexHintListOpt
		{
		tn := $1.(*ast.TableName)
		tn.PartitionNames = $2.([]lex.Ident)
		if len(tn.PartitionNames) > 0 {
			tn.SetSpan(loc.Cover(tn.Span(), yyS[yypt-2].span))
		}
		tableSource := $3.(*ast.TableSource)
		tableSource.Source = tn
		tableSource.IndexHints = $4.([]*ast.IndexHint)
		tableSource.SetSpan(yyVAL.span)
		$$ = tableSource
		}
	| SubSelect TableAsName ParenthesizedColumnListOpt
		{
		tableSource := $2.(*ast.TableSource)
		tableSource.Source, tableSource.Columns = $1.(*ast.SubqueryExpr).Query, $3.([]lex.Ident)
		tableSource.SetSpan(yyVAL.span)
		$$ = tableSource
		}
	| '(' ValuesStmt ')' TableAsName ParenthesizedColumnListOpt
		{
		tableSource := $4.(*ast.TableSource)
		tableSource.Source, tableSource.Columns = $2.(*ast.ValuesStmt), $5.([]lex.Ident)
		tableSource.SetSpan(yyVAL.span)
		$$ = tableSource
		}
	| '(' TableRefs ')'
		{
		parser := yyGetParser(yylex)
		if parser.joinGroups == nil {
			parser.joinGroups = make(map[*ast.JoinExpr]bool)
		}
		join := $2.(*ast.JoinExpr)
		parser.joinGroups[join] = true
		join.SetSpan(yyVAL.span)
		$$ = join
		}
	/* https://dev.mysql.com/doc/refman/8.0/en/lateral-derived-tables.html */
	| lateralKeyword '(' SelectStmt ')' TableAsName
		{
		selectStmt := $3.(*ast.SelectStmt)
		endOffset := yyGetParser(yylex).endOffset(&yyS[yypt-1])
		yyGetParser(yylex).setLastSelectFieldText(selectStmt, endOffset)
		tableSource := $5.(*ast.TableSource)
		tableSource.Source, tableSource.Lateral = selectStmt, true
		tableSource.SetSpan(yyVAL.span)
		$$ = tableSource
		}
	/* https://dev.mysql.com/doc/refman/8.0/en/lateral-derived-tables.html */
	| lateralKeyword '(' SetOprStmt ')' TableAsName
		{
		tableSource := $5.(*ast.TableSource)
		tableSource.Source, tableSource.Lateral = $3.(*ast.SetOprStmt), true
		tableSource.SetSpan(yyVAL.span)
		$$ = tableSource
		}
	/* https://dev.mysql.com/doc/refman/8.0/en/json-table-functions.html */
	| JSONTableExpr TableAsName
		{
		tableSource := $2.(*ast.TableSource)
		tableSource.Source = $1.(*ast.JSONTable)
		tableSource.SetSpan(yyVAL.span)
		$$ = tableSource
		}
	;

JoinTable:
	TableRef InnerJoinOperator TableRef %prec conditionlessJoinPrecedence /* Use %prec to evaluate production TableRef before cross join */
		{
		j := yyGetParser(yylex).addCrossJoin($1.(ast.ResultSetNode), $3.(ast.ResultSetNode))
		j.SetSpan(yyVAL.span)
		$$ = j
		}
	| TableRef InnerJoinOperator TableRef onKeyword Expression
		{

		var resultSpan loc.Span = yyVAL.span
		expr := pkast.BaseJoinExpr{}
		expr.Left = $1.(ast.ResultSetNode)
		expr.Right = $3.(ast.ResultSetNode)
		expr.Type = pkast.JoinTypeInner
		expr.On = $5
		var base pkast.BaseJoinExpr = expr

		join := &ast.JoinExpr{}
		join.BaseJoinExpr = base

		join.SetSpan(resultSpan)
		$$ = (*ast.JoinExpr)(join)
		}
	| TableRef InnerJoinOperator TableRef usingKeyword '(' ColumnNameList ')'
		{

		var resultSpan loc.Span = yyVAL.span
		expr := pkast.BaseJoinExpr{}
		expr.Left = $1.(ast.ResultSetNode)
		expr.Right = $3.(ast.ResultSetNode)
		expr.Type = pkast.JoinTypeInner
		expr.Using = $6.([]ast.QualifiedName)
		var base pkast.BaseJoinExpr = expr

		join := &ast.JoinExpr{}
		join.BaseJoinExpr = base

		join.SetSpan(resultSpan)
		$$ = (*ast.JoinExpr)(join)
		}
	| TableRef JoinType OuterOpt joinKeyword TableRef onKeyword Expression
		{

		var resultSpan loc.Span = yyVAL.span
		expr := pkast.BaseJoinExpr{}
		expr.Left = $1.(ast.ResultSetNode)
		expr.Right = $5.(ast.ResultSetNode)
		expr.Type = $2.(pkast.JoinType)
		expr.On = $7
		var base pkast.BaseJoinExpr = expr

		join := &ast.JoinExpr{}
		join.BaseJoinExpr = base

		join.SetSpan(resultSpan)
		$$ = (*ast.JoinExpr)(join)
		}
	| TableRef JoinType OuterOpt joinKeyword TableRef usingKeyword '(' ColumnNameList ')'
		{

		var resultSpan loc.Span = yyVAL.span
		expr := pkast.BaseJoinExpr{}
		expr.Left = $1.(ast.ResultSetNode)
		expr.Right = $5.(ast.ResultSetNode)
		expr.Type = $2.(pkast.JoinType)
		expr.Using = $8.([]ast.QualifiedName)
		var base pkast.BaseJoinExpr = expr

		join := &ast.JoinExpr{}
		join.BaseJoinExpr = base

		join.SetSpan(resultSpan)
		$$ = (*ast.JoinExpr)(join)
		}
	| TableRef naturalKeyword joinKeyword TableRef
		{

		var resultSpan loc.Span = yyVAL.span
		expr := pkast.BaseJoinExpr{}
		expr.Left = $1.(ast.ResultSetNode)
		expr.Right = $4.(ast.ResultSetNode)
		expr.Type = pkast.JoinTypeInner
		expr.Natural = true
		var base pkast.BaseJoinExpr = expr

		join := &ast.JoinExpr{}
		join.BaseJoinExpr = base

		join.SetSpan(resultSpan)
		$$ = (*ast.JoinExpr)(join)
		}
	| TableRef naturalKeyword innerKeyword joinKeyword TableRef
		{

		var resultSpan loc.Span = yyVAL.span
		expr := pkast.BaseJoinExpr{}
		expr.Left = $1.(ast.ResultSetNode)
		expr.Right = $5.(ast.ResultSetNode)
		expr.Type = pkast.JoinTypeInner
		expr.Natural = true
		var base pkast.BaseJoinExpr = expr

		join := &ast.JoinExpr{}
		join.BaseJoinExpr = base

		join.SetSpan(resultSpan)
		$$ = (*ast.JoinExpr)(join)
		}
	| TableRef naturalKeyword JoinType OuterOpt joinKeyword TableRef
		{

		var resultSpan loc.Span = yyVAL.span
		expr := pkast.BaseJoinExpr{}
		expr.Left = $1.(ast.ResultSetNode)
		expr.Right = $6.(ast.ResultSetNode)
		expr.Type = $3.(pkast.JoinType)
		expr.Natural = true
		var base pkast.BaseJoinExpr = expr

		join := &ast.JoinExpr{}
		join.BaseJoinExpr = base

		join.SetSpan(resultSpan)
		$$ = (*ast.JoinExpr)(join)
		}
	| TableRef straightJoinKeyword TableRef
		{

		var resultSpan loc.Span = yyVAL.span
		expr := pkast.BaseJoinExpr{}
		expr.Left = $1.(ast.ResultSetNode)
		expr.Right = $3.(ast.ResultSetNode)
		expr.Type = pkast.JoinTypeInner
		var base pkast.BaseJoinExpr = expr

		joinExpr := &ast.JoinExpr{}
		joinExpr.BaseJoinExpr = base

		joinExpr.SetSpan(resultSpan)
		join := (*ast.JoinExpr)(joinExpr)

		join.StraightJoin = true
		$$ = join
		}
	| TableRef straightJoinKeyword TableRef onKeyword Expression
		{

		var resultSpan loc.Span = yyVAL.span
		expr := pkast.BaseJoinExpr{}
		expr.Left = $1.(ast.ResultSetNode)
		expr.Right = $3.(ast.ResultSetNode)
		expr.Type = pkast.JoinTypeInner
		expr.On = $5
		var base pkast.BaseJoinExpr = expr

		joinExpr := &ast.JoinExpr{}
		joinExpr.BaseJoinExpr = base

		joinExpr.SetSpan(resultSpan)
		join := (*ast.JoinExpr)(joinExpr)

		join.StraightJoin = true
		$$ = join
		}
	| TableRef straightJoinKeyword TableRef usingKeyword '(' ColumnNameList ')'
		{

		var resultSpan loc.Span = yyVAL.span
		expr := pkast.BaseJoinExpr{}
		expr.Left = $1.(ast.ResultSetNode)
		expr.Right = $3.(ast.ResultSetNode)
		expr.Type = pkast.JoinTypeInner
		expr.Using = $6.([]ast.QualifiedName)
		var base pkast.BaseJoinExpr = expr

		joinExpr := &ast.JoinExpr{}
		joinExpr.BaseJoinExpr = base

		joinExpr.SetSpan(resultSpan)
		join := (*ast.JoinExpr)(joinExpr)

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

OuterOpt:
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

TableName:
	Identifier
		{

		var name ast.QualifiedName = syntaxName(syntaxIdent(yylex, $1, yyS[yypt].span))

		tableName := &ast.TableName{}
		tableName.BaseTableRef.Name = name

		tableName.SetSpan(name.Span)
		$$ = (*ast.TableName)(tableName)
		}
	| FunctionNameIdentifier
		{

		var name ast.QualifiedName = syntaxName(syntaxIdent(yylex, $1, yyS[yypt].span))

		tableName := &ast.TableName{}
		tableName.BaseTableRef.Name = name

		tableName.SetSpan(name.Span)
		$$ = (*ast.TableName)(tableName)
		}
	| Identifier '.' Identifier
		{

		var name ast.QualifiedName = syntaxName(syntaxIdent(yylex, $1, yyS[yypt-2].span), syntaxIdent(yylex, $3, yyS[yypt].span))

		tableName := &ast.TableName{}
		tableName.BaseTableRef.Name = name

		tableName.SetSpan(name.Span)
		$$ = (*ast.TableName)(tableName)
		}
	| Identifier '.' '*'
		{

		var name ast.QualifiedName = syntaxName(syntaxIdent(yylex, $1, yyS[yypt-2].span))

		tableName := &ast.TableName{}
		tableName.BaseTableRef.Name = name

		tableName.SetSpan(name.Span)
		$$ = (*ast.TableName)(tableName)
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

		var name ast.QualifiedName = syntaxName(syntaxIdent(yylex, $1, yyS[yypt].span))

		tableName := &ast.TableName{}
		tableName.BaseTableRef.Name = name

		tableName.SetSpan(name.Span)
		$$ = (*ast.TableName)(tableName)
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

ValuesStmt:
	ValuesStmtKeyword ValuesRowList
		{

		stmt := &ast.ValuesStmt{}
		stmt.BaseValuesStmt.Rows = $2.([]pkast.RowNode)
		stmt.ValuesKeywordOffset = $1.(int)

		stmt.SetSpan(yyVAL.span)
		$$ = stmt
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

		stmt := &ast.TableStmt{}
		stmt.BaseTableStmt.Table = $2.(*ast.TableName)

		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	;

ValuesRowList:
	ValuesRow
		{
		$$ = []pkast.RowNode{$1.(*ast.RowExpr)}
		}
	| ValuesRowList ',' ValuesRow
		{
		rows := $1.([]pkast.RowNode)
		next := $3.(*ast.RowExpr)
		if rows[0].(*ast.RowExpr).OmitRowKeyword != next.OmitRowKeyword {
			yyAppendErr(yylex, yyErrorf(yylex, "VALUES cannot mix ROW and parenthesized row forms"))
			return 1
		}
		$$ = append(rows, next)
		}
	;

ValuesRow:
	rowKeyword '(' ExpressionList ')'
		{

		expr := &ast.RowExpr{}
		expr.BaseRowExpr.Items = $3

		expr.SetSpan(yyVAL.span)
		$$ = expr
		}
	| '(' ExpressionList ')'
		{

		expr := &ast.RowExpr{}
		expr.BaseRowExpr.Items = $2
		expr.OmitRowKeyword = true

		expr.SetSpan(yyVAL.span)
		$$ = expr
		}
	;

QuickOpt:
	%prec emptyPrecedence
		{
		$$ = false
		}
	| quickKeyword
		{
		$$ = true
		}
	;

TableAsNameOpt:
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

IndexHintScopeOpt:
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
	IndexHintType IndexHintScopeOpt '(' IndexNameListOpt ')'
		{

		hint := &ast.IndexHint{}
		hint.IndexNames = $4.([]lex.Ident)
		hint.Span = yyVAL.span
		hint.HintType = $1.(ast.IndexHintType)
		hint.HintScope = $2.(ast.IndexHintScope)
		$$ = hint
		}
	;

IndexNameListOpt:
	/* EMPTY */
		{
		var nameList []lex.Ident
		$$ = nameList
		}
	| Identifier
		{
		$$ = []lex.Ident{syntaxIdent(yylex, $1, yyS[yypt].span)}
		}
	| IndexNameListOpt ',' Identifier
		{
		$$ = append($1.([]lex.Ident), syntaxIdent(yylex, $3, yyS[yypt].span))
		}
	| primaryKeyword
		{
		$$ = []lex.Ident{syntaxIdent(yylex, $1, yyS[yypt].span)}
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

IndexHintListOpt:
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

WhereClauseOpt:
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
	whereKeyword Expression
		{
		$$ = $2
		}
	;

GroupByClause:
	groupKeyword byKeyword ByList GroupByWithOpt
		{
		gc := syntaxGroupBy($3.([]*syntaxByItem), yyVAL.span)
		switch $4.(int) {
		case 1:
			gc.WithRollup = true
		case 2:
			gc.WithCube = true
		case 3:
			gc.CheckOption = model.CheckOptionCascaded
			gc.HasCheckOption = true
		case 4:
			gc.CheckOption = model.CheckOptionLocal
			gc.HasCheckOption = true
		}
		$$ = gc
		}
	;

GroupByWithOpt:
	/* EMPTY */ %prec emptyPrecedence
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

HavingClauseOpt:
	/* EMPTY */
		{
		$$ = nil
		}
	| havingKeyword Expression
		{
		$2.SetSpan(yyS[yypt].span)
		$$ = $2
		}
	;

IfExistsOpt:
	/* EMPTY */
		{
		$$ = false
		}
	| ifKeyword existsKeyword
		{
		$$ = true
		}
	;

IfNotExistsOpt:
	/* EMPTY */
		{
		$$ = false
		}
	| ifKeyword notKeyword existsKeyword
		{
		$$ = true
		}
	;

IgnoreOpt:
	/* EMPTY */
		{
		$$ = false
		}
	| ignoreKeyword
		{
		$$ = true
		}
	;

IndexNameOpt:
	/* EMPTY */
		{
		$$ = lex.Ident{Span: loc.InvalidSpan()}
		}
	| Identifier
		{
		$$ = syntaxIdent(yylex, $1, yyS[yypt].span)
		}
	;

//"index name"
IndexOptionListOpt:
	/* EMPTY */
		{
		$$ = nil
		}
	| IndexOptionListOpt IndexOption
		{
		// Merge the options
		if $1 == nil {
			$$ = $2
		} else {
			mergedOptions := $1.(*ast.IndexOption)
			nextOption := $2.(*ast.IndexOption)
			if len(nextOption.Comment) > 0 {
				mergedOptions.Comment = nextOption.Comment
			} else if nextOption.Tp != 0 {
				mergedOptions.Tp = nextOption.Tp
			} else if nextOption.KeyBlockSize > 0 {
				mergedOptions.KeyBlockSize = nextOption.KeyBlockSize
			}
			$$ = mergedOptions
		}
		}
	;

IndexOption:
	keyBlockSizeKeyword EqOpt LengthNum
		{

		option := &ast.IndexOption{}
		option.KeyBlockSize = $3.(uint64)
		$$ = option

		$$.(*ast.IndexOption).SetSpan(yyVAL.span)
		}
	| IndexType
		{

		option := &ast.IndexOption{}
		option.Tp = $1.(model.IndexType)
		$$ = option

		$$.(*ast.IndexOption).SetSpan(yyVAL.span)
		}
	| typeKeyword btreeKeyword
		{

		option := &ast.IndexOption{}
		option.Tp = model.IndexTypeBtree
		$$ = option

		$$.(*ast.IndexOption).SetSpan(yyVAL.span)
		}
	| typeKeyword hashKeyword
		{

		option := &ast.IndexOption{}
		option.Tp = model.IndexTypeHash
		$$ = option

		$$.(*ast.IndexOption).SetSpan(yyVAL.span)
		}
	| typeKeyword rtreeKeyword
		{

		option := &ast.IndexOption{}
		option.Tp = model.IndexTypeRtree
		$$ = option

		$$.(*ast.IndexOption).SetSpan(yyVAL.span)
		}
	| commentKeyword stringLiteralToken
		{

		option := &ast.IndexOption{}
		option.Comment = $2
		$$ = option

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

IndexTypeOpt:
	/* EMPTY */
		{
		$$ = nil
		}
	| IndexType
		{
		$$ = $1
		}
	;

CreateIndexTypeOpt:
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

OrderByClause:
	orderKeyword byKeyword ByList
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

OrderByClauseOpt:
	/* EMPTY */
		{
		$$ = nil
		}
	| OrderByClause
		{
		$$ = $1
		}
	;

BitExpr:
	BitExpr '|' BitExpr %prec '|'
		{

		var op opcode.Op = opcode.Or
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.BaseBinaryExpr.Op = pkast.Operator(op)
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		}
	| BitExpr '&' BitExpr %prec '&'
		{

		var op opcode.Op = opcode.And
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.BaseBinaryExpr.Op = pkast.Operator(op)
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		}
	| BitExpr shiftLeftToken BitExpr %prec shiftLeftToken
		{

		var op opcode.Op = opcode.LeftShift
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.BaseBinaryExpr.Op = pkast.Operator(op)
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		}
	| BitExpr shiftRightToken BitExpr %prec shiftRightToken
		{

		var op opcode.Op = opcode.RightShift
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.BaseBinaryExpr.Op = pkast.Operator(op)
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		}
	| BitExpr '+' BitExpr %prec '+'
		{

		var op opcode.Op = opcode.Plus
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.BaseBinaryExpr.Op = pkast.Operator(op)
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		}
	| BitExpr '-' BitExpr %prec '-'
		{

		var op opcode.Op = opcode.Minus
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.BaseBinaryExpr.Op = pkast.Operator(op)
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		}
	| BitExpr '+' intervalKeyword Expression TimeUnit %prec '+'
		{

		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, "DATE_ADD", loc.InvalidSpan())
		expr.BaseCallExpr.Args = []ast.ExprNode{
			$1,
			$4,
		}
		expr.Unit = syntaxIdent(yylex, $5, yyS[yypt].span)
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| BitExpr '-' intervalKeyword Expression TimeUnit %prec '+'
		{

		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, "DATE_SUB", loc.InvalidSpan())
		expr.BaseCallExpr.Args = []ast.ExprNode{
			$1,
			$4,
		}
		expr.Unit = syntaxIdent(yylex, $5, yyS[yypt].span)
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| BitExpr '*' BitExpr %prec '*'
		{

		var op opcode.Op = opcode.Mul
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.BaseBinaryExpr.Op = pkast.Operator(op)
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		}
	| BitExpr '/' BitExpr %prec '/'
		{

		var op opcode.Op = opcode.Div
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.BaseBinaryExpr.Op = pkast.Operator(op)
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		}
	| BitExpr '%' BitExpr %prec '%'
		{

		var op opcode.Op = opcode.Mod
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.BaseBinaryExpr.Op = pkast.Operator(op)
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		}
	| BitExpr divKeyword BitExpr %prec divKeyword
		{

		var op opcode.Op = opcode.IntDiv
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.BaseBinaryExpr.Op = pkast.Operator(op)
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		}
	| BitExpr modKeyword BitExpr %prec modKeyword
		{

		var op opcode.Op = opcode.Mod
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.BaseBinaryExpr.Op = pkast.Operator(op)
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		}
	| BitExpr '^' BitExpr
		{

		var op opcode.Op = opcode.Xor
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.BaseBinaryExpr.Op = pkast.Operator(op)
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		}
	| SimpleExpr %prec emptyPrecedence
	;

ByList:
	ByItem
		{
		$$ = []*syntaxByItem{$1.(*syntaxByItem)}
		}
	| ByList ',' ByItem
		{
		$$ = append($1.([]*syntaxByItem), $3.(*syntaxByItem))
		}
	;

ByItem:
	Expression SortDirectionOpt
		{

		expr := $1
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
		$$ = &syntaxByItem{expr: expr, desc: $2.(bool), span: yyVAL.span}
		}
	;

SortDirectionOpt:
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

LimitClauseOpt:
	/* EMPTY */
		{
		$$ = nil
		}
	| limitKeyword LimitOption
		{

		limit := &ast.Limit{}
		limit.BaseLimit.Count = $2.(ast.ExprNode)

		limit.SetSpan(yyVAL.span)
		$$ = limit
		}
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

SelectLimitOpt:
	/* EMPTY */
		{
		$$ = nil
		}
	| limitKeyword LimitOption
		{

		limit := &ast.Limit{}
		limit.BaseLimit.Count = $2.(ast.ExprNode)

		limit.SetSpan(yyVAL.span)
		$$ = limit
		}
	| limitKeyword LimitOption ',' LimitOption
		{

		limit := &ast.Limit{}
		limit.BaseLimit.Offset = $2.(ast.ExprNode)
		limit.BaseLimit.Count = $4.(ast.ExprNode)

		limit.SetSpan(yyVAL.span)
		$$ = limit
		}
	| limitKeyword LimitOption offsetKeyword LimitOption
		{

		limit := &ast.Limit{}
		limit.BaseLimit.Offset = $4.(ast.ExprNode)
		limit.BaseLimit.Count = $2.(ast.ExprNode)

		limit.SetSpan(yyVAL.span)
		$$ = limit
		}
	;

SelectStmtOptions:
	TableOptimizerHintsOpt SelectOptionListOpt %prec emptyPrecedence
		{
		state := $2.(*selectOptionState)
		if $1 != nil {
			state.options.TableHints = $1.([]*ast.OptimizerHint)
		}
		$$ = state
		}
	;

SelectOptionListOpt:
	SelectOptionListNoCacheOpt %prec emptyPrecedence
	| SelectOptionListNoCacheOpt sqlCacheKeyword SelectOptionListNoCacheOpt
		{
		state := mergeSelectOptionStates($1.(*selectOptionState), $3.(*selectOptionState))
		state.options.SQLCache = true
		$$ = state
		}
	| SelectOptionListNoCacheOpt sqlNoCacheKeyword SelectOptionListNoCacheOpt
		{
		state := mergeSelectOptionStates($1.(*selectOptionState), $3.(*selectOptionState))
		state.options.SQLCache = false
		$$ = state
		}
	;

SelectOptionListNoCacheOpt:
	/* EMPTY */
		{
		$$ = newSelectOptionState()
		}
	| SelectOptionListNoCacheOpt SelectOption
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

TableOptimizerHintsOpt:
		{
		/* EMPTY */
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

		hint := &ast.OptimizerHint{}
		hint.Kind = ast.OptimizerHintMaxExecutionTime
		hint.MaxExecutionTime = getUint64FromNUM($3)
		$$ = hint

		$$.(*ast.OptimizerHint).SetSpan(yyVAL.span)
		}
	;

SelectStmtFieldList:
	FieldList
		{

		fieldList := &ast.FieldList{}
		fieldList.Items = $1

		fieldList.SetSpan(yyVAL.span)
		$$ = fieldList
		}
	;

GroupByClauseOpt:
		{
		/* EMPTY */
		$$ = nil
		}
	| GroupByClause
	;

// See https://dev.mysql.com/doc/refman/5.7/en/subqueries.html
SubSelect:
	'(' SelectStmt ')'
		{

		s := $2.(*ast.SelectStmt)
		endOffset := yyGetParser(yylex).endOffset(&yyS[yypt])
		yyGetParser(yylex).setLastSelectFieldText(s, endOffset)
		src := yyGetParser(yylex).src
		// See the implementation of yyParse function
		s.SetText(src[yyS[yypt-1].offset:yyS[yypt].offset])
		var query ast.QueryNode = s
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.SubqueryExpr{}
		expr.Query = query

		expr.SetSpan(resultSpan)
		$$ = (*ast.SubqueryExpr)(expr)
		}
	| '(' SetOprStmt ')'
		{

		s := $2.(*ast.SetOprStmt)
		src := yyGetParser(yylex).src
		// See the implementation of yyParse function
		s.SetText(src[yyS[yypt-1].offset:yyS[yypt].offset])
		var query ast.QueryNode = s
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.SubqueryExpr{}
		expr.Query = query

		expr.SetSpan(resultSpan)
		$$ = (*ast.SubqueryExpr)(expr)
		}
	| '(' WithSelectStmt ')'
		{

		s := $2.(ast.QueryNode)
		s.SetText(yyGetParser(yylex).src[yyS[yypt-1].offset:yyS[yypt].offset])
		var query ast.QueryNode = s
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.SubqueryExpr{}
		expr.Query = query

		expr.SetSpan(resultSpan)
		$$ = (*ast.SubqueryExpr)(expr)
		}
	| '(' SubSelect ')'
		{
		expr := $2.(*ast.SubqueryExpr)
		expr.SetSpan(yyVAL.span)
		$$ = expr
		}
	| '(' SubSelect ParenQueryTail ')'
		{

		var sourceQuery ast.QueryNode = $2.(*ast.SubqueryExpr).Query
		var tail parenQueryTailShape = $3.(parenQueryTailShape)

		queryTail := &ast.QueryTailStmt{}
		queryTail.BaseQueryTailStmt.Query = sourceQuery
		queryTail.BaseQueryTailStmt.Tail = tail.pagination()
		queryTail.BaseQueryTailStmt.Parenthesized = true
		queryTail.Into = tail.Into

		if tail.Lock != nil {
			queryTail.LockTp = tail.Lock.Type
			queryTail.LockedTables = tail.Lock.Tables
			queryTail.LockWaitPolicy = tail.Lock.WaitPolicy
		}
		queryTailStmt := (*ast.QueryTailStmt)(queryTail)

		queryTailStmt.SetSpan(loc.Cover(yyS[yypt-2].span, yyS[yypt-1].span))
		queryTailStmt.SetText(yyGetParser(yylex).src[yyS[yypt-2].offset:yyS[yypt].offset])
		var wrappedQuery ast.QueryNode = queryTailStmt
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.SubqueryExpr{}
		expr.Query = wrappedQuery

		expr.SetSpan(resultSpan)
		$$ = (*ast.SubqueryExpr)(expr)
		}
	;

// See https://dev.mysql.com/doc/refman/5.7/en/innodb-locking-reads.html
SelectLockOpt:
	/* EMPTY */ %prec emptyPrecedence
		{
		$$ = nil
		}
	| SelectLockClause
	;

SelectLockClause:
	forKeyword updateKeyword LockedTableListOpt SelectLockWaitOpt
		{

		lock := &ast.SelectLockInfo{}
		lock.Type = ast.SelectLockForUpdate
		lock.Tables = $3.([]*ast.TableName)
		lock.WaitPolicy = $4.(ast.SelectLockWaitPolicy)
		$$ = lock
		}
	| forKeyword shareKeyword LockedTableListOpt SelectLockWaitOpt
		{

		lock := &ast.SelectLockInfo{}
		lock.Type = ast.SelectLockForShare
		lock.Tables = $3.([]*ast.TableName)
		lock.WaitPolicy = $4.(ast.SelectLockWaitPolicy)
		$$ = lock
		}
	| lockKeyword inKeyword shareKeyword modeKeyword
		{

		lock := &ast.SelectLockInfo{}
		lock.Type = ast.SelectLockInShareMode
		$$ = lock
		}
	;

LockedTableListOpt:
		{
		/* EMPTY */
		$$ = ([]*ast.TableName)(nil)
		}
	| ofKeyword TableNameList
		{
		$$ = $2.([]*ast.TableName)
		}
	;

SelectLockWaitOpt:
		{
		/* EMPTY */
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
ValuesSetOprStmt:
	ValuesSetOprList
		{
		parts := $1.(setOprParts)
		setOprStmt := buildSetOpr(parts)
		if setOprStmt == nil {
			yyAppendErr(yylex, yyErrorf(yylex, "invalid VALUES set operation"))
			return 1
		}
		if selectStmt, ok := parts[len(parts)-1].query.(*ast.SelectStmt); ok {
			if err := moveSelectPagination(setOprStmt, selectStmt); err != nil {
				yyAppendErr(yylex, err)
				return 1
			}
		}
		setOprStmt.SetSpan(yyVAL.span)
		$$ = setOprStmt
		}
	;

ValuesSetOprList:
	ValuesStmt SetOpr ValuesSetOprOperand
		{
		first := $1.(*ast.ValuesStmt)
		next := $3.(ast.QueryNode)
		$$ = setOprParts{{query: first}, {query: next, operator: *$2.(*ast.SetOprType)}}
		}
	| SetOprClauseList SetOpr ValuesStmt
		{
		setOprList := $1.(setOprParts)
		if selectStmt, isSelect := setOprList[len(setOprList)-1].query.(*ast.SelectStmt); isSelect {
			endOffset := yyGetParser(yylex).endOffset(&yyS[yypt-1])
			yyGetParser(yylex).setLastSelectFieldText(selectStmt, endOffset)
		}
		valuesStmt := $3.(*ast.ValuesStmt)
		$$ = append(setOprList, setOprPart{query: valuesStmt, operator: *$2.(*ast.SetOprType)})
		}
	| SetOprClauseList SetOpr ValuesSetOprGroup
		{
		setOprList := $1.(setOprParts)
		if sel, isSelect := setOprList[len(setOprList)-1].query.(*ast.SelectStmt); isSelect {
			endOffset := yyGetParser(yylex).endOffset(&yyS[yypt-1])
			yyGetParser(yylex).setLastSelectFieldText(sel, endOffset)
		}
		next := $3.(ast.QueryNode)
		$$ = append(setOprList, setOprPart{query: next, operator: *$2.(*ast.SetOprType)})
		}
	| ValuesSetOprGroup SetOpr ValuesSetOprOperand
		{
		first := $1.(ast.QueryNode)
		next := $3.(ast.QueryNode)
		$$ = setOprParts{{query: first}, {query: next, operator: *$2.(*ast.SetOprType)}}
		}
	| ValuesSetOprList SetOpr ValuesSetOprOperand
		{
		setOprList := $1.(setOprParts)
		if last, ok := setOprList[len(setOprList)-1].query.(*ast.SelectStmt); ok {
			endOffset := yyGetParser(yylex).endOffset(&yyS[yypt-1])
			yyGetParser(yylex).setLastSelectFieldText(last, endOffset)
		}
		next := $3.(ast.QueryNode)
		$$ = append(setOprList, setOprPart{query: next, operator: *$2.(*ast.SetOprType)})
		}
	;

ValuesSetOprOperand:
	SetOprClause
		{
		$$ = $1.(setOprParts)[0].query
		}
	| ValuesStmt
		{
		$$ = $1.(*ast.ValuesStmt)
		}
	| ValuesSetOprGroup
		{
		$$ = $1.(ast.QueryNode)
		}
	;

ValuesSetOprGroup:
	'(' ValuesSetOprStmt ')'
		// Do not add ValuesSetOprStmt to SubSelect: that would make VALUES '('
		// ambiguous with the VALUES(column) expression in general expression contexts.
		{

		stmt := &ast.QueryTailStmt{}
		stmt.BaseQueryTailStmt.Query = $2.(ast.QueryNode)
		stmt.BaseQueryTailStmt.Parenthesized = true

		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	;

SetOprStmt:
	SetOprStmtWithoutSeparateTail
	| SetOprStmtWithSeparateTail
	;

SetOprStmtWithoutSeparateTail:
	SetOprClauseList SetOpr SelectStmt
		{
		setOprList := $1.(setOprParts)
		if setOprOperandsPaged(setOprList) {
			yyAppendErr(yylex, yyErrorf(yylex, "ORDER BY or LIMIT cannot precede another set operation operand"))
			return 1
		}
		if precedingSelectStmt, isSelect := setOprList[len(setOprList)-1].query.(*ast.SelectStmt); isSelect {
			endOffset := yyGetParser(yylex).endOffset(&yyS[yypt-1])
			yyGetParser(yylex).setLastSelectFieldText(precedingSelectStmt, endOffset)
		}
		selectStmt := $3.(*ast.SelectStmt)
		// The trailing ORDER BY / LIMIT of the last operand belongs to the
		// whole set operation, so move them up.
		pagination := &ast.SetOprStmt{}
		if err := moveSelectPagination(pagination, selectStmt); err != nil {
			yyAppendErr(yylex, err)
			return 1
		}
		setOprList = append(setOprList, setOprPart{query: selectStmt, operator: *$2.(*ast.SetOprType)})
		setOprStmt := buildSetOpr(setOprList)
		if setOprStmt == nil {
			yyAppendErr(yylex, yyErrorf(yylex, "invalid SELECT set operation"))
			return 1
		}
		setOprStmt.Tail = pagination.Tail
		setOprStmt.SetSpan(yyVAL.span)
		$$ = setOprStmt
		}
	| SetOprClauseList SetOpr SubSelect
		{
		setOprList := $1.(setOprParts)
		if setOprOperandsPaged(setOprList) {
			yyAppendErr(yylex, yyErrorf(yylex, "ORDER BY or LIMIT cannot precede another set operation operand"))
			return 1
		}
		if selectStmt, isSelect := setOprList[len(setOprList)-1].query.(*ast.SelectStmt); isSelect {
			endOffset := yyGetParser(yylex).endOffset(&yyS[yypt-1])
			yyGetParser(yylex).setLastSelectFieldText(selectStmt, endOffset)
		}
		nextQuery := setOprQueryFromSubSelect($3.(*ast.SubqueryExpr))
		setOprStmt := buildSetOpr(append(setOprList, setOprPart{query: nextQuery, operator: *$2.(*ast.SetOprType)}))
		if setOprStmt == nil {
			yyAppendErr(yylex, yyErrorf(yylex, "invalid SELECT set operation"))
			return 1
		}
		setOprStmt.SetSpan(yyVAL.span)
		$$ = setOprStmt
		}
	;

SetOprStmtWithSeparateTail:
	SetOprClauseList SetOpr SubSelect ParenQueryTail
		{
		setOprList := $1.(setOprParts)
		if setOprOperandsPaged(setOprList) {
			yyAppendErr(yylex, yyErrorf(yylex, "ORDER BY or LIMIT cannot precede another set operation operand"))
			return 1
		}
		if selectStmt, isSelect := setOprList[len(setOprList)-1].query.(*ast.SelectStmt); isSelect {
			endOffset := yyGetParser(yylex).endOffset(&yyS[yypt-2])
			yyGetParser(yylex).setLastSelectFieldText(selectStmt, endOffset)
		}
		nextQuery := setOprQueryFromSubSelect($3.(*ast.SubqueryExpr))
		setOprStmt := buildSetOpr(append(setOprList, setOprPart{query: nextQuery, operator: *$2.(*ast.SetOprType)}))
		if setOprStmt == nil {
			yyAppendErr(yylex, yyErrorf(yylex, "invalid SELECT set operation"))
			return 1
		}
		tail := $4.(parenQueryTailShape)
		setOprStmt.Tail = tail.pagination()
		setOprStmt.Into = tail.Into
		if tail.Lock != nil {
			setOprStmt.LockTp = tail.Lock.Type
			setOprStmt.LockedTables = tail.Lock.Tables
			setOprStmt.LockWaitPolicy = tail.Lock.WaitPolicy
		}
		setOprStmt.SetSpan(yyVAL.span)
		$$ = setOprStmt
		}
	;

SetOprClauseList:
	SetOprClause
	| SetOprClauseList SetOpr SetOprClause
		{
		leftParts := $1.(setOprParts)
		rightParts := $3.(setOprParts)
		if sel, isSelect := leftParts[len(leftParts)-1].query.(*ast.SelectStmt); isSelect {
			endOffset := yyGetParser(yylex).endOffset(&yyS[yypt-1])
			yyGetParser(yylex).setLastSelectFieldText(sel, endOffset)
		}
		rightParts[0].operator = *$2.(*ast.SetOprType)
		$$ = append(leftParts, rightParts...)
		}
	;

SetOprClause:
	SelectStmt
		{
		$$ = setOprParts{{query: $1.(*ast.SelectStmt)}}
		}
	| SubSelect
		{
		$$ = setOprParts{{query: setOprQueryFromSubSelect($1.(*ast.SubqueryExpr))}}
		}
	;

SetOpr:
	unionKeyword SetOprQuantifierOpt
		{
		var tp ast.SetOprType
		tp = ast.Union
		if !$2.(bool) {
			tp = ast.UnionAll
		}
		$$ = &tp
		}
	| exceptKeyword SetOprQuantifierOpt
		{
		var tp ast.SetOprType
		tp = ast.Except
		if !$2.(bool) {
			tp = ast.ExceptAll
		}
		$$ = &tp
		}
	| intersectKeyword SetOprQuantifierOpt
		{
		var tp ast.SetOprType
		tp = ast.Intersect
		if !$2.(bool) {
			tp = ast.IntersectAll
		}
		$$ = &tp
		}
	;

SetOprQuantifierOpt:
	SetQuantifierDefaultDistinctOpt
	;

// SetOprLimit is a non-empty LIMIT clause, used so that a set operation
// operand followed by an optional LIMIT does not introduce a reduce/reduce
// conflict against the operand-without-LIMIT production.
SetOprLimit:
	limitKeyword LimitOption
		{

		limit := &ast.Limit{}
		limit.BaseLimit.Count = $2.(ast.ExprNode)

		limit.SetSpan(yyVAL.span)
		$$ = limit
		}
	| limitKeyword LimitOption ',' LimitOption
		{

		limit := &ast.Limit{}
		limit.BaseLimit.Offset = $2.(ast.ExprNode)
		limit.BaseLimit.Count = $4.(ast.ExprNode)

		limit.SetSpan(yyVAL.span)
		$$ = limit
		}
	| limitKeyword LimitOption offsetKeyword LimitOption
		{

		limit := &ast.Limit{}
		limit.BaseLimit.Offset = $4.(ast.ExprNode)
		limit.BaseLimit.Count = $2.(ast.ExprNode)

		limit.SetSpan(yyVAL.span)
		$$ = limit
		}
	;

// Set Statement
SetStmt:
	setKeyword VariableAssignmentListOpt
		{

		stmt := &ast.SetStmt{}
		stmt.Variables = $2.([]*ast.VariableAssignment)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	/* https://dev.mysql.com/doc/refman/8.0/en/set-variable.html */
	| setKeyword persistKeyword VariableAssignmentListOpt
		{

		vars := $3.([]*ast.VariableAssignment)
		for _, v := range vars {
			if v.Target != nil {
				v.Target.Kind = ast.VariableTargetSystem
				v.Target.Scope = ast.VariableScopePersist
				v.Target.ScopeExplicit = true
			}
		}
		stmt := &ast.SetStmt{}
		stmt.Variables = vars
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	/* https://dev.mysql.com/doc/refman/8.0/en/set-variable.html */
	| setKeyword persistOnlyKeyword VariableAssignmentListOpt
		{

		vars := $3.([]*ast.VariableAssignment)
		for _, v := range vars {
			if v.Target != nil {
				v.Target.Kind = ast.VariableTargetSystem
				v.Target.Scope = ast.VariableScopePersistOnly
				v.Target.ScopeExplicit = true
			}
		}
		stmt := &ast.SetStmt{}
		stmt.Variables = vars
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| setKeyword passwordKeyword equalToken PasswordValue
		{

		stmt := &ast.SetPwdStmt{}
		stmt.Password = $4.(string)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| setKeyword passwordKeyword forKeyword Username equalToken PasswordValue
		{

		stmt := &ast.SetPwdStmt{}
		stmt.User = $4.(*auth.UserIdentity)
		stmt.Password = $6.(string)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| setKeyword globalKeyword transactionKeyword TransactionChars
		{

		vars := $4.([]*ast.VariableAssignment)
		for _, v := range vars {
			if v.Target != nil {
				v.Target.Scope = ast.VariableScopeGlobal
				v.Target.ScopeExplicit = true
			}
		}
		stmt := &ast.SetStmt{}
		stmt.Variables = vars
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| setKeyword sessionKeyword transactionKeyword TransactionChars
		{

		vars := $4.([]*ast.VariableAssignment)
		for _, v := range vars {
			if v.Target != nil {
				v.Target.Scope = ast.VariableScopeSession
				v.Target.ScopeExplicit = true
			}
		}
		stmt := &ast.SetStmt{}
		stmt.Variables = vars
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| setKeyword transactionKeyword TransactionChars
		{

		assigns := $3.([]*ast.VariableAssignment)
		for i := 0; i < len(assigns); i++ {
			if assigns[i].Target != nil && len(assigns[i].Target.Name.Parts) == 1 && assigns[i].Target.Name.Parts[0].Name == "tx_isolation" {
				// A special session variable that make setting tx_isolation take effect one time.
				assigns[i].Target.Name.Parts[0].Name = "tx_isolation_one_shot"
			}
		}
		stmt := &ast.SetStmt{}
		stmt.Variables = assigns
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

SetStatementStmt:
	setKeyword statementKeyword StatementAssignmentList forKeyword Statement
		{

		if $5 == nil {
			yyAppendErr(yylex, yyErrorf(yylex, "SET STATEMENT requires a statement after FOR"))
			return 1
		}
		stmt := &ast.SetStatementStmt{}
		stmt.Variables = $3.([]*ast.VariableAssignment)
		stmt.Stmt = $5
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

StatementAssignment:
	Identifier equalToken SetExpr
		{

		assignment := &ast.VariableAssignment{}
		var l yyLexer = yylex
		var name string = $1
		var tokenSpan loc.Span = yyS[yypt-2].span
		var kind ast.VariableTargetKind = ast.VariableTargetSystem
		var prefix ast.VariablePrefix = ast.VariablePrefixNone

		target := &ast.VariableTarget{}
		target.Name = syntaxName(syntaxIdent(l, name, tokenSpan))
		target.Kind = kind
		target.Prefix = prefix

		target.SetSpan(tokenSpan)
		assignment.Target = (*ast.VariableTarget)(target)

		assignment.Value = $3
		$$ = assignment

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

		setRoleStmt := $4.(*ast.SetRoleStmt)
		setDefaultRoleStmt := &ast.SetDefaultRoleStmt{}
		setDefaultRoleStmt.SetRoleOpt = setRoleStmt.SetRoleOpt
		setDefaultRoleStmt.RoleList = setRoleStmt.RoleList
		setDefaultRoleStmt.UserList = $6.([]*auth.UserIdentity)
		$$ = setDefaultRoleStmt

		$$.SetSpan(yyVAL.span)
		}
	;

SetDefaultRoleOption:
	noneKeyword
		{

		stmt := &ast.SetRoleStmt{}
		stmt.SetRoleOpt = ast.SetRoleNone
		stmt.RoleList = nil
		$$ = stmt
		}
	| allKeyword
		{

		stmt := &ast.SetRoleStmt{}
		stmt.SetRoleOpt = ast.SetRoleAll
		stmt.RoleList = nil
		$$ = stmt
		}
	| RolenameList
		{

		stmt := &ast.SetRoleStmt{}
		stmt.SetRoleOpt = ast.SetRoleRegular
		stmt.RoleList = $1.([]*auth.RoleIdentity)
		$$ = stmt
		}
	;

SetRoleOption:
	allKeyword exceptKeyword RolenameList
		{

		stmt := &ast.SetRoleStmt{}
		stmt.SetRoleOpt = ast.SetRoleAllExcept
		stmt.RoleList = $3.([]*auth.RoleIdentity)
		$$ = stmt
		}
	| SetDefaultRoleOption
		{
		$$ = $1
		}
	| defaultKeyword
		{

		stmt := &ast.SetRoleStmt{}
		stmt.SetRoleOpt = ast.SetRoleDefault
		stmt.RoleList = nil
		$$ = stmt
		}
	;

TransactionChars:
	TransactionChar
		{
		if $1 != nil {
			$$ = $1
		} else {
			$$ = []*ast.VariableAssignment{}
		}
		}
	| TransactionChars ',' TransactionChar
		{
		if $3 != nil {
			varAssigns := $3.([]*ast.VariableAssignment)
			$$ = append($1.([]*ast.VariableAssignment), varAssigns...)
		} else {
			$$ = $1
		}
		}
	;

TransactionChar:
	isolationKeyword levelKeyword IsolationLevel
		{

		varAssigns := []*ast.VariableAssignment{}
		expr := stringLiteral(yylex, $3, yyS[yypt].span)
		var l yyLexer = yylex
		var name string = "tx_isolation"
		var invalidSpan loc.Span = loc.InvalidSpan()
		var kind ast.VariableTargetKind = ast.VariableTargetSystem
		var prefix ast.VariablePrefix = ast.VariablePrefixNone

		target := &ast.VariableTarget{}
		target.Name = syntaxName(syntaxIdent(l, name, invalidSpan))
		target.Kind = kind
		target.Prefix = prefix

		target.SetSpan(invalidSpan)
		nested := (*ast.VariableTarget)(target)

		assignment := &ast.VariableAssignment{}
		assignment.Target = nested
		assignment.Value = expr
		varAssigns = append(varAssigns, assignment)
		$$ = varAssigns

		}
	| readKeyword writeKeyword
		{

		varAssigns := []*ast.VariableAssignment{}
		expr := syntaxLiteral(yylex, pkast.LiteralString, "0", yyVAL.span)
		var l yyLexer = yylex
		var name string = "tx_read_only"
		var invalidSpan loc.Span = loc.InvalidSpan()
		var kind ast.VariableTargetKind = ast.VariableTargetSystem
		var prefix ast.VariablePrefix = ast.VariablePrefixNone

		target := &ast.VariableTarget{}
		target.Name = syntaxName(syntaxIdent(l, name, invalidSpan))
		target.Kind = kind
		target.Prefix = prefix

		target.SetSpan(invalidSpan)
		nested := (*ast.VariableTarget)(target)

		assignment := &ast.VariableAssignment{}
		assignment.Target = nested
		assignment.Value = expr
		varAssigns = append(varAssigns, assignment)
		$$ = varAssigns

		}
	| readKeyword onlyKeyword
		{

		varAssigns := []*ast.VariableAssignment{}
		expr := syntaxLiteral(yylex, pkast.LiteralString, "1", yyVAL.span)
		var l yyLexer = yylex
		var name string = "tx_read_only"
		var invalidSpan loc.Span = loc.InvalidSpan()
		var kind ast.VariableTargetKind = ast.VariableTargetSystem
		var prefix ast.VariablePrefix = ast.VariablePrefixNone

		target := &ast.VariableTarget{}
		target.Name = syntaxName(syntaxIdent(l, name, invalidSpan))
		target.Kind = kind
		target.Prefix = prefix

		target.SetSpan(invalidSpan)
		nested := (*ast.VariableTarget)(target)

		assignment := &ast.VariableAssignment{}
		assignment.Target = nested
		assignment.Value = expr
		varAssigns = append(varAssigns, assignment)
		$$ = varAssigns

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
		{

		if isBareSetScopeKeyword($1) {
			yyAppendErr(yylex, yyErrorf(yylex, "SET %s requires a variable name before '='", $1))
			return 1
		}
		assignment := &ast.VariableAssignment{}
		var l yyLexer = yylex
		var name string = $1
		var tokenSpan loc.Span = yyS[yypt-2].span
		var kind ast.VariableTargetKind = ast.VariableTargetSystem
		var prefix ast.VariablePrefix = ast.VariablePrefixNone

		target := &ast.VariableTarget{}
		target.Name = syntaxName(syntaxIdent(l, name, tokenSpan))
		target.Kind = kind
		target.Prefix = prefix

		target.SetSpan(tokenSpan)
		assignment.Target = (*ast.VariableTarget)(target)

		assignment.Value = $3
		$$ = assignment

		$$.(*ast.VariableAssignment).SetSpan(yyVAL.span)
		}
	| Identifier '.' Identifier SetAssignmentEq SetExpr
		{

		assignment := &ast.VariableAssignment{}
		var l yyLexer = yylex
		var left string = $1
		var right string = $3
		var tokenSpan loc.Span = loc.Cover(yyS[yypt-4].span, yyS[yypt-2].span)
		var rightSpan loc.Span = yyS[yypt-2].span
		var kind ast.VariableTargetKind = ast.VariableTargetRowField

		target := &ast.VariableTarget{}
		target.Name = syntaxName(
			syntaxIdent(l, left, loc.Span{Start: tokenSpan.Start, End: rightSpan.Start - 1}),
			syntaxIdent(l, right, rightSpan),
		)
		target.Kind = kind

		target.SetSpan(tokenSpan)
		assignment.Target = (*ast.VariableTarget)(target)

		assignment.Value = $5
		$$ = assignment

		$$.(*ast.VariableAssignment).SetSpan(yyVAL.span)
		}
	| globalKeyword Identifier SetAssignmentEq SetExpr
		{

		var l yyLexer = yylex
		var name string = $2
		var tokenSpan loc.Span = yyS[yypt-2].span
		var kind ast.VariableTargetKind = ast.VariableTargetSystem
		var prefix ast.VariablePrefix = ast.VariablePrefixNone

		variableTarget := &ast.VariableTarget{}
		variableTarget.Name = syntaxName(syntaxIdent(l, name, tokenSpan))
		variableTarget.Kind = kind
		variableTarget.Prefix = prefix

		variableTarget.SetSpan(tokenSpan)
		target := (*ast.VariableTarget)(variableTarget)

		target.Scope, target.ScopeExplicit = ast.VariableScopeGlobal, true
		target.SetSpan(loc.Cover(yyS[yypt-3].span, yyS[yypt-2].span))
		assignment := &ast.VariableAssignment{}
		assignment.Target = target
		assignment.Value = $4
		$$ = assignment

		$$.(*ast.VariableAssignment).SetSpan(yyVAL.span)
		}
	| sessionKeyword Identifier SetAssignmentEq SetExpr
		{

		var l yyLexer = yylex
		var name string = $2
		var tokenSpan loc.Span = yyS[yypt-2].span
		var kind ast.VariableTargetKind = ast.VariableTargetSystem
		var prefix ast.VariablePrefix = ast.VariablePrefixNone

		variableTarget := &ast.VariableTarget{}
		variableTarget.Name = syntaxName(syntaxIdent(l, name, tokenSpan))
		variableTarget.Kind = kind
		variableTarget.Prefix = prefix

		variableTarget.SetSpan(tokenSpan)
		target := (*ast.VariableTarget)(variableTarget)

		target.Scope, target.ScopeExplicit = ast.VariableScopeSession, true
		target.SetSpan(loc.Cover(yyS[yypt-3].span, yyS[yypt-2].span))
		assignment := &ast.VariableAssignment{}
		assignment.Target = target
		assignment.Value = $4
		$$ = assignment

		$$.(*ast.VariableAssignment).SetSpan(yyVAL.span)
		}
	| localKeyword Identifier SetAssignmentEq SetExpr
		{

		var l yyLexer = yylex
		var name string = $2
		var tokenSpan loc.Span = yyS[yypt-2].span
		var kind ast.VariableTargetKind = ast.VariableTargetSystem
		var prefix ast.VariablePrefix = ast.VariablePrefixNone

		variableTarget := &ast.VariableTarget{}
		variableTarget.Name = syntaxName(syntaxIdent(l, name, tokenSpan))
		variableTarget.Kind = kind
		variableTarget.Prefix = prefix

		variableTarget.SetSpan(tokenSpan)
		target := (*ast.VariableTarget)(variableTarget)

		target.Scope, target.ScopeExplicit = ast.VariableScopeSession, true
		target.SetSpan(loc.Cover(yyS[yypt-3].span, yyS[yypt-2].span))
		assignment := &ast.VariableAssignment{}
		assignment.Target = target
		assignment.Value = $4
		$$ = assignment

		$$.(*ast.VariableAssignment).SetSpan(yyVAL.span)
		}
	/* https://dev.mysql.com/doc/refman/8.0/en/set-variable.html */
	| doubleAtIdentifierToken SetAssignmentEq SetExpr
		{

		target := syntaxSystemVariableTarget(yylex, $1, yyS[yypt-2].span)
		if !target.ScopeExplicit {
			target.Scope, target.ScopeExplicit = ast.VariableScopeSession, true
		}
		assignment := &ast.VariableAssignment{}
		assignment.Target = target
		assignment.Value = $3
		$$ = assignment

		$$.(*ast.VariableAssignment).SetSpan(yyVAL.span)
		}
	| singleAtIdentifierToken equalToken Expression
		{

		assignment := &ast.VariableAssignment{}
		assignment.Target = syntaxAtVariableTarget(yylex, $1, yyS[yypt-2].span)
		assignment.Value = $3
		$$ = assignment

		$$.(*ast.VariableAssignment).SetSpan(yyVAL.span)
		}
	| singleAtIdentifierToken assignmentToken Expression
		{

		assignment := &ast.VariableAssignment{}
		assignment.Target = syntaxAtVariableTarget(yylex, $1, yyS[yypt-2].span)
		assignment.Value = $3
		$$ = assignment

		$$.(*ast.VariableAssignment).SetSpan(yyVAL.span)
		}
	| namesKeyword CharsetName
		{

		assignment := &ast.VariableAssignment{}
		assignment.Kind = ast.VariableAssignmentNames
		assignment.Value = stringLiteral(yylex, charsetName($2.(lex.Ident)), yyS[yypt].span)
		$$ = assignment

		$$.(*ast.VariableAssignment).SetSpan(yyVAL.span)
		}
	| namesKeyword defaultKeyword
		{

		assignment := &ast.VariableAssignment{}
		assignment.Kind = ast.VariableAssignmentNames
		assignment.Value = &ast.DefaultExpr{}
		$$ = assignment

		$$.(*ast.VariableAssignment).Value.SetSpan(yyS[yypt].span)
		$$.(*ast.VariableAssignment).SetSpan(yyVAL.span)
		}
	| namesKeyword CharsetName collateKeyword defaultKeyword
		{

		assignment := &ast.VariableAssignment{}
		assignment.Kind = ast.VariableAssignmentNames
		assignment.Value = stringLiteral(yylex, charsetName($2.(lex.Ident)), yyS[yypt-2].span)
		$$ = assignment

		$$.(*ast.VariableAssignment).SetSpan(yyVAL.span)
		}
	| namesKeyword CharsetName collateKeyword StringName
		{

		assignment := &ast.VariableAssignment{}
		assignment.Kind = ast.VariableAssignmentNames
		assignment.Value = stringLiteral(yylex, charsetName($2.(lex.Ident)), yyS[yypt-2].span)
		assignment.ExtendValue = stringLiteral(yylex, $4.(string), yyS[yypt].span)
		$$ = assignment

		$$.(*ast.VariableAssignment).SetSpan(yyVAL.span)
		}
	| CharsetOrCharacterSet SetCharsetName
		{

		assignment := &ast.VariableAssignment{}
		assignment.Kind = ast.VariableAssignmentCharset
		assignment.Value = stringLiteral(yylex, $2.(string), yyS[yypt].span)
		$$ = assignment

		$$.(*ast.VariableAssignment).SetSpan(yyVAL.span)
		}
	| CharsetOrCharacterSet defaultKeyword
		{

		assignment := &ast.VariableAssignment{}
		assignment.Kind = ast.VariableAssignmentCharset
		assignment.Value = &ast.DefaultExpr{}
		$$ = assignment

		$$.(*ast.VariableAssignment).Value.SetSpan(yyS[yypt].span)
		$$.(*ast.VariableAssignment).SetSpan(yyVAL.span)
		}
	;

CharsetName:
	StringName
		{
		// Validate input charset name to keep the same behavior as parser of MySQL.
		_, _, err := charset.GetCharsetInfo($1.(string))
		if err != nil {
			yyAppendErr(yylex, ErrUnknownCharacterSet.GenWithStackByArgs($1))
			return 1
		}
		$$ = syntaxTypeIdent(yylex, $1.(string), yyS[yypt].span)
		}
	| binaryKeyword
		{
		$$ = syntaxTypeIdent(yylex, charset.CharsetBin, yyS[yypt].span)
		}
	;

SetCharsetName:
	StringName
		{
		// This legacy conversion pair is not a charset for DDL or SET NAMES.
		if strings.EqualFold($1.(string), "cp1250_latin2") {
			$$ = "cp1250_latin2"
			break
		}
		name, _, err := charset.GetCharsetInfo($1.(string))
		if err != nil {
			yyAppendErr(yylex, ErrUnknownCharacterSet.GenWithStackByArgs($1))
			return 1
		}
		$$ = name
		}
	| binaryKeyword
		{
		$$ = charset.CharsetBin
		}
	;

CollationName:
	StringName
		{
		info, err := charset.GetCollationByName($1.(string))
		if err != nil {
			yyAppendErr(yylex, err)
			return 1
		}
		$$ = info.Name
		}
	;

VariableAssignmentListOpt:
	/* EMPTY */
		{
		$$ = []*ast.VariableAssignment{}
		}
	| VariableAssignment
		{
		$$ = []*ast.VariableAssignment{$1.(*ast.VariableAssignment)}
		}
	| VariableAssignmentListOpt ',' VariableAssignment
		{
		$$ = append($1.([]*ast.VariableAssignment), $3.(*ast.VariableAssignment))
		}
	;

Variable:
	SystemVariable
	| UserVariable
	;

SystemVariable:
	doubleAtIdentifierToken
		{

		target := syntaxSystemVariableTarget(yylex, $1, yyS[yypt].span)
		expr := &ast.VariableExpr{}
		expr.Target = target
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	;

UserVariable:
	singleAtIdentifierToken
		{

		expr := &ast.VariableExpr{}
		expr.Target = syntaxAtVariableTarget(yylex, $1, yyS[yypt].span)
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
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
	| currentUserKeyword EmptyParensOpt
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

RoleNameString:
	stringLiteralToken
		{
		$$ = $1
		}
	| identifierToken
		{
		if isReservedRoleName(yyGetParser(yylex).src, yyS[yypt].offset, $1) {
			yyAppendErr(yylex, yyErrorf(yylex, "Reserved word '%s' must be quoted to be used as a role name", $1))
			return 1
		}
		$$ = $1
		}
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

// Show Statement
ShowStmt:
	showKeyword ShowTargetFilterable ShowLikeOrWhereOpt
		{
		stmt := $2.(*ast.ShowStmt)
		if $3 != nil {
			if patternLikeExpr, ok := $3.(*ast.PatternLikeExpr); ok && patternLikeExpr.Expr == nil {
				stmt.Pattern = patternLikeExpr
			} else {
				stmt.Where = $3.(ast.ExprNode)
			}
		}
		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	| showKeyword createKeyword viewKeyword TableName
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowCreateView
		stmt.Table = $4.(*ast.TableName)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| showKeyword createKeyword databaseKeyword IfNotExistsOpt DBName
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowCreateDatabase
		stmt.IfNotExists = $4.(bool)
		stmt.Database = syntaxIdent(yylex, $5.(string), yyS[yypt].span)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| showKeyword createKeyword tableKeyword TableName
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowCreateTable
		stmt.Table = $4.(*ast.TableName)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| showKeyword createKeyword procedureKeyword TableName
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowCreateProcedure
		stmt.Table = $4.(*ast.TableName)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| showKeyword createKeyword functionKeyword TableName
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowCreateFunction
		stmt.Table = $4.(*ast.TableName)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| showKeyword createKeyword triggerKeyword TableName
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowCreateTrigger
		stmt.Table = $4.(*ast.TableName)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| showKeyword createKeyword eventKeyword TableName
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowCreateEvent
		stmt.Table = $4.(*ast.TableName)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| showKeyword createKeyword userKeyword Username
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowCreateUser
		stmt.User = $4.(*auth.UserIdentity)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| showKeyword grantsKeyword
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowGrants
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| showKeyword grantsKeyword forKeyword Username UsingRolesOpt
		{

		if $5 != nil {
			stmt := &ast.ShowStmt{}
			stmt.Tp = ast.ShowGrants
			stmt.User = $4.(*auth.UserIdentity)
			stmt.Roles = $5.([]*auth.RoleIdentity)
			$$ = stmt

		} else {
			stmt := &ast.ShowStmt{}
			stmt.Tp = ast.ShowGrants
			stmt.User = $4.(*auth.UserIdentity)
			stmt.Roles = nil
			$$ = stmt

		}
		$$.SetSpan(yyVAL.span)
		}
	| showKeyword masterKeyword statusKeyword
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowMasterStatus
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| showKeyword replicaKeyword statusKeyword
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowReplicaStatus
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| showKeyword replicasKeyword
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowReplicas
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| showKeyword binaryKeyword logKeyword statusKeyword
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowBinaryLogStatus
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| showKeyword binaryKeyword logsKeyword
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowBinaryLogs
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| showKeyword FullOpt processlistKeyword
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowProcessList
		stmt.Full = $2.(bool)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| showKeyword profilesKeyword
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowProfiles
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| showKeyword profileKeyword ShowProfileTypesOpt ShowProfileArgsOpt SelectLimitOpt
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowProfile

		if $3 != nil {
			stmt.ShowProfileTypes = $3.([]int)
		}
		if $4 != nil {
			stmt.ShowProfileArgs = $4.(*int64)
		}
		if $5 != nil {
			stmt.ShowProfileLimit = $5.(*ast.Limit)
		}
		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	| showKeyword privilegesKeyword
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowPrivileges
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| showKeyword warningsKeyword SelectLimitOpt
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowWarnings

		if $3 != nil {
			stmt.Limit = $3.(*ast.Limit)
		}
		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	| showKeyword errorsKeyword SelectLimitOpt
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowErrors

		if $3 != nil {
			stmt.Limit = $3.(*ast.Limit)
		}
		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	;

ShowProfileTypesOpt:
	/* EMPTY */
		{
		$$ = nil
		}
	| ShowProfileTypes
		{
		$$ = $1
		}
	;

ShowProfileTypes:
	ShowProfileType
		{
		$$ = []int{$1.(int)}
		}
	| ShowProfileTypes ',' ShowProfileType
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

ShowProfileArgsOpt:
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

UsingRolesOpt:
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
	| FullOpt tablesKeyword ShowDatabaseNameOpt
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowTables
		stmt.Database = $3.(lex.Ident)
		stmt.Full = $1.(bool)
		$$ = stmt
		}
	| openKeyword tablesKeyword ShowDatabaseNameOpt
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowOpenTables
		stmt.Database = $3.(lex.Ident)
		$$ = stmt
		}
	| tableKeyword statusKeyword ShowDatabaseNameOpt
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowTableStatus
		stmt.Database = $3.(lex.Ident)
		$$ = stmt
		}
	| ShowIndexKeyword FromOrIn TableName
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowIndex
		stmt.Table = $3.(*ast.TableName)
		$$ = stmt
		}
	| ShowIndexKeyword FromOrIn Identifier FromOrIn Identifier
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowIndex
		var name ast.QualifiedName = syntaxName(
			syntaxIdent(yylex, $5, yyS[yypt].span),
			syntaxIdent(yylex, $3, yyS[yypt-2].span),
		)

		table := &ast.TableName{}
		table.BaseTableRef.Name = name

		table.SetSpan(name.Span)
		stmt.Table = (*ast.TableName)(table)

		$$ = stmt
		}
	| FullOpt columnsKeyword ShowTableTarget ShowDatabaseNameOpt
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowColumns
		stmt.Table = $3.(*ast.TableName)
		stmt.Database = $4.(lex.Ident)
		stmt.Full = $1.(bool)
		$$ = stmt
		}
	| FullOpt fieldsKeyword ShowTableTarget ShowDatabaseNameOpt
		{

		// SHOW FIELDS is a synonym for SHOW COLUMNS.
		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowColumns
		stmt.Table = $3.(*ast.TableName)
		stmt.Database = $4.(lex.Ident)
		stmt.Full = $1.(bool)
		$$ = stmt
		}
	| ShowScopeOpt variablesKeyword
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowVariables
		stmt.GlobalScope = $1.(bool)
		$$ = stmt
		}
	| ShowScopeOpt statusKeyword
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowStatus
		stmt.GlobalScope = $1.(bool)
		$$ = stmt
		}
	| triggersKeyword ShowDatabaseNameOpt
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowTriggers
		stmt.Database = $2.(lex.Ident)
		$$ = stmt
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
	| eventsKeyword ShowDatabaseNameOpt
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowEvents
		stmt.Database = $2.(lex.Ident)
		$$ = stmt
		}
	| pluginsKeyword
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowPlugins
		$$ = stmt
		}
	;

ShowLikeOrWhereOpt:
	/* EMPTY */
		{
		$$ = nil
		}
	| likeKeyword SimpleExpr
		{

		expr := &ast.PatternLikeExpr{}
		expr.Pattern = $2
		expr.Escape = '\\'
		$$ = expr

		$$.(*ast.PatternLikeExpr).SetSpan(yyVAL.span)
		}
	| whereKeyword Expression
		{
		$$ = $2
		}
	;

ShowScopeOpt:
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

// Expressions
Expression:
	singleAtIdentifierToken assignmentToken Expression %prec assignmentToken
		{

		expr := &ast.VariableExpr{}
		expr.Target = syntaxAtVariableTarget(yylex, $1, yyS[yypt-2].span)
		expr.Value = $3
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| Expression LogOr Expression %prec concatenationToken
		{

		var op opcode.Op = opcode.LogicOr
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.BaseBinaryExpr.Op = pkast.Operator(op)
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		}
	| Expression xorKeyword Expression %prec xorKeyword
		{

		var op opcode.Op = opcode.LogicXor
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.BaseBinaryExpr.Op = pkast.Operator(op)
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		}
	| Expression LogAnd Expression %prec logicalAndToken
		{

		var op opcode.Op = opcode.LogicAnd
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.BaseBinaryExpr.Op = pkast.Operator(op)
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		}
	| notKeyword Expression %prec notKeyword
		{

		existsSubqueryExpr, ok := $2.(*ast.ExistsSubqueryExpr)
		if ok {
			existsSubqueryExpr.Not = true
			$$ = $2
		} else {
			expr := &ast.UnaryOperationExpr{}
			expr.BaseUnaryExpr.Op = pkast.Operator(opcode.Not)
			expr.BaseUnaryExpr.Expr = $2
			$$ = expr

		}
		$$.SetSpan(yyVAL.span)
		}
	| BoolPri IsOrNotOp trueKeyword %prec isKeyword
		{

		var operand ast.ExprNode = $1
		var not bool = !$2.(bool)
		var truth int64 = 1
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.IsTruthExpr{}
		expr.Expr = operand
		expr.Not = not
		expr.True = truth

		expr.SetSpan(resultSpan)
		$$ = (*ast.IsTruthExpr)(expr)
		}
	| BoolPri IsOrNotOp falseKeyword %prec isKeyword
		{

		var operand ast.ExprNode = $1
		var not bool = !$2.(bool)
		var truth int64 = 0
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.IsTruthExpr{}
		expr.Expr = operand
		expr.Not = not
		expr.True = truth

		expr.SetSpan(resultSpan)
		$$ = (*ast.IsTruthExpr)(expr)
		}
	| BoolPri IsOrNotOp unknownKeyword %prec isKeyword
		{

		/* https://dev.mysql.com/doc/refman/5.7/en/comparison-operators.html#operator_is */
		var operand ast.ExprNode = $1
		var not bool = !$2.(bool)
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.IsNullExpr{}
		expr.Expr = operand
		expr.Not = not

		expr.SetSpan(resultSpan)
		$$ = (*ast.IsNullExpr)(expr)
		}
	/* https://mariadb.com/docs/server/reference/sql-structure/operators/comparison-operators/is-json */
	| BoolPri IsOrNotOp jsonKeyword IsJSONTypeOpt IsJSONUniqueKeysOpt %prec isKeyword
		{

		expr := &ast.IsJSONExpr{}
		expr.Expr = $1
		expr.Not = !$2.(bool)
		expr.Type = $4
		expr.UniqueKeys = $5
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| BoolPri %prec emptyPrecedence
	;

/* MariaDB 12.3: https://mariadb.com/docs/server/reference/sql-structure/operators/comparison-operators/is-json */
IsJSONTypeOpt:
	/* EMPTY */ %prec emptyPrecedence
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
IsJSONUniqueKeysOpt:
	/* EMPTY */ %prec emptyPrecedence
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
	/* EMPTY */ maxvalueKeyword
		{
		$$ = &ast.MaxValueExpr{}
		$$.SetSpan(yyVAL.span)
		}
	| Expression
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
	whenKeyword Expression thenKeyword Expression
		{

		whenClause := &ast.WhenClause{}
		whenClause.Expr = $2
		whenClause.Result = $4
		$$ = whenClause

		$$.(*ast.WhenClause).SetSpan(yyVAL.span)
		}
	;

ElseOpt:
	/* EMPTY */
		{
		$$ = nil
		}
	| elseKeyword Expression
		{
		$$ = $2
		}
	;

CastType:
	binaryKeyword FieldLenOpt
		{
		typeName := ast.NewTypeName("BINARY")
		typeName.Modifiers = typeModifiers($2.(*pkast.BaseLiteralExpr))
		$$ = typeName
		}
	| charKeyword FieldLenOpt CharacterTypeModifiersOpt
		{
		typeName := ast.NewTypeName("CHAR")
		typeName.Modifiers = typeModifiers($2.(*pkast.BaseLiteralExpr))
		typeName.Charset = $3.(*ast.OptBinary).Charset
		typeName.Binary = $3.(*ast.OptBinary).IsBinary
		$$ = typeName
		}
	| varcharKeyword FieldLen CharacterTypeModifiersOpt
		{
		typeName := ast.NewTypeName("VARCHAR")
		typeName.Modifiers = typeModifiers($2.(*pkast.BaseLiteralExpr))
		typeName.Charset = $3.(*ast.OptBinary).Charset
		typeName.Binary = $3.(*ast.OptBinary).IsBinary
		$$ = typeName
		}
	| dateKeyword
		{
		$$ = ast.NewTypeName("DATE")
		}
	| CastDatetimeType
	| decimalKeyword NumericPrecisionOpt
		{
		typeName := ast.NewTypeName("DECIMAL")
		typeName.Modifiers = typeModifiers($2.([]*pkast.BaseLiteralExpr)...)
		$$ = typeName
		}
	| FloatingPointType NumericPrecisionOpt
		{
		typeName := newSyntaxType($1.(byte))
		typeName.Modifiers = typeModifiers($2.([]*pkast.BaseLiteralExpr)...)
		$$ = typeName
		}
	| timeKeyword CastPrecisionOpt
		{
		$$ = temporalCastType(mysql.TypeDuration, $2.(*pkast.BaseLiteralExpr))
		}
	| intervalKeyword daySecondKeyword CastPrecisionOpt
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
	| signedKeyword IntegerKeywordOpt
		{
		$$ = ast.NewTypeName("SIGNED")
		}
	| unsignedKeyword IntegerKeywordOpt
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
	datetimeKeyword CastPrecisionOpt
		{
		$$ = temporalCastType(mysql.TypeDatetime, $2.(*pkast.BaseLiteralExpr))
		}
	;

CastPrecisionOpt:
	/* EMPTY */ %prec emptyPrecedence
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

		castTimeZone := &ast.CastTimeZone{}
		castTimeZone.Expr = stringLiteral(yylex, $5, yyS[yypt].span)
		castTimeZone.Interval = true
		$$ = castTimeZone
		}
	;

PriorityOpt:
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

WindowClauseOpt:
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
		var spec = $3.(ast.WindowSpec)
		spec.Name = syntaxIdent(yylex, $1, yyS[yypt-2].span)
		spec.SetSpan(yyVAL.span)
		$$ = &spec
		}
	;

WindowName:
	Identifier
		{
		$$ = $1
		}
	;

WindowSpec:
	'(' WindowSpecDetails ')'
		{
		windowSpec := $2.(ast.WindowSpec)
		windowSpec.SetSpan(yyVAL.span)
		$$ = windowSpec
		}
	;

WindowSpecDetails:
	ExistingWindowNameOpt WindowPartitionClauseOpt WindowOrderByClauseOpt WindowFrameClauseOpt
		{

		windowSpec := ast.WindowSpec{}
		windowSpec.Name = lex.Ident{Span: loc.InvalidSpan()}
		windowSpec.Ref = syntaxIdent(yylex, $1, yyS[yypt-3].span)

		windowSpec.SetSpan(yyVAL.span)
		if $2 != nil {
			windowSpec.PartitionBy = $2.(*ast.PartitionByClause)
		}
		if $3 != nil {
			windowSpec.OrderBy = $3.(*ast.OrderByClause)
		}
		if $4 != nil {
			windowSpec.Frame = $4.(*ast.FrameClause)
		}
		$$ = windowSpec
		}
	;

ExistingWindowNameOpt:
	/* EMPTY */
		{
		$$ = ""
		}
	| WindowName
		{
		$$ = $1
		}
	;

WindowPartitionClauseOpt:
	/* EMPTY */
		{
		$$ = nil
		}
	| partitionKeyword byKeyword ByList
		{
		$$ = syntaxPartitionBy($3.([]*syntaxByItem), yyVAL.span)
		}
	;

WindowOrderByClauseOpt:
	/* EMPTY */
		{
		$$ = nil
		}
	| orderKeyword byKeyword ByList
		{
		$$ = syntaxOrderBy($3.([]*syntaxByItem), yyVAL.span)
		}
	;

WindowFrameClauseOpt:
	/* EMPTY */
		{
		$$ = nil
		}
	| WindowFrameUnits WindowFrameExtent WindowFrameExclusionOpt
		{
		frame, _ := $3.(*ast.FrameClause)
		if frame == nil {
			frame = &ast.FrameClause{}
		}
		frame.Type, frame.Extent = $1.(ast.FrameType), $2.(ast.FrameExtent)
		frame.TypeOffset = yyS[yypt-2].offset
		frame.SetSpan(yyVAL.span)
		$$ = frame
		}
	;

WindowFrameExtent:
	WindowFrameStart
		{

		extent := ast.FrameExtent{}
		extent.Start = $1.(*ast.FrameBound)
		end := &ast.FrameBound{}
		end.BaseWindowFrameBound.Type = ast.CurrentRow
		extent.End = end

		$$ = extent
		}
	| WindowFrameBetween
		{
		$$ = $1.(ast.FrameExtent)
		}
	;

WindowFrameStart:
	unboundedKeyword precedingKeyword
		{

		bound := &ast.FrameBound{}
		bound.BaseWindowFrameBound.Type = ast.Preceding
		bound.BaseWindowFrameBound.Unbounded = true

		bound.SetSpan(yyVAL.span)
		$$ = bound
		}
	| NumLiteral precedingKeyword
		{

		bound := &ast.FrameBound{}
		bound.BaseWindowFrameBound.Type = ast.Preceding
		bound.BaseWindowFrameBound.Expr = $1.(ast.ExprNode)

		bound.SetSpan(yyVAL.span)
		$$ = bound
		}
	| StringLiteral precedingKeyword
		{

		bound := &ast.FrameBound{}
		bound.BaseWindowFrameBound.Type = ast.Preceding
		bound.BaseWindowFrameBound.Expr = finalizeStringLiteral(yylex, $1.(*stringLiteralParts))
		bound.ExprOffset = yyS[yypt-1].offset

		bound.SetSpan(yyVAL.span)
		$$ = bound
		}
	| parameterToken precedingKeyword
		{

		bound := &ast.FrameBound{}
		bound.BaseWindowFrameBound.Type = ast.Preceding
		bound.BaseWindowFrameBound.Expr = yyGetParser(yylex).newParamMarkerExpr(yyS[yypt-1].span)

		bound.SetSpan(yyVAL.span)
		$$ = bound
		}
	| intervalKeyword Expression TimeUnit precedingKeyword
		{

		bound := &ast.FrameBound{}
		bound.BaseWindowFrameBound.Type = ast.Preceding
		bound.BaseWindowFrameBound.Expr = $2
		bound.BaseWindowFrameBound.Unit = syntaxIdent(yylex, $3, yyS[yypt-1].span)

		bound.SetSpan(yyVAL.span)
		$$ = bound
		}
	| currentKeyword rowKeyword
		{

		bound := &ast.FrameBound{}
		bound.BaseWindowFrameBound.Type = ast.CurrentRow

		bound.SetSpan(yyVAL.span)
		$$ = bound
		}
	;

WindowFrameBetween:
	betweenKeyword WindowFrameBound andKeyword WindowFrameBound
		{

		extent := ast.FrameExtent{}
		extent.Start = $2.(*ast.FrameBound)
		extent.End = $4.(*ast.FrameBound)

		extent.Start.SetSpan(yyS[yypt-2].span)
		extent.End.SetSpan(yyS[yypt].span)
		$$ = extent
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

		bound := &ast.FrameBound{}
		bound.BaseWindowFrameBound.Type = ast.Following
		bound.BaseWindowFrameBound.Unbounded = true

		bound.SetSpan(yyVAL.span)
		$$ = bound
		}
	| NumLiteral followingKeyword
		{

		bound := &ast.FrameBound{}
		bound.BaseWindowFrameBound.Type = ast.Following
		bound.BaseWindowFrameBound.Expr = $1.(ast.ExprNode)

		bound.SetSpan(yyVAL.span)
		$$ = bound
		}
	| StringLiteral followingKeyword
		{

		bound := &ast.FrameBound{}
		bound.BaseWindowFrameBound.Type = ast.Following
		bound.BaseWindowFrameBound.Expr = finalizeStringLiteral(yylex, $1.(*stringLiteralParts))
		bound.ExprOffset = yyS[yypt-1].offset

		bound.SetSpan(yyVAL.span)
		$$ = bound
		}
	| parameterToken followingKeyword
		{

		bound := &ast.FrameBound{}
		bound.BaseWindowFrameBound.Type = ast.Following
		bound.BaseWindowFrameBound.Expr = yyGetParser(yylex).newParamMarkerExpr(yyS[yypt-1].span)

		bound.SetSpan(yyVAL.span)
		$$ = bound
		}
	| intervalKeyword Expression TimeUnit followingKeyword
		{

		bound := &ast.FrameBound{}
		bound.BaseWindowFrameBound.Type = ast.Following
		bound.BaseWindowFrameBound.Expr = $2
		bound.BaseWindowFrameBound.Unit = syntaxIdent(yylex, $3, yyS[yypt-1].span)

		bound.SetSpan(yyVAL.span)
		$$ = bound
		}
	;

OverClauseOpt:
	/* EMPTY */
		{
		$$ = nil
		}
	| OverClause
		{
		spec := $1.(ast.WindowSpec)
		$$ = &spec
		}
	;

OverClause:
	overKeyword WindowNameOrSpec
		{
		windowSpec := $2.(ast.WindowSpec)
		windowSpec.SetSpan(yyVAL.span)
		$$ = windowSpec
		}
	;

WindowNameOrSpec:
	WindowName
		{

		windowSpec := ast.WindowSpec{}
		windowSpec.Name = syntaxIdent(yylex, $1, yyS[yypt].span)
		windowSpec.Ref = lex.Ident{Span: loc.InvalidSpan()}
		windowSpec.OnlyAlias = true

		windowSpec.SetSpan(yyVAL.span)
		$$ = windowSpec
		}
	| WindowSpec
		{
		$$ = $1.(ast.WindowSpec)
		}
	;

WindowFuncCall:
	rowNumberKeyword '(' ')' OverClause
		{

		expr := &ast.WindowFuncExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-3].span)
		expr.Spec = $4.(ast.WindowSpec)
		$$ = expr

		$$.(ast.ExprNode).SetSpan(yyVAL.span)
		}
	| rankKeyword '(' ')' OverClause
		{

		expr := &ast.WindowFuncExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-3].span)
		expr.Spec = $4.(ast.WindowSpec)
		$$ = expr

		$$.(ast.ExprNode).SetSpan(yyVAL.span)
		}
	| denseRankKeyword '(' ')' OverClause
		{

		expr := &ast.WindowFuncExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-3].span)
		expr.Spec = $4.(ast.WindowSpec)
		$$ = expr

		$$.(ast.ExprNode).SetSpan(yyVAL.span)
		}
	| cumeDistKeyword '(' ')' OverClause
		{

		expr := &ast.WindowFuncExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-3].span)
		expr.Spec = $4.(ast.WindowSpec)
		$$ = expr

		$$.(ast.ExprNode).SetSpan(yyVAL.span)
		}
	| percentRankKeyword '(' ')' OverClause
		{

		expr := &ast.WindowFuncExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-3].span)
		expr.Spec = $4.(ast.WindowSpec)
		$$ = expr

		$$.(ast.ExprNode).SetSpan(yyVAL.span)
		}
	| ntileKeyword '(' Expression ')' OverClause
		{

		expr := &ast.WindowFuncExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-4].span)
		expr.BaseCallExpr.Args = []ast.ExprNode{$3}
		expr.Spec = $5.(ast.WindowSpec)
		$$ = expr

		$$.(ast.ExprNode).SetSpan(yyVAL.span)
		}
	| leadKeyword '(' Expression LeadLagOffsetAndDefaultOpt ')' NullTreatmentOpt OverClause
		{

		args := []ast.ExprNode{$3}
		if $4 != nil {
			args = append(args, $4.([]ast.ExprNode)...)
		}
		expr := &ast.WindowFuncExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-6].span)
		expr.BaseCallExpr.Args = args
		expr.IgnoreNull = $6.(bool)
		expr.Spec = $7.(ast.WindowSpec)
		$$ = expr

		$$.(ast.ExprNode).SetSpan(yyVAL.span)
		}
	| lagKeyword '(' Expression LeadLagOffsetAndDefaultOpt ')' NullTreatmentOpt OverClause
		{

		args := []ast.ExprNode{$3}
		if $4 != nil {
			args = append(args, $4.([]ast.ExprNode)...)
		}
		expr := &ast.WindowFuncExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-6].span)
		expr.BaseCallExpr.Args = args
		expr.IgnoreNull = $6.(bool)
		expr.Spec = $7.(ast.WindowSpec)
		$$ = expr

		$$.(ast.ExprNode).SetSpan(yyVAL.span)
		}
	| firstValueKeyword '(' Expression ')' NullTreatmentOpt OverClause
		{

		expr := &ast.WindowFuncExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-5].span)
		expr.BaseCallExpr.Args = []ast.ExprNode{$3}
		expr.IgnoreNull = $5.(bool)
		expr.Spec = $6.(ast.WindowSpec)
		$$ = expr

		$$.(ast.ExprNode).SetSpan(yyVAL.span)
		}
	| lastValueKeyword '(' Expression ')' LastValueSuffixOpt
		{

		if window, ok := $5.(*lastValueWindow); ok {
			expr := &ast.WindowFuncExpr{}
			expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-4].span)
			expr.BaseCallExpr.Args = []ast.ExprNode{$3}
			expr.IgnoreNull = window.ignoreNull
			expr.Spec = window.spec
			$$ = expr

		} else {
			// MariaDB scalar LAST_VALUE without OVER: evaluates all arguments and returns the last.
			expr := &ast.FuncCallExpr{}
			expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-4].span)
			expr.BaseCallExpr.Args = []ast.ExprNode{$3}
			$$ = expr

		}
		$$.(ast.ExprNode).SetSpan(yyVAL.span)
		}
	| lastValueKeyword '(' Expression ',' ExpressionList ')'
		{

		// MariaDB scalar LAST_VALUE without OVER: evaluates all arguments and returns the last.
		args := append([]ast.ExprNode{$3}, $5...)
		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-5].span)
		expr.BaseCallExpr.Args = args
		$$ = expr

		$$.(ast.ExprNode).SetSpan(yyVAL.span)
		}
	| nthValueKeyword '(' Expression ',' Expression ')' FromFirstLastOpt NullTreatmentOpt OverClause
		{

		expr := &ast.WindowFuncExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-8].span)
		expr.BaseCallExpr.Args = []ast.ExprNode{$3, $5}
		expr.FromLast = $7.(bool)
		expr.IgnoreNull = $8.(bool)
		expr.Spec = $9.(ast.WindowSpec)
		$$ = expr

		$$.(ast.ExprNode).SetSpan(yyVAL.span)
		}
	;

LeadLagOffsetAndDefaultOpt:
	/* EMPTY */
		{
		$$ = nil
		}
	| ',' Expression LeadLagDefaultOpt
		{
		args := []ast.ExprNode{$2}
		if $3 != nil {
			args = append(args, $3.(ast.ExprNode))
		}
		$$ = args
		}
	;

LeadLagDefaultOpt:
	/* EMPTY */
		{
		$$ = nil
		}
	| ',' Expression
		{
		$$ = $2
		}
	;

NullTreatmentOpt:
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
LastValueSuffixOpt:
	/* EMPTY */
		{
		$$ = nil
		}
	| OverClause
		{
		$$ = &lastValueWindow{spec: $1.(ast.WindowSpec)}
		}
	| respectNullsToken OverClause
		{
		$$ = &lastValueWindow{spec: $2.(ast.WindowSpec)}
		}
	| ignoreNullsToken OverClause
		{
		$$ = &lastValueWindow{spec: $2.(ast.WindowSpec), ignoreNull: true}
		}
	;

FromFirstLastOpt:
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

WindowFrameExclusionOpt:
	/* EMPTY */
		{
		$$ = nil
		}
	| excludeKeyword currentKeyword rowKeyword
		{

		frame := &ast.FrameClause{}
		frame.BaseWindowFrameClause.Exclusion = pkast.WindowFrameExcludeCurrentRow
		frame.ExclusionOffset = yyS[yypt-2].offset
		$$ = frame
		}
	| excludeKeyword groupKeyword
		{

		frame := &ast.FrameClause{}
		frame.BaseWindowFrameClause.Exclusion = pkast.WindowFrameExcludeGroup
		frame.ExclusionOffset = yyS[yypt-1].offset
		$$ = frame
		}
	| excludeKeyword tiesKeyword
		{

		frame := &ast.FrameClause{}
		frame.BaseWindowFrameClause.Exclusion = pkast.WindowFrameExcludeTies
		frame.ExclusionOffset = yyS[yypt-1].offset
		$$ = frame
		}
	| excludeKeyword noKeyword othersKeyword
		{

		frame := &ast.FrameClause{}
		frame.BaseWindowFrameClause.Exclusion = pkast.WindowFrameExcludeNoOthers
		frame.ExclusionOffset = yyS[yypt-2].offset
		$$ = frame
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

ColumnRef:
	Identifier
		{

		var name ast.QualifiedName = syntaxName(syntaxIdent(yylex, $1, yyS[yypt].span))
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.ColumnRef{}
		expr.BaseColumnRef.Name = name

		expr.SetSpan(resultSpan)
		$$ = (*ast.ColumnRef)(expr)
		}
	| windowKeyword
		{

		var name ast.QualifiedName = syntaxName(syntaxIdent(yylex, $1, yyS[yypt].span))
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.ColumnRef{}
		expr.BaseColumnRef.Name = name

		expr.SetSpan(resultSpan)
		$$ = (*ast.ColumnRef)(expr)
		}
	| rankKeyword %prec emptyPrecedence
		{

		var name ast.QualifiedName = syntaxName(syntaxIdent(yylex, $1, yyS[yypt].span))
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.ColumnRef{}
		expr.BaseColumnRef.Name = name

		expr.SetSpan(resultSpan)
		$$ = (*ast.ColumnRef)(expr)
		}
	| Identifier '.' Identifier
		{

		var name ast.QualifiedName = syntaxName(syntaxIdent(yylex, $1, yyS[yypt-2].span), syntaxIdent(yylex, $3, yyS[yypt].span))
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.ColumnRef{}
		expr.BaseColumnRef.Name = name

		expr.SetSpan(resultSpan)
		$$ = (*ast.ColumnRef)(expr)
		}
	| '.' Identifier '.' Identifier
		{

		var name ast.QualifiedName = syntaxName(syntaxIdent(yylex, $2, yyS[yypt-2].span), syntaxIdent(yylex, $4, yyS[yypt].span))
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.ColumnRef{}
		expr.BaseColumnRef.Name = name

		expr.SetSpan(resultSpan)
		$$ = (*ast.ColumnRef)(expr)
		}
	| Identifier '.' Identifier '.' Identifier
		{

		var name ast.QualifiedName = syntaxName(syntaxIdent(yylex, $1, yyS[yypt-4].span), syntaxIdent(yylex, $3, yyS[yypt-2].span), syntaxIdent(yylex, $5, yyS[yypt].span))
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.ColumnRef{}
		expr.BaseColumnRef.Name = name

		expr.SetSpan(resultSpan)
		$$ = (*ast.ColumnRef)(expr)
		}
	;

SimpleExpr:
	ColumnRef
	| FunctionCallKeyword
	| FunctionCallNonKeyword
	| FunctionCallGeneric
	| intervalKeyword Expression TimeUnit '+' Expression %prec intervalKeyword
		{

		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, "DATE_ADD", loc.InvalidSpan())
		expr.BaseCallExpr.Args = []ast.ExprNode{$5, $2}
		expr.Unit = syntaxIdent(yylex, $3, yyS[yypt-3].span)
		expr.IntervalFirst = true
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| cubeKeyword '(' ExpressionListOpt ')'
		{

		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-3].span)
		expr.BaseCallExpr.Args = $3
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| rollupKeyword '(' ExpressionListOpt ')'
		{

		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-3].span)
		expr.BaseCallExpr.Args = $3
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| SimpleExpr collateKeyword StringName %prec unaryMinusPrecedence
		{

		expr := &ast.CollateExpr{}
		expr.Expr = $1
		expr.Collation = $3.(string)
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| WindowFuncCall
		{
		$$ = $1.(ast.ExprNode)
		}
	/* https://dev.mysql.com/doc/refman/8.0/en/fulltext-search.html */
	| matchKeyword '(' ColumnNameList ')' againstKeyword '(' BitExpr MatchAgainstOpt ')'
		{

		expr := &ast.MatchAgainst{}
		expr.Columns = $3.([]ast.QualifiedName)
		expr.Expr = $7

		switch $8.(int) {
		case 1:
			expr.Modifier = ast.MatchAgainstBoolean
		case 2:
			expr.QueryExpansion = true
		}
		$$ = expr
		expr.SetSpan(yyVAL.span)
		}
	| Literal
	| parameterToken
		{
		$$ = yyGetParser(yylex).newParamMarkerExpr(yyS[yypt].span)
		}
	| Variable
	| SumExpr
	| '!' SimpleExpr %prec unaryMinusPrecedence
		{

		expr := &ast.UnaryOperationExpr{}
		expr.BaseUnaryExpr.Op = pkast.Operator(opcode.Not)
		expr.BaseUnaryExpr.Expr = $2
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| '~' SimpleExpr %prec unaryMinusPrecedence
		{

		expr := &ast.UnaryOperationExpr{}
		expr.BaseUnaryExpr.Op = pkast.Operator(opcode.BitNeg)
		expr.BaseUnaryExpr.Expr = $2
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| '-' SimpleExpr %prec unaryMinusPrecedence
		{

		expr := &ast.UnaryOperationExpr{}
		expr.BaseUnaryExpr.Op = pkast.Operator(opcode.Minus)
		expr.BaseUnaryExpr.Expr = $2
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| '+' SimpleExpr %prec unaryMinusPrecedence
		{

		expr := &ast.UnaryOperationExpr{}
		expr.BaseUnaryExpr.Op = pkast.Operator(opcode.Plus)
		expr.BaseUnaryExpr.Expr = $2
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| SimpleExpr concatenationToken SimpleExpr
		{

		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, ast.Concat, loc.InvalidSpan())
		expr.BaseCallExpr.Args = []ast.ExprNode{$1, $3}
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| highPrecedenceNotToken SimpleExpr %prec unaryMinusPrecedence
		{

		expr := &ast.UnaryOperationExpr{}
		expr.BaseUnaryExpr.Op = pkast.Operator(opcode.Not)
		expr.BaseUnaryExpr.Expr = $2
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| SubSelect %prec emptyPrecedence /* Complete nested query parentheses before treating the subquery as a scalar. */
	| '(' Expression ')'
		{

		startOffset := yyGetParser(yylex).startOffset(&yyS[yypt-1])
		endOffset := yyGetParser(yylex).endOffset(&yyS[yypt])
		innerExpr := $2
		innerExpr.SetText(yyGetParser(yylex).src[startOffset:endOffset])
		expr := &ast.ParenthesesExpr{}
		expr.Expr = innerExpr
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| '(' ExpressionList ',' Expression ')'
		{

		values := append($2, $4)
		expr := &ast.RowExpr{}
		expr.BaseRowExpr.Items = values
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| rowKeyword '(' ExpressionList ',' Expression ')'
		{

		values := append($3, $5)
		expr := &ast.RowExpr{}
		expr.BaseRowExpr.Items = values
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| existsKeyword SubSelect
		{

		sq := $2.(*ast.SubqueryExpr)
		expr := &ast.ExistsSubqueryExpr{}
		expr.Sel = sq
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| binaryKeyword SimpleExpr %prec unaryMinusPrecedence
		{

		// See https://dev.mysql.com/doc/refman/5.7/en/cast-functions.html#operator_binary
		expr := &ast.FuncCastExpr{}
		expr.Expr = $2
		expr.Type = syntaxTypeNode(yylex, ast.NewTypeName("BINARY"), yyS[yypt-1].span)
		expr.FunctionType = ast.CastBinaryOperator
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| castFunction '(' Expression asKeyword CastType ')'
		{

		/* See https://dev.mysql.com/doc/refman/5.7/en/cast-functions.html#function_cast */
		expr := &ast.FuncCastExpr{}
		expr.Expr = $3
		expr.Type = syntaxTypeNode(yylex, $5.(*ast.TypeName), yyS[yypt-1].span)
		expr.FunctionType = ast.CastFunction
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| castFunction '(' Expression CastTimeZone asKeyword CastDatetimeType ')'
		{

		/* AT TIME ZONE / AT LOCAL may only target DATETIME[(fsp)]. */
		expr := &ast.FuncCastExpr{}
		expr.Expr = $3
		expr.Type = syntaxTypeNode(yylex, $6.(*ast.TypeName), yyS[yypt-1].span)
		expr.FunctionType = ast.CastFunction
		expr.TimeZone = $4.(*ast.CastTimeZone)
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| caseKeyword ExpressionOpt WhenClauseList ElseOpt endKeyword
		{

		expr := &ast.CaseExpr{}
		expr.WhenClauses = $3.([]*ast.WhenClause)

		if $2 != nil {
			expr.Value = $2
		}
		if $4 != nil {
			expr.ElseClause = $4.(ast.ExprNode)
		}
		expr.SetSpan(yyVAL.span)
		$$ = expr
		}
	| convertKeyword '(' Expression ',' CastType ')'
		{

		// See https://dev.mysql.com/doc/refman/5.7/en/cast-functions.html#function_convert
		expr := &ast.FuncCastExpr{}
		expr.Expr = $3
		expr.Type = syntaxTypeNode(yylex, $5.(*ast.TypeName), yyS[yypt-1].span)
		expr.FunctionType = ast.CastConvertFunction
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| convertKeyword '(' Expression usingKeyword CharsetName ')'
		{

		// See https://dev.mysql.com/doc/refman/5.7/en/cast-functions.html#function_convert
		charset := $5.(lex.Ident)
		charset.Name = charsetName(charset)
		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-5].span)
		expr.BaseCallExpr.Args = []ast.ExprNode{$3}
		expr.Charset = charset
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| defaultKeyword '(' ColumnRef ')'
		{

		expr := &ast.DefaultExpr{}
		expr.Name = $3.(*ast.ColumnRef).Name
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| valuesKeyword '(' ColumnRef ')' %prec belowInsertValuesPrecedence
		{

		expr := &ast.ValuesExpr{}
		expr.Column = $3.(*ast.ColumnRef)
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| valueKeyword '(' ColumnRef ')'
		{

		expr := &ast.ValuesExpr{}
		expr.Column = $3.(*ast.ColumnRef)
		expr.Singular = true
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| ColumnRef jsonExtractToken stringLiteralToken
		{

		pathLiteral := stringLiteral(yylex, $3, yyS[yypt].span)
		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, ast.JSONExtract, loc.InvalidSpan())
		expr.BaseCallExpr.Args = []ast.ExprNode{$1, pathLiteral}
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| ColumnRef jsonUnquoteExtractToken stringLiteralToken
		{

		pathLiteral := stringLiteral(yylex, $3, yyS[yypt].span)
		extractExpr := &ast.FuncCallExpr{}
		extractExpr.BaseCallExpr.Name = functionName(yylex, ast.JSONExtract, loc.InvalidSpan())
		extractExpr.BaseCallExpr.Args = []ast.ExprNode{$1, pathLiteral}

		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, ast.JSONUnquote, loc.InvalidSpan())
		expr.BaseCallExpr.Args = []ast.ExprNode{extractExpr}
		$$ = expr

		$$.SetSpan(yyVAL.span)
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

SetQuantifierDefaultAllOpt:
	/* EMPTY */
		{
		$$ = false
		}
	| SetQuantifier
	;

SetQuantifierDefaultDistinctOpt:
	/* EMPTY */
		{
		$$ = true
		}
	| SetQuantifier
	;

AggregateQuantifierOpt:
	SetQuantifierDefaultAllOpt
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

EmptyParensOpt:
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
	FunctionNameConflict '(' ExpressionListOpt ')'
		{

		args := $3
		if err := validateFunctionCall($1, args); err != nil {
			yyAppendErr(yylex, yyErrorf(yylex, "%v", err))
			return 1
		}
		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-3].span)
		expr.BaseCallExpr.Args = args
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| intervalKeyword '(' Expression ',' ExpressionList ')'
		{

		args := append([]ast.ExprNode{$3}, $5...)
		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-5].span)
		expr.BaseCallExpr.Args = args
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| SpatialFunctionName '(' ExpressionListOpt ')'
		{

		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-3].span)
		expr.BaseCallExpr.Args = $3
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| userFunction '(' ExpressionListOpt ')'
		{

		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-3].span)
		expr.BaseCallExpr.Args = $3
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| FunctionNameWithOptionalParens EmptyParensOpt
		{

		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-1].span)
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| currentDateFunction '(' ')'
		{

		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-2].span)
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| FunctionNameDatetimePrecision FuncDatetimePrecOpt
		{

		args := []ast.ExprNode{}
		if $2 != nil {
			args = append(args, $2.(ast.ExprNode))
		}
		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-1].span)
		expr.BaseCallExpr.Args = args
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| charKeyword '(' ExpressionList ')'
		{

		nilVal := syntaxLiteral(yylex, pkast.LiteralNull, "null", loc.InvalidSpan())
		args := $3
		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, ast.CharFunc, yyS[yypt-3].span)
		expr.BaseCallExpr.Args = append(args, nilVal)
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| charKeyword '(' ExpressionList usingKeyword CharsetName ')'
		{

		charset := stringLiteral(yylex, charsetName($5.(lex.Ident)), yyS[yypt-1].span)
		args := $3
		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, ast.CharFunc, yyS[yypt-5].span)
		expr.BaseCallExpr.Args = append(args, charset)
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| dateKeyword stringLiteralToken
		{

		literal := stringLiteral(yylex, $2, yyS[yypt].span)
		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, ast.DateLiteral, yyS[yypt-1].span)
		expr.BaseCallExpr.Args = []ast.ExprNode{literal}
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| timeKeyword stringLiteralToken
		{

		literal := stringLiteral(yylex, $2, yyS[yypt].span)
		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, ast.TimeLiteral, yyS[yypt-1].span)
		expr.BaseCallExpr.Args = []ast.ExprNode{literal}
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| timestampKeyword stringLiteralToken
		{

		literal := stringLiteral(yylex, $2, yyS[yypt].span)
		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, ast.TimestampLiteral, yyS[yypt-1].span)
		expr.BaseCallExpr.Args = []ast.ExprNode{literal}
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| insertKeyword '(' ExpressionListOpt ')'
		{

		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, ast.InsertFunc, yyS[yypt-3].span)
		expr.BaseCallExpr.Args = $3
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| modKeyword '(' BitExpr ',' BitExpr ')'
		{

		expr := &ast.BinaryOperationExpr{}
		expr.BaseBinaryExpr.Op = pkast.Operator(opcode.Mod)
		expr.BaseBinaryExpr.Left = $3
		expr.BaseBinaryExpr.Right = $5
		$$ = expr
		}
	| passwordKeyword '(' ExpressionListOpt ')'
		{

		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, ast.PasswordFunc, yyS[yypt-3].span)
		expr.BaseCallExpr.Args = $3
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	;

FunctionCallNonKeyword:
	weightStringKeyword '(' Expression WeightStringAsOpt WeightStringLevelOpt ')'
		{
		expr := $4.(*ast.WeightStringExpr)
		level := $5.(*ast.WeightStringExpr)
		if expr.CastType == ast.WeightStringCastBinary && level.HasLevel {
			yyAppendErr(yylex, yyErrorf(yylex, "WEIGHT_STRING AS BINARY does not allow LEVEL"))
			return 1
		}
		expr.Expr = $3
		expr.Levels = level.Levels
		expr.LevelRange = level.LevelRange
		expr.HasLevel = level.HasLevel
		expr.Level = level.Level
		expr.LevelOrder = level.LevelOrder
		expr.Reverse = level.Reverse
		$$ = expr
		$$.SetSpan(yyVAL.span)
		}
	| weightStringKeyword '(' Expression ',' WeightStringParam ',' WeightStringParam ',' WeightStringParam ')'
		{

		expr := &ast.WeightStringExpr{}
		expr.Expr = $3
		expr.Params = []ast.ExprNode{$5, $7, $9}
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| currentTimeFunction '(' FuncDatetimePrecListOpt ')'
		{

		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-3].span)
		expr.BaseCallExpr.Args = $3.([]ast.ExprNode)
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| sysDateFunction '(' FuncDatetimePrecListOpt ')'
		{

		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-3].span)
		expr.BaseCallExpr.Args = $3.([]ast.ExprNode)
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| FunctionNameDateArithMultiForms '(' Expression ',' Expression ')'
		{

		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-5].span)
		expr.BaseCallExpr.Args = []ast.ExprNode{
			$3,
			$5,
		}
		expr.Unit = syntaxIdent(yylex, "DAY", loc.InvalidSpan())
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| FunctionNameDateArithMultiForms '(' Expression ',' intervalKeyword Expression TimeUnit ')'
		{

		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-7].span)
		expr.BaseCallExpr.Args = []ast.ExprNode{
			$3,
			$6,
		}
		expr.Unit = syntaxIdent(yylex, $7, yyS[yypt-1].span)
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| FunctionNameDateArith '(' Expression ',' intervalKeyword Expression TimeUnit ')'
		{

		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-7].span)
		expr.BaseCallExpr.Args = []ast.ExprNode{
			$3,
			$6,
		}
		expr.Unit = syntaxIdent(yylex, $7, yyS[yypt-1].span)
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| extractFunction '(' TimeUnit fromKeyword Expression ')'
		{

		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-5].span)
		expr.BaseCallExpr.Args = []ast.ExprNode{$5}
		expr.Unit = syntaxIdent(yylex, $3, yyS[yypt-3].span)
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| getFormatKeyword '(' GetFormatSelector ',' Expression ')'
		{

		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-5].span)
		expr.BaseCallExpr.Args = []ast.ExprNode{$5}
		expr.FormatSelector = syntaxIdent(yylex, $3, yyS[yypt-3].span)
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| positionFunction '(' BitExpr inKeyword Expression ')'
		{

		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-5].span)
		expr.BaseCallExpr.Args = []ast.ExprNode{$3, $5}
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| substringFunction '(' Expression ',' Expression ')'
		{

		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-5].span)
		expr.BaseCallExpr.Args = []ast.ExprNode{$3, $5}
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| substringFunction '(' Expression fromKeyword Expression ')'
		{

		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-5].span)
		expr.BaseCallExpr.Args = []ast.ExprNode{$3, $5}
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| substringFunction '(' Expression ',' Expression ',' Expression ')'
		{

		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-7].span)
		expr.BaseCallExpr.Args = []ast.ExprNode{$3, $5, $7}
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| substringFunction '(' Expression fromKeyword Expression forKeyword Expression ')'
		{

		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-7].span)
		expr.BaseCallExpr.Args = []ast.ExprNode{$3, $5, $7}
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| timestampaddKeyword '(' TimestampUnit ',' Expression ',' Expression ')'
		{

		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-7].span)
		expr.BaseCallExpr.Args = []ast.ExprNode{$5, $7}
		expr.Unit = syntaxIdent(yylex, $3, yyS[yypt-5].span)
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| timestampdiffKeyword '(' TimestampUnit ',' Expression ',' Expression ')'
		{

		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-7].span)
		expr.BaseCallExpr.Args = []ast.ExprNode{$5, $7}
		expr.Unit = syntaxIdent(yylex, $3, yyS[yypt-5].span)
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| trimFunction '(' Expression ')'
		{

		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-3].span)
		expr.BaseCallExpr.Args = []ast.ExprNode{$3}
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| trimFunction '(' Expression fromKeyword Expression ')'
		{

		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-5].span)
		expr.BaseCallExpr.Args = []ast.ExprNode{$5, $3}
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| trimFunction '(' TrimDirection fromKeyword Expression ')'
		{

		nilVal := syntaxLiteral(yylex, pkast.LiteralNull, "null", loc.InvalidSpan())
		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-5].span)
		expr.BaseCallExpr.Args = []ast.ExprNode{$5, nilVal}
		expr.TrimDirection = $3.(ast.TrimDirectionType)
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| trimFunction '(' TrimDirection Expression fromKeyword Expression ')'
		{

		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-6].span)
		expr.BaseCallExpr.Args = []ast.ExprNode{$6, $4}
		expr.TrimDirection = $3.(ast.TrimDirectionType)
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	;

WeightStringAsOpt:
		{
		/* EMPTY */
		$$ = &ast.WeightStringExpr{}
		}
	| asKeyword charKeyword '(' WeightStringLength ')'
		{

		expr := &ast.WeightStringExpr{}
		expr.CastType = ast.WeightStringCastChar
		expr.Length = $4.(uint64)
		$$ = expr
		}
	| asKeyword binaryKeyword '(' WeightStringLength ')'
		{

		expr := &ast.WeightStringExpr{}
		expr.CastType = ast.WeightStringCastBinary
		expr.Length = $4.(uint64)
		$$ = expr
		}
	;

WeightStringLevelOpt:
		{
		/* EMPTY */
		$$ = &ast.WeightStringExpr{}
		}
	| levelKeyword WeightStringLevelList
		{

		levels := $2.([]ast.WeightStringLevel)
		first := levels[0]
		expr := &ast.WeightStringExpr{}
		expr.HasLevel = true
		expr.Levels = levels
		expr.Level = first.Number
		expr.LevelOrder = first.Order
		expr.Reverse = first.Reverse
		$$ = expr
		}
	| levelKeyword UnsignedInteger '-' UnsignedInteger
		{

		expr := &ast.WeightStringExpr{}
		expr.HasLevel = true
		expr.Level = $2.(uint64)
		levelRange := &ast.WeightStringLevelRange{}
		levelRange.Start = $2.(uint64)
		levelRange.End = $4.(uint64)
		expr.LevelRange = levelRange
		$$ = expr
		}
	;

WeightStringLevelList:
	WeightStringLevelItem
		{
		$$ = []ast.WeightStringLevel{$1.(ast.WeightStringLevel)}
		}
	| WeightStringLevelList ',' WeightStringLevelItem
		{
		$$ = append($1.([]ast.WeightStringLevel), $3.(ast.WeightStringLevel))
		}
	;

WeightStringLevelItem:
	UnsignedInteger WeightStringLevelFlagsOpt
		{

		flags := $2.(int)
		weightStringLevel := ast.WeightStringLevel{}
		weightStringLevel.Number = $1.(uint64)

		if flags&1 != 0 {
			weightStringLevel.Order = ast.WeightStringLevelOrderAsc
		} else if flags&2 != 0 {
			weightStringLevel.Order = ast.WeightStringLevelOrderDesc
		}
		weightStringLevel.Reverse = flags&4 != 0
		$$ = weightStringLevel
		}
	;

WeightStringLevelFlagsOpt:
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
		{
		value := $1.(uint64)
		if value == 0 {
			yyAppendErr(yylex, yyErrorf(yylex, "length must be greater than zero"))
			return 1
		}
		$$ = value
		}
	| hexLiteralToken
		{
		value, err := hexInteger(yyDollar[1].text, true)
		if err != nil || value == 0 {
			yyAppendErr(yylex, yyErrorf(yylex, "expected a positive integer length"))
			return 1
		}
		$$ = value
		}
	;

UnsignedInteger:
	LengthNum
	| HexInteger
	;

HexInteger:
	hexLiteralToken
		{
		value, err := hexInteger(yyDollar[1].text, false)
		if err != nil {
			yyAppendErr(yylex, yyErrorf(yylex, "%v", err))
			return 1
		}
		$$ = value
		}
	;

WeightStringParam:
	NumLiteral
		{
		$$ = $1.(ast.ExprNode)
		}
	| hexLiteralToken
		{
		value, err := hexInteger(yyDollar[1].text, true)
		if err != nil {
			yyAppendErr(yylex, yyErrorf(yylex, "%v", err))
			return 1
		}
		$$ = numericLiteral(yylex, value, yyS[yypt].span)
		}
	| '+' NumLiteral
		{

		expr := &ast.UnaryOperationExpr{}
		expr.BaseUnaryExpr.Op = pkast.Operator(opcode.Plus)
		expr.BaseUnaryExpr.Expr = $2.(ast.ExprNode)
		$$ = expr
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

SumExpr:
	avgKeyword '(' AggregateQuantifierOpt Expression ')' OverClauseOpt
		{

		if $6 != nil {
			expr := &ast.WindowFuncExpr{}
			expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-5].span)
			expr.BaseCallExpr.Args = []ast.ExprNode{$4}
			expr.Distinct = $3.(bool)
			expr.Spec = *($6.(*ast.WindowSpec))
			$$ = expr

		} else {
			expr := &ast.AggregateFuncExpr{}
			expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-5].span)
			expr.BaseCallExpr.Args = []ast.ExprNode{$4}
			expr.Distinct = $3.(bool)
			$$ = expr

		}
		$$.(ast.ExprNode).SetSpan(yyVAL.span)
		}
	| bitAndFunction '(' Expression ')' OverClauseOpt
		{

		if $5 != nil {
			expr := &ast.WindowFuncExpr{}
			expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-4].span)
			expr.BaseCallExpr.Args = []ast.ExprNode{$3}
			expr.Spec = *($5.(*ast.WindowSpec))
			$$ = expr

		} else {
			expr := &ast.AggregateFuncExpr{}
			expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-4].span)
			expr.BaseCallExpr.Args = []ast.ExprNode{$3}
			$$ = expr

		}
		$$.(ast.ExprNode).SetSpan(yyVAL.span)
		}
	| bitAndFunction '(' allKeyword Expression ')' OverClauseOpt
		{

		if $6 != nil {
			expr := &ast.WindowFuncExpr{}
			expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-5].span)
			expr.BaseCallExpr.Args = []ast.ExprNode{$4}
			expr.Spec = *($6.(*ast.WindowSpec))
			$$ = expr

		} else {
			expr := &ast.AggregateFuncExpr{}
			expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-5].span)
			expr.BaseCallExpr.Args = []ast.ExprNode{$4}
			$$ = expr

		}
		$$.(ast.ExprNode).SetSpan(yyVAL.span)
		}
	| bitOrFunction '(' Expression ')' OverClauseOpt
		{

		if $5 != nil {
			expr := &ast.WindowFuncExpr{}
			expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-4].span)
			expr.BaseCallExpr.Args = []ast.ExprNode{$3}
			expr.Spec = *($5.(*ast.WindowSpec))
			$$ = expr

		} else {
			expr := &ast.AggregateFuncExpr{}
			expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-4].span)
			expr.BaseCallExpr.Args = []ast.ExprNode{$3}
			$$ = expr

		}
		$$.(ast.ExprNode).SetSpan(yyVAL.span)
		}
	| bitOrFunction '(' allKeyword Expression ')' OverClauseOpt
		{

		if $6 != nil {
			expr := &ast.WindowFuncExpr{}
			expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-5].span)
			expr.BaseCallExpr.Args = []ast.ExprNode{$4}
			expr.Spec = *($6.(*ast.WindowSpec))
			$$ = expr

		} else {
			expr := &ast.AggregateFuncExpr{}
			expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-5].span)
			expr.BaseCallExpr.Args = []ast.ExprNode{$4}
			$$ = expr

		}
		$$.(ast.ExprNode).SetSpan(yyVAL.span)
		}
	| bitXorFunction '(' Expression ')' OverClauseOpt
		{

		if $5 != nil {
			expr := &ast.WindowFuncExpr{}
			expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-4].span)
			expr.BaseCallExpr.Args = []ast.ExprNode{$3}
			expr.Spec = *($5.(*ast.WindowSpec))
			$$ = expr

		} else {
			expr := &ast.AggregateFuncExpr{}
			expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-4].span)
			expr.BaseCallExpr.Args = []ast.ExprNode{$3}
			$$ = expr

		}
		$$.(ast.ExprNode).SetSpan(yyVAL.span)
		}
	| bitXorFunction '(' allKeyword Expression ')' OverClauseOpt
		{

		if $6 != nil {
			expr := &ast.WindowFuncExpr{}
			expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-5].span)
			expr.BaseCallExpr.Args = []ast.ExprNode{$4}
			expr.Spec = *($6.(*ast.WindowSpec))
			$$ = expr

		} else {
			expr := &ast.AggregateFuncExpr{}
			expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-5].span)
			expr.BaseCallExpr.Args = []ast.ExprNode{$4}
			$$ = expr

		}
		$$.(ast.ExprNode).SetSpan(yyVAL.span)
		}
	| countFunction '(' DistinctKeyword ExpressionList ')' OverClauseOpt
		{

		if $6 != nil {
			expr := &ast.WindowFuncExpr{}
			expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-5].span)
			expr.BaseCallExpr.Args = $4
			expr.Distinct = true
			expr.Spec = *($6.(*ast.WindowSpec))
			$$ = expr

		} else {
			expr := &ast.AggregateFuncExpr{}
			expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-5].span)
			expr.BaseCallExpr.Args = $4
			expr.Distinct = true
			$$ = expr

		}
		$$.(ast.ExprNode).SetSpan(yyVAL.span)
		}
	| countFunction '(' allKeyword Expression ')' OverClauseOpt
		{

		if $6 != nil {
			expr := &ast.WindowFuncExpr{}
			expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-5].span)
			expr.BaseCallExpr.Args = []ast.ExprNode{$4}
			expr.Spec = *($6.(*ast.WindowSpec))
			$$ = expr

		} else {
			expr := &ast.AggregateFuncExpr{}
			expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-5].span)
			expr.BaseCallExpr.Args = []ast.ExprNode{$4}
			$$ = expr

		}
		$$.(ast.ExprNode).SetSpan(yyVAL.span)
		}
	| countFunction '(' Expression ')' OverClauseOpt
		{

		if $5 != nil {
			expr := &ast.WindowFuncExpr{}
			expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-4].span)
			expr.BaseCallExpr.Args = []ast.ExprNode{$3}
			expr.Spec = *($5.(*ast.WindowSpec))
			$$ = expr

		} else {
			expr := &ast.AggregateFuncExpr{}
			expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-4].span)
			expr.BaseCallExpr.Args = []ast.ExprNode{$3}
			$$ = expr

		}
		$$.(ast.ExprNode).SetSpan(yyVAL.span)
		}
	| countFunction '(' '*' ')' OverClauseOpt
		{

		if $5 != nil {
			expr := &ast.WindowFuncExpr{}
			expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-4].span)
			expr.Star = true
			expr.Spec = *($5.(*ast.WindowSpec))
			$$ = expr

		} else {
			expr := &ast.AggregateFuncExpr{}
			expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-4].span)
			expr.Star = true
			$$ = expr

		}
		$$.(ast.ExprNode).SetSpan(yyVAL.span)
		}
	| groupConcatFunction '(' AggregateQuantifierOpt ExpressionList OrderByClauseOpt GroupConcatSeparatorOpt SelectLimitOpt ')' OverClauseOpt
		{

		args := $4
		if $9 != nil {
			expr := &ast.WindowFuncExpr{}
			expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-8].span)
			expr.BaseCallExpr.Args = args
			expr.Distinct = $3.(bool)
			expr.Spec = *($9.(*ast.WindowSpec))

			if $5 != nil {
				expr.OrderBy = $5.(*ast.OrderByClause)
			}
			if $6 != nil {
				expr.Separator = $6.(ast.ExprNode)
			}
			if $7 != nil {
				expr.Limit = $7.(*ast.Limit)
			}
			$$ = expr
		} else {
			expr := &ast.AggregateFuncExpr{}
			expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-8].span)
			expr.BaseCallExpr.Args = args
			expr.Distinct = $3.(bool)

			if $5 != nil {
				expr.OrderBy = $5.(*ast.OrderByClause)
			}
			if $6 != nil {
				expr.Separator = $6.(ast.ExprNode)
			}
			if $7 != nil {
				expr.Limit = $7.(*ast.Limit)
			}
			$$ = expr
		}
		$$.(ast.ExprNode).SetSpan(yyVAL.span)
		}
	| jsonArrayAggregateFunction '(' AggregateQuantifierOpt Expression OrderByClauseOpt SelectLimitOpt ')' OverClauseOpt
		{

		if $8 != nil {
			if $3.(bool) || $5 != nil || $6 != nil {
				yyAppendErr(yylex, yyErrorf(yylex, "JSON_ARRAYAGG window calls do not accept DISTINCT, ORDER BY, or LIMIT"))
				return 1
			}
			expr := &ast.WindowFuncExpr{}
			expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-7].span)
			expr.BaseCallExpr.Args = []ast.ExprNode{$4}
			expr.Spec = *($8.(*ast.WindowSpec))
			$$ = expr

		} else {
			expr := &ast.AggregateFuncExpr{}
			expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-7].span)
			expr.BaseCallExpr.Args = []ast.ExprNode{$4}
			expr.Distinct = $3.(bool)

			if $5 != nil {
				expr.OrderBy = $5.(*ast.OrderByClause)
			}
			if $6 != nil {
				expr.Limit = $6.(*ast.Limit)
			}
			$$ = expr
		}
		$$.(ast.ExprNode).SetSpan(yyVAL.span)
		}
	| maxFunction '(' AggregateQuantifierOpt Expression ')' OverClauseOpt
		{

		if $6 != nil {
			expr := &ast.WindowFuncExpr{}
			expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-5].span)
			expr.BaseCallExpr.Args = []ast.ExprNode{$4}
			expr.Distinct = $3.(bool)
			expr.Spec = *($6.(*ast.WindowSpec))
			$$ = expr

		} else {
			expr := &ast.AggregateFuncExpr{}
			expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-5].span)
			expr.BaseCallExpr.Args = []ast.ExprNode{$4}
			expr.Distinct = $3.(bool)
			$$ = expr

		}
		$$.(ast.ExprNode).SetSpan(yyVAL.span)
		}
	| minFunction '(' AggregateQuantifierOpt Expression ')' OverClauseOpt
		{

		if $6 != nil {
			expr := &ast.WindowFuncExpr{}
			expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-5].span)
			expr.BaseCallExpr.Args = []ast.ExprNode{$4}
			expr.Distinct = $3.(bool)
			expr.Spec = *($6.(*ast.WindowSpec))
			$$ = expr

		} else {
			expr := &ast.AggregateFuncExpr{}
			expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-5].span)
			expr.BaseCallExpr.Args = []ast.ExprNode{$4}
			expr.Distinct = $3.(bool)
			$$ = expr

		}
		$$.(ast.ExprNode).SetSpan(yyVAL.span)
		}
	| sumFunction '(' AggregateQuantifierOpt Expression ')' OverClauseOpt
		{

		if $6 != nil {
			expr := &ast.WindowFuncExpr{}
			expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-5].span)
			expr.BaseCallExpr.Args = []ast.ExprNode{$4}
			expr.Distinct = $3.(bool)
			expr.Spec = *($6.(*ast.WindowSpec))
			$$ = expr

		} else {
			expr := &ast.AggregateFuncExpr{}
			expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-5].span)
			expr.BaseCallExpr.Args = []ast.ExprNode{$4}
			expr.Distinct = $3.(bool)
			$$ = expr

		}
		$$.(ast.ExprNode).SetSpan(yyVAL.span)
		}
	| populationStandardDeviationFunction '(' AggregateQuantifierOpt Expression ')' OverClauseOpt
		{

		if $6 != nil {
			expr := &ast.WindowFuncExpr{}
			expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-5].span)
			expr.BaseCallExpr.Args = []ast.ExprNode{$4}
			expr.Distinct = $3.(bool)
			expr.Spec = *($6.(*ast.WindowSpec))
			$$ = expr

		} else {
			expr := &ast.AggregateFuncExpr{}
			expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-5].span)
			expr.BaseCallExpr.Args = []ast.ExprNode{$4}
			expr.Distinct = $3.(bool)
			$$ = expr

		}
		$$.(ast.ExprNode).SetSpan(yyVAL.span)
		}
	| sampleStandardDeviationFunction '(' AggregateQuantifierOpt Expression ')' OverClauseOpt
		{

		if $6 != nil {
			expr := &ast.WindowFuncExpr{}
			expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-5].span)
			expr.BaseCallExpr.Args = []ast.ExprNode{$4}
			expr.Distinct = $3.(bool)
			expr.Spec = *($6.(*ast.WindowSpec))
			$$ = expr

		} else {
			expr := &ast.AggregateFuncExpr{}
			expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-5].span)
			expr.BaseCallExpr.Args = []ast.ExprNode{$4}
			expr.Distinct = $3.(bool)
			$$ = expr

		}
		$$.(ast.ExprNode).SetSpan(yyVAL.span)
		}
	| populationVarianceFunction '(' AggregateQuantifierOpt Expression ')' OverClauseOpt
		{

		if $6 != nil {
			expr := &ast.WindowFuncExpr{}
			expr.BaseCallExpr.Name = functionName(yylex, ast.AggFuncVarPop, yyS[yypt-5].span)
			expr.BaseCallExpr.Args = []ast.ExprNode{$4}
			expr.Distinct = $3.(bool)
			expr.Spec = *($6.(*ast.WindowSpec))
			$$ = expr

		} else {
			expr := &ast.AggregateFuncExpr{}
			expr.BaseCallExpr.Name = functionName(yylex, ast.AggFuncVarPop, yyS[yypt-5].span)
			expr.BaseCallExpr.Args = []ast.ExprNode{$4}
			expr.Distinct = $3.(bool)
			$$ = expr

		}
		$$.(ast.ExprNode).SetSpan(yyVAL.span)
		}
	| sampleVarianceFunction '(' AggregateQuantifierOpt Expression ')' OverClauseOpt
		{

		if $6 != nil {
			expr := &ast.WindowFuncExpr{}
			expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-5].span)
			expr.BaseCallExpr.Args = []ast.ExprNode{$4}
			expr.Distinct = $3.(bool)
			expr.Spec = *($6.(*ast.WindowSpec))
			$$ = expr

		} else {
			expr := &ast.AggregateFuncExpr{}
			expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-5].span)
			expr.BaseCallExpr.Args = []ast.ExprNode{$4}
			expr.Distinct = $3.(bool)
			$$ = expr

		}
		$$.(ast.ExprNode).SetSpan(yyVAL.span)
		}
	;

GroupConcatSeparatorOpt:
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
	identifierToken '(' ExpressionListOpt ')' %prec belowWithinPrecedence
		{

		args := $3
		if err := validateSourceFunctionCall(yylex, yyDollar[1].offset, $1, args); err != nil {
			yyAppendErr(yylex, yyErrorf(yylex, "%v", err))
			return 1
		}
		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-3].span)
		expr.BaseCallExpr.Args = args
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| identifierToken '(' ExpressionListOpt ')' OverClause
		{

		expr := &ast.WindowFuncExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-4].span)
		expr.BaseCallExpr.Args = $3
		expr.Spec = $5.(ast.WindowSpec)
		$$ = expr

		$$.(ast.ExprNode).SetSpan(yyVAL.span)
		}
	| identifierToken '(' ExpressionListOpt ')' withinKeyword groupKeyword '(' WithinGroupOrderBy ')' OverClause
		{

		expr := &ast.WindowFuncExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-9].span)
		expr.BaseCallExpr.Args = $3
		expr.WithinGroup = $8.(*ast.OrderByClause)
		expr.Spec = $10.(ast.WindowSpec)
		$$ = expr

		$$.(ast.ExprNode).SetSpan(yyVAL.span)
		}
	;

FuncDatetimePrecOpt:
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
		{
		unit := strings.ToUpper($1)
		switch unit {
		case "SQL_TSI_SECOND", "SQL_TSI_MINUTE",
			"SQL_TSI_HOUR", "SQL_TSI_DAY", "SQL_TSI_WEEK", "SQL_TSI_MONTH", "SQL_TSI_QUARTER", "SQL_TSI_YEAR":
			$$ = unit
		default:
			yyAppendErr(yylex, yyErrorf(yylex, "invalid TIMESTAMPADD/TIMESTAMPDIFF unit %q", $1))
			return 1
		}
		}
	;

ExpressionOpt:
	/* EMPTY */
		{
		$$ = nil
		}
	| Expression
		{
		$$ = $1
		}
	;

// Names and keywords
// Identifier
Identifier:
	identifierToken
	| UnReservedKeyword
	| NotKeywordToken
	;

ExpressionList:
	Expression %prec belowCommaPrecedence
		{
		$$ = []ast.ExprNode{$1}
		}
	| ExpressionList ',' Expression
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

ExpressionListOpt:
	/* EMPTY */
		{
		$$ = []ast.ExprNode{}
		}
	| ExpressionList
	;

FuncDatetimePrecListOpt:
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

BoolPri:
	BoolPri IsOrNotOp nullKeyword %prec isKeyword
		{

		var operand ast.ExprNode = $1
		var not bool = !$2.(bool)
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.IsNullExpr{}
		expr.Expr = operand
		expr.Not = not

		expr.SetSpan(resultSpan)
		$$ = (*ast.IsNullExpr)(expr)
		}
	| BoolPri CompareOp PredicateExpr %prec equalToken
		{

		var op opcode.Op = $2.(opcode.Op)
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.BaseBinaryExpr.Op = pkast.Operator(op)
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		}
	| BoolPri CompareOp AnyOrAll SubSelect %prec equalToken
		{

		sq := $4.(*ast.SubqueryExpr)
		expr := &ast.CompareSubqueryExpr{}
		expr.Op = $2.(opcode.Op)
		expr.L = $1
		expr.R = sq
		expr.All = $3.(bool)
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| BoolPri CompareOp AnyOrAll '(' ValuesStmt ')' %prec equalToken
		{

		sq := &ast.SubqueryExpr{}
		sq.Query = $5.(*ast.ValuesStmt)

		sq.SetSpan(loc.Cover(yyS[yypt-2].span, yyS[yypt].span))
		expr := &ast.CompareSubqueryExpr{}
		expr.Op = $2.(opcode.Op)
		expr.L = $1
		expr.R = sq
		expr.All = $3.(bool)
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| BoolPri CompareOp singleAtIdentifierToken assignmentToken PredicateExpr %prec assignmentToken
		{

		variable := &ast.VariableExpr{}
		variable.Target = syntaxAtVariableTarget(yylex, $3, yyS[yypt-2].span)
		variable.Value = $5

		variable.SetSpan(loc.Cover(yyS[yypt-2].span, yyS[yypt].span))
		var op opcode.Op = $2.(opcode.Op)
		var left ast.ExprNode = $1
		var right ast.ExprNode = variable
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.BaseBinaryExpr.Op = pkast.Operator(op)
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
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
	BitExpr InOrNotOp '(' ExpressionList ')'
		{

		var operand ast.ExprNode = $1
		var list []ast.ExprNode = $4
		var subquery ast.ExprNode = nil
		var not bool = !$2.(bool)
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.PatternInExpr{}
		expr.Expr = operand
		expr.List = list
		expr.Sel = subquery
		expr.Not = not

		expr.SetSpan(resultSpan)
		$$ = (*ast.PatternInExpr)(expr)
		}
	| BitExpr InOrNotOp SubSelect
		{

		sq := $3.(*ast.SubqueryExpr)
		var operand ast.ExprNode = $1
		var list []ast.ExprNode = nil
		var subquery ast.ExprNode = sq
		var not bool = !$2.(bool)
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.PatternInExpr{}
		expr.Expr = operand
		expr.List = list
		expr.Sel = subquery
		expr.Not = not

		expr.SetSpan(resultSpan)
		$$ = (*ast.PatternInExpr)(expr)
		}
	| BitExpr BetweenOrNotOp BitExpr andKeyword PredicateExpr
		{

		var operand ast.ExprNode = $1
		var left ast.ExprNode = $3
		var right ast.ExprNode = $5
		var not bool = !$2.(bool)
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BetweenExpr{}
		expr.Expr = operand
		expr.Left = left
		expr.Right = right
		expr.Not = not

		expr.SetSpan(resultSpan)
		$$ = (*ast.BetweenExpr)(expr)
		}
	| BitExpr LikeOrNotOp Expression LikeEscapeOpt %prec likeKeyword
		{

		escapeExpr, _ := $4.(ast.ExprNode)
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
		expr := &ast.PatternLikeExpr{}
		expr.Expr = $1
		expr.Pattern = $3
		expr.Not = !$2.(bool)
		expr.Escape = escape
		expr.EscapeExpr = escapeExpr
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| BitExpr RegexpOrNotOp Expression %prec regexpKeyword
		{

		expr := &ast.PatternRegexpExpr{}
		expr.Expr = $1
		expr.Pattern = $3
		expr.Not = !$2.(bool)
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	/* https://dev.mysql.com/doc/refman/8.0/en/json-search-functions.html#operator_member-of */
	| BitExpr memberKeyword ofKeyword '(' SimpleExpr ')' %prec memberKeyword
		{

		expr := &ast.MemberOfExpr{}
		expr.Value = $1
		expr.Array = $5
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	/* https://dev.mysql.com/doc/refman/8.0/en/string-functions.html#operator_sounds-like */
	| BitExpr soundsKeyword likeKeyword BitExpr %prec soundsKeyword
		{

		expr := &ast.SoundsLikeExpr{}
		expr.Expr = $1
		expr.Pattern = $4
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| BitExpr %prec emptyPrecedence
	;

RegexpKeyword:
	regexpKeyword
	| rlikeKeyword
	;

LikeEscapeOpt:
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
MatchAgainstOpt:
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

NumericType:
	IntegerType FieldLenOpt NumericTypeOptionListOpt
		{
		typeName := newSyntaxType($1.(byte))
		typeName.Modifiers = typeModifiers($2.(*pkast.BaseLiteralExpr))
		for _, o := range $3.([]*ast.TypeOpt) {
			if o.IsUnsigned {
				typeName.Unsigned = true
			}
			if o.IsZerofill {
				typeName.Zerofill = true
			}
		}
		$$ = typeName
		}
	| BooleanType NumericTypeOptionListOpt
		{
		typeName := ast.NewTypeName("BOOL")
		for _, o := range $2.([]*ast.TypeOpt) {
			if o.IsUnsigned {
				typeName.Unsigned = true
			}
			if o.IsZerofill {
				typeName.Zerofill = true
			}
		}
		$$ = typeName
		}
	| FixedPointType NumericPrecisionOpt NumericTypeOptionListOpt
		{
		typeName := newSyntaxType($1.(byte))
		typeName.Modifiers = typeModifiers($2.([]*pkast.BaseLiteralExpr)...)
		for _, o := range $3.([]*ast.TypeOpt) {
			if o.IsUnsigned {
				typeName.Unsigned = true
			}
			if o.IsZerofill {
				typeName.Zerofill = true
			}
		}
		$$ = typeName
		}
	| FloatingPointType NumericPrecisionOpt NumericTypeOptionListOpt
		{
		typeName := newSyntaxType($1.(byte))
		typeName.Modifiers = typeModifiers($2.([]*pkast.BaseLiteralExpr)...)
		for _, o := range $3.([]*ast.TypeOpt) {
			if o.IsUnsigned {
				typeName.Unsigned = true
			}
			if o.IsZerofill {
				typeName.Zerofill = true
			}
		}
		$$ = typeName
		}
	| BitValueType FieldLenOpt
		{
		core := $2.(*pkast.BaseLiteralExpr)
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

IntegerKeywordOpt:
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
		if yyGetParser(yylex).lexer.GetSQLMode().HasRealAsFloatMode() {
			$$ = mysql.TypeFloat
		} else {
			$$ = mysql.TypeDouble
		}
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
	charKeyword FieldLen CharacterTypeModifiersOpt
		{
		typeName := ast.NewTypeName("CHAR")
		typeName.Modifiers = typeModifiers($2.(*pkast.BaseLiteralExpr))
		typeName.Charset = $3.(*ast.OptBinary).Charset
		typeName.Binary = $3.(*ast.OptBinary).IsBinary
		$$ = typeName
		}
	| charKeyword CharacterTypeModifiersOpt
		{
		typeName := ast.NewTypeName("CHAR")
		typeName.Charset = $2.(*ast.OptBinary).Charset
		typeName.Binary = $2.(*ast.OptBinary).IsBinary
		$$ = typeName
		}
	| Varchar FieldLen CharacterTypeModifiersOpt
		{
		typeName := ast.NewTypeName("VARCHAR")
		typeName.Modifiers = typeModifiers($2.(*pkast.BaseLiteralExpr))
		typeName.Charset = $3.(*ast.OptBinary).Charset
		typeName.Binary = $3.(*ast.OptBinary).IsBinary
		$$ = typeName
		}
	| binaryKeyword FieldLenOpt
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
	| TextType CharacterTypeModifiersOpt
		{
		typeName := $1.(*ast.TypeName)
		typeName.Charset = $2.(*ast.OptBinary).Charset
		typeName.Binary = $2.(*ast.OptBinary).IsBinary
		$$ = typeName
		}
	| enumKeyword '(' StringList ')' TypeCharsetClauseOpt
		{
		$$ = ast.NewTypeName("ENUM")
		$$.(*ast.TypeName).Modifiers = typeModifiers($3.([]*pkast.BaseLiteralExpr)...)
		$$.(*ast.TypeName).Charset = $5.(lex.Ident)
		}
	| setKeyword '(' StringList ')' TypeCharsetClauseOpt
		{
		$$ = ast.NewTypeName("SET")
		$$.(*ast.TypeName).Modifiers = typeModifiers($3.([]*pkast.BaseLiteralExpr)...)
		$$.(*ast.TypeName).Charset = $5.(lex.Ident)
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
	| blobKeyword FieldLenOpt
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
	| textKeyword FieldLenOpt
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
	| datetimeKeyword FieldLenOpt
		{
		typeName := ast.NewTypeName("DATETIME")
		typeName.Modifiers = typeModifiers($2.(*pkast.BaseLiteralExpr))
		$$ = typeName
		}
	| timestampKeyword FieldLenOpt
		{
		typeName := ast.NewTypeName("TIMESTAMP")
		typeName.Modifiers = typeModifiers($2.(*pkast.BaseLiteralExpr))
		$$ = typeName
		}
	| timeKeyword FieldLenOpt
		{
		typeName := ast.NewTypeName("TIME")
		typeName.Modifiers = typeModifiers($2.(*pkast.BaseLiteralExpr))
		$$ = typeName
		}
	| yearKeyword YearLenOpt NumericTypeOptionListOpt
		{
		typeName := ast.NewTypeName("YEAR")
		typeName.Modifiers = typeModifiers($2.(*pkast.BaseLiteralExpr))
		$$ = typeName
		}
	;

FieldLen:
	'(' LengthNum ')'
		{
		if $2.(uint64) > math.MaxInt64 {
			yyAppendErr(yylex, yyErrorf(yylex, "field length is out of range"))
			return 1
		}
		$$ = typeLiteral(yylex, pkast.LiteralInteger, strconv.FormatUint($2.(uint64), 10), yyS[yypt-1].span)
		}
	;

FieldLenOpt:
	/* EMPTY */ %prec emptyPrecedence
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
YearLenOpt:
	/* EMPTY */ %prec emptyPrecedence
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

		typeOpt := &ast.TypeOpt{}
		typeOpt.IsZerofill = true
		typeOpt.IsUnsigned = true
		$$ = typeOpt
		}
	;

NumericTypeOptionListOpt:
	/* EMPTY */
		{
		$$ = []*ast.TypeOpt{}
		}
	| NumericTypeOptionListOpt NumericTypeOption
		{
		$$ = append($1.([]*ast.TypeOpt), $2.(*ast.TypeOpt))
		}
	;

NumericPrecisionOpt:
	/* EMPTY */ %prec emptyPrecedence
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
		{
		flen, decimal := $2.(uint64), $4.(uint64)
		// Both pinned servers reject floating-point display widths and
		// fractional digits above the signed 32-bit range during parsing.
		if flen > math.MaxInt32 || decimal > math.MaxInt32 {
			yyAppendErr(yylex, yyErrorf(yylex, "Too big precision"))
			return 1
		}
		$$ = []*pkast.BaseLiteralExpr{
			typeLiteral(yylex, pkast.LiteralInteger, strconv.FormatUint(flen, 10), yyS[yypt-3].span),
			typeLiteral(yylex, pkast.LiteralInteger, strconv.FormatUint(decimal, 10), yyS[yypt-1].span),
		}
		}
	;

BinaryModifierOpt:
	/* EMPTY */
		{
		$$ = false
		}
	| binaryKeyword
		{
		$$ = true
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

		var sqlText string
		var sqlTextPresent bool
		var sqlVar *ast.VariableExpr
		switch $4.(type) {
		case string:
			sqlText, sqlTextPresent = $4.(string), true
		case *ast.VariableExpr:
			sqlVar = $4.(*ast.VariableExpr)
		}
		stmt := &ast.PrepareStmt{}
		stmt.Name = syntaxIdent(yylex, $2, yyS[yypt-2].span)
		stmt.SQLText = sqlText
		stmt.SQLTextPresent = sqlTextPresent
		stmt.SQLVar = sqlVar

		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	;

PrepareSQL:
	/* EMPTY */ stringLiteralToken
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
	executeKeyword Identifier ExecuteUsingOpt
		{

		stmt := &ast.ExecuteStmt{}
		stmt.Name = syntaxIdent(yylex, $2, yyS[yypt-1].span)
		stmt.UsingVars = $3.([]ast.ExprNode)

		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	| executeKeyword immediateKeyword Expression ExecuteUsingOpt
		{

		stmt := &ast.ExecuteStmt{}
		stmt.Name = lex.Ident{Span: loc.InvalidSpan()}
		stmt.SQLExpr = $3
		stmt.UsingVars = $4.([]ast.ExprNode)

		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	;

ExecuteUsingOpt:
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

		stmt := &ast.DeallocateStmt{}
		stmt.Name = syntaxIdent(yylex, $3, yyS[yypt].span)

		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	;

DeallocateKeyword:
	deallocateKeyword
	| dropKeyword
	;

// Prepared Statement End
/* EMPTY */
WithSelectStmt:
	WithClause SelectStmt
		{
		stmt := $2.(*ast.SelectStmt)
		stmt.With = $1.(*ast.WithClause)
		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	| WithClause SetOprStmt
		{
		stmt := $2.(*ast.SetOprStmt)
		stmt.With = $1.(*ast.WithClause)
		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	| WithClause ValuesSetOprStmt
		{
		stmt := $2.(*ast.SetOprStmt)
		stmt.With = $1.(*ast.WithClause)
		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	| WithClause ParenthesizedQueryStmt
		{
		stmt := withClauseSelect($1.(*ast.WithClause), $2.(ast.QueryNode)).(ast.StmtNode)
		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	;

WithUpdateStmt:
	WithClause UpdateStmt
		{
		stmt := $2.(*ast.UpdateStmt)
		stmt.With = $1.(*ast.WithClause)
		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	;

WithDeleteStmt:
	WithClause DeleteStmt
		{
		stmt := $2.(*ast.DeleteStmt)
		stmt.With = $1.(*ast.WithClause)
		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	;

// Table maintenance
TruncateTableStmt:
	truncateKeyword TableOpt TableName
		{

		stmt := &ast.TruncateTableStmt{}
		stmt.Table = $3.(*ast.TableName)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

RowFormat:
	rowFormatKeyword EqOpt defaultKeyword
		{
		$$ = ast.RowFormatDefault
		}
	| rowFormatKeyword EqOpt dynamicKeyword
		{
		$$ = ast.RowFormatDynamic
		}
	| rowFormatKeyword EqOpt fixedKeyword
		{
		$$ = ast.RowFormatFixed
		}
	| rowFormatKeyword EqOpt compressedKeyword
		{
		$$ = ast.RowFormatCompressed
		}
	| rowFormatKeyword EqOpt redundantKeyword
		{
		$$ = ast.RowFormatRedundant
		}
	| rowFormatKeyword EqOpt compactKeyword
		{
		$$ = ast.RowFormatCompact
		}
	| rowFormatKeyword EqOpt tokudbDefaultKeyword
		{
		$$ = ast.TokuDBRowFormatDefault
		}
	| rowFormatKeyword EqOpt tokudbFastKeyword
		{
		$$ = ast.TokuDBRowFormatFast
		}
	| rowFormatKeyword EqOpt tokudbSmallKeyword
		{
		$$ = ast.TokuDBRowFormatSmall
		}
	| rowFormatKeyword EqOpt tokudbZlibKeyword
		{
		$$ = ast.TokuDBRowFormatZlib
		}
	| rowFormatKeyword EqOpt tokudbQuicklzKeyword
		{
		$$ = ast.TokuDBRowFormatQuickLZ
		}
	| rowFormatKeyword EqOpt tokudbLzmaKeyword
		{
		$$ = ast.TokuDBRowFormatLzma
		}
	| rowFormatKeyword EqOpt tokudbSnappyKeyword
		{
		$$ = ast.TokuDBRowFormatSnappy
		}
	| rowFormatKeyword EqOpt tokudbUncompressedKeyword
		{
		$$ = ast.TokuDBRowFormatUncompressed
		}
	;

TableOpt:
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
	killKeyword KillTargetOpt Expression
		{

		var query bool = $2.(bool)
		var expr ast.ExprNode = $3

		stmt := &ast.KillStmt{}
		stmt.Query = query
		stmt.Expr = expr

		if literal, ok := expr.(*ast.LiteralExpr); ok && literal.Kind == pkast.LiteralBoolean {
			if literal.Value == "true" {
				stmt.ConnectionID = 1
			}
			stmt.Expr = nil
		}
		if literalExpr, ok := expr.(*ast.LiteralExpr); ok && literalExpr.Kind == pkast.LiteralInteger {
			if id, err := strconv.ParseUint(literalExpr.Value, 10, 64); err == nil {
				stmt.ConnectionID, stmt.Expr = id, nil
			}
		}
		$$ = (*ast.KillStmt)(stmt)

		$$.SetSpan(yyVAL.span)
		}
	;

KillTargetOpt:
	/* EMPTY */ %prec emptyPrecedence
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

		var start bool = true
		var replica bool = false
		var all bool = false
		var suffix *ast.ReplicaSuffix = $3.(*ast.ReplicaSuffix)

		stmt := &ast.ReplicaControlStmt{}
		stmt.Start = start
		stmt.Replica = replica
		stmt.All = all
		stmt.Threads = suffix.Threads
		stmt.UntilOptions = suffix.UntilOptions
		stmt.UntilAfterGaps = suffix.UntilAfterGaps
		stmt.ConnectionOptions = suffix.ConnectionOptions
		stmt.ConnectionName = suffix.ConnectionName
		stmt.HasConnectionName = suffix.HasConnectionName
		stmt.Channel = suffix.Channel
		stmt.HasChannel = suffix.HasChannel
		stmt.ChannelBeforeUntil = suffix.ChannelBeforeUntil
		$$ = (*ast.ReplicaControlStmt)(stmt)

		$$.SetSpan(yyVAL.span)
		}
	/* https://dev.mysql.com/doc/refman/8.4/en/start-replica.html */
	| startKeyword replicaKeyword ReplicaStartSuffix
		{

		var start bool = true
		var replica bool = true
		var all bool = false
		var suffix *ast.ReplicaSuffix = $3.(*ast.ReplicaSuffix)

		stmt := &ast.ReplicaControlStmt{}
		stmt.Start = start
		stmt.Replica = replica
		stmt.All = all
		stmt.Threads = suffix.Threads
		stmt.UntilOptions = suffix.UntilOptions
		stmt.UntilAfterGaps = suffix.UntilAfterGaps
		stmt.ConnectionOptions = suffix.ConnectionOptions
		stmt.ConnectionName = suffix.ConnectionName
		stmt.HasConnectionName = suffix.HasConnectionName
		stmt.Channel = suffix.Channel
		stmt.HasChannel = suffix.HasChannel
		stmt.ChannelBeforeUntil = suffix.ChannelBeforeUntil
		$$ = (*ast.ReplicaControlStmt)(stmt)

		$$.SetSpan(yyVAL.span)
		}
	/* https://dev.mysql.com/doc/refman/8.0/en/stop-slave.html */
	| stopKeyword slaveKeyword ReplicaStopSuffix
		{

		var start bool = false
		var replica bool = false
		var all bool = false
		var suffix *ast.ReplicaSuffix = $3.(*ast.ReplicaSuffix)

		stmt := &ast.ReplicaControlStmt{}
		stmt.Start = start
		stmt.Replica = replica
		stmt.All = all
		stmt.Threads = suffix.Threads
		stmt.UntilOptions = suffix.UntilOptions
		stmt.UntilAfterGaps = suffix.UntilAfterGaps
		stmt.ConnectionOptions = suffix.ConnectionOptions
		stmt.ConnectionName = suffix.ConnectionName
		stmt.HasConnectionName = suffix.HasConnectionName
		stmt.Channel = suffix.Channel
		stmt.HasChannel = suffix.HasChannel
		stmt.ChannelBeforeUntil = suffix.ChannelBeforeUntil
		$$ = (*ast.ReplicaControlStmt)(stmt)

		$$.SetSpan(yyVAL.span)
		}
	/* https://dev.mysql.com/doc/refman/8.4/en/stop-replica.html */
	| stopKeyword replicaKeyword ReplicaStopSuffix
		{

		var start bool = false
		var replica bool = true
		var all bool = false
		var suffix *ast.ReplicaSuffix = $3.(*ast.ReplicaSuffix)

		stmt := &ast.ReplicaControlStmt{}
		stmt.Start = start
		stmt.Replica = replica
		stmt.All = all
		stmt.Threads = suffix.Threads
		stmt.UntilOptions = suffix.UntilOptions
		stmt.UntilAfterGaps = suffix.UntilAfterGaps
		stmt.ConnectionOptions = suffix.ConnectionOptions
		stmt.ConnectionName = suffix.ConnectionName
		stmt.HasConnectionName = suffix.HasConnectionName
		stmt.Channel = suffix.Channel
		stmt.HasChannel = suffix.HasChannel
		stmt.ChannelBeforeUntil = suffix.ChannelBeforeUntil
		$$ = (*ast.ReplicaControlStmt)(stmt)

		$$.SetSpan(yyVAL.span)
		}
	/* https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/replication-statements/start-replica */
	| startKeyword allKeyword slavesKeyword ReplicaThreadOpt
		{

		var start bool = true
		var replica bool = false
		var all bool = true
		replicaSuffix := &ast.ReplicaSuffix{}
		replicaSuffix.Threads = $4.([]string)
		var suffix *ast.ReplicaSuffix = replicaSuffix

		stmt := &ast.ReplicaControlStmt{}
		stmt.Start = start
		stmt.Replica = replica
		stmt.All = all
		stmt.Threads = suffix.Threads
		stmt.UntilOptions = suffix.UntilOptions
		stmt.UntilAfterGaps = suffix.UntilAfterGaps
		stmt.ConnectionOptions = suffix.ConnectionOptions
		stmt.ConnectionName = suffix.ConnectionName
		stmt.HasConnectionName = suffix.HasConnectionName
		stmt.Channel = suffix.Channel
		stmt.HasChannel = suffix.HasChannel
		stmt.ChannelBeforeUntil = suffix.ChannelBeforeUntil
		$$ = (*ast.ReplicaControlStmt)(stmt)

		$$.SetSpan(yyVAL.span)
		}
	/* https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/replication-statements/start-replica */
	| startKeyword allKeyword replicasKeyword ReplicaThreadOpt
		{

		var start bool = true
		var replica bool = true
		var all bool = true
		replicaSuffix := &ast.ReplicaSuffix{}
		replicaSuffix.Threads = $4.([]string)
		var suffix *ast.ReplicaSuffix = replicaSuffix

		stmt := &ast.ReplicaControlStmt{}
		stmt.Start = start
		stmt.Replica = replica
		stmt.All = all
		stmt.Threads = suffix.Threads
		stmt.UntilOptions = suffix.UntilOptions
		stmt.UntilAfterGaps = suffix.UntilAfterGaps
		stmt.ConnectionOptions = suffix.ConnectionOptions
		stmt.ConnectionName = suffix.ConnectionName
		stmt.HasConnectionName = suffix.HasConnectionName
		stmt.Channel = suffix.Channel
		stmt.HasChannel = suffix.HasChannel
		stmt.ChannelBeforeUntil = suffix.ChannelBeforeUntil
		$$ = (*ast.ReplicaControlStmt)(stmt)

		$$.SetSpan(yyVAL.span)
		}
	/* https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/replication-statements/stop-replica */
	| stopKeyword allKeyword slavesKeyword ReplicaThreadOpt
		{

		var start bool = false
		var replica bool = false
		var all bool = true
		replicaSuffix := &ast.ReplicaSuffix{}
		replicaSuffix.Threads = $4.([]string)
		var suffix *ast.ReplicaSuffix = replicaSuffix

		stmt := &ast.ReplicaControlStmt{}
		stmt.Start = start
		stmt.Replica = replica
		stmt.All = all
		stmt.Threads = suffix.Threads
		stmt.UntilOptions = suffix.UntilOptions
		stmt.UntilAfterGaps = suffix.UntilAfterGaps
		stmt.ConnectionOptions = suffix.ConnectionOptions
		stmt.ConnectionName = suffix.ConnectionName
		stmt.HasConnectionName = suffix.HasConnectionName
		stmt.Channel = suffix.Channel
		stmt.HasChannel = suffix.HasChannel
		stmt.ChannelBeforeUntil = suffix.ChannelBeforeUntil
		$$ = (*ast.ReplicaControlStmt)(stmt)

		$$.SetSpan(yyVAL.span)
		}
	/* https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/replication-statements/stop-replica */
	| stopKeyword allKeyword replicasKeyword ReplicaThreadOpt
		{

		var start bool = false
		var replica bool = true
		var all bool = true
		replicaSuffix := &ast.ReplicaSuffix{}
		replicaSuffix.Threads = $4.([]string)
		var suffix *ast.ReplicaSuffix = replicaSuffix

		stmt := &ast.ReplicaControlStmt{}
		stmt.Start = start
		stmt.Replica = replica
		stmt.All = all
		stmt.Threads = suffix.Threads
		stmt.UntilOptions = suffix.UntilOptions
		stmt.UntilAfterGaps = suffix.UntilAfterGaps
		stmt.ConnectionOptions = suffix.ConnectionOptions
		stmt.ConnectionName = suffix.ConnectionName
		stmt.HasConnectionName = suffix.HasConnectionName
		stmt.Channel = suffix.Channel
		stmt.HasChannel = suffix.HasChannel
		stmt.ChannelBeforeUntil = suffix.ChannelBeforeUntil
		$$ = (*ast.ReplicaControlStmt)(stmt)

		$$.SetSpan(yyVAL.span)
		}
	;

/* https://dev.mysql.com/doc/refman/8.4/en/start-replica.html */
/* https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/replication-statements/start-replica */
ReplicaStartSuffix:
	ReplicationLiteralMode ReplicaConnectionNameOpt ReplicaThreadOpt ReplicaStartTailOpt
		{
		name := $2.(*ast.ReplicaSuffix)
		suffix := $4.(*ast.ReplicaSuffix)
		suffix.Threads = $3.([]string)
		suffix.ConnectionName = name.ConnectionName
		suffix.HasConnectionName = name.HasConnectionName
		if err := validateReplicaStart(suffix); err != nil {
			yyAppendErr(yylex, yyErrorf(yylex, "%v", err))
			return 1
		}
		$$ = suffix
		}
	;

/* https://dev.mysql.com/doc/refman/8.4/en/start-replica.html */
ReplicaStartTailOpt:
	/* EMPTY */
		{
		$$ = &ast.ReplicaSuffix{}
		}
	| ReplicaUntil ReplicaConnectionOptionsOpt ReplicaChannelOpt
		{
		suffix := $1.(*ast.ReplicaSuffix)
		channel := $3.(*ast.ReplicaSuffix)
		suffix.ConnectionOptions = $2.([]*ast.ReplicationOption)
		suffix.Channel = channel.Channel
		suffix.HasChannel = channel.HasChannel
		$$ = suffix
		}
	| ReplicaConnectionOptions ReplicaChannelOpt
		{
		suffix := $2.(*ast.ReplicaSuffix)
		suffix.ConnectionOptions = $1.([]*ast.ReplicationOption)
		$$ = suffix
		}
	/* MariaDB places FOR CHANNEL before UNTIL.
   https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/replication-statements/start-replica */
	| ReplicaChannel ReplicaUntilOpt
		{
		channel := $1.(*ast.ReplicaSuffix)
		suffix := $2.(*ast.ReplicaSuffix)
		suffix.Channel = channel.Channel
		suffix.HasChannel = true
		suffix.ChannelBeforeUntil = len(suffix.UntilOptions) != 0 || suffix.UntilAfterGaps
		$$ = suffix
		}
	;

/* https://dev.mysql.com/doc/refman/8.4/en/stop-replica.html */
/* https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/replication-statements/stop-replica */
ReplicaStopSuffix:
	ReplicaConnectionNameOpt ReplicaThreadOpt ReplicaChannelOpt
		{
		name := $1.(*ast.ReplicaSuffix)
		suffix := $3.(*ast.ReplicaSuffix)
		suffix.Threads = $2.([]string)
		suffix.ConnectionName = name.ConnectionName
		suffix.HasConnectionName = name.HasConnectionName
		if suffix.HasConnectionName && suffix.HasChannel {
			yyAppendErr(yylex, yyErrorf(yylex, "Connection name and FOR CHANNEL cannot be specified together"))
			return 1
		}
		$$ = suffix
		}
	;

/* https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/replication-statements/change-master-to */
ReplicaConnectionNameOpt:
	/* EMPTY */
		{
		$$ = &ast.ReplicaSuffix{}
		}
	| stringLiteralToken
		{

		suffix := &ast.ReplicaSuffix{}
		suffix.ConnectionName = $1
		suffix.HasConnectionName = true
		$$ = suffix
		}
	;

/* https://dev.mysql.com/doc/refman/8.4/en/start-replica.html */
ReplicaThreadOpt:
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
ReplicaUntilOpt:
	/* EMPTY */
		{
		$$ = &ast.ReplicaSuffix{}
		}
	| ReplicaUntil
	;

/* https://dev.mysql.com/doc/refman/8.4/en/start-replica.html */
/* https://dev.mysql.com/doc/refman/8.0/en/start-replica.html */
ReplicaUntil:
	untilKeyword ReplicaUntilFileOptions
		{

		options := $2.([]*ast.ReplicationOption)
		if err := validateReplicaUntilFiles(options); err != nil {
			yyAppendErr(yylex, yyErrorf(yylex, "%v", err))
			return 1
		}
		suffix := &ast.ReplicaSuffix{}
		suffix.UntilOptions = options
		$$ = suffix
		}
	| untilKeyword sqlBeforeGtidsKeyword equalToken stringLiteralToken
		{

		var name lex.Ident = syntaxIdent(yylex, $2, yyS[yypt-2].span)
		var value ast.ExprNode = stringLiteral(yylex, $4, yyS[yypt].span)

		replicationOption := &ast.ReplicationOption{}
		replicationOption.Name = name
		replicationOption.Expr = value
		opt := (*ast.ReplicationOption)(replicationOption)

		opt.SetSpan(loc.Cover(yyS[yypt-2].span, yyS[yypt].span))
		suffix := &ast.ReplicaSuffix{}
		suffix.UntilOptions = []*ast.ReplicationOption{opt}
		$$ = suffix
		}
	| untilKeyword sqlAfterGtidsKeyword equalToken stringLiteralToken
		{

		var name lex.Ident = syntaxIdent(yylex, $2, yyS[yypt-2].span)
		var value ast.ExprNode = stringLiteral(yylex, $4, yyS[yypt].span)

		replicationOption := &ast.ReplicationOption{}
		replicationOption.Name = name
		replicationOption.Expr = value
		opt := (*ast.ReplicationOption)(replicationOption)

		opt.SetSpan(loc.Cover(yyS[yypt-2].span, yyS[yypt].span))
		suffix := &ast.ReplicaSuffix{}
		suffix.UntilOptions = []*ast.ReplicationOption{opt}
		$$ = suffix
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

		var name lex.Ident = syntaxIdent(yylex, $2, yyS[yypt-2].span)
		var value ast.ExprNode = stringLiteral(yylex, $4, yyS[yypt].span)

		replicationOption := &ast.ReplicationOption{}
		replicationOption.Name = name
		replicationOption.Expr = value
		opt := (*ast.ReplicationOption)(replicationOption)

		opt.SetSpan(loc.Cover(yyS[yypt-2].span, yyS[yypt].span))
		suffix := &ast.ReplicaSuffix{}
		suffix.UntilOptions = []*ast.ReplicationOption{opt}
		$$ = suffix
		}
	;

/* https://dev.mysql.com/doc/refman/8.4/en/start-replica.html */
ReplicaUntilFileOptions:
	ReplicationFileOption
		{
		$$ = []*ast.ReplicationOption{$1.(*ast.ReplicationOption)}
		}
	| ReplicaUntilFileOptions ',' ReplicationFileOption
		{
		$$ = append($1.([]*ast.ReplicationOption), $3.(*ast.ReplicationOption))
		}
	;

/* https://dev.mysql.com/doc/refman/8.4/en/start-replica.html */
ReplicaConnectionOptionsOpt:
	/* EMPTY */
		{
		$$ = []*ast.ReplicationOption(nil)
		}
	| ReplicaConnectionOptions
	;

/* https://dev.mysql.com/doc/refman/8.4/en/start-replica.html */
ReplicaConnectionOptions:
	userKeyword equalToken stringLiteralToken ReplicaPasswordOpt ReplicaDefaultAuthOpt ReplicaPluginDirOpt
		{

		var name lex.Ident = syntaxIdent(yylex, $1, yyS[yypt-5].span)
		var value ast.ExprNode = stringLiteral(yylex, $3, yyS[yypt-3].span)

		replicationOption := &ast.ReplicationOption{}
		replicationOption.Name = name
		replicationOption.Expr = value
		head := (*ast.ReplicationOption)(replicationOption)

		head.SetSpan(loc.Cover(yyS[yypt-5].span, yyS[yypt-3].span))
		options := []*ast.ReplicationOption{head}
		options = append(options, $4.([]*ast.ReplicationOption)...)
		options = append(options, $5.([]*ast.ReplicationOption)...)
		$$ = append(options, $6.([]*ast.ReplicationOption)...)
		}
	| passwordKeyword equalToken stringLiteralToken ReplicaDefaultAuthOpt ReplicaPluginDirOpt
		{

		var name lex.Ident = syntaxIdent(yylex, $1, yyS[yypt-4].span)
		var value ast.ExprNode = stringLiteral(yylex, $3, yyS[yypt-2].span)

		replicationOption := &ast.ReplicationOption{}
		replicationOption.Name = name
		replicationOption.Expr = value
		head := (*ast.ReplicationOption)(replicationOption)

		head.SetSpan(loc.Cover(yyS[yypt-4].span, yyS[yypt-2].span))
		options := []*ast.ReplicationOption{head}
		options = append(options, $4.([]*ast.ReplicationOption)...)
		$$ = append(options, $5.([]*ast.ReplicationOption)...)
		}
	| defaultAuthKeyword equalToken stringLiteralToken ReplicaPluginDirOpt
		{

		var name lex.Ident = syntaxIdent(yylex, $1, yyS[yypt-3].span)
		var value ast.ExprNode = stringLiteral(yylex, $3, yyS[yypt-1].span)

		replicationOption := &ast.ReplicationOption{}
		replicationOption.Name = name
		replicationOption.Expr = value
		head := (*ast.ReplicationOption)(replicationOption)

		head.SetSpan(loc.Cover(yyS[yypt-3].span, yyS[yypt-1].span))
		$$ = append([]*ast.ReplicationOption{head}, $4.([]*ast.ReplicationOption)...)
		}
	| pluginDirKeyword equalToken stringLiteralToken
		{

		var name lex.Ident = syntaxIdent(yylex, $1, yyS[yypt-2].span)
		var value ast.ExprNode = stringLiteral(yylex, $3, yyS[yypt].span)

		replicationOption := &ast.ReplicationOption{}
		replicationOption.Name = name
		replicationOption.Expr = value
		opt := (*ast.ReplicationOption)(replicationOption)

		opt.SetSpan(yyVAL.span)
		$$ = []*ast.ReplicationOption{opt}
		}
	;

/* https://dev.mysql.com/doc/refman/8.4/en/start-replica.html */
ReplicaPasswordOpt:
	/* EMPTY */
		{
		$$ = []*ast.ReplicationOption(nil)
		}
	| passwordKeyword equalToken stringLiteralToken
		{

		var name lex.Ident = syntaxIdent(yylex, $1, yyS[yypt-2].span)
		var value ast.ExprNode = stringLiteral(yylex, $3, yyS[yypt].span)

		replicationOption := &ast.ReplicationOption{}
		replicationOption.Name = name
		replicationOption.Expr = value
		opt := (*ast.ReplicationOption)(replicationOption)

		opt.SetSpan(yyVAL.span)
		$$ = []*ast.ReplicationOption{opt}
		}
	;

/* https://dev.mysql.com/doc/refman/8.4/en/start-replica.html */
ReplicaDefaultAuthOpt:
	/* EMPTY */
		{
		$$ = []*ast.ReplicationOption(nil)
		}
	| defaultAuthKeyword equalToken stringLiteralToken
		{

		var name lex.Ident = syntaxIdent(yylex, $1, yyS[yypt-2].span)
		var value ast.ExprNode = stringLiteral(yylex, $3, yyS[yypt].span)

		replicationOption := &ast.ReplicationOption{}
		replicationOption.Name = name
		replicationOption.Expr = value
		opt := (*ast.ReplicationOption)(replicationOption)

		opt.SetSpan(yyVAL.span)
		$$ = []*ast.ReplicationOption{opt}
		}
	;

/* https://dev.mysql.com/doc/refman/8.4/en/start-replica.html */
ReplicaPluginDirOpt:
	/* EMPTY */
		{
		$$ = []*ast.ReplicationOption(nil)
		}
	| pluginDirKeyword equalToken stringLiteralToken
		{

		var name lex.Ident = syntaxIdent(yylex, $1, yyS[yypt-2].span)
		var value ast.ExprNode = stringLiteral(yylex, $3, yyS[yypt].span)

		replicationOption := &ast.ReplicationOption{}
		replicationOption.Name = name
		replicationOption.Expr = value
		opt := (*ast.ReplicationOption)(replicationOption)

		opt.SetSpan(yyVAL.span)
		$$ = []*ast.ReplicationOption{opt}
		}
	;

/* https://dev.mysql.com/doc/refman/8.4/en/start-replica.html */
ReplicaChannelOpt:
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

		suffix := &ast.ReplicaSuffix{}
		suffix.Channel = $3
		suffix.HasChannel = true
		$$ = suffix
		}
	;

/* https://dev.mysql.com/doc/refman/8.4/en/reset-replica.html */
ChannelOpt:
	/* EMPTY */
		{
		$$ = &ast.ResetSuffix{}
		}
	| forKeyword channelKeyword stringLiteralToken
		{

		suffix := &ast.ResetSuffix{}
		suffix.Channel = $3
		suffix.HasChannel = true
		$$ = suffix
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/change-master-to.html */
/* https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/replication-statements/change-master-to */
ChangeMasterStmt:
	changeKeyword masterKeyword ReplicationLiteralMode ReplicaConnectionNameOpt toKeyword ReplicationOptionList ReplicaChannelOpt
		{

		name := $4.(*ast.ReplicaSuffix)
		channel := $7.(*ast.ReplicaSuffix)
		stmt := &ast.ChangeMasterStmt{}
		stmt.Options = $6.([]*ast.ReplicationOption)
		stmt.ConnectionName = name.ConnectionName
		stmt.HasConnectionName = name.HasConnectionName
		stmt.Channel = channel.Channel
		stmt.HasChannel = channel.HasChannel

		if err := validateChangeMaster(stmt); err != nil {
			yyAppendErr(yylex, yyErrorf(yylex, "%v", err))
			return 1
		}
		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	/* https://dev.mysql.com/doc/refman/8.4/en/change-replication-source-to.html */ /* MySQL 8.0 also accepts MASTER_* aliases with this spelling.
   https://dev.mysql.com/doc/refman/8.0/en/change-replication-source-to.html */
	| changeKeyword replicationKeyword sourceKeyword ReplicationLiteralMode toKeyword ReplicationOptionList ReplicaChannelOpt
		{

		channel := $7.(*ast.ReplicaSuffix)
		stmt := &ast.ChangeMasterStmt{}
		stmt.Replica = true
		stmt.Options = $6.([]*ast.ReplicationOption)
		stmt.Channel = channel.Channel
		stmt.HasChannel = channel.HasChannel

		if err := validateChangeMaster(stmt); err != nil {
			yyAppendErr(yylex, yyErrorf(yylex, "%v", err))
			return 1
		}
		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	;

/* Integer replication options convert token text using my_strtoll10 rather than
   NUM_literal's decimal/float evaluation; heartbeat periods are the exception.
   https://dev.mysql.com/doc/refman/8.4/en/change-replication-source-to.html
   https://github.com/mysql/mysql-server/blob/8.4/sql/sql_yacc.yy
   https://github.com/MariaDB/server/blob/12.3/sql/sql_yacc.yy */
ReplicationLiteralMode:
		{
		/* EMPTY */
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

		var name lex.Ident = syntaxIdent(yylex, $1, yyS[yypt-2].span)
		var value ast.ExprNode = stringLiteral(yylex, $3, yyS[yypt].span)

		replicationOption := &ast.ReplicationOption{}
		replicationOption.Name = name
		replicationOption.Expr = value
		$$ = (*ast.ReplicationOption)(replicationOption)

		$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| ReplicationTLSCipherSuitesOptionName equalToken ReplicationStringOrNullValue
		{

		var name lex.Ident = syntaxIdent(yylex, $1, yyS[yypt-2].span)
		var value ast.ExprNode = $3

		replicationOption := &ast.ReplicationOption{}
		replicationOption.Name = name
		replicationOption.Expr = value
		$$ = (*ast.ReplicationOption)(replicationOption)

		$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| ReplicationNumericOptionName equalToken ReplicationUnsignedValue
		{

		var name lex.Ident = syntaxIdent(yylex, $1, yyS[yypt-2].span)
		var value ast.ExprNode = $3

		replicationOption := &ast.ReplicationOption{}
		replicationOption.Name = name
		replicationOption.Expr = value
		$$ = (*ast.ReplicationOption)(replicationOption)

		$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| sourceHeartbeatPeriodKeyword equalToken ReplicationNumber
		{

		var name lex.Ident = syntaxIdent(yylex, $1, yyS[yypt-2].span)
		var value ast.ExprNode = $3

		replicationOption := &ast.ReplicationOption{}
		replicationOption.Name = name
		replicationOption.Expr = value
		$$ = (*ast.ReplicationOption)(replicationOption)

		$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| ReplicationBooleanOptionName equalToken ReplicationUnsignedValue
		{

		var name lex.Ident = syntaxIdent(yylex, $1, yyS[yypt-2].span)
		var value ast.ExprNode = $3

		replicationOption := &ast.ReplicationOption{}
		replicationOption.Name = name
		replicationOption.Expr = value
		$$ = (*ast.ReplicationOption)(replicationOption)

		$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| requireRowFormatKeyword equalToken ReplicationBinaryValue
		{

		var name lex.Ident = syntaxIdent(yylex, $1, yyS[yypt-2].span)
		var value ast.ExprNode = $3

		replicationOption := &ast.ReplicationOption{}
		replicationOption.Name = name
		replicationOption.Expr = value
		$$ = (*ast.ReplicationOption)(replicationOption)

		$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| ReplicationStrictBinaryOptionName equalToken ReplicationStrictBinaryValue
		{

		var name lex.Ident = syntaxIdent(yylex, $1, yyS[yypt-2].span)
		var value ast.ExprNode = $3

		replicationOption := &ast.ReplicationOption{}
		replicationOption.Name = name
		replicationOption.Expr = value
		$$ = (*ast.ReplicationOption)(replicationOption)

		$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| ReplicationIDListOptionName equalToken '(' ReplicationIDListOpt ')'
		{

		var name lex.Ident = syntaxIdent(yylex, $1, yyS[yypt-4].span)
		replicationOptionValue := &ast.ReplicationOptionValue{}
		replicationOptionValue.Values = $4.([]ast.ExprNode)
		var value ast.ExprNode = replicationOptionValue

		replicationOption := &ast.ReplicationOption{}
		replicationOption.Name = name
		replicationOption.Expr = value
		$$ = (*ast.ReplicationOption)(replicationOption)

		$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| requireTablePrimaryKeyCheckKeyword equalToken ReplicationPrimaryKeyCheckValue
		{

		var name lex.Ident = syntaxIdent(yylex, $1, yyS[yypt-2].span)
		var value ast.ExprNode = $3

		replicationOption := &ast.ReplicationOption{}
		replicationOption.Name = name
		replicationOption.Expr = value
		$$ = (*ast.ReplicationOption)(replicationOption)

		$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| assignGtidsToAnonymousTransactionsKeyword equalToken ReplicationAssignGTIDValue
		{

		var name lex.Ident = syntaxIdent(yylex, $1, yyS[yypt-2].span)
		var value ast.ExprNode = $3

		replicationOption := &ast.ReplicationOption{}
		replicationOption.Name = name
		replicationOption.Expr = value
		$$ = (*ast.ReplicationOption)(replicationOption)

		$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| privilegeChecksUserKeyword equalToken ReplicationPrivilegeValue
		{

		var name lex.Ident = syntaxIdent(yylex, $1, yyS[yypt-2].span)
		var value ast.ExprNode = $3

		replicationOption := &ast.ReplicationOption{}
		replicationOption.Name = name
		replicationOption.Expr = value
		$$ = (*ast.ReplicationOption)(replicationOption)

		$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| ReplicationFileOption /* https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/replication-statements/change-master-to */
	| ReplicationStringDefaultOptionName equalToken ReplicationStringOrDefaultValue
		{

		var name lex.Ident = syntaxIdent(yylex, $1, yyS[yypt-2].span)
		var value ast.ExprNode = $3

		replicationOption := &ast.ReplicationOption{}
		replicationOption.Name = name
		replicationOption.Expr = value
		$$ = (*ast.ReplicationOption)(replicationOption)

		$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| ReplicationNumericDefaultOptionName equalToken ReplicationUnsignedOrDefaultValue
		{

		var name lex.Ident = syntaxIdent(yylex, $1, yyS[yypt-2].span)
		var value ast.ExprNode = $3

		replicationOption := &ast.ReplicationOption{}
		replicationOption.Name = name
		replicationOption.Expr = value
		$$ = (*ast.ReplicationOption)(replicationOption)

		$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| masterHeartbeatPeriodKeyword equalToken ReplicationNumberOrDefaultValue
		{

		var name lex.Ident = syntaxIdent(yylex, $1, yyS[yypt-2].span)
		var value ast.ExprNode = $3

		replicationOption := &ast.ReplicationOption{}
		replicationOption.Name = name
		replicationOption.Expr = value
		$$ = (*ast.ReplicationOption)(replicationOption)

		$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| ReplicationMariaBooleanDefaultOptionName equalToken ReplicationBoolOrDefaultValue
		{

		var name lex.Ident = syntaxIdent(yylex, $1, yyS[yypt-2].span)
		var value ast.ExprNode = $3

		replicationOption := &ast.ReplicationOption{}
		replicationOption.Name = name
		replicationOption.Expr = value
		$$ = (*ast.ReplicationOption)(replicationOption)

		$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| ReplicationMariaBooleanOptionName equalToken ReplicationBoolValue
		{

		var name lex.Ident = syntaxIdent(yylex, $1, yyS[yypt-2].span)
		var value ast.ExprNode = $3

		replicationOption := &ast.ReplicationOption{}
		replicationOption.Name = name
		replicationOption.Expr = value
		$$ = (*ast.ReplicationOption)(replicationOption)

		$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| masterUseGTIDKeyword equalToken ReplicationUseGTIDValue
		{

		var name lex.Ident = syntaxIdent(yylex, $1, yyS[yypt-2].span)
		var value ast.ExprNode = $3

		replicationOption := &ast.ReplicationOption{}
		replicationOption.Name = name
		replicationOption.Expr = value
		$$ = (*ast.ReplicationOption)(replicationOption)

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
		{
		if !replicationBinaryValue($1) {
			yyAppendErr(yylex, yyErrorf(yylex, "Replication boolean option only accepts 0 or 1"))
			return 1
		}
		$$ = $1
		}
	;

/* https://dev.mysql.com/doc/refman/8.4/en/change-replication-source-to.html */
ReplicationStrictBinaryValue:
	NUM
		{
		if getUint64FromNUM($1) > 1 {
			yyAppendErr(yylex, yyErrorf(yylex, "Replication boolean option only accepts integer 0 or 1"))
			return 1
		}
		$$ = numericLiteral(yylex, $1, yyS[yypt].span)
		}
	| ReplicationHexNumber
		{
		if !replicationBinaryValue($1) {
			yyAppendErr(yylex, yyErrorf(yylex, "Replication boolean option only accepts integer 0 or 1"))
			return 1
		}
		$$ = $1
		}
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

		expr := &ast.UnaryOperationExpr{}
		expr.BaseUnaryExpr.Op = pkast.Operator(opcode.Plus)
		expr.BaseUnaryExpr.Expr = replicationUnsignedNumber(yyDollar[2].text, yyS[yypt].span)
		$$ = expr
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

		expr := &ast.UnaryOperationExpr{}
		expr.BaseUnaryExpr.Op = pkast.Operator(opcode.Plus)
		expr.BaseUnaryExpr.Expr = $2.(ast.ExprNode)
		$$ = expr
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
		{
		value, err := replicationHexNumber($1, yyDollar[1].text, yyS[yypt].span)
		if err != nil {
			yyAppendErr(yylex, yyErrorf(yylex, "%v", err))
			return 1
		}
		$$ = value
		}
	;

/* https://dev.mysql.com/doc/refman/8.4/en/change-replication-source-to.html */
ReplicationIDListOpt:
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

		replicationOptionValue := &ast.ReplicationOptionValue{}
		replicationOptionValue.Keyword = "STREAM"
		$$ = replicationOptionValue

		$$.(*ast.ReplicationOptionValue).SetSpan(yyVAL.span)
		}
	| onKeyword
		{

		replicationOptionValue := &ast.ReplicationOptionValue{}
		replicationOptionValue.Keyword = "ON"
		$$ = replicationOptionValue

		$$.(*ast.ReplicationOptionValue).SetSpan(yyVAL.span)
		}
	| offKeyword
		{

		replicationOptionValue := &ast.ReplicationOptionValue{}
		replicationOptionValue.Keyword = "OFF"
		$$ = replicationOptionValue

		$$.(*ast.ReplicationOptionValue).SetSpan(yyVAL.span)
		}
	| generateKeyword
		{

		replicationOptionValue := &ast.ReplicationOptionValue{}
		replicationOptionValue.Keyword = "GENERATE"
		$$ = replicationOptionValue

		$$.(*ast.ReplicationOptionValue).SetSpan(yyVAL.span)
		}
	;

/* https://dev.mysql.com/doc/refman/8.4/en/change-replication-source-to.html */
ReplicationAssignGTIDValue:
	offKeyword
		{

		replicationOptionValue := &ast.ReplicationOptionValue{}
		replicationOptionValue.Keyword = "OFF"
		$$ = replicationOptionValue

		$$.(*ast.ReplicationOptionValue).SetSpan(yyVAL.span)
		}
	| localKeyword
		{

		replicationOptionValue := &ast.ReplicationOptionValue{}
		replicationOptionValue.Keyword = "LOCAL"
		$$ = replicationOptionValue

		$$.(*ast.ReplicationOptionValue).SetSpan(yyVAL.span)
		}
	| stringLiteralToken
		{
		if !validReplicationUUID($1) {
			yyAppendErr(yylex, yyErrorf(yylex, "Invalid UUID for ASSIGN_GTIDS_TO_ANONYMOUS_TRANSACTIONS"))
			return 1
		}
		$$ = stringLiteral(yylex, $1, yyS[yypt].span)
		}
	;

/* https://dev.mysql.com/doc/refman/8.4/en/change-replication-source-to.html */
ReplicationPrivilegeValue:
	Username
		{

		user := $1.(*auth.UserIdentity)
		if user.CurrentUser || user.Username == "" {
			yyAppendErr(yylex, yyErrorf(yylex, "PRIVILEGE_CHECKS_USER requires a named account, not CURRENT_USER"))
			return 1
		}
		replicationOptionValue := &ast.ReplicationOptionValue{}
		replicationOptionValue.User = user
		$$ = replicationOptionValue

		$$.(*ast.ReplicationOptionValue).SetSpan(yyVAL.span)
		}
	| nullKeyword
		{
		$$ = syntaxLiteral(yylex, pkast.LiteralNull, "null", yyS[yypt].span)
		}
	;

/* https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/replication-statements/change-master-to */
ReplicationUseGTIDValue:
	noKeyword
		{

		replicationOptionValue := &ast.ReplicationOptionValue{}
		replicationOptionValue.Keyword = "NO"
		$$ = replicationOptionValue

		$$.(*ast.ReplicationOptionValue).SetSpan(yyVAL.span)
		}
	| currentPosKeyword
		{

		replicationOptionValue := &ast.ReplicationOptionValue{}
		replicationOptionValue.Keyword = "CURRENT_POS"
		$$ = replicationOptionValue

		$$.(*ast.ReplicationOptionValue).SetSpan(yyVAL.span)
		}
	| slavePosKeyword
		{

		replicationOptionValue := &ast.ReplicationOptionValue{}
		replicationOptionValue.Keyword = "SLAVE_POS"
		$$ = replicationOptionValue

		$$.(*ast.ReplicationOptionValue).SetSpan(yyVAL.span)
		}
	/* https://github.com/MariaDB/server/blob/12.3/sql/lex.h */ /* https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/replication-statements/change-master-to */
	| replicaPosKeyword
		{

		replicationOptionValue := &ast.ReplicationOptionValue{}
		replicationOptionValue.Keyword = "REPLICA_POS"
		$$ = replicationOptionValue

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

		var name lex.Ident = syntaxIdent(yylex, $1, yyS[yypt-2].span)
		var value ast.ExprNode = stringLiteral(yylex, $3, yyS[yypt].span)

		replicationOption := &ast.ReplicationOption{}
		replicationOption.Name = name
		replicationOption.Expr = value
		$$ = (*ast.ReplicationOption)(replicationOption)

		$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| masterLogPosKeyword equalToken ReplicationUnsignedNumber
		{

		var name lex.Ident = syntaxIdent(yylex, $1, yyS[yypt-2].span)
		var value ast.ExprNode = $3

		replicationOption := &ast.ReplicationOption{}
		replicationOption.Name = name
		replicationOption.Expr = value
		$$ = (*ast.ReplicationOption)(replicationOption)

		$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| sourceLogPosKeyword equalToken ReplicationUnsignedNumber
		{

		var name lex.Ident = syntaxIdent(yylex, $1, yyS[yypt-2].span)
		var value ast.ExprNode = $3

		replicationOption := &ast.ReplicationOption{}
		replicationOption.Name = name
		replicationOption.Expr = value
		$$ = (*ast.ReplicationOption)(replicationOption)

		$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| relayLogPosKeyword equalToken ReplicationUnsignedValue
		{

		var name lex.Ident = syntaxIdent(yylex, $1, yyS[yypt-2].span)
		var value ast.ExprNode = $3

		replicationOption := &ast.ReplicationOption{}
		replicationOption.Name = name
		replicationOption.Expr = value
		$$ = (*ast.ReplicationOption)(replicationOption)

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

		options := $2.([]*ast.ResetStmt)
		if len(options) == 1 {
			$$ = options[0]
			$$.SetSpan(yyVAL.span)
		} else {
			stmt := &ast.ResetStmt{}
			stmt.Options = options
			$$ = stmt

			$$.SetSpan(yyVAL.span)
		}
		}
	/* https://dev.mysql.com/doc/refman/8.0/en/reset-persist.html */
	| resetKeyword persistKeyword
		{

		stmt := &ast.ResetStmt{}
		stmt.Tp = ast.ResetPersist
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| resetKeyword persistKeyword ResetPersistName
		{

		stmt := &ast.ResetStmt{}
		stmt.Tp = ast.ResetPersist
		stmt.PersistName = $3.(ast.QualifiedName)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| resetKeyword persistKeyword ifKeyword existsKeyword ResetPersistName
		{

		stmt := &ast.ResetStmt{}
		stmt.Tp = ast.ResetPersist
		stmt.IfExists = true
		stmt.PersistName = $5.(ast.QualifiedName)
		$$ = stmt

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

		stmt := &ast.ResetStmt{}
		stmt.Tp = ast.ResetMaster
		$$ = stmt

		$$.(*ast.ResetStmt).SetSpan(yyVAL.span)
		}
	| masterKeyword toKeyword NUM
		{

		stmt := &ast.ResetStmt{}
		stmt.Tp = ast.ResetMaster
		stmt.Args = []ast.ExprNode{numericLiteral(yylex, $3, yyS[yypt].span)}
		$$ = stmt

		$$.(*ast.ResetStmt).SetSpan(yyVAL.span)
		}
	/* https://dev.mysql.com/doc/refman/8.0/en/reset-slave.html */
	| slaveKeyword ResetAllOpt ChannelOpt
		{

		channel := $3.(*ast.ResetSuffix)
		stmt := &ast.ResetStmt{}
		stmt.Tp = ast.ResetSlave
		stmt.All = $2.(bool)
		stmt.Channel = channel.Channel
		stmt.HasChannel = channel.HasChannel
		$$ = stmt

		$$.(*ast.ResetStmt).SetSpan(yyVAL.span)
		}
	/* https://dev.mysql.com/doc/refman/8.0/en/reset-replica.html */
	| replicaKeyword ResetAllOpt ChannelOpt
		{

		channel := $3.(*ast.ResetSuffix)
		stmt := &ast.ResetStmt{}
		stmt.Tp = ast.ResetReplica
		stmt.All = $2.(bool)
		stmt.Channel = channel.Channel
		stmt.HasChannel = channel.HasChannel
		$$ = stmt

		$$.(*ast.ResetStmt).SetSpan(yyVAL.span)
		}
	/* RESET BINARY LOGS AND GTIDS was added in MySQL 8.4.
   https://dev.mysql.com/doc/refman/8.4/en/reset-binary-logs-and-gtids.html */
	| binaryKeyword logsKeyword andKeyword gtidsKeyword
		{

		stmt := &ast.ResetStmt{}
		stmt.Tp = ast.ResetBinaryLogsAndGTIDs
		$$ = stmt

		$$.(*ast.ResetStmt).SetSpan(yyVAL.span)
		}
	| binaryKeyword logsKeyword andKeyword gtidsKeyword toKeyword NUM
		{

		stmt := &ast.ResetStmt{}
		stmt.Tp = ast.ResetBinaryLogsAndGTIDs
		stmt.Args = []ast.ExprNode{numericLiteral(yylex, $6, yyS[yypt].span)}
		$$ = stmt

		$$.(*ast.ResetStmt).SetSpan(yyVAL.span)
		}
	/* https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/reset */
	| queryKeyword cacheKeyword
		{

		stmt := &ast.ResetStmt{}
		stmt.Tp = ast.ResetQueryCache
		$$ = stmt

		$$.(*ast.ResetStmt).SetSpan(yyVAL.span)
		}
	;

/* https://dev.mysql.com/doc/refman/8.4/en/reset-replica.html */
ResetAllOpt:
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
		$$ = syntaxName(syntaxIdent(yylex, $1, yyS[yypt].span))
		}
	| Identifier '.' Identifier
		{
		$$ = syntaxName(syntaxIdent(yylex, $1, yyS[yypt-2].span), syntaxIdent(yylex, $3, yyS[yypt].span))
		}
	| defaultKeyword '.' Identifier
		{
		$$ = syntaxName(syntaxIdent(yylex, "default", yyS[yypt-2].span), syntaxIdent(yylex, $3, yyS[yypt].span))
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

		stmt := &ast.ShutdownStmt{}
		stmt.WaitForAllSlaves = true
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| shutdownKeyword waitKeyword forKeyword allKeyword replicasKeyword
		{

		stmt := &ast.ShutdownStmt{}
		stmt.WaitForAllSlaves = true
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/handler.html */
HandlerStmt:
	handlerKeyword TableName openKeyword HandlerAliasOpt
		{

		stmt := &ast.HandlerStmt{}
		stmt.Tp = ast.HandlerOpen
		stmt.Table = $2.(*ast.TableName)
		stmt.Alias = $4.(lex.Ident)
		stmt.Index = lex.Ident{Span: loc.InvalidSpan()}
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| handlerKeyword Identifier closeKeyword
		{

		stmt := &ast.HandlerStmt{}
		stmt.Tp = ast.HandlerClose
		var name ast.QualifiedName = syntaxName(syntaxIdent(yylex, $2, yyS[yypt-1].span))

		table := &ast.TableName{}
		table.BaseTableRef.Name = name

		table.SetSpan(name.Span)
		stmt.Table = (*ast.TableName)(table)

		stmt.Alias = lex.Ident{Span: loc.InvalidSpan()}
		stmt.Index = lex.Ident{Span: loc.InvalidSpan()}
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| handlerKeyword Identifier readKeyword HandlerDirection HandlerWhereOpt HandlerLimitOpt
		{

		stmt := &ast.HandlerStmt{}
		stmt.Tp = ast.HandlerRead
		var name ast.QualifiedName = syntaxName(syntaxIdent(yylex, $2, yyS[yypt-4].span))

		table := &ast.TableName{}
		table.BaseTableRef.Name = name

		table.SetSpan(name.Span)
		stmt.Table = (*ast.TableName)(table)

		stmt.Direction = $4.(ast.HandlerReadDirection)
		stmt.Limit = $6.(*ast.Limit)

		if $5 != nil {
			stmt.Where = $5.(ast.ExprNode)
		}
		stmt.Alias, stmt.Index = lex.Ident{Span: loc.InvalidSpan()}, lex.Ident{Span: loc.InvalidSpan()}
		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	| handlerKeyword Identifier readKeyword Identifier HandlerRKeyFunction HandlerWhereOpt HandlerLimitOpt
		{

		stmt := &ast.HandlerStmt{}
		stmt.Tp = ast.HandlerRead
		var name ast.QualifiedName = syntaxName(syntaxIdent(yylex, $2, yyS[yypt-5].span))

		table := &ast.TableName{}
		table.BaseTableRef.Name = name

		table.SetSpan(name.Span)
		stmt.Table = (*ast.TableName)(table)

		stmt.Alias = lex.Ident{Span: loc.InvalidSpan()}
		stmt.Index = syntaxIdent(yylex, $4, yyS[yypt-3].span)
		stmt.Direction = $5.(ast.HandlerReadDirection)
		stmt.Limit = $7.(*ast.Limit)

		if $6 != nil {
			stmt.Where = $6.(ast.ExprNode)
		}
		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	| handlerKeyword Identifier readKeyword Identifier HandlerRKeyMode '(' ExpressionList ')' HandlerWhereOpt HandlerLimitOpt
		{

		stmt := &ast.HandlerStmt{}
		stmt.Tp = ast.HandlerRead
		var name ast.QualifiedName = syntaxName(syntaxIdent(yylex, $2, yyS[yypt-8].span))

		table := &ast.TableName{}
		table.BaseTableRef.Name = name

		table.SetSpan(name.Span)
		stmt.Table = (*ast.TableName)(table)

		stmt.Alias = lex.Ident{Span: loc.InvalidSpan()}
		stmt.Index = syntaxIdent(yylex, $4, yyS[yypt-6].span)
		stmt.Op = $5.(pkast.Operator)
		stmt.Values = $7
		stmt.Limit = $10.(*ast.Limit)

		if $9 != nil {
			stmt.Where = $9.(ast.ExprNode)
		}
		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/handler.html */
HandlerAliasOpt:
	/* EMPTY */
		{
		$$ = lex.Ident{Span: loc.InvalidSpan()}
		}
	| Identifier
		{
		$$ = syntaxIdent(yylex, $1, yyS[yypt].span)
		}
	| asKeyword Identifier
		{
		$$ = syntaxIdent(yylex, $2, yyS[yypt].span)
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
HandlerLimitOpt:
	/* EMPTY */
		{
		$$ = (*ast.Limit)(nil)
		}
	| limitKeyword LimitOption
		{

		limit := &ast.Limit{}
		limit.BaseLimit.Count = $2.(ast.ExprNode)

		limit.SetSpan(yyVAL.span)
		$$ = limit
		}
	| limitKeyword LimitOption ',' LimitOption
		{

		limit := &ast.Limit{}
		limit.BaseLimit.Offset = $2.(ast.ExprNode)
		limit.BaseLimit.Count = $4.(ast.ExprNode)

		limit.SetSpan(yyVAL.span)
		$$ = limit
		}
	| limitKeyword LimitOption offsetKeyword LimitOption
		{

		limit := &ast.Limit{}
		limit.BaseLimit.Offset = $4.(ast.ExprNode)
		limit.BaseLimit.Count = $2.(ast.ExprNode)

		limit.SetSpan(yyVAL.span)
		$$ = limit
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/handler.html */
HandlerWhereOpt:
	/* EMPTY */
		{
		$$ = nil
		}
	| whereKeyword Expression
		{
		$$ = $2
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/cache-index.html */
CacheIndexStmt:
	cacheKeyword indexKeyword CacheIndexTableList inKeyword CacheIndexName
		{

		stmt := &ast.CacheIndexStmt{}
		stmt.Tables = $3.([]*ast.CacheIndexTable)
		stmt.Target = $5.(*ast.CacheIndexTarget)

		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	/* https://dev.mysql.com/doc/refman/8.0/en/cache-index.html */
	| cacheKeyword indexKeyword TableName AdminPartition CacheIndexListOpt inKeyword CacheIndexName
		{

		table := $3.(*ast.TableName)
		partitions := $4.([]lex.Ident)
		table.PartitionNames = partitions
		table.SetSpan(loc.Cover(table.Span(), yyS[yypt-3].span))
		entry := &ast.CacheIndexTable{}
		entry.Table = table
		entry.PartitionAll = len(partitions) == 0
		entry.IndexNames = $5.([]lex.Ident)

		entry.SetSpan(loc.Cover(table.Span(), yyS[yypt-2].span))
		stmt := &ast.CacheIndexStmt{}
		stmt.Tables = []*ast.CacheIndexTable{entry}
		stmt.Target = $7.(*ast.CacheIndexTarget)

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
	TableName CacheIndexListOpt
		{

		entry := &ast.CacheIndexTable{}
		entry.Table = $1.(*ast.TableName)
		entry.IndexNames = $2.([]lex.Ident)

		entry.SetSpan(yyVAL.span)
		$$ = entry
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/cache-index.html */
/* https://dev.mysql.com/doc/refman/8.0/en/load-index.html */
CacheIndexListOpt:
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

		cacheIndexTarget := &ast.CacheIndexTarget{}
		cacheIndexTarget.Kind = ast.CacheIndexDefaultTarget
		cacheIndexTarget.Name = lex.Ident{Span: loc.InvalidSpan()}

		cacheIndexTarget.SetSpan(yyVAL.span)
		$$ = cacheIndexTarget
		}
	| Identifier
		{

		cacheIndexTarget := &ast.CacheIndexTarget{}
		cacheIndexTarget.Kind = ast.CacheIndexIdentifierTarget
		cacheIndexTarget.Name = syntaxIdent(yylex, $1, yyS[yypt].span)

		cacheIndexTarget.SetSpan(yyVAL.span)
		$$ = cacheIndexTarget
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/load-index.html */
LoadIndexStmt:
	loadKeyword indexKeyword intoKeyword cacheKeyword LoadIndexTableList
		{

		stmt := &ast.LoadIndexStmt{}
		stmt.Tables = $5.([]*ast.LoadIndexTable)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	/* https://dev.mysql.com/doc/refman/8.0/en/load-index.html */
	| loadKeyword indexKeyword intoKeyword cacheKeyword TableName AdminPartition CacheIndexListOpt LoadIndexIgnoreLeavesOpt
		{

		table := $5.(*ast.TableName)
		partitions := $6.([]lex.Ident)
		table.PartitionNames = partitions
		table.SetSpan(loc.Cover(table.Span(), yyS[yypt-2].span))
		entry := &ast.LoadIndexTable{}
		entry.Table = table
		entry.PartitionAll = len(partitions) == 0
		entry.IndexNames = $7.([]lex.Ident)
		entry.IgnoreLeaves = $8.(bool)

		entry.SetSpan(loc.Span{Start: table.Span().Start, End: yyVAL.span.End})
		stmt := &ast.LoadIndexStmt{}
		stmt.Tables = []*ast.LoadIndexTable{entry}
		$$ = stmt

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
	TableName CacheIndexListOpt LoadIndexIgnoreLeavesOpt
		{

		entry := &ast.LoadIndexTable{}
		entry.Table = $1.(*ast.TableName)
		entry.IndexNames = $2.([]lex.Ident)
		entry.IgnoreLeaves = $3.(bool)
		$$ = entry

		$$.(*ast.LoadIndexTable).SetSpan(yyVAL.span)
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/load-index.html */
LoadIndexIgnoreLeavesOpt:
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

/* https://dev.mysql.com/doc/refman/8.0/en/load-index.html */
LoadIndexName:
	Identifier
	| primaryKeyword
		{
		$$ = "PRIMARY"
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/load-xml.html */
LoadXMLStmt:
	loadKeyword xmlKeyword LoadXMLPriorityOpt LocalOpt infileKeyword stringLiteralToken DuplicateOpt intoKeyword tableKeyword TableName PartitionNameListOpt FileCharsetClauseOpt LoadXMLRowTagOpt LoadXMLIgnoreLinesOpt ParenthesizedColumnNameOrUserVariableListOpt LoadDataSetSpecOpt
		{
		stmt := $14.(*ast.LoadXMLStmt)
		stmt.Priority = $3
		stmt.Path = $6
		stmt.OnDuplicate = $7.(ast.OnDuplicateKeyHandlingType)
		stmt.Table = $10.(*ast.TableName)
		stmt.Table.PartitionNames = $11.([]lex.Ident)
		stmt.Charset = charsetName($12.(lex.Ident))
		stmt.ColumnsAndUserVars = $15.([]*ast.ColumnNameOrUserVar)
		if $16 != nil {
			stmt.ColumnAssignments = $16.([]*ast.Assignment)
		}
		if $4 != nil {
			stmt.IsLocal = true
		}
		if tag := $13.(*ast.LoadXMLTagInfo); tag != nil {
			stmt.RowTag = tag.RowTag
			stmt.HasRowTag = tag.HasRowTag
		}
		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/load-xml.html */
LoadXMLPriorityOpt:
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
LoadXMLIgnoreLinesOpt:
	/* EMPTY */
		{
		$$ = &ast.LoadXMLStmt{}
		}
	| ignoreKeyword NUM linesKeyword
		{

		loadXMLStmt := &ast.LoadXMLStmt{}
		loadDataStmt := ast.LoadDataStmt{}
		loadDataStmt.IgnoreLines = getUint64FromNUM($2)
		loadXMLStmt.LoadDataStmt = loadDataStmt
		loadXMLStmt.HasIgnoreLines = true
		$$ = loadXMLStmt
		}
	| ignoreKeyword NUM rowsKeyword
		{

		loadXMLStmt := &ast.LoadXMLStmt{}
		loadDataStmt := ast.LoadDataStmt{}
		loadDataStmt.IgnoreLines = getUint64FromNUM($2)
		loadXMLStmt.LoadDataStmt = loadDataStmt
		loadXMLStmt.HasIgnoreLines = true
		loadXMLStmt.IgnoreRows = true
		$$ = loadXMLStmt
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/load-xml.html */
LoadXMLRowTagOpt:
	/* EMPTY */
		{
		$$ = (*ast.LoadXMLTagInfo)(nil)
		}
	| rowsKeyword identifiedKeyword byKeyword stringLiteralToken
		{

		loadXMLTagInfo := &ast.LoadXMLTagInfo{}
		loadXMLTagInfo.RowTag = $4
		loadXMLTagInfo.HasRowTag = true
		$$ = loadXMLTagInfo
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/rename-user.html */
RenameUserStmt:
	renameKeyword userKeyword RenameUserPairList
		{

		stmt := &ast.RenameUserStmt{}
		stmt.Pairs = $3.([]*ast.RenameUserPair)
		$$ = stmt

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

		renameUserPair := &ast.RenameUserPair{}
		renameUserPair.From = $1.(*auth.UserIdentity)
		renameUserPair.To = $3.(*auth.UserIdentity)
		$$ = renameUserPair

		$$.(*ast.RenameUserPair).SetSpan(yyVAL.span)
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/import-table.html */
ImportTableStmt:
	importKeyword tableKeyword fromKeyword StringList
		{

		stmt := &ast.ImportTableStmt{}
		stmt.Paths = typeStringValues($4.([]*pkast.BaseLiteralExpr))
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/install-plugin.html */
InstallPluginStmt:
	installKeyword pluginKeyword Identifier sonameKeyword stringLiteralToken
		{

		stmt := &ast.InstallPluginStmt{}
		stmt.Name = syntaxIdent(yylex, $3, yyS[yypt-2].span)
		stmt.Soname = $5
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/uninstall-plugin.html */
UninstallPluginStmt:
	uninstallKeyword pluginKeyword Identifier
		{

		stmt := &ast.UninstallPluginStmt{}
		stmt.Name = syntaxIdent(yylex, $3, yyS[yypt].span)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/install-component.html */
InstallComponentStmt:
	installKeyword componentKeyword StringList
		{

		stmt := &ast.InstallComponentStmt{}
		stmt.URIs = typeStringValues($3.([]*pkast.BaseLiteralExpr))
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| installKeyword componentKeyword StringList setKeyword ComponentSetValueList
		{

		stmt := &ast.InstallComponentStmt{}
		stmt.URIs = typeStringValues($3.([]*pkast.BaseLiteralExpr))
		stmt.SetValues = $5.([]*ast.ComponentSetValue)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/uninstall-component.html */
UninstallComponentStmt:
	uninstallKeyword componentKeyword StringList
		{

		stmt := &ast.UninstallComponentStmt{}
		stmt.URIs = typeStringValues($3.([]*pkast.BaseLiteralExpr))
		$$ = stmt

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

		componentSetValue := &ast.ComponentSetValue{}
		componentSetValue.Scope = "GLOBAL"
		componentSetValue.Name = $2
		componentSetValue.Value = $4
		$$ = componentSetValue

		$$.(*ast.ComponentSetValue).SetSpan(yyVAL.span)
		}
	| persistKeyword Identifier equalToken SetExpr
		{

		componentSetValue := &ast.ComponentSetValue{}
		componentSetValue.Scope = "PERSIST"
		componentSetValue.Name = $2
		componentSetValue.Value = $4
		$$ = componentSetValue

		$$.(*ast.ComponentSetValue).SetSpan(yyVAL.span)
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/clone.html */
CloneStmt:
	cloneKeyword localKeyword dataKeyword directoryKeyword EqOpt stringLiteralToken
		{

		stmt := &ast.CloneStmt{}
		stmt.Local = true
		stmt.DataDir = $6
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| cloneKeyword instanceKeyword fromKeyword Username ':' NUM identifiedKeyword byKeyword stringLiteralToken CloneSSLOpt
		{

		stmt := &ast.CloneStmt{}
		stmt.User = $4.(*auth.UserIdentity)
		stmt.Port = getUint64FromNUM($6)
		stmt.Password = $9
		stmt.SSL = $10.(string)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| cloneKeyword instanceKeyword fromKeyword Username ':' NUM identifiedKeyword byKeyword stringLiteralToken dataKeyword directoryKeyword EqOpt stringLiteralToken CloneSSLOpt
		{

		stmt := &ast.CloneStmt{}
		stmt.User = $4.(*auth.UserIdentity)
		stmt.Port = getUint64FromNUM($6)
		stmt.Password = $9
		stmt.DataDir = $13
		stmt.SSL = $14.(string)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/clone.html */
CloneSSLOpt:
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
	getKeyword DiagnosticsAreaOpt diagnosticsKeyword DiagnosticsInfo
		{
		stmt := $4.(*ast.GetDiagnosticsStmt)
		stmt.Stacked = $2.(bool)
		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/get-diagnostics.html */
DiagnosticsAreaOpt:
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

		stmt := &ast.GetDiagnosticsStmt{}
		stmt.Condition = $2
		stmt.Items = $3.([]*ast.DiagnosticsItem)
		$$ = stmt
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
		{
		diagnosticsItem := $1.(*ast.DiagnosticsItem)
		name, ok := diagnosticsStatementItemName($3)
		if !ok {
			yyAppendErr(yylex, yyErrorf(yylex, "unknown diagnostics statement item '%s'", $3))
			return 1
		}
		diagnosticsItem.Name = name
		diagnosticsItem.SetSpan(yyVAL.span)
		$$ = diagnosticsItem
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/get-diagnostics.html */
DiagnosticsConditionItem:
	DiagnosticsTarget equalToken DiagnosticsConditionItemName
		{
		diagnosticsItem := $1.(*ast.DiagnosticsItem)
		name, ok := diagnosticsConditionItemName($3)
		if !ok {
			yyAppendErr(yylex, yyErrorf(yylex, "unknown diagnostics condition item '%s'", $3))
			return 1
		}
		diagnosticsItem.Name = name
		diagnosticsItem.SetSpan(yyVAL.span)
		$$ = diagnosticsItem
		}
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

		diagnosticsItem := &ast.DiagnosticsItem{}
		var l yyLexer = yylex
		var name string = $1
		var tokenSpan loc.Span = yyS[yypt].span
		var kind ast.VariableTargetKind = ast.VariableTargetLocal
		var prefix ast.VariablePrefix = ast.VariablePrefixNone

		target := &ast.VariableTarget{}
		target.Name = syntaxName(syntaxIdent(l, name, tokenSpan))
		target.Kind = kind
		target.Prefix = prefix

		target.SetSpan(tokenSpan)
		diagnosticsItem.Target = (*ast.VariableTarget)(target)

		$$ = diagnosticsItem
		}
	| singleAtIdentifierToken
		{

		diagnosticsItem := &ast.DiagnosticsItem{}
		diagnosticsItem.Target = syntaxAtVariableTarget(yylex, $1, yyS[yypt].span)
		$$ = diagnosticsItem
		}
	;

FullOpt:
	/* EMPTY */
		{
		$$ = false
		}
	| fullKeyword
		{
		$$ = true
		}
	;

ShowDatabaseNameOpt:
	/* EMPTY */
		{
		$$ = lex.Ident{Span: loc.InvalidSpan()}
		}
	| FromOrIn DBName
		{
		$$ = syntaxIdent(yylex, $2.(string), yyS[yypt].span)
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
	flushKeyword NoWriteToBinLogAliasOpt FlushOption
		{
		stmt := $3.(*ast.FlushStmt)
		stmt.NoWriteToBinLog = $2.(bool)
		$$ = stmt
		$$.SetSpan(yyVAL.span)
		}
	;

FlushOption:
	privilegesKeyword
		{

		stmt := &ast.FlushStmt{}
		stmt.Tp = ast.FlushPrivileges
		$$ = stmt

		$$.(ast.Node).SetSpan(yyVAL.span)
		}
	| statusKeyword
		{

		stmt := &ast.FlushStmt{}
		stmt.Tp = ast.FlushStatus
		$$ = stmt

		$$.(ast.Node).SetSpan(yyVAL.span)
		}
	| TableOrTables TableNameListOpt WithReadLockOpt
		{

		stmt := &ast.FlushStmt{}
		stmt.Tp = ast.FlushTables
		stmt.Tables = $2.([]*ast.TableName)
		stmt.ReadLock = $3.(bool)
		$$ = stmt

		$$.(ast.Node).SetSpan(yyVAL.span)
		}
	;

NoWriteToBinLogAliasOpt:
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

TableNameListOpt:
	%prec emptyPrecedence
		{
		$$ = []*ast.TableName{}
		}
	| TableNameList
		{
		$$ = $1
		}
	;

WithReadLockOpt:
	/* EMPTY */
		{
		$$ = false
		}
	| withKeyword readKeyword lockKeyword
		{
		$$ = true
		}
	;

SpStmtOpt:
		{
		/* EMPTY */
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
	| ValuesSetOprStmt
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
	| SetOprStmt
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

SpStmtListOpt:
		{
		/* EMPTY */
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

SpLabelPrefixOpt:
		{
		/* EMPTY */
		$$ = lex.Ident{Span: loc.InvalidSpan()}
		}
	| SpLabelName ':'
		{
		$$ = $1
		}
	;

SpLabelName:
	identifierToken
		{
		$$ = syntaxIdent(yylex, $1, yyS[yypt].span)
		}
	| accountKeyword
		{
		$$ = syntaxIdent(yylex, $1, yyS[yypt].span)
		}
	| alwaysKeyword
		{
		$$ = syntaxIdent(yylex, $1, yyS[yypt].span)
		}
	| backupKeyword
		{
		$$ = syntaxIdent(yylex, $1, yyS[yypt].span)
		}
	| closeKeyword
		{
		$$ = syntaxIdent(yylex, $1, yyS[yypt].span)
		}
	| formatKeyword
		{
		$$ = syntaxIdent(yylex, $1, yyS[yypt].span)
		}
	| invisibleKeyword
		{
		$$ = syntaxIdent(yylex, $1, yyS[yypt].span)
		}
	| openKeyword
		{
		$$ = syntaxIdent(yylex, $1, yyS[yypt].span)
		}
	| optionsKeyword
		{
		$$ = syntaxIdent(yylex, $1, yyS[yypt].span)
		}
	| removeKeyword
		{
		$$ = syntaxIdent(yylex, $1, yyS[yypt].span)
		}
	| roleKeyword
		{
		$$ = syntaxIdent(yylex, $1, yyS[yypt].span)
		}
	| queryKeyword
		{
		$$ = syntaxIdent(yylex, $1, yyS[yypt].span)
		}
	| namesKeyword
		{
		$$ = syntaxIdent(yylex, $1, yyS[yypt].span)
		}
	| passwordKeyword
		{
		$$ = syntaxIdent(yylex, $1, yyS[yypt].span)
		}
	| securityKeyword
		{
		$$ = syntaxIdent(yylex, $1, yyS[yypt].span)
		}
	| serverKeyword
		{
		$$ = syntaxIdent(yylex, $1, yyS[yypt].span)
		}
	| sonameKeyword
		{
		$$ = syntaxIdent(yylex, $1, yyS[yypt].span)
		}
	| upgradeKeyword
		{
		$$ = syntaxIdent(yylex, $1, yyS[yypt].span)
		}
	| visibleKeyword
		{
		$$ = syntaxIdent(yylex, $1, yyS[yypt].span)
		}
	| wrapperKeyword
		{
		$$ = syntaxIdent(yylex, $1, yyS[yypt].span)
		}
	;

SpLabelSuffixOpt:
		{
		/* EMPTY */
		$$ = lex.Ident{Span: loc.InvalidSpan()}
		}
	| SpLabelName
		{
		$$ = $1
		}
	;

SpAtomicOpt:
		{
		/* EMPTY */
		$$ = false
		}
	| notKeyword atomicKeyword
		{
		$$ = true
		}
	;

SpBeginStmt:
	SpLabelPrefixOpt beginKeyword SpAtomicOpt SpStmtListOpt endKeyword SpLabelSuffixOpt
		{

		if $6.(lex.Ident).Present() && $1.(lex.Ident).Present() && $6.(lex.Ident).Name != $1.(lex.Ident).Name {
			yyAppendErr(yylex, yyErrorf(yylex, "the end label '%s' does not match the begin label '%s'", $6.(lex.Ident).Name, $1.(lex.Ident).Name))
			return 1
		}
		stmt := &ast.BeginEndStmt{}
		stmt.NotAtomic = $3.(bool)
		stmt.List = $4.([]ast.StmtNode)

		stmt.Label = $1.(lex.Ident)
		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	;

SpIfStmt:
	ifKeyword Expression thenKeyword SpStmtListOpt SpElseIfClauseListOpt SpElseOpt endKeyword ifKeyword
		{

		conditions := make([]*ast.IfClause, 0, 1+len($5.([]*ast.IfClause)))
		first := &ast.IfClause{}
		first.Condition = $2.(ast.ExprNode)
		first.List = $4.([]ast.StmtNode)

		first.SetSpan(loc.Cover(yyS[yypt-7].span, loc.Cover(yyS[yypt-5].span, yyS[yypt-4].span)))
		conditions = append(conditions, first)
		conditions = append(conditions, $5.([]*ast.IfClause)...)
		stmt := &ast.IfStmt{}
		stmt.Conditions = conditions
		stmt.ElseList = $6.([]ast.StmtNode)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

SpElseIfClauseListOpt:
		{
		/* EMPTY */
		$$ = []*ast.IfClause(nil)
		}
	| SpElseIfClauseListOpt elseifKeyword Expression thenKeyword SpStmtListOpt
		{

		clause := &ast.IfClause{}
		clause.Condition = $3.(ast.ExprNode)
		clause.List = $5.([]ast.StmtNode)
		clause.ElseIf = true

		clause.SetSpan(loc.Cover(yyS[yypt-3].span, loc.Cover(yyS[yypt-1].span, yyS[yypt].span)))
		$$ = append($1.([]*ast.IfClause), clause)
		}
	;

SpElseOpt:
		{
		/* EMPTY */
		$$ = []ast.StmtNode(nil)
		}
	| elseKeyword SpStmtListOpt
		{
		$$ = $2
		}
	;

SpCaseStmt:
	caseKeyword ExpressionOpt SpWhenClauseList SpCaseElseOpt endKeyword caseKeyword
		{

		stmt := &ast.CaseStmt{}
		stmt.Whens = $3.([]*ast.CaseWhenClause)
		stmt.ElseList = $4.([]ast.StmtNode)

		if v, ok := $2.(ast.ExprNode); ok {
			stmt.Value = v
		}
		stmt.SetSpan(yyVAL.span)
		$$ = stmt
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
	whenKeyword Expression thenKeyword SpStmtListOpt
		{

		caseWhenClause := &ast.CaseWhenClause{}
		caseWhenClause.Expr = $2.(ast.ExprNode)
		caseWhenClause.List = $4.([]ast.StmtNode)
		$$ = caseWhenClause

		$$.(*ast.CaseWhenClause).SetSpan(yyVAL.span)
		}
	;

SpCaseElseOpt:
		{
		/* EMPTY */
		$$ = []ast.StmtNode(nil)
		}
	| elseKeyword SpStmtListOpt
		{
		$$ = $2
		}
	;

SpWhileStmt:
	SpLabelPrefixOpt whileKeyword Expression doKeyword SpStmtListOpt endKeyword whileKeyword SpLabelSuffixOpt
		{

		if $8.(lex.Ident).Present() && $1.(lex.Ident).Present() && $8.(lex.Ident).Name != $1.(lex.Ident).Name {
			yyAppendErr(yylex, yyErrorf(yylex, "the end label '%s' does not match the begin label '%s'", $8.(lex.Ident).Name, $1.(lex.Ident).Name))
			return 1
		}
		stmt := &ast.WhileStmt{}
		stmt.Label = $1.(lex.Ident)
		stmt.Condition = $3.(ast.ExprNode)
		stmt.List = $5.([]ast.StmtNode)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

SpRepeatStmt:
	SpLabelPrefixOpt repeatKeyword SpStmtListOpt untilKeyword Expression endKeyword repeatKeyword SpLabelSuffixOpt
		{

		if $8.(lex.Ident).Present() && $1.(lex.Ident).Present() && $8.(lex.Ident).Name != $1.(lex.Ident).Name {
			yyAppendErr(yylex, yyErrorf(yylex, "the end label '%s' does not match the begin label '%s'", $8.(lex.Ident).Name, $1.(lex.Ident).Name))
			return 1
		}
		stmt := &ast.RepeatStmt{}
		stmt.Label = $1.(lex.Ident)
		stmt.Condition = $5.(ast.ExprNode)
		stmt.List = $3.([]ast.StmtNode)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

SpLoopStmt:
	SpLabelPrefixOpt loopKeyword SpStmtListOpt endKeyword loopKeyword SpLabelSuffixOpt
		{

		if $6.(lex.Ident).Present() && $1.(lex.Ident).Present() && $6.(lex.Ident).Name != $1.(lex.Ident).Name {
			yyAppendErr(yylex, yyErrorf(yylex, "the end label '%s' does not match the begin label '%s'", $6.(lex.Ident).Name, $1.(lex.Ident).Name))
			return 1
		}
		stmt := &ast.LoopStmt{}
		stmt.Label = $1.(lex.Ident)
		stmt.List = $3.([]ast.StmtNode)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

SpForStmt:
	SpLabelPrefixOpt SpForBody SpLabelSuffixOpt
		{
		if $3.(lex.Ident).Present() && $1.(lex.Ident).Present() && $3.(lex.Ident).Name != $1.(lex.Ident).Name {
			yyAppendErr(yylex, yyErrorf(yylex, "the end label '%s' does not match the begin label '%s'", $3.(lex.Ident).Name, $1.(lex.Ident).Name))
			return 1
		}
		stmt := $2.(*ast.ForStmt)
		stmt.Label = $1.(lex.Ident)
		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	;

TopLevelForStmt:
	SpForBody
	;

SpForBody:
	forKeyword identifierToken inKeyword Expression rangeDotsToken Expression doKeyword SpStmtListOpt endKeyword forKeyword
		{

		stmt := &ast.ForStmt{}
		stmt.Variable = syntaxIdent(yylex, $2, yyS[yypt-8].span)
		stmt.LowerBound = $4
		stmt.UpperBound = $6
		stmt.List = $8.([]ast.StmtNode)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| forKeyword identifierToken inKeyword '(' SelectStmt ')' doKeyword SpStmtListOpt endKeyword forKeyword
		{

		stmt := &ast.ForStmt{}
		stmt.Variable = syntaxIdent(yylex, $2, yyS[yypt-8].span)
		stmt.Query = $5.(ast.QueryNode)
		stmt.List = $8.([]ast.StmtNode)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

SpLeaveStmt:
	leaveKeyword SpLabelName
		{

		stmt := &ast.LeaveStmt{}
		stmt.Label = $2.(lex.Ident)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

SpIterateStmt:
	iterateKeyword SpLabelName
		{

		stmt := &ast.IterateStmt{}
		stmt.Label = $2.(lex.Ident)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

SpOpenStmt:
	openKeyword identifierToken
		{

		stmt := &ast.OpenStmt{}
		stmt.Name = syntaxIdent(yylex, $2, yyS[yypt].span)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

SpCloseStmt:
	closeKeyword identifierToken
		{

		stmt := &ast.CloseStmt{}
		stmt.Name = syntaxIdent(yylex, $2, yyS[yypt].span)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

SpFetchStmt:
	fetchKeyword Identifier intoKeyword SpLocalNameList
		{

		targets := $4.([]*ast.VariableTarget)
		stmt := &ast.FetchStmt{}
		stmt.Name = syntaxIdent(yylex, $2, yyS[yypt-2].span)
		stmt.Targets = targets
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| fetchKeyword fromKeyword Identifier intoKeyword SpLocalNameList
		{

		targets := $5.([]*ast.VariableTarget)
		stmt := &ast.FetchStmt{}
		stmt.Name = syntaxIdent(yylex, $3, yyS[yypt-2].span)
		stmt.HasFrom = true
		stmt.Targets = targets
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| fetchKeyword nextKeyword fromKeyword Identifier intoKeyword SpLocalNameList
		{

		targets := $6.([]*ast.VariableTarget)
		stmt := &ast.FetchStmt{}
		stmt.Name = syntaxIdent(yylex, $4, yyS[yypt-2].span)
		stmt.HasNext = true
		stmt.HasFrom = true
		stmt.Targets = targets
		$$ = stmt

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

		var l yyLexer = yylex
		var name string = $1
		var tokenSpan loc.Span = yyS[yypt].span
		var kind ast.VariableTargetKind = ast.VariableTargetLocal
		var prefix ast.VariablePrefix = ast.VariablePrefixNone

		variableTarget := &ast.VariableTarget{}
		variableTarget.Name = syntaxName(syntaxIdent(l, name, tokenSpan))
		variableTarget.Kind = kind
		variableTarget.Prefix = prefix

		variableTarget.SetSpan(tokenSpan)
		$$ = (*ast.VariableTarget)(variableTarget)
		}
	| Identifier '.' Identifier
		{

		var l yyLexer = yylex
		var left string = $1
		var right string = $3
		var resultSpan loc.Span = yyVAL.span
		var rightSpan loc.Span = yyS[yypt].span
		var kind ast.VariableTargetKind = ast.VariableTargetRowField

		variableTarget := &ast.VariableTarget{}
		variableTarget.Name = syntaxName(
			syntaxIdent(l, left, loc.Span{Start: resultSpan.Start, End: rightSpan.Start - 1}),
			syntaxIdent(l, right, rightSpan),
		)
		variableTarget.Kind = kind

		variableTarget.SetSpan(resultSpan)
		$$ = (*ast.VariableTarget)(variableTarget)
		}
	;

SpLocalNameList:
	Identifier
		{

		var l yyLexer = yylex
		var name string = $1
		var tokenSpan loc.Span = yyS[yypt].span
		var kind ast.VariableTargetKind = ast.VariableTargetLocal
		var prefix ast.VariablePrefix = ast.VariablePrefixNone

		target := &ast.VariableTarget{}
		target.Name = syntaxName(syntaxIdent(l, name, tokenSpan))
		target.Kind = kind
		target.Prefix = prefix

		target.SetSpan(tokenSpan)
		nested := (*ast.VariableTarget)(target)

		$$ = []*ast.VariableTarget{nested}
		}
	| SpLocalNameList ',' Identifier
		{

		names := $1.([]*ast.VariableTarget)
		var l yyLexer = yylex
		var name string = $3
		var tokenSpan loc.Span = yyS[yypt].span
		var kind ast.VariableTargetKind = ast.VariableTargetLocal
		var prefix ast.VariablePrefix = ast.VariablePrefixNone

		variableTarget := &ast.VariableTarget{}
		variableTarget.Name = syntaxName(syntaxIdent(l, name, tokenSpan))
		variableTarget.Kind = kind
		variableTarget.Prefix = prefix

		variableTarget.SetSpan(tokenSpan)
		target := (*ast.VariableTarget)(variableTarget)

		$$ = append(names, target)
		}
	;

SelectIntoOpt:
	/* EMPTY */ %prec emptyPrecedence
		{
		$$ = nil
		}
	| SelectIntoClause
	;

SelectIntoClause:
	intoKeyword SpNameList
		{

		targets := $2.([]*ast.VariableTarget)
		intoClause := &ast.SelectIntoStatement{}
		intoClause.Tp = ast.SelectIntoVarList
		intoClause.Targets = targets
		$$ = intoClause

		$$.(*ast.SelectIntoStatement).SetSpan(yyVAL.span)
		}
	| intoKeyword outfileKeyword stringLiteralToken SelectIntoOutfileOptions
		{
		intoClause := $4.(*ast.SelectIntoStatement)
		intoClause.FileName = $3
		intoClause.SetSpan(yyVAL.span)
		$$ = intoClause
		}
	| intoKeyword dumpfileKeyword stringLiteralToken
		{

		intoClause := &ast.SelectIntoStatement{}
		intoClause.Tp = ast.SelectIntoDumpfile
		intoClause.FileName = $3
		$$ = intoClause

		$$.(*ast.SelectIntoStatement).SetSpan(yyVAL.span)
		}
	;

SelectIntoOutfileOptions:
	FileCharsetClauseOpt FieldsOpt LinesOpt
		{

		intoClause := &ast.SelectIntoStatement{}
		intoClause.Tp = ast.SelectIntoOutfile
		intoClause.Charset = charsetName($1.(lex.Ident))
		intoClause.Fields = $2.(*ast.FieldsClause)
		intoClause.Lines = $3.(*ast.LinesClause)
		$$ = intoClause
		}
	;

SpDeclareStmt:
	declareKeyword SpVarNameList Type SpDeclareDefaultOpt
		{

		stmt := &ast.DeclareStmt{}
		stmt.Names = $2.([]lex.Ident)
		stmt.Type = $3.(*ast.TypeName)

		if $4 != nil {
			stmt.Default = $4.(ast.ExprNode)
		}
		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	| declareKeyword SpVarNameList SpRowType SpDeclareDefaultOpt
		{

		stmt := &ast.DeclareStmt{}
		stmt.Names = $2.([]lex.Ident)
		stmt.RowType = $3.([]*ast.ColumnDef)

		if $4 != nil {
			stmt.Default = $4.(ast.ExprNode)
		}
		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	| declareKeyword SpVarNameList typeKeyword ofKeyword ColumnName SpDeclareDefaultOpt
		{

		stmt := &ast.DeclareStmt{}
		stmt.Names = $2.([]lex.Ident)
		stmt.TypeRef = namePointer($5.(ast.QualifiedName))

		if $6 != nil {
			stmt.Default = $6.(ast.ExprNode)
		}
		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	| declareKeyword SpVarNameList rowKeyword typeKeyword ofKeyword ColumnName SpDeclareDefaultOpt
		{

		stmt := &ast.DeclareStmt{}
		stmt.Names = $2.([]lex.Ident)
		stmt.TypeRef = namePointer($6.(ast.QualifiedName))
		stmt.RowTypeRef = true

		if $7 != nil {
			stmt.Default = $7.(ast.ExprNode)
		}
		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	| declareKeyword identifierToken conditionKeyword forKeyword SpConditionValue
		{

		stmt := &ast.DeclareConditionStmt{}
		stmt.Name = syntaxIdent(yylex, $2, yyS[yypt-3].span)
		stmt.Condition = $5.(*ast.HandlerCondition)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| declareKeyword identifierToken cursorKeyword forKeyword SelectStmt
		{

		stmt := &ast.DeclareCursorStmt{}
		stmt.Name = syntaxIdent(yylex, $2, yyS[yypt-3].span)
		stmt.Select = $5.(ast.QueryNode)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| declareKeyword identifierToken cursorKeyword forKeyword ProcedureAnalyseStmt
		{

		stmt := &ast.DeclareCursorStmt{}
		stmt.Name = syntaxIdent(yylex, $2, yyS[yypt-3].span)
		stmt.Select = $5.(ast.QueryNode)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| declareKeyword SpHandlerAction handlerKeyword forKeyword SpConditionValueList SpStmt
		{

		stmt := &ast.DeclareHandlerStmt{}
		stmt.Action = $2.(ast.HandlerType)
		stmt.Conditions = $5.([]*ast.HandlerCondition)
		stmt.Stmt = $6.(ast.StmtNode)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

SpVarNameList:
	SpVarName
		{
		$$ = []lex.Ident{$1.(lex.Ident)}
		}
	| SpVarNameList ',' SpVarName
		{
		$$ = append($1.([]lex.Ident), $3.(lex.Ident))
		}
	;

SpVarName:
	identifierToken
		{
		$$ = syntaxIdent(yylex, $1, yyS[yypt].span)
		}
	| queryKeyword
		{
		$$ = syntaxIdent(yylex, $1, yyS[yypt].span)
		}
	| namesKeyword
		{
		$$ = syntaxIdent(yylex, $1, yyS[yypt].span)
		}
	| roleKeyword
		{
		$$ = syntaxIdent(yylex, $1, yyS[yypt].span)
		}
	| passwordKeyword
		{
		$$ = syntaxIdent(yylex, $1, yyS[yypt].span)
		}
	| countKeyword
		{
		$$ = syntaxIdent(yylex, $1, yyS[yypt].span)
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

		name := syntaxName(syntaxIdent(yylex, $1, yyS[yypt-1].span))
		var qualifiedName ast.QualifiedName = name
		var typ pkast.TypeNode = $2.(*ast.TypeName)
		var options []*ast.ColumnOption = nil
		var resultSpan loc.Span = yyVAL.span

		column := &ast.ColumnDef{}
		column.BaseColumnDef.Name = qualifiedName
		column.BaseColumnDef.Type = typ
		column.Options = options

		column.SetSpan(resultSpan)
		$$ = (*ast.ColumnDef)(column)
		}
	;

SpDeclareDefaultOpt:
		{
		/* EMPTY */
		$$ = (ast.ExprNode)(nil)
		}
	| defaultKeyword Expression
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

		handlerCondition := &ast.HandlerCondition{}
		handlerCondition.Type = ast.HandlerConditionSQLState
		handlerCondition.SQLState = $3
		$$ = handlerCondition
		}
	| sqlStateKeyword stringLiteralToken
		{

		handlerCondition := &ast.HandlerCondition{}
		handlerCondition.Type = ast.HandlerConditionSQLState
		handlerCondition.SQLState = $2
		$$ = handlerCondition
		}
	| integerLiteralToken
		{
		$$ = ast.NewErrnoHandlerCondition($1)
		}
	| identifierToken
		{

		handlerCondition := &ast.HandlerCondition{}
		handlerCondition.Type = ast.HandlerConditionName
		handlerCondition.Value = syntaxIdent(yylex, $1, yyS[yypt].span)
		$$ = handlerCondition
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

SpConditionValueOpt:
		{
		/* EMPTY */
		$$ = (*ast.HandlerCondition)(nil)
		}
	| SpConditionValue
		{
		$$ = $1
		}
	;

SpSignalInfoItemListOpt:
		{
		/* EMPTY */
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
	identifierToken equalToken Expression
		{

		signalInfoItem := &ast.SignalInfoItem{}
		signalInfoItem.Name = syntaxIdent(yylex, $1, yyS[yypt-2].span)
		signalInfoItem.Value = $3.(ast.ExprNode)
		$$ = signalInfoItem
		}
	;

SpSignalStmt:
	signalKeyword SpConditionValue SpSignalInfoItemListOpt
		{

		stmt := &ast.SignalStmt{}
		stmt.Condition = $2.(*ast.HandlerCondition)
		stmt.InfoItems = $3.([]*ast.SignalInfoItem)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

SpResignalStmt:
	resignalKeyword SpConditionValueOpt SpSignalInfoItemListOpt
		{

		stmt := &ast.ResignalStmt{}
		stmt.Condition = $2.(*ast.HandlerCondition)
		stmt.InfoItems = $3.([]*ast.SignalInfoItem)
		$$ = stmt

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

// A nonempty tail avoids ambiguity with ordinary parenthesized expressions.
ParenQueryTail:
	OrderByClause SelectLimitOpt SelectLockOpt SelectIntoOpt
		{
		limit, _ := $2.(*ast.Limit)
		tail := parenQueryTailShape{OrderBy: $1.(*ast.OrderByClause), Limit: limit}
		if $3 != nil {
			tail.Lock = $3.(*ast.SelectLockInfo)
		}
		if $4 != nil {
			tail.Into = $4.(*ast.SelectIntoStatement)
		}
		$$ = tail
		}
	| OrderByClause SelectLimitOpt SelectIntoClause SelectLockOpt
		{
		limit, _ := $2.(*ast.Limit)
		tail := parenQueryTailShape{OrderBy: $1.(*ast.OrderByClause), Limit: limit, Into: $3.(*ast.SelectIntoStatement)}
		if $4 != nil {
			tail.Lock = $4.(*ast.SelectLockInfo)
		}
		$$ = tail
		}
	| SetOprLimit SelectLockOpt SelectIntoOpt
		{
		tail := parenQueryTailShape{Limit: $1.(*ast.Limit)}
		if $2 != nil {
			tail.Lock = $2.(*ast.SelectLockInfo)
		}
		if $3 != nil {
			tail.Into = $3.(*ast.SelectIntoStatement)
		}
		$$ = tail
		}
	| SetOprLimit SelectIntoClause SelectLockOpt
		{
		tail := parenQueryTailShape{Limit: $1.(*ast.Limit), Into: $2.(*ast.SelectIntoStatement)}
		if $3 != nil {
			tail.Lock = $3.(*ast.SelectLockInfo)
		}
		$$ = tail
		}
	| SelectLockClause SelectIntoOpt
		{
		tail := parenQueryTailShape{Lock: $1.(*ast.SelectLockInfo)}
		if $2 != nil {
			tail.Into = $2.(*ast.SelectIntoStatement)
		}
		$$ = tail
		}
	| SelectIntoClause SelectLockOpt
		{
		tail := parenQueryTailShape{Into: $1.(*ast.SelectIntoStatement)}
		if $2 != nil {
			tail.Lock = $2.(*ast.SelectLockInfo)
		}
		$$ = tail
		}
	;

ParenthesizedQueryStmt:
	SubSelect %prec '('
		{
		$$ = $1.(*ast.SubqueryExpr).Query.(ast.StmtNode)
		}
	| SubSelect ParenQueryTail %prec '('
		{

		var sourceQuery ast.QueryNode = $1.(*ast.SubqueryExpr).Query
		var tail parenQueryTailShape = $2.(parenQueryTailShape)

		queryTail := &ast.QueryTailStmt{}
		queryTail.BaseQueryTailStmt.Query = sourceQuery
		queryTail.BaseQueryTailStmt.Tail = tail.pagination()
		queryTail.BaseQueryTailStmt.Parenthesized = true
		queryTail.Into = tail.Into

		if tail.Lock != nil {
			queryTail.LockTp = tail.Lock.Type
			queryTail.LockedTables = tail.Lock.Tables
			queryTail.LockWaitPolicy = tail.Lock.WaitPolicy
		}
		queryTailStmt := (*ast.QueryTailStmt)(queryTail)

		queryTailStmt.SetSpan(yyVAL.span)
		$$ = queryTailStmt
		}
	;

ProcedureAnalyseStmt:
	SelectStmt ProcedureAnalyseClause SelectLockOpt
		{
		stmt := $1.(ast.StmtNode)
		if err := attachProcedureAnalyse(stmt, $2.(*ast.ProcedureAnalyseClause), $3); err != nil {
			yyAppendErr(yylex, yyErrorf(yylex, "%v", err))
			return 1
		}
		$$ = stmt
		}
	| SetOprStmt ProcedureAnalyseClause SelectLockOpt
		{
		stmt := $1.(ast.StmtNode)
		if err := attachProcedureAnalyse(stmt, $2.(*ast.ProcedureAnalyseClause), $3); err != nil {
			yyAppendErr(yylex, yyErrorf(yylex, "%v", err))
			return 1
		}
		$$ = stmt
		}
	| ParenthesizedQueryStmt ProcedureAnalyseClause SelectLockOpt
		{
		stmt := $1.(ast.StmtNode)
		if err := attachProcedureAnalyse(stmt, $2.(*ast.ProcedureAnalyseClause), $3); err != nil {
			yyAppendErr(yylex, yyErrorf(yylex, "%v", err))
			return 1
		}
		$$ = stmt
		}
	;

// Routine invocation
CallStmt:
	callKeyword RoutineName
		{

		stmt := &ast.CallStmt{}
		stmt.Name = $2.(*ast.TableName)
		stmt.Args = []ast.ExprNode{}
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| callKeyword RoutineName '(' ExpressionListOpt ')'
		{

		stmt := &ast.CallStmt{}
		stmt.Name = $2.(*ast.TableName)
		stmt.Args = $4
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

EqOpt:
	/* EMPTY */
		{

		}
	| equalToken
	;

EmptyStmt:
	/* EMPTY */
		{
		$$ = nil
		}
	;

// Do statement
// See https://dev.mysql.com/doc/refman/5.7/en/do.html
DoStmt:
	doKeyword ExpressionList
		{

		stmt := &ast.DoStmt{}
		stmt.Exprs = $2
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

AlterFunctionStmt:
	alterKeyword functionKeyword TableName RoutineCharacteristicListOpt
		{

		if !$4.(*ast.RoutineCharacteristics).HasAny() {
			yyAppendErr(yylex, yyErrorf(yylex, "at least one routine characteristic is required"))
			return 1
		}
		stmt := &ast.AlterFunctionStmt{}
		stmt.Name = $3.(*ast.TableName)
		stmt.Characteristics = $4.(*ast.RoutineCharacteristics)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

AlterProcedureStmt:
	alterKeyword procedureKeyword TableName RoutineCharacteristicListOpt
		{

		if !$4.(*ast.RoutineCharacteristics).HasAny() {
			yyAppendErr(yylex, yyErrorf(yylex, "at least one routine characteristic is required"))
			return 1
		}
		stmt := &ast.AlterProcedureStmt{}
		stmt.Name = $3.(*ast.TableName)
		stmt.Characteristics = $4.(*ast.RoutineCharacteristics)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

CreateTriggerStmt:
	createKeyword OrReplaceOpt ViewAlgorithmOpt DefinerClauseOpt ViewSQLSecurityOpt triggerKeyword IfNotExistsOpt TableName TriggerTime TriggerEvent TriggerUpdateColumnsOpt onKeyword TableName forKeyword eachKeyword rowKeyword TriggerOrderOpt SpStmtOpt
		{

		if $3.(*model.ViewAlgorithm) != nil || $5.(*model.ViewSecurity) != nil {
			yyAppendErr(yylex, yyErrorf(yylex, "ALGORITHM and SQL SECURITY are not valid for a trigger"))
			return 1
		}
		body, _ := $18.(ast.StmtNode)
		if body == nil {
			yyAppendErr(yylex, yyErrorf(yylex, "a trigger body is required"))
			return 1
		}
		stmt := &ast.CreateTriggerStmt{}
		stmt.OrReplace = $2.(bool)
		stmt.Definer = $4.(*auth.UserIdentity)
		stmt.IfNotExists = $7.(bool)
		stmt.Name = $8.(*ast.TableName)
		stmt.Time = $9.(string)
		stmt.Event = $10.(string)
		stmt.Table = $13.(*ast.TableName)
		stmt.Body = body

		if cols := $11.([]ast.QualifiedName); cols != nil {
			if stmt.Event != "UPDATE" {
				yyAppendErr(yylex, yyErrorf(yylex, "UPDATE OF clause is only valid for UPDATE triggers"))
				return 1
			}
			stmt.UpdateColumns = cols
		}
		if order := $17.([]interface{}); order != nil {
			stmt.Order = order[0].(string)
			stmt.OtherTriggerName = order[1].(lex.Ident)
		}
		$$ = stmt
		$$.SetSpan(yyVAL.span)
		}
	;

CreateEventStmt:
	createKeyword OrReplaceOpt ViewAlgorithmOpt DefinerClauseOpt ViewSQLSecurityOpt eventKeyword IfNotExistsOpt TableName EventSchedule EventOnCompletionOpt EventStatusOpt EventCommentOpt doKeyword SpStmtOpt
		{

		if $3.(*model.ViewAlgorithm) != nil || $5.(*model.ViewSecurity) != nil {
			yyAppendErr(yylex, yyErrorf(yylex, "ALGORITHM and SQL SECURITY are not valid for an event"))
			return 1
		}
		body, _ := $14.(ast.StmtNode)
		if body == nil {
			yyAppendErr(yylex, yyErrorf(yylex, "an event body is required"))
			return 1
		}
		stmt := &ast.CreateEventStmt{}
		stmt.Definer = $4.(*auth.UserIdentity)
		stmt.IfNotExists = $7.(bool)
		stmt.Name = $8.(*ast.TableName)
		stmt.Schedule = $9.(*ast.EventSchedule)
		stmt.Status = $11.(ast.EventStatus)
		stmt.Body = body

		if preserve := $10.(*bool); preserve != nil {
			stmt.OnCompletion = true
			stmt.Preserve = *preserve
		}
		if comment := $12.(*string); comment != nil {
			stmt.Comment = *comment
			stmt.CommentSpecified = true
		}
		$$ = stmt
		$$.SetSpan(yyVAL.span)
		}
	;

AlterEventStmt:
	alterKeyword ViewAlgorithmOpt DefinerClauseOpt ViewSQLSecurityOpt eventKeyword TableName AlterEventClausesOpt EventDoOpt
		{
		if $2.(*model.ViewAlgorithm) != nil || $4.(*model.ViewSecurity) != nil {
			yyAppendErr(yylex, yyErrorf(yylex, "ALGORITHM and SQL SECURITY are not valid for an event"))
			return 1
		}
		stmt := $7.(*ast.AlterEventStmt)
		stmt.Definer = $3.(*auth.UserIdentity)
		stmt.Name = $6.(*ast.TableName)
		if body, ok := $8.(ast.StmtNode); ok && body != nil {
			stmt.Body = body
		}
		if stmt.Schedule == nil && !stmt.OnCompletion && stmt.Status == ast.EventStatusDefault &&
			!stmt.CommentSpecified && stmt.RenameName == nil && stmt.Body == nil {
			yyAppendErr(yylex, yyErrorf(yylex, "ALTER EVENT requires at least one clause"))
			return 1
		}
		$$ = stmt
		$$.SetSpan(yyVAL.span)
		}
	;

AlterEventClause:
	EventSchedule
		{

		stmt := &ast.AlterEventStmt{}
		stmt.Schedule = $1.(*ast.EventSchedule)
		$$ = stmt

		$$.(ast.Node).SetSpan(yyVAL.span)
		}
	| onKeyword completionKeyword preserveKeyword
		{

		stmt := &ast.AlterEventStmt{}
		stmt.OnCompletion = true
		stmt.Preserve = true
		$$ = stmt

		$$.(ast.Node).SetSpan(yyVAL.span)
		}
	| onKeyword completionKeyword notKeyword preserveKeyword
		{

		stmt := &ast.AlterEventStmt{}
		stmt.OnCompletion = true
		stmt.Preserve = false
		$$ = stmt

		$$.(ast.Node).SetSpan(yyVAL.span)
		}
	| enableKeyword
		{

		stmt := &ast.AlterEventStmt{}
		stmt.Status = ast.EventStatusEnable
		$$ = stmt

		$$.(ast.Node).SetSpan(yyVAL.span)
		}
	| disableKeyword %prec emptyPrecedence
		{

		stmt := &ast.AlterEventStmt{}
		stmt.Status = ast.EventStatusDisable
		$$ = stmt

		$$.(ast.Node).SetSpan(yyVAL.span)
		}
	| disableKeyword onKeyword slaveKeyword
		{

		stmt := &ast.AlterEventStmt{}
		stmt.Status = ast.EventStatusDisableOnSlave
		$$ = stmt

		$$.(ast.Node).SetSpan(yyVAL.span)
		}
	| commentKeyword stringLiteralToken
		{

		stmt := &ast.AlterEventStmt{}
		stmt.Comment = $2
		stmt.CommentSpecified = true
		$$ = stmt

		$$.(ast.Node).SetSpan(yyVAL.span)
		}
	| renameKeyword toKeyword TableName
		{

		stmt := &ast.AlterEventStmt{}
		stmt.RenameName = $3.(*ast.TableName)
		$$ = stmt

		$$.(ast.Node).SetSpan(yyVAL.span)
		}
	;

AlterEventClausesOpt:
		{
		/* EMPTY */
		$$ = &ast.AlterEventStmt{}
		$$.(ast.Node).SetSpan(yyVAL.span)
		}
	| AlterEventClausesOpt AlterEventClause
		{
		stmt := $1.(*ast.AlterEventStmt)
		clause := $2.(*ast.AlterEventStmt)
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
		$$ = stmt
		$$.(ast.Node).SetSpan(yyVAL.span)
		}
	;

EventDoOpt:
		{
		/* EMPTY */
		$$ = (ast.StmtNode)(nil)
		}
	| doKeyword SpStmtOpt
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

		param := &ast.FuncParam{}
		param.Name = syntaxIdent(yylex, $1, yyS[yypt-1].span)
		param.Type = $2.(*ast.TypeName)
		param.Dir = ast.FuncParamDirIn
		$$ = param
		}
	| inKeyword Identifier Type
		{

		param := &ast.FuncParam{}
		param.Name = syntaxIdent(yylex, $2, yyS[yypt-1].span)
		param.Type = $3.(*ast.TypeName)
		param.Dir = ast.FuncParamDirIn
		$$ = param
		}
	| outKeyword Identifier Type
		{

		param := &ast.FuncParam{}
		param.Name = syntaxIdent(yylex, $2, yyS[yypt-1].span)
		param.Type = $3.(*ast.TypeName)
		param.Dir = ast.FuncParamDirOut
		$$ = param
		}
	| inoutKeyword Identifier Type
		{

		param := &ast.FuncParam{}
		param.Name = syntaxIdent(yylex, $2, yyS[yypt-1].span)
		param.Type = $3.(*ast.TypeName)
		param.Dir = ast.FuncParamDirInOut
		$$ = param
		}
	;

RoutineCharacteristicListOpt:
		{
		/* EMPTY */
		$$ = &ast.RoutineCharacteristics{}
		}
	| RoutineCharacteristicListOpt RoutineCharacteristic
		{
		characteristics := $1.(*ast.RoutineCharacteristics)
		characteristic := $2.(*ast.RoutineCharacteristics)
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
		$$ = characteristics
		}
	;

RoutineCharacteristic:
	languageKeyword sqlKeyword
		{

		characteristics := &ast.RoutineCharacteristics{}
		characteristics.Language = "SQL"
		characteristics.LanguageSpecified = true
		$$ = characteristics
		}
	| deterministicKeyword
		{

		characteristics := &ast.RoutineCharacteristics{}
		characteristics.Deterministic = true
		characteristics.DeterministicSpecified = true
		$$ = characteristics
		}
	| notKeyword deterministicKeyword
		{

		characteristics := &ast.RoutineCharacteristics{}
		characteristics.Deterministic = false
		characteristics.DeterministicSpecified = true
		$$ = characteristics
		}
	| containsKeyword sqlKeyword
		{

		characteristics := &ast.RoutineCharacteristics{}
		characteristics.DataAccess = ast.RoutineDataAccessContainsSQL
		characteristics.DataAccessSpecified = true
		$$ = characteristics
		}
	| noKeyword sqlKeyword
		{

		characteristics := &ast.RoutineCharacteristics{}
		characteristics.DataAccess = ast.RoutineDataAccessNoSQL
		characteristics.DataAccessSpecified = true
		$$ = characteristics
		}
	| readsKeyword sqlKeyword dataKeyword
		{

		characteristics := &ast.RoutineCharacteristics{}
		characteristics.DataAccess = ast.RoutineDataAccessReadsSQLData
		characteristics.DataAccessSpecified = true
		$$ = characteristics
		}
	| modifiesKeyword sqlKeyword dataKeyword
		{

		characteristics := &ast.RoutineCharacteristics{}
		characteristics.DataAccess = ast.RoutineDataAccessModifiesSQLData
		characteristics.DataAccessSpecified = true
		$$ = characteristics
		}
	| sqlKeyword securityKeyword definerKeyword
		{

		characteristics := &ast.RoutineCharacteristics{}
		characteristics.Security = model.SecurityDefiner
		characteristics.SecuritySpecified = true
		$$ = characteristics
		}
	| sqlKeyword securityKeyword invokerKeyword
		{

		characteristics := &ast.RoutineCharacteristics{}
		characteristics.Security = model.SecurityInvoker
		characteristics.SecuritySpecified = true
		$$ = characteristics
		}
	| commentKeyword stringLiteralToken
		{

		characteristics := &ast.RoutineCharacteristics{}
		characteristics.Comment = $2
		characteristics.CommentSpecified = true
		$$ = characteristics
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

TriggerUpdateColumnsOpt:
		{
		/* EMPTY */
		$$ = ([]ast.QualifiedName)(nil)
		}
	| ofKeyword ColumnNameList
		{
		$$ = $2.([]ast.QualifiedName)
		}
	;

TriggerOrderOpt:
		{
		/* EMPTY */
		$$ = ([]interface{})(nil)
		}
	| followsKeyword Identifier
		{
		$$ = []interface{}{"FOLLOWS", syntaxIdent(yylex, $2, yyS[yypt].span)}
		}
	| precedesKeyword Identifier
		{
		$$ = []interface{}{"PRECEDES", syntaxIdent(yylex, $2, yyS[yypt].span)}
		}
	;

EventSchedule:
	onKeyword scheduleKeyword atKeyword Expression
		{

		schedule := &ast.EventSchedule{}
		schedule.At = $4.(ast.ExprNode)
		$$ = schedule
		}
	| onKeyword scheduleKeyword everyKeyword Expression TimeUnit EventStartsOpt EventEndsOpt
		{

		starts, _ := $6.(ast.ExprNode)
		ends, _ := $7.(ast.ExprNode)
		schedule := &ast.EventSchedule{}
		schedule.Every = $4.(ast.ExprNode)
		schedule.Interval = $5
		schedule.Starts = starts
		schedule.Ends = ends
		$$ = schedule
		}
	;

EventStartsOpt:
		{
		/* EMPTY */
		$$ = (ast.ExprNode)(nil)
		}
	| startsKeyword Expression
		{
		$$ = $2.(ast.ExprNode)
		}
	;

EventEndsOpt:
		{
		/* EMPTY */
		$$ = (ast.ExprNode)(nil)
		}
	| endsKeyword Expression
		{
		$$ = $2.(ast.ExprNode)
		}
	;

EventStatusOpt:
		{
		/* EMPTY */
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

EventOnCompletionOpt:
		{
		/* EMPTY */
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

EventCommentOpt:
		{
		/* EMPTY */
		$$ = (*string)(nil)
		}
	| commentKeyword stringLiteralToken
		{
		s := $2
		$$ = &s
		}
	;

CreateTablespaceStmt:
	createKeyword UndoOpt tablespaceKeyword Identifier TablespaceOptionListOpt
		{

		stmt := &ast.CreateTablespaceStmt{}
		stmt.Undo = $2.(bool)
		stmt.Name = syntaxIdent(yylex, $4, yyS[yypt-1].span)
		stmt.Options = $5.([]*ast.TablespaceOption)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

DropServerStmt:
	dropKeyword serverKeyword IfExistsOpt Identifier
		{

		stmt := &ast.DropServerStmt{}
		stmt.IfExists = $3.(bool)
		stmt.Name = syntaxIdent(yylex, $4, yyS[yypt].span)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

ServerOptionListOpt:
		{
		/* EMPTY */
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

		serverOption := &ast.ServerOption{}
		serverOption.Name = syntaxIdent(yylex, $1, yyS[yypt-1].span)
		serverOption.Value = $2
		$$ = serverOption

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
	dropKeyword UndoOpt tablespaceKeyword Identifier
		{

		stmt := &ast.DropTablespaceStmt{}
		stmt.Undo = $2.(bool)
		stmt.Name = syntaxIdent(yylex, $4, yyS[yypt].span)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| dropKeyword UndoOpt tablespaceKeyword Identifier TablespaceOption
		{

		stmt := &ast.DropTablespaceStmt{}
		stmt.Undo = $2.(bool)
		stmt.Name = syntaxIdent(yylex, $4, yyS[yypt-1].span)
		stmt.Option = $5.(*ast.TablespaceOption)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

TablespaceOptionListOpt:
		{
		/* EMPTY */
		$$ = []*ast.TablespaceOption{}
		}
	| TablespaceOptionListOpt TablespaceOption
		{
		$$ = append($1.([]*ast.TablespaceOption), $2.(*ast.TablespaceOption))
		}
	;

TablespaceOption:
	addKeyword datafileKeyword stringLiteralToken
		{

		option := &ast.TablespaceOption{}
		option.Tp = ast.TablespaceOptionDataFile
		option.Str = $3
		option.Engine = lex.Ident{Span: loc.InvalidSpan()}
		$$ = option

		$$.(*ast.TablespaceOption).SetSpan(yyVAL.span)
		}
	| fileBlockSizeKeyword EqOpt LengthNum
		{

		option := &ast.TablespaceOption{}
		option.Tp = ast.TablespaceOptionFileBlockSize
		option.Val = $3.(uint64)
		option.Engine = lex.Ident{Span: loc.InvalidSpan()}
		$$ = option

		$$.(*ast.TablespaceOption).SetSpan(yyVAL.span)
		}
	| extentSizeKeyword EqOpt LengthNum
		{

		option := &ast.TablespaceOption{}
		option.Tp = ast.TablespaceOptionExtentSize
		option.Val = $3.(uint64)
		option.Engine = lex.Ident{Span: loc.InvalidSpan()}
		$$ = option

		$$.(*ast.TablespaceOption).SetSpan(yyVAL.span)
		}
	| initialSizeKeyword EqOpt LengthNum
		{

		option := &ast.TablespaceOption{}
		option.Tp = ast.TablespaceOptionInitialSize
		option.Val = $3.(uint64)
		option.Engine = lex.Ident{Span: loc.InvalidSpan()}
		$$ = option

		$$.(*ast.TablespaceOption).SetSpan(yyVAL.span)
		}
	| autoextendSizeKeyword EqOpt LengthNum
		{

		option := &ast.TablespaceOption{}
		option.Tp = ast.TablespaceOptionAutoextendSize
		option.Val = $3.(uint64)
		option.Engine = lex.Ident{Span: loc.InvalidSpan()}
		$$ = option

		$$.(*ast.TablespaceOption).SetSpan(yyVAL.span)
		}
	| maxSizeKeyword EqOpt LengthNum
		{

		option := &ast.TablespaceOption{}
		option.Tp = ast.TablespaceOptionMaxSize
		option.Val = $3.(uint64)
		option.Engine = lex.Ident{Span: loc.InvalidSpan()}
		$$ = option

		$$.(*ast.TablespaceOption).SetSpan(yyVAL.span)
		}
	| nodegroupKeyword EqOpt LengthNum
		{

		option := &ast.TablespaceOption{}
		option.Tp = ast.TablespaceOptionNodegroup
		option.Val = $3.(uint64)
		option.Engine = lex.Ident{Span: loc.InvalidSpan()}
		$$ = option

		$$.(*ast.TablespaceOption).SetSpan(yyVAL.span)
		}
	| waitKeyword
		{

		option := &ast.TablespaceOption{}
		option.Tp = ast.TablespaceOptionWait
		option.Engine = lex.Ident{Span: loc.InvalidSpan()}
		$$ = option

		$$.(*ast.TablespaceOption).SetSpan(yyVAL.span)
		}
	| noKeyword waitKeyword
		{

		option := &ast.TablespaceOption{}
		option.Tp = ast.TablespaceOptionNoWait
		option.Engine = lex.Ident{Span: loc.InvalidSpan()}
		$$ = option

		$$.(*ast.TablespaceOption).SetSpan(yyVAL.span)
		}
	| commentKeyword EqOpt stringLiteralToken
		{

		option := &ast.TablespaceOption{}
		option.Tp = ast.TablespaceOptionComment
		option.Str = $3
		option.Engine = lex.Ident{Span: loc.InvalidSpan()}
		$$ = option

		$$.(*ast.TablespaceOption).SetSpan(yyVAL.span)
		}
	| engineKeyword EqOpt Identifier
		{

		option := &ast.TablespaceOption{}
		option.Tp = ast.TablespaceOptionEngine
		option.Engine = syntaxIdent(yylex, $3, yyS[yypt].span)
		$$ = option

		$$.(*ast.TablespaceOption).SetSpan(yyVAL.span)
		}
	;

CreateServerStmt:
	createKeyword serverKeyword Identifier foreignKeyword dataKeyword wrapperKeyword stringLiteralToken ServerOptionListOpt
		{

		stmt := &ast.CreateServerStmt{}
		stmt.Name = syntaxIdent(yylex, $3, yyS[yypt-5].span)
		stmt.Wrapper = $7
		stmt.Options = $8.([]*ast.ServerOption)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

AlterServerStmt:
	alterKeyword serverKeyword Identifier ServerOptionListOpt
		{

		stmt := &ast.AlterServerStmt{}
		stmt.Name = syntaxIdent(yylex, $3, yyS[yypt-1].span)
		stmt.Options = $4.([]*ast.ServerOption)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

AlterTablespaceStmt:
	alterKeyword UndoOpt tablespaceKeyword Identifier TablespaceOptionListOpt
		{

		stmt := &ast.AlterTablespaceStmt{}
		stmt.Undo = $2.(bool)
		stmt.Name = syntaxIdent(yylex, $4, yyS[yypt-1].span)
		stmt.RenameTo = lex.Ident{Span: loc.InvalidSpan()}
		stmt.Options = $5.([]*ast.TablespaceOption)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| alterKeyword UndoOpt tablespaceKeyword Identifier renameKeyword toKeyword Identifier
		{

		stmt := &ast.AlterTablespaceStmt{}
		stmt.Undo = $2.(bool)
		stmt.Name = syntaxIdent(yylex, $4, yyS[yypt-3].span)
		stmt.RenameTo = syntaxIdent(yylex, $7, yyS[yypt].span)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

ResourceGroupType:
	Identifier
		{
		$$ = syntaxIdent(yylex, $1, yyS[yypt].span)
		}
	;

VCPUListOpt:
		{
		/* EMPTY */
		$$ = []*ast.ResourceGroupVCPU{}
		}
	| vcpuKeyword EqOpt VCPUList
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

		resourceGroupVCPU := &ast.ResourceGroupVCPU{}
		resourceGroupVCPU.From = getUint64FromNUM($1)
		resourceGroupVCPU.To = getUint64FromNUM($1)
		$$ = resourceGroupVCPU

		$$.(*ast.ResourceGroupVCPU).SetSpan(yyVAL.span)
		}
	| NUM '-' NUM
		{

		resourceGroupVCPU := &ast.ResourceGroupVCPU{}
		resourceGroupVCPU.From = getUint64FromNUM($1)
		resourceGroupVCPU.To = getUint64FromNUM($3)
		$$ = resourceGroupVCPU

		$$.(*ast.ResourceGroupVCPU).SetSpan(yyVAL.span)
		}
	;

ThreadPriorityOpt:
		{
		/* EMPTY */
		$$ = (*int)(nil)
		}
	| threadPriorityKeyword EqOpt integerLiteralToken
		{
		v, err := strconv.Atoi(strconv.FormatUint(getUint64FromNUM($3), 10))
		if err != nil {
			yyAppendErr(yylex, yyErrorf(yylex, "thread priority is out of range"))
			return 1
		}
		$$ = &v
		}
	;

ResourceGroupStateOpt:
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
	createKeyword resourceKeyword groupKeyword Identifier typeKeyword EqOpt ResourceGroupType VCPUListOpt ThreadPriorityOpt ResourceGroupStateOpt
		{

		var tp *int
		if $9 != nil {
			tp = $9.(*int)
		}
		stmt := &ast.CreateResourceGroupStmt{}
		stmt.Name = syntaxIdent(yylex, $4, yyS[yypt-6].span)
		stmt.Type = $7.(lex.Ident)
		stmt.VCPU = $8.([]*ast.ResourceGroupVCPU)
		stmt.ThreadPriority = tp
		stmt.State = $10.(int)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

AlterResourceGroupStmt:
	alterKeyword resourceKeyword groupKeyword Identifier VCPUListOpt ThreadPriorityOpt ResourceGroupStateOpt
		{

		var tp *int
		if $6 != nil {
			tp = $6.(*int)
		}
		stmt := &ast.AlterResourceGroupStmt{}
		stmt.Name = syntaxIdent(yylex, $4, yyS[yypt-3].span)
		stmt.VCPU = $5.([]*ast.ResourceGroupVCPU)
		stmt.ThreadPriority = tp
		stmt.State = $7.(int)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

ForceOpt:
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
	dropKeyword resourceKeyword groupKeyword Identifier ForceOpt
		{

		stmt := &ast.DropResourceGroupStmt{}
		stmt.Name = syntaxIdent(yylex, $4, yyS[yypt-1].span)
		stmt.Force = $5.(bool)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

LogfileGroupOptionListOpt:
		{
		/* EMPTY */
		$$ = []*ast.LogfileGroupOption{}
		}
	| LogfileGroupOptionListOpt LogfileGroupOption
		{
		$$ = append($1.([]*ast.LogfileGroupOption), $2.(*ast.LogfileGroupOption))
		}
	;

LogfileGroupOption:
	initialSizeKeyword EqOpt LengthNum
		{

		option := &ast.LogfileGroupOption{}
		option.Tp = ast.LogfileGroupOptionInitialSize
		option.Val = $3.(uint64)
		option.Engine = lex.Ident{Span: loc.InvalidSpan()}
		$$ = option

		$$.(*ast.LogfileGroupOption).SetSpan(yyVAL.span)
		}
	| undoBufferSizeKeyword EqOpt LengthNum
		{

		option := &ast.LogfileGroupOption{}
		option.Tp = ast.LogfileGroupOptionUndoBufferSize
		option.Val = $3.(uint64)
		option.Engine = lex.Ident{Span: loc.InvalidSpan()}
		$$ = option

		$$.(*ast.LogfileGroupOption).SetSpan(yyVAL.span)
		}
	| redoBufferSizeKeyword EqOpt LengthNum
		{

		option := &ast.LogfileGroupOption{}
		option.Tp = ast.LogfileGroupOptionRedoBufferSize
		option.Val = $3.(uint64)
		option.Engine = lex.Ident{Span: loc.InvalidSpan()}
		$$ = option

		$$.(*ast.LogfileGroupOption).SetSpan(yyVAL.span)
		}
	| nodegroupKeyword EqOpt LengthNum
		{

		option := &ast.LogfileGroupOption{}
		option.Tp = ast.LogfileGroupOptionNodegroup
		option.Val = $3.(uint64)
		option.Engine = lex.Ident{Span: loc.InvalidSpan()}
		$$ = option

		$$.(*ast.LogfileGroupOption).SetSpan(yyVAL.span)
		}
	| waitKeyword
		{

		option := &ast.LogfileGroupOption{}
		option.Tp = ast.LogfileGroupOptionWait
		option.Engine = lex.Ident{Span: loc.InvalidSpan()}
		$$ = option

		$$.(*ast.LogfileGroupOption).SetSpan(yyVAL.span)
		}
	| commentKeyword EqOpt stringLiteralToken
		{

		option := &ast.LogfileGroupOption{}
		option.Tp = ast.LogfileGroupOptionComment
		option.Str = $3
		option.Engine = lex.Ident{Span: loc.InvalidSpan()}
		$$ = option

		$$.(*ast.LogfileGroupOption).SetSpan(yyVAL.span)
		}
	| engineKeyword EqOpt Identifier
		{

		option := &ast.LogfileGroupOption{}
		option.Tp = ast.LogfileGroupOptionEngine
		option.Engine = syntaxIdent(yylex, $3, yyS[yypt].span)
		$$ = option

		$$.(*ast.LogfileGroupOption).SetSpan(yyVAL.span)
		}
	;

CreateLogfileGroupStmt:
	createKeyword logfileKeyword groupKeyword Identifier addKeyword undofileKeyword stringLiteralToken LogfileGroupOptionListOpt
		{

		stmt := &ast.CreateLogfileGroupStmt{}
		stmt.Name = syntaxIdent(yylex, $4, yyS[yypt-4].span)
		stmt.UndoFile = $7
		stmt.Options = $8.([]*ast.LogfileGroupOption)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

AlterLogfileGroupStmt:
	alterKeyword logfileKeyword groupKeyword Identifier addKeyword undofileKeyword stringLiteralToken LogfileGroupOptionListOpt
		{

		stmt := &ast.AlterLogfileGroupStmt{}
		stmt.Name = syntaxIdent(yylex, $4, yyS[yypt-4].span)
		stmt.UndoFile = $7
		stmt.Options = $8.([]*ast.LogfileGroupOption)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

DropLogfileGroupStmt:
	dropKeyword logfileKeyword groupKeyword Identifier LogfileGroupOptionListOpt
		{

		stmt := &ast.DropLogfileGroupStmt{}
		stmt.Name = syntaxIdent(yylex, $4, yyS[yypt-1].span)
		stmt.Options = $5.([]*ast.LogfileGroupOption)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

DBName:
	Identifier
		{
		$$ = $1
		}
	;

DatabaseOption:
	DefaultOpt CharsetOrCharacterSet EqOpt CharsetName
		{

		option := &ast.DatabaseOption{}
		option.Tp = ast.DatabaseOptionCharset
		option.Value = charsetName($4.(lex.Ident))
		$$ = option
		}
	| DefaultOpt collateKeyword EqOpt CollationName
		{

		option := &ast.DatabaseOption{}
		option.Tp = ast.DatabaseOptionCollate
		option.Value = $4.(string)
		$$ = option
		}
	;

DatabaseOptionListOpt:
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
		$$ = append($1.([]*ast.DatabaseOption), $2.(*ast.DatabaseOption))
		}
	;

TablePersistenceOpt:
	/* EMPTY */
		{
		$$ = false
		}
	| temporaryKeyword
		{
		$$ = true
		}
	;

DefaultOpt:
	%prec belowCharsetPrecedence
		{

		}
	| defaultKeyword
	;

PartitionOpt:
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
	partitionKeyword byKeyword LinearOpt keyKeyword '(' ColumnNameListOpt ')' PartitionNumOpt PartitionDefinitionListOpt
		{

		partition := &ast.PartitionOptions{}
		partition.Tp = model.PartitionTypeKey
		partition.ColumnNames = $6.([]ast.QualifiedName)
		partition.Num = 1
		partition.HasNum = true
		partition.Linear = $3 != ""

		if $8 != nil {
			partition.Num = getUint64FromNUM($8)
		}
		if $9 != nil {
			partition.Definitions = $9.([]*ast.PartitionDefinition)
			for _, def := range partition.Definitions {
				if def.LessThan != nil {
					yyAppendErr(yylex, yyErrorf(yylex, "KEY partitions do not accept VALUES LESS THAN"))
					return 1
				}
			}
		}
		$$ = partition
		partition.SetSpan(yyVAL.span)
		}
	| partitionKeyword byKeyword LinearOpt hashKeyword '(' Expression ')' PartitionNumOpt
		{

		partition := &ast.PartitionOptions{}
		partition.Tp = model.PartitionTypeHash
		partition.Expr = $6.(ast.ExprNode)
		partition.Num = 1
		partition.HasNum = true
		partition.Linear = $3 != ""

		if $8 != nil {
			partition.Num = getUint64FromNUM($8)
		}
		$$ = partition
		partition.SetSpan(yyVAL.span)
		}
	| partitionKeyword byKeyword rangeKeyword '(' Expression ')' PartitionNumOpt SubPartitionOpt PartitionDefinitionListOpt
		{

		var defs []*ast.PartitionDefinition
		if $9 != nil {
			defs = $9.([]*ast.PartitionDefinition)
		}
		partition := &ast.PartitionOptions{}
		partition.Tp = model.PartitionTypeRange
		partition.Expr = $5.(ast.ExprNode)
		partition.Definitions = defs

		if $7 != nil {
			partition.Num, partition.HasNum = getUint64FromNUM($7), true
		}
		if $8 != nil {
			partition.Sub = $8.(*ast.PartitionOptions)
		}
		$$ = partition
		partition.SetSpan(yyVAL.span)
		}
	| partitionKeyword byKeyword rangeKeyword columnsKeyword '(' ColumnNameList ')' PartitionNumOpt SubPartitionOpt PartitionDefinitionListOpt
		{

		var defs []*ast.PartitionDefinition
		if $10 != nil {
			defs = $10.([]*ast.PartitionDefinition)
		}
		partition := &ast.PartitionOptions{}
		partition.Tp = model.PartitionTypeRange
		partition.ColumnNames = $6.([]ast.QualifiedName)
		partition.Definitions = defs

		if $8 != nil {
			partition.Num, partition.HasNum = getUint64FromNUM($8), true
		}
		if $9 != nil {
			partition.Sub = $9.(*ast.PartitionOptions)
		}
		$$ = partition
		partition.SetSpan(yyVAL.span)
		}
	;

LinearOpt:
	/* EMPTY */
		{
		$$ = ""
		}
	| linearKeyword
		{
		$$ = $1
		}
	;

SubPartitionOpt:
	/* EMPTY */
		{
		$$ = nil
		}
	| subpartitionKeyword byKeyword LinearOpt hashKeyword '(' Expression ')' SubPartitionNumOpt
		{

		partition := &ast.PartitionOptions{}
		partition.Tp = model.PartitionTypeHash
		partition.Expr = $6.(ast.ExprNode)
		partition.Linear = $3 != ""
		partition.IsSubPartition = true

		if $8 != nil {
			partition.Num, partition.HasNum = getUint64FromNUM($8), true
		}
		$$ = partition
		partition.SetSpan(yyVAL.span)
		}
	| subpartitionKeyword byKeyword LinearOpt keyKeyword '(' ColumnNameListOpt ')' SubPartitionNumOpt
		{

		partition := &ast.PartitionOptions{}
		partition.Tp = model.PartitionTypeKey
		partition.ColumnNames = $6.([]ast.QualifiedName)
		partition.Linear = $3 != ""
		partition.IsSubPartition = true

		if $8 != nil {
			partition.Num, partition.HasNum = getUint64FromNUM($8), true
		}
		$$ = partition
		partition.SetSpan(yyVAL.span)
		}
	;

SubPartitionNumOpt:
	/* EMPTY */
		{
		$$ = nil
		}
	| subpartitionsKeyword NUM
		{
		$$ = $2
		}
	;

PartitionNumOpt:
	/* EMPTY */
		{
		$$ = nil
		}
	| partitionsKeyword NUM
		{
		$$ = $2
		}
	;

PartitionDefinitionListOpt:
	/* EMPTY */ %prec belowCreateTableSelectPrecedence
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
	PartitionKeywordOpt Identifier PartDefValuesOpt PartDefOptionsOpt
		{

		partitionDef := &ast.PartitionDefinition{}
		partitionDef.Name = syntaxIdent(yylex, $2, yyS[yypt-2].span)
		partitionDef.OmitPartitionKeyword = $1.(bool)

		partitionDef.SetSpan(yyVAL.span)
		switch $3.(type) {
		case []ast.ExprNode:
			partitionDef.LessThan = $3.([]ast.ExprNode)
		case ast.ExprNode:
			partitionDef.LessThan = make([]ast.ExprNode, 1)
			partitionDef.LessThan[0] = $3.(ast.ExprNode)
			partitionDef.OmitValueParentheses = true
		}

		if $4 != nil {
			partitionDef.Options = $4.([]*ast.TableOption)
		}
		$$ = partitionDef
		}
	;

PartitionKeywordOpt:
	/* EMPTY */
		{
		$$ = true
		}
	| partitionKeyword
		{
		$$ = false
		}
	;

PartDefOptionsOpt:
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
	commentKeyword EqOpt stringLiteralToken
		{

		option := &ast.TableOption{}
		option.Tp = ast.TableOptionComment
		option.StrValue = $3
		$$ = option

		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| engineKeyword EqOpt Identifier
		{

		option := &ast.TableOption{}
		option.Tp = ast.TableOptionEngine
		option.StrValue = $3
		$$ = option

		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| tablespaceKeyword EqOpt Identifier
		{

		option := &ast.TableOption{}
		option.Tp = ast.TableOptionTablespace
		option.StrValue = $3
		$$ = option

		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	;

PartDefValuesOpt:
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

DuplicateOpt:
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

AsOpt:
	/* EMPTY */
		{

		}
	| asKeyword
		{

		}
	;

CreateTableSelectOpt:
	/* EMPTY */
		{
		$$ = &createTableParts{}
		}
	| SelectStmt
		{
		$$ = &createTableParts{query: $1.(*ast.SelectStmt)}
		}
	| SetOprStmt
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

UnReservedKeyword:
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
	| charsetKeyword %prec charsetKeyword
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
InsertRowAliasOpt:
		{
		/* EMPTY */
		$$ = (*ast.InsertRowAlias)(nil)
		}
	| asKeyword Identifier InsertRowAliasColumnsOpt
		{

		insertRowAlias := &ast.InsertRowAlias{}
		insertRowAlias.Name = syntaxIdent(yylex, $2, yyS[yypt-1].span)
		insertRowAlias.Span = yyVAL.span

		if $3 != nil {
			insertRowAlias.Columns = $3.([]ast.QualifiedName)
		}
		$$ = insertRowAlias
		}
	;

InsertRowAliasColumnsOpt:
		{
		/* EMPTY */
		$$ = ([]ast.QualifiedName)(nil)
		}
	| '(' ColumnNameList ')'
		{
		$$ = $2.([]ast.QualifiedName)
		}
	;

IntoOpt:
	/* EMPTY */
		{

		}
	| intoKeyword
	;

%%
