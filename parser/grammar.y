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

// Union type for semantic values
%union {
	span       loc.Span
	offset     int // offset
	item       interface{}
	ident      string
	expr       ast.ExprNode
	exprs      []ast.ExprNode
	field      *ast.SelectItem
	fields     []*ast.SelectItem
	statement  ast.StmtNode
	statements []ast.StmtNode
}

// Token types from the lexer
%token <ident>
	/*yy:token "%c"     */
	identifier /* "identifier" */
	/*yy:token "_%c"    */
	underscoreCS /* "UNDERSCORE_CHARSET" */
	/*yy:token "\"%c\"" */
	stringLit /* "string literal" */
	singleAtIdentifier /* "identifier with single leading at" */
	doubleAtIdentifier /* "identifier with double leading at" */
	invalid /* "a special token never used by parser, used by lexer to indicate error" */
	hintBegin /* "hintBegin is a virtual token for optimizer hint grammar" */
	hintEnd /* "hintEnd is a virtual token for optimizer hint grammar" */
	andand /* "&&" */
	pipes /* "||" */
	/* The following tokens belong to ReservedKeyword. */
	add /* "ADD" */
	all /* "ALL" */
	alter /* "ALTER" */
	analyze /* "ANALYZE" */
	and /* "AND" */
	as /* "AS" */
	asc /* "ASC" */
	between /* "BETWEEN" */
	bigIntType /* "BIGINT" */
	binaryType /* "BINARY" */
	blobType /* "BLOB" */
	both /* "BOTH" */
	by /* "BY" */
	call /* "CALL" */
	cascade /* "CASCADE" */
	caseKwd /* "CASE" */
	change /* "CHANGE" */
	character /* "CHARACTER" */
	charType /* "CHAR" */
	check /* "CHECK" */
	collate /* "COLLATE" */
	column /* "COLUMN" */
	constraint /* "CONSTRAINT" */
	convert /* "CONVERT" */
	create /* "CREATE" */
	cross /* "CROSS" */
	cumeDist /* "CUME_DIST" */
	currentDate /* "CURRENT_DATE" */
	currentTime /* "CURRENT_TIME" */
	currentTs /* "CURRENT_TIMESTAMP" */
	currentUser /* "CURRENT_USER" */
	currentRole /* "CURRENT_ROLE" */
	database /* "DATABASE" */
	databases /* "DATABASES" */
	dayHour /* "DAY_HOUR" */
	dayMicrosecond /* "DAY_MICROSECOND" */
	dayMinute /* "DAY_MINUTE" */
	daySecond /* "DAY_SECOND" */
	decimalType /* "DECIMAL" */
	defaultKwd /* "DEFAULT" */
	delayed /* "DELAYED" */
	deleteKwd /* "DELETE" */
	denseRank /* "DENSE_RANK" */
	desc /* "DESC" */
	describe /* "DESCRIBE" */
	distinct /* "DISTINCT" */
	distinctRow /* "DISTINCTROW" */
	div /* "DIV" */
	doubleType /* "DOUBLE" */
	drop /* "DROP" */
	dual /* "DUAL" */
	elseKwd /* "ELSE" */
	enclosed /* "ENCLOSED" */
	escaped /* "ESCAPED" */
	exists /* "EXISTS" */
	explain /* "EXPLAIN" */
	except /* "EXCEPT" */
	intersect /* "INTERSECT" */
	falseKwd /* "FALSE" */
	firstValue /* "FIRST_VALUE" */
	floatType /* "FLOAT" */
	forKwd /* "FOR" */
	force /* "FORCE" */
	foreign /* "FOREIGN" */
	from /* "FROM" */
	fulltext /* "FULLTEXT" */
	generated /* "GENERATED" */
	grant /* "GRANT" */
	group /* "GROUP" */
	groups /* "GROUPS" */
	having /* "HAVING" */
	highPriority /* "HIGH_PRIORITY" */
	hourMicrosecond /* "HOUR_MICROSECOND" */
	hourMinute /* "HOUR_MINUTE" */
	hourSecond /* "HOUR_SECOND" */
	ifKwd /* "IF" */
	ignore /* "IGNORE" */
	in /* "IN" */
	index /* "INDEX" */
	infile /* "INFILE" */
	inner /* "INNER" */
	integerType /* "INTEGER" */
	interval /* "INTERVAL" */
	into /* "INTO" */
	is /* "IS" */
	insertKwd /* "INSERT" */
	intType /* "INT" */
	int1Type /* "INT1" */
	int2Type /* "INT2" */
	int3Type /* "INT3" */
	int4Type /* "INT4" */
	int8Type /* "INT8" */
	join /* "JOIN" */
	key /* "KEY" */
	keys /* "KEYS" */
	kill /* "KILL" */
	lag /* "LAG" */
	lastValue /* "LAST_VALUE" */
	lead /* "LEAD" */
	leading /* "LEADING" */
	left /* "LEFT" */
	like /* "LIKE" */
	limit /* "LIMIT" */
	lines /* "LINES" */
	linear /* "LINEAR" */
	load /* "LOAD" */
	localTime /* "LOCALTIME" */
	localTs /* "LOCALTIMESTAMP" */
	lock /* "LOCK" */
	longblobType /* "LONGBLOB" */
	longtextType /* "LONGTEXT" */
	lowPriority /* "LOW_PRIORITY" */
	maxValue /* "MAXVALUE" */
	mediumblobType /* "MEDIUMBLOB" */
	mediumIntType /* "MEDIUMINT" */
	mediumtextType /* "MEDIUMTEXT" */
	minuteMicrosecond /* "MINUTE_MICROSECOND" */
	minuteSecond /* "MINUTE_SECOND" */
	mod /* "MOD" */
	not /* "NOT" */
	noWriteToBinLog /* "NO_WRITE_TO_BINLOG" */
	nthValue /* "NTH_VALUE" */
	ntile /* "NTILE" */
	null /* "NULL" */
	numericType /* "NUMERIC" */
	nvarcharType /* "NVARCHAR" */
	on /* "ON" */
	option /* "OPTION" */
	optionally /* "OPTIONALLY" */
	or /* "OR" */
	order /* "ORDER" */
	outer /* "OUTER" */
	inout /* "INOUT" */
	out /* "OUT" */
	over /* "OVER" */
	packKeys /* "PACK_KEYS" */
	partition /* "PARTITION" */
	percentRank /* "PERCENT_RANK" */
	precisionType /* "PRECISION" */
	primary /* "PRIMARY" */
	procedure /* "PROCEDURE" */
	shardRowIDBits /* "SHARD_ROW_ID_BITS" */
	rangeKwd /* "RANGE" */
	rank /* "RANK" */
	read /* "READ" */
	realType /* "REAL" */
	references /* "REFERENCES" */
	regexpKwd /* "REGEXP" */
	rename /* "RENAME" */
	repeat /* "REPEAT" */
	replaceKwd /* "REPLACE" */
	require /* "REQUIRE" */
	restrict /* "RESTRICT" */
	recursive /* "RECURSIVE" */
	revoke /* "REVOKE" */
	returning /* "RETURNING" */
	right /* "RIGHT" */
	rlike /* "RLIKE" */
	row /* "ROW" */
	rows /* "ROWS" */
	rowNumber /* "ROW_NUMBER" */
	secondMicrosecond /* "SECOND_MICROSECOND" */
	selectKwd /* "SELECT" */
	set /* "SET" */
	show /* "SHOW" */
	smallIntType /* "SMALLINT" */
	sql /* "SQL" */
	sqlBigResult /* "SQL_BIG_RESULT" */
	sqlCalcFoundRows /* "SQL_CALC_FOUND_ROWS" */
	sqlSmallResult /* "SQL_SMALL_RESULT" */
	ssl /* "SSL" */
	starting /* "STARTING" */
	straightJoin /* "STRAIGHT_JOIN" */
	tableKwd /* "TABLE" */
	stored /* "STORED" */
	terminated /* "TERMINATED" */
	then /* "THEN" */
	tinyblobType /* "TINYBLOB" */
	tinyIntType /* "TINYINT" */
	tinytextType /* "TINYTEXT" */
	to /* "TO" */
	trailing /* "TRAILING" */
	trigger /* "TRIGGER" */
	trueKwd /* "TRUE" */
	unique /* "UNIQUE" */
	union /* "UNION" */
	unlock /* "UNLOCK" */
	unsigned /* "UNSIGNED" */
	updateKwd /* "UPDATE" */
	usage /* "USAGE" */
	use /* "USE" */
	using /* "USING" */
	utcDate /* "UTC_DATE" */
	utcTimestamp /* "UTC_TIMESTAMP" */
	utcTime /* "UTC_TIME" */
	values /* "VALUES" */
	long /* "LONG" */
	varcharType /* "VARCHAR" */
	varbinaryType /* "VARBINARY" */
	virtual /* "VIRTUAL" */
	when /* "WHEN" */
	where /* "WHERE" */
	write /* "WRITE" */
	window /* "WINDOW" */
	with /* "WITH" */
	xor /* "XOR" */
	yearMonth /* "YEAR_MONTH" */
	zerofill /* "ZEROFILL" */
	lateral /* "LATERAL" */
	jsonTable /* "JSON_TABLE" */
	errorKwd /* "ERROR" */
	natural /* "NATURAL" */
	against /* "AGAINST" */
	clone /* "CLONE" */
	component /* "COMPONENT" */
	diagnostics /* "DIAGNOSTICS" */
	expansion /* "EXPANSION" */
	get /* "GET" */
	gtids /* "GTIDS" */
	install /* "INSTALL" */
	instance /* "INSTANCE" */
	match /* "MATCH" */
	replica /* "REPLICA" */
	reset /* "RESET" */
	shutdown /* "SHUTDOWN" */
	sounds /* "SOUNDS" */
	stacked /* "STACKED" */
	stop /* "STOP" */
	uninstall /* "UNINSTALL" */
	spatial /* "SPATIAL" */
	/* The following tokens belong to UnReservedKeyword. */
	account /* "ACCOUNT" */
	action /* "ACTION" */
	after /* "AFTER" */
	always /* "ALWAYS" */
	algorithm /* "ALGORITHM" */
	any /* "ANY" */
	ascii /* "ASCII" */
	autoIncrement /* "AUTO_INCREMENT" */
	avgRowLength /* "AVG_ROW_LENGTH" */
	avg /* "AVG" */
	backup /* "BACKUP" */
	begin /* "BEGIN" */
	binlog /* "BINLOG" */
	bitType /* "BIT" */
	block /* "BLOCK" */
	booleanType /* "BOOLEAN" */
	boolType /* "BOOL" */
	btree /* "BTREE" */
	rtree /* "RTREE" */
	byteType /* "BYTE" */
	cascaded /* "CASCADED" */
	chain /* "CHAIN" */
	charsetKwd /* "CHARSET" */
	checksum /* "CHECKSUM" */
	cipher /* "CIPHER" */
	cleanup /* "CLEANUP" */
	client /* "CLIENT" */
	coalesce /* "COALESCE" */
	collation /* "COLLATION" */
	columns /* "COLUMNS" */
	comment /* "COMMENT" */
	commit /* "COMMIT" */
	committed /* "COMMITTED" */
	compact /* "COMPACT" */
	compressed /* "COMPRESSED" */
	compression /* "COMPRESSION" */
	connection /* "CONNECTION" */
	consistent /* "CONSISTENT" */
	context /* "CONTEXT" */
	cpu /* "CPU" */
	current /* "CURRENT" */
	day /* "DAY" */
	data /* "DATA" */
	dateType /* "DATE" */
	datetimeType /* "DATETIME" */
	deallocate /* "DEALLOCATE" */
	definer /* "DEFINER" */
	delayKeyWrite /* "DELAY_KEY_WRITE" */
	disable /* "DISABLE" */
	do /* "DO" */
	duplicate /* "DUPLICATE" */
	dynamic /* "DYNAMIC" */
	enable /* "ENABLE" */
	end /* "END" */
	engine /* "ENGINE" */
	engines /* "ENGINES" */
	enum /* "ENUM" */
	event /* "EVENT" */
	events /* "EVENTS" */
	escape /* "ESCAPE" */
	exclude /* "EXCLUDE" */
	exclusive /* "EXCLUSIVE" */
	execute /* "EXECUTE" */
	expire /* "EXPIRE" */
	extended /* "EXTENDED" */
	immediate /* "IMMEDIATE" */
	persist /* "PERSIST" */
	persistOnly /* "PERSIST_ONLY" */
	persistent /* "PERSISTENT" */
	statement /* "STATEMENT" */
	faultsSym /* "FAULTS" */
	fields /* "FIELDS" */
	first /* "FIRST" */
	fixed /* "FIXED" */
	flush /* "FLUSH" */
	following /* "FOLLOWING" */
	format /* "FORMAT" */
	full /* "FULL" */
	function /* "FUNCTION" */
	grants /* "GRANTS" */
	hash /* "HASH" */
	hour /* "HOUR" */
	identified /* "IDENTIFIED" */
	isolation /* "ISOLATION" */
	issuer /* "ISSUER" */
	indexes /* "INDEXES" */
	invoker /* "INVOKER" */
	io /* "IO" */
	ipc /* "IPC" */
	jsonType /* "JSON" */
	serialType /* "SERIAL" */
	keyBlockSize /* "KEY_BLOCK_SIZE" */
	local /* "LOCAL" */
	last /* "LAST" */
	less /* "LESS" */
	level /* "LEVEL" */
	master /* "MASTER" */
	microsecond /* "MICROSECOND" */
	minute /* "MINUTE" */
	mode /* "MODE" */
	modify /* "MODIFY" */
	month /* "MONTH" */
	maxRows /* "MAX_ROWS" */
	maxConnectionsPerHour /* "MAX_CONNECTIONS_PER_HOUR" */
	maxQueriesPerHour /* "MAX_QUERIES_PER_HOUR" */
	maxUpdatesPerHour /* "MAX_UPDATES_PER_HOUR" */
	maxUserConnections /* "MAX_USER_CONNECTIONS" */
	memory /* "MEMORY" */
	merge /* "MERGE" */
	minRows /* "MIN_ROWS" */
	names /* "NAMES" */
	national /* "NATIONAL" */
	never /* "NEVER" */
	no /* "NO" */
	none /* "NONE" */
	nulls /* "NULLS" */
	offset /* "OFFSET" */
	only /* "ONLY" */
	others /* "OTHERS" */
	pageSym /* "PAGE" */
	password /* "PASSWORD" */
	partitions /* "PARTITIONS" */
	period /* "PERIOD" */
	pipesAsOr
	plugins /* "PLUGINS" */
	preceding /* "PRECEDING" */
	prepare /* "PREPARE" */
	privileges /* "PRIVILEGES" */
	process /* "PROCESS" */
	processlist /* "PROCESSLIST" */
	profile /* "PROFILE" */
	profiles /* "PROFILES" */
	quarter /* "QUARTER" */
	query /* "QUERY" */
	queries /* "QUERIES" */
	quick /* "QUICK" */
	recover /* "RECOVER" */
	redundant /* "REDUNDANT" */
	reload /* "RELOAD" */
	repeatable /* "REPEATABLE" */
	respect /* "RESPECT" */
	replication /* "REPLICATION" */
	reverse /* "REVERSE" */
	role /* "ROLE" */
	rollback /* "ROLLBACK" */
	routine /* "ROUTINE" */
	rowCount /* "ROW_COUNT" */
	rowFormat /* "ROW_FORMAT" */
	second /* "SECOND" */
	security /* "SECURITY" */
	separator /* "SEPARATOR" */
	serializable /* "SERIALIZABLE" */
	session /* "SESSION" */
	share /* "SHARE" */
	shared /* "SHARED" */
	signed /* "SIGNED" */
	slave /* "SLAVE" */
	slow /* "SLOW" */
	snapshot /* "SNAPSHOT" */
	sqlBufferResult /* "SQL_BUFFER_RESULT" */
	sqlCache /* "SQL_CACHE" */
	sqlNoCache /* "SQL_NO_CACHE" */
	start /* "START" */
	statsPersistent /* "STATS_PERSISTENT" */
	status /* "STATUS" */
	swaps /* "SWAPS" */
	switchesSym /* "SWITCHES" */
	open /* "OPEN" */
	source /* "SOURCE" */
	subject /* "SUBJECT" */
	subpartition /* "SUBPARTITION" */
	subpartitions /* "SUBPARTITIONS" */
	super /* "SUPER" */
	some /* "SOME" */
	global /* "GLOBAL" */
	tables /* "TABLES" */
	tablespace /* "TABLESPACE" */
	temporary /* "TEMPORARY" */
	temptable /* "TEMPTABLE" */
	textType /* "TEXT" */
	than /* "THAN" */
	timeType /* "TIME" */
	ties /* "TIES" */
	timestampType /* "TIMESTAMP" */
	transaction /* "TRANSACTION" */
	triggers /* "TRIGGERS" */
	truncate /* "TRUNCATE" */
	unbounded /* "UNBOUNDED" */
	uncommitted /* "UNCOMMITTED" */
	unknown /* "UNKNOWN" */
	user /* "USER" */
	undefined /* "UNDEFINED" */
	value /* "VALUE" */
	variables /* "VARIABLES" */
	view /* "VIEW" */
	warnings /* "WARNINGS" */
	within /* "WITHIN" */
	identSQLErrors /* "ERRORS" */
	week /* "WEEK" */
	x509 /* "X509" */
	yearType /* "YEAR" */
	uuidType /* "UUID" */
	inet4Type /* "INET4" */
	inet6Type /* "INET6" */
	purge /* "PURGE" */
	logs /* "LOGS" */
	log /* "LOG" */
	before /* "BEFORE" */
	buckets /* "BUCKETS" */
	at /* "AT" */
	completion /* "COMPLETION" */
	contains /* "CONTAINS" */
	deterministic /* "DETERMINISTIC" */
	each /* "EACH" */
	ends /* "ENDS" */
	every /* "EVERY" */
	follows /* "FOLLOWS" */
	language /* "LANGUAGE" */
	modifies /* "MODIFIES" */
	of /* "OF" */
	precedes /* "PRECEDES" */
	preserve /* "PRESERVE" */
	reads /* "READS" */
	returns /* "RETURNS" */
	returnKwd /* "RETURN" */
	schedule /* "SCHEDULE" */
	starts /* "STARTS" */
	atomic /* "ATOMIC" */
	close /* "CLOSE" */
	condition /* "CONDITION" */
	continueKwd /* "CONTINUE" */
	cursor /* "CURSOR" */
	declare /* "DECLARE" */
	elseif /* "ELSEIF" */
	exit /* "EXIT" */
	fetch /* "FETCH" */
	found /* "FOUND" */
	handler /* "HANDLER" */
	iterate /* "ITERATE" */
	leave /* "LEAVE" */
	loop /* "LOOP" */
	resignal /* "RESIGNAL" */
	signal /* "SIGNAL" */
	sqlException /* "SQLEXCEPTION" */
	sqlState /* "SQLSTATE" */
	sqlWarning /* "SQLWARNING" */
	undo /* "UNDO" */
	until /* "UNTIL" */
	while /* "WHILE" */
	nowait /* "NOWAIT" */
	skip /* "SKIP" */
	locked /* "LOCKED" */
	rollup /* "ROLLUP" */
	work /* "WORK" */
	release /* "RELEASE" */
	savepoint /* "SAVEPOINT" */
	sequence /* "SEQUENCE" */
	increment /* "INCREMENT" */
	minvalue /* "MINVALUE" */
	cache /* "CACHE" */
	cycle /* "CYCLE" */
	nomaxvalue /* "NOMAXVALUE" */
	nominvalue /* "NOMINVALUE" */
	nocycle /* "NOCYCLE" */
	nocache /* "NOCACHE" */
	aggregate /* "AGGREGATE" */
	soname /* "SONAME" */
	stringType /* "STRING" */
	xa /* "XA" */
	resume /* "RESUME" */
	migrate /* "MIGRATE" */
	suspend /* "SUSPEND" */
	one /* "ONE" */
	phase /* "PHASE" */
	cube /* "CUBE" */
	server /* "SERVER" */
	datafile /* "DATAFILE" */
	wrapper /* "WRAPPER" */
	options /* "OPTIONS" */
	fileBlockSize /* "FILE_BLOCK_SIZE" */
	extentSize /* "EXTENT_SIZE" */
	initialSize /* "INITIAL_SIZE" */
	autoextendSize /* "AUTOEXTEND_SIZE" */
	maxSize /* "MAX_SIZE" */
	nodegroup /* "NODEGROUP" */
	wait /* "WAIT" */
	resource /* "RESOURCE" */
	logfile /* "LOGFILE" */
	vcpu /* "VCPU" */
	undoBufferSize /* "UNDO_BUFFER_SIZE" */
	redoBufferSize /* "REDO_BUFFER_SIZE" */
	threadPriority /* "THREAD_PRIORITY" */
	undofile /* "UNDOFILE" */
	typeSym /* "TYPE" */
	systemSym /* "SYSTEM" */
	reorganize /* "REORGANIZE" */
	exchange /* "EXCHANGE" */
	discard /* "DISCARD" */
	import_ /* "IMPORT" */
	validation /* "VALIDATION" */
	without /* "WITHOUT" */
	remove /* "REMOVE" */
	partitioning /* "PARTITIONING" */
	outfile /* "OUTFILE" */
	dumpfile /* "DUMPFILE" */
	repair /* "REPAIR" */
	optimize /* "OPTIMIZE" */
	upgrade /* "UPGRADE" */
	visible /* "VISIBLE" */
	invisible /* "INVISIBLE" */
	traditional /* "TRADITIONAL" */
	tree /* "TREE" */
	pathKwd /* "PATH" */
	nested /* "NESTED" */
	ordinality /* "ORDINALITY" */
	emptyKwd /* "EMPTY" */
	channel /* "CHANNEL" */
	directory /* "DIRECTORY" */
	ioThread /* "IO_THREAD" */
	leaves /* "LEAVES" */
	memberKwd /* "MEMBER" */
	next /* "NEXT" */
	plugin /* "PLUGIN" */
	prev /* "PREV" */
	replicas /* "REPLICAS" */
	slaves /* "SLAVES" */
	sqlThread /* "SQL_THREAD" */
	xml /* "XML" */
	arrayKwd /* "ARRAY" */
	objectKwd /* "OBJECT" */
	scalarKwd /* "SCALAR" */
	concurrent /* "CONCURRENT" */
	masterHost /* "MASTER_HOST" */
	sourceHost /* "SOURCE_HOST" */
	masterBind /* "MASTER_BIND" */
	sourceBind /* "SOURCE_BIND" */
	masterUser /* "MASTER_USER" */
	sourceUser /* "SOURCE_USER" */
	masterPassword /* "MASTER_PASSWORD" */
	sourcePassword /* "SOURCE_PASSWORD" */
	masterPort /* "MASTER_PORT" */
	sourcePort /* "SOURCE_PORT" */
	masterConnectRetry /* "MASTER_CONNECT_RETRY" */
	sourceConnectRetry /* "SOURCE_CONNECT_RETRY" */
	masterRetryCount /* "MASTER_RETRY_COUNT" */
	sourceRetryCount /* "SOURCE_RETRY_COUNT" */
	masterDelay /* "MASTER_DELAY" */
	sourceDelay /* "SOURCE_DELAY" */
	masterSSL /* "MASTER_SSL" */
	sourceSSL /* "SOURCE_SSL" */
	masterSSLCA /* "MASTER_SSL_CA" */
	sourceSSLCA /* "SOURCE_SSL_CA" */
	masterSSLCAPath /* "MASTER_SSL_CAPATH" */
	sourceSSLCAPath /* "SOURCE_SSL_CAPATH" */
	masterSSLCert /* "MASTER_SSL_CERT" */
	sourceSSLCert /* "SOURCE_SSL_CERT" */
	masterSSLCipher /* "MASTER_SSL_CIPHER" */
	sourceSSLCipher /* "SOURCE_SSL_CIPHER" */
	masterSSLKey /* "MASTER_SSL_KEY" */
	sourceSSLKey /* "SOURCE_SSL_KEY" */
	masterSSLVerifyServerCert /* "MASTER_SSL_VERIFY_SERVER_CERT" */
	sourceSSLVerifyServerCert /* "SOURCE_SSL_VERIFY_SERVER_CERT" */
	masterSSLCRL /* "MASTER_SSL_CRL" */
	sourceSSLCRL /* "SOURCE_SSL_CRL" */
	masterSSLCRLPath /* "MASTER_SSL_CRLPATH" */
	sourceSSLCRLPath /* "SOURCE_SSL_CRLPATH" */
	masterTLSVersion /* "MASTER_TLS_VERSION" */
	sourceTLSVersion /* "SOURCE_TLS_VERSION" */
	masterTLSCipherSuites /* "MASTER_TLS_CIPHERSUITES" */
	sourceTLSCipherSuites /* "SOURCE_TLS_CIPHERSUITES" */
	masterPublicKeyPath /* "MASTER_PUBLIC_KEY_PATH" */
	sourcePublicKeyPath /* "SOURCE_PUBLIC_KEY_PATH" */
	getMasterPublicKey /* "GET_MASTER_PUBLIC_KEY" */
	getSourcePublicKey /* "GET_SOURCE_PUBLIC_KEY" */
	masterHeartbeatPeriod /* "MASTER_HEARTBEAT_PERIOD" */
	sourceHeartbeatPeriod /* "SOURCE_HEARTBEAT_PERIOD" */
	masterCompressionAlgorithms /* "MASTER_COMPRESSION_ALGORITHMS" */
	sourceCompressionAlgorithms /* "SOURCE_COMPRESSION_ALGORITHMS" */
	masterZstdCompressionLevel /* "MASTER_ZSTD_COMPRESSION_LEVEL" */
	sourceZstdCompressionLevel /* "SOURCE_ZSTD_COMPRESSION_LEVEL" */
	masterAutoPosition /* "MASTER_AUTO_POSITION" */
	sourceAutoPosition /* "SOURCE_AUTO_POSITION" */
	sourceConnectionAutoFailover /* "SOURCE_CONNECTION_AUTO_FAILOVER" */
	requireRowFormat /* "REQUIRE_ROW_FORMAT" */
	requireTablePrimaryKeyCheck /* "REQUIRE_TABLE_PRIMARY_KEY_CHECK" */
	assignGTIDsToAnonymousTransactions /* "ASSIGN_GTIDS_TO_ANONYMOUS_TRANSACTIONS" */
	privilegeChecksUser /* "PRIVILEGE_CHECKS_USER" */
	gtidOnly /* "GTID_ONLY" */
	networkNamespace /* "NETWORK_NAMESPACE" */
	ignoreServerIDs /* "IGNORE_SERVER_IDS" */
	doDomainIDs /* "DO_DOMAIN_IDS" */
	ignoreDomainIDs /* "IGNORE_DOMAIN_IDS" */
	masterUseGTID /* "MASTER_USE_GTID" */
	masterDemoteToSlave /* "MASTER_DEMOTE_TO_SLAVE" */
	masterDemoteToReplica /* "MASTER_DEMOTE_TO_REPLICA" */
	masterLogFile /* "MASTER_LOG_FILE" */
	sourceLogFile /* "SOURCE_LOG_FILE" */
	masterLogPos /* "MASTER_LOG_POS" */
	sourceLogPos /* "SOURCE_LOG_POS" */
	relayLogFile /* "RELAY_LOG_FILE" */
	relayLogPos /* "RELAY_LOG_POS" */
	masterGTIDPos /* "MASTER_GTID_POS" */
	sqlBeforeGTIDs /* "SQL_BEFORE_GTIDS" */
	sqlAfterGTIDs /* "SQL_AFTER_GTIDS" */
	sqlAfterMTSGaps /* "SQL_AFTER_MTS_GAPS" */
	defaultAuth /* "DEFAULT_AUTH" */
	pluginDir /* "PLUGIN_DIR" */
	currentPos /* "CURRENT_POS" */
	slavePos /* "SLAVE_POS" */
	replicaPos /* "REPLICA_POS" */
	streamKwd /* "STREAM" */
	generateKwd /* "GENERATE" */
	off /* "OFF" */
	analyse /* "ANALYSE" */
	geometryType /* "GEOMETRY" */
	pointType /* "POINT" */
	lineStringType /* "LINESTRING" */
	polygonType /* "POLYGON" */
	multiPointType /* "MULTIPOINT" */
	multiLineStringType /* "MULTILINESTRING" */
	multiPolygonType /* "MULTIPOLYGON" */
	geometryCollectionType /* "GEOMETRYCOLLECTION" */
	srid /* "SRID" */
	zone /* "ZONE" */
	/* The following tokens belong to NotKeywordToken. */
	addDate /* "ADDDATE" */
	bitAnd /* "BIT_AND" */
	bitOr /* "BIT_OR" */
	bitXor /* "BIT_XOR" */
	cast /* "CAST" */
	copyKwd /* "COPY" */
	count /* "COUNT" */
	curTime /* "CURTIME" */
	dateAdd /* "DATE_ADD" */
	dateSub /* "DATE_SUB" */
	extract /* "EXTRACT" */
	getFormat /* "GET_FORMAT" */
	groupConcat /* "GROUP_CONCAT" */
	next_row_id /* "NEXT_ROW_ID" */
	inplace /* "INPLACE" */
	instant /* "INSTANT" */
	internal /* "INTERNAL" */
	min /* "MIN" */
	max /* "MAX" */
	maxExecutionTime /* "MAX_EXECUTION_TIME" */
	now /* "NOW" */
	position /* "POSITION" */
	recent /* "RECENT" */
	std /* "STD" */
	stddev /* "STDDEV" */
	stddevPop /* "STDDEV_POP" */
	stddevSamp /* "STDDEV_SAMP" */
	subDate /* "SUBDATE" */
	sum /* "SUM" */
	substring /* "SUBSTRING" */
	timestampAdd /* "TIMESTAMPADD" */
	timestampDiff /* "TIMESTAMPDIFF" */
	tokudbDefault /* "TOKUDB_DEFAULT" */
	tokudbFast /* "TOKUDB_FAST" */
	tokudbLzma /* "TOKUDB_LZMA" */
	tokudbQuickLZ /* "TOKUDB_QUICKLZ" */
	tokudbSnappy /* "TOKUDB_SNAPPY" */
	tokudbSmall /* "TOKUDB_SMALL" */
	tokudbUncompressed /* "TOKUDB_UNCOMPRESSED" */
	tokudbZlib /* "TOKUDB_ZLIB" */
	top /* "TOP" */
	trim /* "TRIM" */
	variance /* "VARIANCE" */
	varPop /* "VAR_POP" */
	varSamp /* "VAR_SAMP" */
	weightString /* "WEIGHT_STRING" */
	builtinAddDate
	builtinBitAnd
	builtinBitOr
	builtinBitXor
	builtinCast
	builtinCount
	builtinCurDate
	builtinCurTime
	builtinDateAdd
	builtinDateSub
	builtinExtract
	builtinGroupConcat
	builtinJSONArrayAgg
	builtinMax
	builtinMin
	builtinNow
	builtinPosition
	builtinSubDate
	builtinSubstring
	builtinSum
	builtinSysDate
	builtinStddevPop
	builtinStddevSamp
	builtinTrim
	builtinUser
	builtinVarPop
	builtinVarSamp

%token <item>
	/*yy:token "1.%d"   */
	floatLit /* "floating-point literal" */
	/*yy:token "1.%d"   */
	decLit /* "decimal literal" */
	/*yy:token "%d"     */
	intLit /* "integer literal" */
	/*yy:token "%x"     */
	hexLit /* "hexadecimal literal" */
	/*yy:token "%b"     */
	bitLit /* "bit literal" */
	andnot /* "&^" */
	assignmentEq /* ":=" */
	eq /* "=" */
	ge /* ">=" */
	le /* "<=" */
	jss /* "->" */
	juss /* "->>" */
	lsh /* "<<" */
	neq /* "!=" */
	neqSynonym /* "<>" */
	nulleq /* "<=>" */
	paramMarker /* "?" */
	rsh /* ">>" */
	rangeDots    /* ".." */

%token
	not2

/* RESPECT NULLS and IGNORE NULLS are the only two-word keywords. The scanner
   merges them, so they are not part of the single word keyword lists. */
%token
	respectNulls
%token
	ignoreNulls

// Non-terminals with types
%start Start

%type <statements>
	Start
	StatementList

%type <expr>
	DiagnosticsConditionNumber /* Literal or variable condition number */
	ReplicationStringOrDefaultValue /* string or MariaDB DEFAULT */
	ReplicationStringOrNullValue /* TLS cipher suites string or NULL */
	ReplicationNumberOrDefaultValue /* unsigned number or MariaDB DEFAULT */
	ReplicationUnsignedOrDefaultValue /* unsigned/hexadecimal number or MariaDB DEFAULT */
	ReplicationBoolValue /* numeric or MariaDB boolean */
	ReplicationBoolOrDefaultValue /* boolean or MariaDB DEFAULT */
	ReplicationBinaryValue /* numeric value 0 or 1 */
	ReplicationStrictBinaryValue /* integer value 0 or 1 */
	ReplicationUnsignedNumber /* unsigned numeric literal, optionally with MariaDB '+' */
	ReplicationNumber /* numeric literal, optionally with MariaDB '+' */
	ReplicationUnsignedValue /* unsigned numeric or hexadecimal literal */
	ReplicationHexNumber /* hexadecimal integer normalized to decimal */
	ReplicationPrimaryKeyCheckValue /* STREAM|ON|OFF|GENERATE */
	ReplicationAssignGTIDValue /* OFF|LOCAL|UUID string */
	ReplicationPrivilegeValue /* account or NULL */
	ReplicationUseGTIDValue /* CURRENT_POS|SLAVE_POS|REPLICA_POS|NO|DEFAULT */
	Expression /* expression */
	MaxValueOrExpression /* maxvalue or expression */
	BoolPri /* boolean primary expression */
	ExprOrDefault /* expression or default */
	PredicateExpr /* Predicate expression factor */
	SetExpr /* Set variable statement value's expression */
	BitExpr /* bit expression */
	SimpleExpr /* simple expression */
	ColumnRef /* Column reference expression */
	SumExpr /* aggregate functions */
	FunctionCallGeneric /* Function call with Identifier */
	FunctionCallKeyword /* Function call with keyword as function name */
	FunctionCallNonKeyword /* Function call with nonkeyword as function name */
	Literal /* literal value */
	Variable /* User or system variable */
	SystemVariable /* System defined variable name */
	UserVariable /* User defined variable name */
	SubSelect /* Sub Select */
	ExpressionOpt /* Optional expression */
	SignedLiteral /* Literal or NumLiteral with sign */
	DefaultValueExpr /* DefaultValueExpr(Now or Signed Literal) */
	SequenceSignedInt /* signed integer sequence option value */
	SequenceStartValue /* signed or unsigned integer sequence value */
	SequenceBoundValue /* sequence bound allowing truncated decimals */
	WeightStringParam /* numeric parameter in four-argument WEIGHT_STRING */
	CurrentTimeFunction            /* Current-time function with optional fractional precision */

%type <statement>
	AlterTableStmt /* Alter table statement */
	AlterDatabaseStmt /* Alter database statement */
	AlterUserStmt /* Alter user statement */
	AlterFunctionStmt /* ALTER FUNCTION statement */
	AlterProcedureStmt /* ALTER PROCEDURE statement */
	AlterEventStmt /* ALTER EVENT statement */
	AlterViewStmt /* Alter view statement */
	AnalyzeTableStmt /* Analyze table statement */
	BackupStmt /* MariaDB BACKUP LOCK / UNLOCK */
	BeginTransactionStmt /* BEGIN TRANSACTION statement */
	BinlogStmt /* Binlog base64 statement */
	CallStmt /* CALL statement */
	CommitStmt /* COMMIT statement */
	CreateTableStmt /* CREATE TABLE statement */
	CreateFunctionStmt /* CREATE FUNCTION statement */
	CreateProcedureStmt /* CREATE PROCEDURE statement */
	CreateTriggerStmt /* CREATE TRIGGER statement */
	CreateEventStmt /* CREATE EVENT statement */
	CreateViewStmt /* CREATE VIEW statement */
	CreateUserStmt /* CREATE USER statement */
	CreateRoleStmt /* CREATE ROLE statement */
	CreateDatabaseStmt /* CREATE DATABASE statement */
	CreateIndexStmt /* CREATE INDEX statement */
	DoStmt /* Do statement */
	DropDatabaseStmt /* DROP DATABASE statement */
	DropIndexStmt /* DROP INDEX statement */
	DropTableStmt /* DROP TABLE statement */
	DropFunctionStmt /* DROP FUNCTION statement */
	DropProcedureStmt /* DROP PROCEDURE statement */
	DropTriggerStmt /* DROP TRIGGER statement */
	DropEventStmt /* DROP EVENT statement */
	DropUserStmt /* DROP USER */
	DropRoleStmt /* DROP ROLE */
	DropViewStmt /* DROP VIEW statement */
	DeallocateStmt /* Deallocate prepared statement */
	DeleteStmt /* DELETE statement */
	EmptyStmt /* empty statement */
	ExecuteStmt /* Execute statement */
	ExplainStmt /* EXPLAIN statement */
	ExplainableStmt /* explainable statement */
	ExplainTarget /* explained statement with INTO/FOR SCHEMA clauses */
	ExplainTargetNoInto /* explained statement with FOR SCHEMA only */
	FlushStmt /* Flush statement */
	GrantStmt /* Grant statement */
	GrantRoleStmt /* Grant role statement */
	InsertStmt /* INSERT statement */
	KillStmt /* Kill statement */
	LoadDataStmt /* Load data statement */
	ChangeMasterStmt /* CHANGE MASTER TO statement */
	ReplicaControlStmt /* START/STOP REPLICA statement */
	ResetStmt /* RESET statement */
	ShutdownStmt /* SHUTDOWN statement */
	HandlerStmt /* HANDLER statement */
	CacheIndexStmt /* CACHE INDEX statement */
	LoadIndexStmt /* LOAD INDEX INTO CACHE statement */
	LoadXMLStmt /* LOAD XML statement */
	RenameUserStmt /* RENAME USER statement */
	ImportTableStmt /* IMPORT TABLE statement */
	InstallPluginStmt /* INSTALL PLUGIN statement */
	UninstallPluginStmt /* UNINSTALL PLUGIN statement */
	InstallComponentStmt /* INSTALL COMPONENT statement */
	UninstallComponentStmt /* UNINSTALL COMPONENT statement */
	CloneStmt /* CLONE statement */
	GetDiagnosticsStmt /* GET DIAGNOSTICS statement */
	LockTablesStmt /* Lock tables statement */
	PrepareStmt /* PrepareStmt */
	SelectStmt /* SELECT statement */
	ValuesStmt /* VALUES statement */
	ValuesSetOprStmt /* set operation containing VALUES */
	TableStmt /* TABLE statement */
	WithSelectStmt /* WITH ... SELECT statement */
	WithUpdateStmt /* WITH ... UPDATE statement */
	WithDeleteStmt /* WITH ... DELETE statement */
	ViewSelect /* SELECT, set operation, or CTE for a view */
	RenameTableStmt /* rename table statement */
	ReplaceStmt /* REPLACE INTO statement */
	RevokeStmt /* Revoke statement */
	RevokeRoleStmt /* Revoke role statement */
	RollbackStmt /* ROLLBACK statement */
	SavepointStmt /* SAVEPOINT statement */
	ReleaseSavepointStmt /* RELEASE SAVEPOINT statement */
	CreateSequenceStmt /* CREATE SEQUENCE statement */
	DropSequenceStmt /* DROP SEQUENCE statement */
	CreateTablespaceStmt /* CREATE TABLESPACE statement */
	AlterTablespaceStmt /* ALTER TABLESPACE statement */
	DropTablespaceStmt /* DROP TABLESPACE statement */
	CreateServerStmt /* CREATE SERVER statement */
	AlterServerStmt /* ALTER SERVER statement */
	DropServerStmt /* DROP SERVER statement */
	CreateResourceGroupStmt /* CREATE RESOURCE GROUP statement */
	AlterResourceGroupStmt /* ALTER RESOURCE GROUP statement */
	DropResourceGroupStmt /* DROP RESOURCE GROUP statement */
	CreateLogfileGroupStmt /* CREATE LOGFILE GROUP statement */
	AlterLogfileGroupStmt /* ALTER LOGFILE GROUP statement */
	DropLogfileGroupStmt /* DROP LOGFILE GROUP statement */
	CheckTableStmt /* CHECK TABLE statement */
	RepairTableStmt /* REPAIR TABLE statement */
	OptimizeTableStmt /* OPTIMIZE TABLE statement */
	ChecksumTableStmt /* CHECKSUM TABLE statement */
	XAStmt /* XA transaction statement */
	SetStmt /* Set variable statement */
	SetStatementStmt /* MariaDB SET STATEMENT ... FOR */
	SetRoleStmt /* Set active role statement */
	SetDefaultRoleStmt /* Set default statement for some user */
	ShowStmt /* Show engines/databases/tables/user/columns/warnings/status statement */
	Statement /* statement */
	TruncateTableStmt /* TRUNCATE TABLE statement */
	UnlockTablesStmt /* Unlock tables statement */
	UpdateStmt /* UPDATE statement */
	SetOprStmt /* Union/Except/Intersect select statement */
	SetOprStmtWithoutSeparateTail /* Set operation select statement without limit/order by */
	SetOprStmtWithSeparateTail /* Set operation select statement with limit/order by */
	ParenthesizedQueryStmt /* parenthesized top-level query */
	ProcedureAnalyseStmt /* query with MariaDB PROCEDURE ANALYSE tail */
	UseStmt /* USE statement */
	PurgeStmt /* PURGE statement */
	ReturnStmt /* RETURN statement */
	SpStmt /* stored program statement */
	SpStmtOpt /* optional stored program statement */
	SpBeginStmt /* BEGIN ... END compound statement */
	SpIfStmt /* IF ... END IF statement */
	SpCaseStmt /* CASE ... END CASE statement */
	SpWhileStmt /* WHILE ... END WHILE statement */
	SpRepeatStmt /* REPEAT ... END REPEAT statement */
	SpLoopStmt /* LOOP ... END LOOP statement */
	SpForStmt /* MariaDB FOR ... END FOR statement */
	SpForBody /* unlabeled MariaDB FOR body */
	TopLevelForStmt /* top-level unlabeled MariaDB FOR statement */
	SpLeaveStmt /* LEAVE statement */
	SpIterateStmt /* ITERATE statement */
	SpDeclareStmt /* DECLARE statement */
	SpOpenStmt /* OPEN cursor statement */
	SpCloseStmt /* CLOSE cursor statement */
	SpFetchStmt /* FETCH cursor statement */
	SpSignalStmt /* SIGNAL statement */
	SpResignalStmt /* RESIGNAL statement */
	SpStartTransactionStmt          /* START TRANSACTION statement */

%type <exprs>
	ExpressionList /* expression list */
	MaxValueOrExpressionList /* maxvalue or expression list */
	ExpressionListOpt               /* expression list opt */

%type <field>
	Field
%type <fields>
	FieldList

%type <item>
	StringLiteral /* adjacent string fragments joined once */
	BinaryOrMaster /* BINARY or MASTER keyword for PURGE */
	KillTargetOpt /* optional KILL CONNECTION/QUERY */
	CTEBody /* CTE query body */
	ParenQueryTail /* ORDER BY/LIMIT tail of a parenthesized query level */
	AlterAlgorithm /* Alter table algorithm */
	AlterTableOptionListOpt /* alter table option list opt */
	AlterTableSpec /* Alter table specification */
	AlterTableSpecList /* Alter table specification list */
	AnyOrAll /* Any or All for subquery */
	Assignment /* assignment */
	AssignmentList /* assignment list */
	BucketsOpt /* analyze partitions with buckets option */
	AnalyzePersistentOpt /* MariaDB PERSISTENT statistics clause */
	AnalyzeColumnList /* ALL or a parenthesized column list */
	AnalyzeIndexList /* ALL or a parenthesized index list */
	AuthOptionOpt /* User auth option */
	AuthString /* Password string value */
	EmptyParensOpt /* optional braces */
	CastType /* Cast function target type */
	CastDatetimeType /* DATETIME target for CAST ... AT TIME ZONE */
	CastTimeZone /* CAST AT TIME ZONE / AT LOCAL clause */
	CharsetName /* Character set name */
	SetCharsetName /* SET CHARACTER SET name or legacy conversion pair */
	ClearPasswordExpireOptions /* Clear password expire options */
	CollationName /* Collation name */
	ColumnDef /* table column definition */
	ColumnDefList /* table column definition list */
	ColumnName /* column name */
	ColumnNameOrUserVariable /* column name or user variable */
	ColumnNameList /* column name list */
	ColumnNameOrUserVariableList /* column name or user variable list */
	ColumnList /* column list */
	ColumnNameListOpt /* column name list opt */
	ColumnNameOrUserVariableListOpt /* column name or user variable list opt */
	ParenthesizedColumnNameOrUserVariableListOpt /* column name or user variable list opt with brackets */
	ColumnSetValue /* insert statement set value by column name */
	ColumnSetValueListOpt /* insert statement set value by column name list */
	CompareOp /* Compare opcode */
	ColumnOption /* column definition option */
	ColumnOptionList /* column definition option list */
	GeneratedColumnStorageOpt /* indicate generated column is stored or not */
	ColumnOptionListOpt /* optional column definition option list */
	ConnectionOption /* single connection options */
	ConnectionOptionList /* connection options for CREATE USER statement */
	ConnectionOptionsOpt /* optional connection options for CREATE USER statement */
	Constraint /* table constraint */
	ConstraintElem /* table constraint element */
	ConstraintKeywordOpt /* Constraint Keyword or empty */
	UniqueOpt /* CREATE INDEX optional UNIQUE clause */
	CreateTableOptionList /* nonempty create table option list */
	CreateTableSelectOpt /* Select/Union statement in CREATE TABLE ... SELECT */
	CreateTableBody /* table definition and/or query */
	CreateTableTail /* table options, partitioning and optional query */
	TablePersistenceOpt /* optional TEMPORARY keyword */
	DatabaseOption /* CREATE Database specification */
	DatabaseOptionList /* CREATE Database specification list */
	DatabaseOptionListOpt /* CREATE Database specification list opt */
	DBName /* Database Name */
	SetQuantifier /* Explicit distinct option */
	SetQuantifierDefaultAllOpt /* Distinct option which defaults to false */
	SetQuantifierDefaultDistinctOpt /* Distinct option which defaults to true */
	AggregateQuantifierOpt /* Distinct option which accepts DISTINCT ALL and defaults to false */
	RequireClauseOpt /* Encrypted connections options */
	RestrictOrCascadeOpt /* optional RESTRICT or CASCADE */
	EqOpt /* = or empty */
	EscapedTableRef /* escaped table reference */
	ExecuteUsingOpt /* optional EXECUTE parameter expressions */
	ExecuteUsingList /* EXECUTE expressions or DEFAULT */
	FuncDatetimePrecListOpt /* Function datetime precision list opt */
	FuncDatetimePrecList /* Function datetime precision list */
	FieldsOpt                          /* Fields clause */
%type <ident>
	FieldAsName /* Field alias name */
	FieldAsNameOpt                  /* Field alias name opt */
%type <item>
	FlushOption /* Flush option */
	TableRefsClause /* Table references clause */
	FieldItem /* Field item for load data clause */
	FieldItemList /* Field items for load data clause */
	FuncDatetimePrecOpt /* Function datetime precision */
	ShowScopeOpt /* The scope of variable */
	GroupByClause /* GROUP BY clause */
	HashString /* Hashed string */
	HavingClauseOpt /* HAVING clause */
	IfExistsOpt /* If Exists */
	IfNotExistsOpt /* If Not Exists */
	IgnoreOpt /* IGNORE or empty */
	IndexColName /* Index column name */
	IndexColNameList /* List of index column name */
	IndexKeyPart /* Column or expression in a secondary index */
	IndexKeyPartList /* Secondary index key parts */
	IndexHint /* index hint */
	IndexHintList /* index hint list */
	IndexHintListOpt /* index hint list opt */
	IndexHintScopeOpt /* index hint scope */
	IndexHintType /* index hint type */
	IndexNameOpt /* index name */
	IndexNameListOpt /* index name list */
	IndexOption /* Index Option */
	IndexOptionListOpt /* Index Option List or empty */
	CreateIndexTypeOpt /* Optional CREATE INDEX type, including TYPE */
	IndexType /* index type */
	IndexTypeOpt /* Optional index type */
	InsertValues /* Rest part of INSERT/REPLACE INTO statement */
	InsertRowAliasOpt /* optional MySQL row alias of INSERT */
	InsertRowAliasColumnsOpt /* optional column alias list of the row alias */
	JoinTable /* join table */
	JoinType /* join type */
	JSONTableExpr /* JSON_TABLE expression */
	JSONTableColumnList /* JSON_TABLE columns list */
	JSONTableColumn /* JSON_TABLE column */
	JSONTablePath /* JSON_TABLE path */
	JSONTableNestedPath /* NESTED [PATH] path */
	JSONTableBehaviorsOpt /* optional ON EMPTY and ON ERROR clauses */
	JSONTableBehavior /* NULL, ERROR, or DEFAULT literal */
	JSONTableOnEmpty /* behavior ON EMPTY */
	JSONTableOnError /* behavior ON ERROR */
	LastValueSuffixOpt /* Optional LAST_VALUE window suffix */
	LikeEscapeOpt /* like escape option */
	LikeTableWithOrWithoutParen /* LIKE table_name or ( LIKE table_name ) */
	LimitClauseOpt /* LIMIT clause */
	LimitOption /* Limit option could be integer or parameter marker. */
	LinesOpt /* Lines clause */
	LinesTerminatedOpt /* Lines terminated by */
	LoadDataSetSpecOpt /* Optional load data specification */
	LoadDataSetList /* Load data specifications */
	LoadDataSetItem /* Single load data specification */
	ReplicationLiteralMode /* integer-prefix replication numeric conversion */
	ReplicationOptionList /* CHANGE MASTER TO option list */
	ReplicationOption /* CHANGE MASTER TO option */
	ReplicationFileOption /* source or relay log coordinate option */
	ReplicationIDListOpt /* optional comma-separated server/domain IDs */
	ReplicationIDList /* comma-separated server/domain IDs */
	ReplicaConnectionNameOpt /* optional MariaDB connection name */
	ReplicaStartSuffix /* START replication clauses */
	ReplicaStartTailOpt /* UNTIL, connection options, and channel clauses */
	ReplicaStopSuffix /* STOP replication clauses */
	ReplicaThreadOpt /* IO_THREAD/SQL_THREAD option list */
	ReplicaThreadList /* comma-separated IO_THREAD/SQL_THREAD options */
	ReplicaUntil /* START replication UNTIL condition */
	ReplicaUntilOpt /* START REPLICA UNTIL option list */
	ReplicaUntilFileOptions /* comma-separated UNTIL log coordinates */
	ReplicaConnectionOptionsOpt /* optional ordered START connection options */
	ReplicaConnectionOptions /* ordered USER/PASSWORD/DEFAULT_AUTH/PLUGIN_DIR options */
	ReplicaPasswordOpt /* optional PASSWORD */
	ReplicaDefaultAuthOpt /* optional DEFAULT_AUTH */
	ReplicaPluginDirOpt /* optional PLUGIN_DIR */
	ReplicaChannel /* FOR CHANNEL clause, preserving empty names */
	ReplicaChannelOpt /* optional FOR CHANNEL */
	ChannelOpt /* FOR CHANNEL option */
	ResetPersistName /* RESET PERSIST variable name */
	ResetAllOpt /* optional RESET REPLICA ALL */
	ResetOption /* single RESET option */
	ResetOptionList /* comma-separated RESET options */
	HandlerLimitOpt /* optional HANDLER LIMIT clause */
	HandlerWhereOpt /* optional HANDLER WHERE clause */
	HandlerAliasOpt /* optional HANDLER OPEN alias */
	HandlerDirection /* HANDLER scan direction */
	HandlerRKeyFunction /* HANDLER index scan function */
	HandlerRKeyMode /* HANDLER index range comparison */
	CacheIndexName /* CACHE INDEX cache name */
	CacheIndexTable /* table and optional cache index names */
	CacheIndexTableList /* tables with cache index specifications */
	CacheIndexListOpt /* optional INDEX|KEY (...) specification */
	AdminPartition /* PARTITION (ALL|partition_list) */
	LoadIndexTable /* single LOAD INDEX INTO CACHE table */
	LoadIndexTableList /* LOAD INDEX INTO CACHE table list */
	LoadIndexNameList /* index name list for LOAD INDEX INTO CACHE */
	LoadIndexIgnoreLeavesOpt /* optional IGNORE LEAVES */
	LoadXMLRowTagOpt /* optional LOAD XML ROWS IDENTIFIED BY clause */
	LoadXMLIgnoreLinesOpt /* optional LOAD XML IGNORE n LINES|ROWS */
	RenameUserPair /* RENAME USER old TO new pair */
	RenameUserPairList /* RENAME USER pair list */
	ComponentSetValue /* INSTALL COMPONENT SET value */
	ComponentSetValueList /* INSTALL COMPONENT SET value list */
	CloneSSLOpt /* CLONE REQUIRE [NO] SSL option */
	DiagnosticsAreaOpt /* GET DIAGNOSTICS CURRENT/STACKED area */
	DiagnosticsInfo /* GET DIAGNOSTICS information */
	DiagnosticsTarget /* GET DIAGNOSTICS assignment target */
	DiagnosticsStatementItem /* GET DIAGNOSTICS statement item */
	DiagnosticsConditionItem /* GET DIAGNOSTICS condition item */
	DiagnosticsStatementItemList /* GET DIAGNOSTICS statement item list */
	DiagnosticsConditionItemList /* GET DIAGNOSTICS condition item list */
	MatchAgainstOpt /* MATCH ... AGAINST fulltext options */
	LocalOpt /* Local opt */
	LockClause /* Alter table lock clause */
	NumLiteral /* Numeric literal expression */
	NoWriteToBinLogAliasOpt /* NO_WRITE_TO_BINLOG alias LOCAL or empty */
	ObjectTypeOpt /* Grant statement object type */
	OnDuplicateKeyUpdateClauseOpt /* ON DUPLICATE KEY UPDATE value list */
	DuplicateOpt /* [IGNORE|REPLACE] in CREATE TABLE ... SELECT statement or LOAD DATA statement */
	FullOpt /* Full or empty */
	SortDirectionOpt /* ORDER BY clause optional collation specification */
	OrderByClause /* ORDER BY clause */
	WithinGroupOrderBy /* ordered-set aggregate ORDER BY clause */
	OrReplaceOpt /* or replace */
	ByItem /* BY item */
	OrderByClauseOpt /* optional ORDER BY clause */
	ByList /* BY list */
	QuickOpt /* QUICK or empty */
	PartitionDefinition /* Partition definition */
	PartitionDefinitionList /* Partition definition list */
	PartitionDefinitionListOpt /* Partition definition list option */
	PartitionOpt /* Partition option */
	PartitionByClause /* Partition option with PARTITION BY */
	PartitionKeywordOpt /* optional PARTITION keyword */
	PartitionNameList /* Partition name list */
	PartitionNameListOpt /* table partition names list optional */
	PartitionNumOpt /* PARTITION NUM option */
	PartDefValuesOpt /* VALUES {LESS THAN {(expr | value_list) | MAXVALUE} | IN {value_list} */
	PartDefOptionsOpt /* PartDefOptionList option */
	PartDefOptionList /* PartDefOption list */
	PartDefOption /* COMMENT [=] xxx | TABLESPACE [=] tablespace_name | ENGINE [=] xxx */
	PasswordExpire /* Single password option for create user statement */
	PasswordValue /* Password option */
	PasswordOrLockOption /* Single password or lock option for create user statement */
	PasswordOrLockOptionList /* Password or lock options for create user statement */
	PasswordOrLockOptionListOpt /* Optional password or lock options for create user statement */
	ColumnPositionOpt /* Column position [First|After ColumnName] */
	PrepareSQL /* Prepare statement sql string */
	PriorityOpt /* Statement priority option */
	PrivElem /* Privilege element */
	PrivElemList /* Privilege element list */
	PrivLevel /* Privilege scope */
	PrivType /* Privilege type */
	ReferDef /* Reference definition */
	ReferentialActionsOpt /* optional ON DELETE / ON UPDATE clauses */
	OnDeleteOpt /* optional ON DELETE clause */
	OnUpdateOpt /* optional ON UPDATE clause */
	GroupConcatSeparatorOpt /* optional GROUP_CONCAT SEPARATOR */
	ReferentialAction /* reference option */
	RequireList /* require list */
	RequireListElement /* require list element */
	Rolename /* Rolename */
	RolenameList /* RolenameList */
	RoleSpec /* Rolename and auth option */
	RoleSpecList /* Rolename and auth option list */
	RoleNameString /* role name string */
	RowFormat /* Row format option */
	RowValue /* Row value */
	GroupByWithOpt /* optional WITH ROLLUP/CUBE */
	SelectLockOpt /* FOR UPDATE or LOCK IN SHARE MODE, */
	SelectLockClause /* non-empty locking clause */
	LockedTableListOpt /* SELECT ... OF tbl_name list */
	SelectLockWaitOpt /* SELECT ... NOWAIT / SKIP LOCKED */
	SelectOption /* one SELECT switch */
	SelectOptionListOpt /* SELECT options, at most one cache switch */
	SelectOptionListNoCacheOpt /* reorderable/repeatable SELECT switches */
	SelectStmtFieldList /* SELECT statement field list */
	SelectLimitOpt /* SELECT statement optional LIMIT clause */
	SelectStmtOptions /* Select statement options */
	SelectStmtBasic /* SELECT statement from constant value */
	SelectStmtWithoutFrom /* optional clauses without a FROM table */
	SelectStmtFromDualTable /* SELECT statement from dual table */
	SelectStmtFromTable /* SELECT statement from table */
	GroupByClauseOpt /* SELECT statement optional GROUP BY clause */
	ProcedureAnalyseClause /* MariaDB PROCEDURE ANALYSE clause */
	SetRoleOption /* Set role options */
	SetDefaultRoleOption /* Set default role options */
	ShowTargetFilterable /* Show target that can be filtered by WHERE or LIKE */
	ShowDatabaseNameOpt /* Show tables/columns statement database name option */
	ShowTableTarget /* Show table alias option */
	ShowLikeOrWhereOpt /* Show like or where clause option */
	ShowProfileArgsOpt /* Show profile args option */
	ShowProfileTypesOpt /* Show profile types option */
	ShowProfileType /* Show profile type */
	ShowProfileTypes /* Show profile types */
	StartingOpt /* Starting by */
	StatsPersistentVal /* stats_persistent value */
	StringName /* string literal or identifier */
	StringList /* string list */
	SubPartitionOpt /* SubPartition option */
	SubPartitionNumOpt /* SubPartition NUM option */
	Symbol /* Constraint Symbol */
	TableAsName /* table alias name */
	TableAsNameOpt /* table alias name optional */
	TableElement /* table definition element */
	TableElementList /* table definition element list */
	CreateTableDefinition /* parenthesized table definition */
	TableFactor /* table factor */
	TableLock /* Table name and lock type */
	TableLockList /* Table lock list */
	TableName /* Table name */
	RoutineName /* Stored routine name */
	TableNameList /* Table name list */
	TableNameListOpt /* Table name list opt */
	TableOption /* create table option */
	TableOptionList /* create table option list */
	TableRef /* table reference */
	TableRefs /* table references */
	TableToTable /* rename table to table */
	TableToTableList /* rename table to table by list */
	TransactionChar /* Transaction characteristic */
	TransactionChars /* Transaction characteristic list */
	TrimDirection /* Trim string direction */
	SetOpr /* Set operator: UNION/EXCEPT/INTERSECT */
	SetOprClause /* Set operation select clause */
	SetOprClauseList /* Set operation select clause list */
	SetOprQuantifierOpt /* Set operator option(empty/ALL/DISTINCT) */
	SetOprLimit /* LIMIT clause of a set operation (non-empty) */
	Username /* Username */
	UsernameList /* UsernameList */
	UserSpec /* Username and auth option */
	UserSpecList /* Username and auth option list */
	UsingRolesOpt /* UsingRolesOpt is the role option for SHOW GRANT */
	RowValueElementList /* values */
	ValuesList /* values list */
	RowValueContents /* values optional */
	ValuesRow /* values table row constructor */
	ValuesRowList /* values table row constructor list */
	ValuesStmtKeyword /* VALUES starting a table value constructor */
	ValuesSetOprOperand /* VALUES-enabled set operation operand */
	ValuesSetOprList /* unfinalized set operation containing VALUES */
	ValuesSetOprGroup /* parenthesized set operation containing VALUES */
	SequenceOption /* sequence option */
	SequenceOptionListOpt /* sequence option list optional */
	TablespaceOption /* tablespace option */
	TablespaceOptionListOpt /* tablespace option list */
	UndoOpt /* optional UNDO keyword */
	ServerOption /* foreign server option */
	ServerOptionList /* foreign server option list */
	ServerOptionListOpt /* optional foreign server option list */
	ResourceGroupType /* resource group type SYSTEM or USER */
	VCPUListOpt /* optional VCPU list */
	VCPUList /* VCPU list */
	ResourceGroupVCPU /* resource group VCPU spec */
	ThreadPriorityOpt /* optional THREAD_PRIORITY */
	ResourceGroupStateOpt /* optional ENABLE/DISABLE */
	ForceOpt /* optional FORCE keyword */
	ExchangePartitionValidationOpt /* optional WITHOUT VALIDATION */
	LogfileGroupOption /* logfile group option */
	LogfileGroupOptionListOpt /* logfile group option list */
	TableMaintenanceOption /* table maintenance option */
	TableMaintenanceOptionListOpt /* table maintenance option list */
	UDFReturnType /* user defined function return type */
	ReturningClauseOpt /* optional RETURNING field list */
	XAIdent /* XA transaction identifier */
	XAStartExtraOpt /* XA START extra keywords */
	XAEndExtraOpt /* XA END extra keywords */
	XACommitExtraOpt /* XA COMMIT extra keywords */
	WithClause /* common table expression clause */
	WithList /* common table expression list */
	WithClauseItem /* single common table expression */
	ParenthesizedColumnListOpt /* optional common table expression column list */
	WithCycleOpt /* optional MariaDB CYCLE ... RESTRICT clause */
	VariableAssignment /* set variable value */
	VariableAssignmentListOpt /* set variable value list */
	StatementAssignment /* per-statement system variable assignment */
	StatementAssignmentList /* nonempty per-statement assignment list */
	SetAssignmentEq /* = or := in SET assignments */
	ViewAlgorithmOpt /* view algorithm */
	ViewCheckOptionOpt /* view check option */
	DefinerClauseOpt /* view definer */
	ViewName /* view name */
	ViewFieldListOpt /* create view statement field list */
	ViewSQLSecurityOpt /* view sql security */
	WhereClause /* WHERE clause */
	WhereClauseOpt /* optional WHERE clause */
	WhenClause /* When clause */
	WhenClauseList /* When clause list */
	WithReadLockOpt /* With Read Lock opt */
	WithGrantOptionOpt /* With Grant Option opt */
	ElseOpt /* Optional else clause */
	Type /* Types */
	TransactionChainOpt /* Optional AND [NO] CHAIN */
	TransactionReleaseOpt /* Optional [NO] RELEASE */
	TransactionChainReleaseOpt      /* Transaction completion options */

%type <ident>
	ExistingWindowNameOpt           /* Optional existing WINDOW name */
%type <item>
	FromFirstLastOpt /* Optional FROM FIRST/LAST */
	LeadLagDefaultOpt /* Optional LEAD/LAG default */
	LeadLagOffsetAndDefaultOpt /* Optional LEAD/LAG info */
	NullTreatmentOpt /* Optional NULL treatment */
	WindowPartitionClauseOpt /* Optional PARTITION clause */
	WindowOrderByClauseOpt /* Optional ORDER BY clause in WINDOW */
	WindowFrameClauseOpt /* Optional FRAME clause in WINDOW */
	WindowFrameExclusionOpt /* Optional EXCLUDE clause in WINDOW */
	OverClauseOpt /* Optional OVER clause */
	OverClause /* OVER clause */
	WindowClauseOpt /* optional WINDOW clause */
	WindowDefinitionList /* WINDOW definition list */
	WindowDefinition /* WINDOW definition */
	WindowFrameUnits /* WINDOW frame units */
	WindowFrameBetween /* WINDOW frame between */
	WindowFrameBound /* WINDOW frame bound */
	WindowFrameExtent /* WINDOW frame extent */
	WindowFrameStart /* WINDOW frame start */
	WindowFuncCall                  /* WINDOW function call */
%type <ident>
	WindowName                      /* WINDOW name */
%type <item>
	WindowNameOrSpec /* WINDOW name or spec */
	WindowSpec /* WINDOW spec */
	WindowSpecDetails /* WINDOW spec details */
	BetweenOrNotOp /* Between predicate */
	IsOrNotOp /* Is predicate */
	InOrNotOp /* In predicate */
	LikeOrNotOp /* Like predicate */
	RegexpOrNotOp /* Regexp predicate */
	NumericType /* Numeric types */
	IntegerType /* Integer Types types */
	BooleanType /* Boolean Types types */
	FixedPointType /* Exact value types */
	FloatingPointType /* Approximate value types */
	BitValueType /* bit value types */
	StringType /* String types */
	BlobType /* Blob types */
	TextType /* Text types */
	DateAndTimeType /* Date and Time types */
	SpatialType /* Spatial types */
	FieldLenOpt /* Field length or empty */
	YearLenOpt /* YEAR field length, tolerating overflowed literals */
	CastPrecisionOpt /* CAST temporal precision without integer narrowing */
	FieldLen /* Field length */
	NumericTypeOptionListOpt /* Field type definition option list */
	NumericTypeOption /* Field type definition option */
	NumericPrecisionOpt /* Floating-point type option */
	Precision /* Floating-point precision option */
	CharacterTypeModifiersOpt /* Optional BINARY */
	BinaryModifierOpt /* Optional BINARY mode */
	TypeCharsetClauseOpt /* Optional Character setting */
	CollationClauseOpt /* Optional Collate setting */
	IgnoreLinesOpt /* Ignore num(int) lines */
	NUM /* A number */
	LengthNum /* Field length num(uint64) */
	TableOptimizerHint /* Table level optimizer hint */
	TableOptimizerHintsOpt /* Table level optimizer hints */
	TableOptimizerHintList /* Table level optimizer hint list */
	FuncParams /* routine parameter list with parentheses */
	FuncParamList /* routine parameter list */
	FuncParam /* single routine parameter */
	RoutineCharacteristicListOpt /* stored routine characteristic list */
	RoutineCharacteristic /* stored routine characteristic */
	TriggerTime /* trigger action time */
	TriggerEvent /* trigger event */
	TriggerUpdateColumnsOpt /* optional trigger UPDATE OF columns */
	TriggerOrderOpt /* optional trigger FOLLOWS/PRECEDES */
	EventSchedule /* event ON SCHEDULE clause */
	EventStartsOpt /* optional event STARTS clause */
	EventEndsOpt /* optional event ENDS clause */
	EventStatusOpt /* optional event status clause */
	EventOnCompletionOpt /* optional event ON COMPLETION clause */
	EventCommentOpt /* optional event COMMENT clause */
	AlterEventClause /* single ALTER EVENT clause */
	AlterEventClausesOpt /* ALTER EVENT clause list */
	EventDoOpt /* optional ALTER EVENT DO body */
	SpStmtListOpt /* optional stored program statement list */
	SpStmtList /* stored program statement list */
	SpLabelPrefixOpt /* optional stored program label prefix */
	SpLabelSuffixOpt /* optional stored program label suffix */
	SpLabelName /* stored program label name */
	SpAtomicOpt /* optional NOT ATOMIC */
	SpElseIfClauseListOpt /* ELSEIF clause list */
	SpElseOpt /* optional ELSE clause */
	SpWhenClauseList /* CASE WHEN clause list */
	SpWhenClause /* single CASE WHEN clause */
	SpCaseElseOpt /* optional CASE ELSE clause */
	SpVarNameList /* DECLARE variable name list */
	SpVarName /* DECLARE variable name */
	SpRowType /* MariaDB ROW local-variable type */
	SpRowFieldList /* MariaDB ROW type fields */
	SpRowField /* MariaDB ROW type field */
	SpDeclareDefaultOpt /* optional DECLARE DEFAULT clause */
	SpHandlerAction /* handler action keyword */
	SpConditionValue /* handler/signal condition value */
	SpConditionValueList /* handler condition value list */
	SpConditionValueOpt /* optional handler/signal condition value */
	SpNameList /* SELECT INTO variable targets */
	SpName /* stored-program or user variable target */
	SpLocalName /* local variable or ROW field target */
	SpLocalNameList /* FETCH local variable targets */
	WeightStringAsOpt /* optional WEIGHT_STRING AS clause */
	WeightStringLevelOpt /* optional WEIGHT_STRING LEVEL clause */
	WeightStringLevelList /* WEIGHT_STRING LEVEL list */
	WeightStringLevelItem /* one WEIGHT_STRING LEVEL item */
	WeightStringLevelFlagsOpt /* WEIGHT_STRING LEVEL flags */
	WeightStringLength /* positive WEIGHT_STRING result length */
	UnsignedInteger /* decimal or numeric hexadecimal integer */
	HexInteger /* numeric 0x hexadecimal integer */
	SelectIntoOpt /* optional SELECT INTO clause */
	SelectIntoClause /* non-empty SELECT INTO clause */
	SelectIntoOutfileOptions /* SELECT INTO OUTFILE options */
	FileCharsetClauseOpt /* optional CHARACTER SET clause */
	SpSignalInfoItemListOpt /* optional SIGNAL/RESIGNAL SET clause */
	SpSignalInfoItemList /* SIGNAL/RESIGNAL SET item list */
	SpSignalInfoItem                /* single SIGNAL/RESIGNAL SET item */

%type <ident>
	AsOpt /* AS or EmptyString */
	WindowFuncAliasName /* window function keyword usable as a field alias */
	KeyOrIndex /* {KEY|INDEX} */
	ColumnKeywordOpt /* Column keyword or empty */
	PrimaryOpt /* Optional primary keyword */
	CurrentTimeKeyword /* CURRENT_TIMESTAMP/LOCALTIME/LOCALTIMESTAMP */
	CurrentTimeFunctionName /* CURRENT_TIMESTAMP/LOCALTIME/LOCALTIMESTAMP/NOW */
	DefaultOpt /* optional DEFAULT keyword */
	DatabaseKeyword /* DATABASE or SCHEMA */
	ExplainKeyword /* EXPLAIN or DESCRIBE or DESC */
	RegexpKeyword /* REGEXP or RLIKE */
	IntoOpt /* INTO or EmptyString */
	ValuesKeyword /* Value or Values */
	Varchar /* VARCHAR */
	TimeUnit /* Time unit for 'DATE_ADD', 'DATE_SUB', 'ADDDATE', 'SUBDATE', 'EXTRACT' */
	TimestampUnit /* Time unit for 'TIMESTAMPADD' and 'TIMESTAMPDIFF' */
	DeallocateKeyword /* Deallocate or drop */
	OuterOpt /* optional OUTER clause */
	InnerJoinOperator /* Cross join option */
	TableKeyword /* {TABLE|TABLES} */
	IsolationLevel /* Isolation level */
	ShowIndexKeyword /* Show index/indexs/key keyword */
	DistinctKeyword /* DISTINCT/DISTINCTROW keyword */
	FromOrIn /* From or In */
	TableOpt /* Optional table keyword */
	IntegerKeywordOpt /* Optional Integer keyword */
	CharsetOrCharacterSet /* charset or character set */
	LockType /* Table locks type */
	LogAnd /* logical AND operator */
	LogOr /* logical OR operator */
	LinearOpt /* linear or empty */
	FieldsOrColumns /* Fields or columns */
	GetFormatSelector /* {DATE|DATETIME|TIME|TIMESTAMP} */
	IsJSONTypeOpt /* optional IS JSON type constraint */
	IsJSONUniqueKeysOpt /* optional IS JSON unique keys constraint */
	DiagnosticsConditionItemName /* GET DIAGNOSTICS condition item name */
	LoadIndexName /* identifier or PRIMARY index name */
	LoadXMLPriorityOpt /* LOW_PRIORITY|CONCURRENT or empty */
	ReplicaThread /* IO_THREAD|SQL_THREAD */
	ReplicationStringOptionName /* string-valued replication options */
	ReplicationStringDefaultOptionName /* MariaDB path options supporting DEFAULT */
	ReplicationTLSCipherSuitesOptionName /* MASTER/SOURCE_TLS_CIPHERSUITES */
	ReplicationNumericOptionName /* numeric-valued replication options */
	ReplicationNumericDefaultOptionName /* MariaDB retry options supporting DEFAULT */
	ReplicationBooleanOptionName /* numeric boolean replication options */
	ReplicationMariaBooleanDefaultOptionName /* MariaDB TLS booleans supporting DEFAULT */
	ReplicationMariaBooleanOptionName /* MariaDB demotion boolean options */
	ReplicationStrictBinaryOptionName /* GTID_ONLY|SOURCE_CONNECTION_AUTO_FAILOVER */
	ReplicationIDListOptionName /* IGNORE_SERVER_IDS|DO_DOMAIN_IDS|IGNORE_DOMAIN_IDS */
	ReplicationLogFileOptionName    /* MASTER/SOURCE/RELAY_LOG_FILE */

%type <ident>
	ExplainFormat /* EXPLAIN FORMAT= option value */
	Identifier /* Identifier or unreserved keyword */
	NotKeywordToken /* Tokens not mysql keyword but treated specially */
	UnReservedKeyword /* MySQL unreserved keywords */
	FunctionNameConflict /* Built-in function call names which are conflict with keywords */
	FunctionNameWithOptionalParens /* Function with optional braces, all of them are reserved keywords. */
	FunctionNameDatetimePrecision /* Function with optional datetime precision, all of them are reserved keywords. */
	FunctionNameDateArith /* Date arith function call names (date_add or date_sub) */
	FunctionNameDateArithMultiForms /* Date arith function call names (adddate or subdate) */
	FunctionNameIdentifier /* Built-in function token usable as a table name */
	SpatialFunctionName /* spatial type keywords used as function names */
	ServerOptionName                /* foreign server option name */

%left      empty
%left      into
%left      with
/* KILL consumes its scope before parsing an expression-valued ID. */
%left      connection query
/* Prefer IS JSON constraints over implicit select aliases. */
%left      value arrayKwd objectKwd scalarKwd without

%left      sqlBufferResult
%left      sqlBigResult
%left      sqlSmallResult
%left      sqlCache sqlNoCache
%left      lowerThanStringLitToken
%left      stringLit
%left      lowerThanSetKeyword
%left      set
%left      lowerThanInsertValues
%left      insertValues
%left      lowerThanCreateTableSelect
%left      createTableSelect
%left      lowerThanCharsetKwd
%left      charsetKwd
%left      lowerThanKey
%left      key

/* Lower than every join/condition token: keep shifting until the last ON is seen. */
%left      conditionlessJoin
%left      join straightJoin inner cross left right full natural
/* A dummy token to force the priority of TableRef production in a join. */
%left      tableRefPriority
%left      lowerThanOn
%left      on using
%right     assignmentEq
%left      pipes or pipesAsOr
%left      xor
%left      andand and
%left      between
%left      memberKwd sounds
%left      lowerThanEq
%left      eq ge le neq neqSynonym nulleq '>' '<' is in regexpKwd rlike
%left      like
%left      '|'
%left      '&'
%left      rsh lsh
%left      '-' '+'
%left      '*' '/' '%' div mod
%left      '^'
%left      '~' neg
%right     not not2
%right     collate
%left      interval

%left      '(' ')'
%left      quick
%left      escape
%left      lowerThanComma
%left      ','
%left      higherThanComma
%left      lowerThanWithin
%left      within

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
	insertKwd TableOptimizerHintsOpt PriorityOpt IgnoreOpt IntoOpt TableName PartitionNameListOpt InsertValues OnDuplicateKeyUpdateClauseOpt ReturningClauseOpt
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
	| returning FieldList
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
	| ValuesKeyword ValuesList InsertRowAliasOpt %prec insertValues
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
	| set ColumnSetValueListOpt InsertRowAliasOpt
		{

		stmt := &ast.InsertStmt{}
		stmt.Assignments = $2.([]*ast.Assignment)
		stmt.RowAlias = $3.(*ast.InsertRowAlias)
		$$ = stmt
		}
	;

ValuesKeyword:
	value
	| values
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
	| defaultKwd
		{
		expr := &ast.DefaultExpr{}
		expr.SetSpan(yyVAL.span)
		$$ = expr
		}
	;

ColumnSetValue:
	ColumnName eq ExprOrDefault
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
	| on duplicate key updateKwd AssignmentList
		{
		$$ = $5
		}
	;

// Insert Statements END
// Replace Statements
// See https://dev.mysql.com/doc/refman/5.7/en/replace.html
ReplaceStmt:
	replaceKwd TableOptimizerHintsOpt PriorityOpt IntoOpt TableName PartitionNameListOpt InsertValues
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
	falseKwd
		{
		$$ = syntaxLiteral(yylex, pkast.LiteralBoolean, "false", yyS[yypt].span)
		}
	| null
		{
		$$ = syntaxLiteral(yylex, pkast.LiteralNull, "null", yyS[yypt].span)
		}
	| trueKwd
		{
		$$ = syntaxLiteral(yylex, pkast.LiteralBoolean, "true", yyS[yypt].span)
		}
	| floatLit
		{
		$$ = numericLiteral(yylex, $1, yyS[yypt].span)
		}
	| decLit
		{
		$$ = numericLiteral(yylex, $1, yyS[yypt].span)
		}
	| intLit
		{
		$$ = numericLiteral(yylex, $1, yyS[yypt].span)
		}
	| StringLiteral %prec lowerThanStringLitToken
		{
		$$ = finalizeStringLiteral(yylex, $1.(*stringLiteralParts))
		}
	| underscoreCS StringLiteral %prec lowerThanStringLitToken
		{
		// See https://dev.mysql.com/doc/refman/5.7/en/charset-literal.html
		_, err := charset.GetDefaultCollation($1)
		if err != nil {
			yyAppendErr(yylex, yyErrorf(yylex, "Get collation error for charset: %s", $1))
			return 1
		}
		$$ = introduceLiteral(yylex, finalizeStringLiteral(yylex, $2.(*stringLiteralParts)), $1, yyS[yypt-1].span, yyVAL.span)
		}
	| underscoreCS hexLit
		{
		_, err := charset.GetDefaultCollation($1)
		if err != nil {
			yyAppendErr(yylex, err)
			return 1
		}
		$$ = introduceLiteral(yylex, binaryLiteral(yylex, pkast.LiteralHex, yyS[yypt].span), $1, yyS[yypt-1].span, yyVAL.span)
		}
	| underscoreCS bitLit
		{
		_, err := charset.GetDefaultCollation($1)
		if err != nil {
			yyAppendErr(yylex, err)
			return 1
		}
		$$ = introduceLiteral(yylex, binaryLiteral(yylex, pkast.LiteralBit, yyS[yypt].span), $1, yyS[yypt-1].span, yyVAL.span)
		}
	| hexLit
		{
		$$ = binaryLiteral(yylex, pkast.LiteralHex, yyS[yypt].span)
		}
	| bitLit
		{
		$$ = binaryLiteral(yylex, pkast.LiteralBit, yyS[yypt].span)
		}
	;

StringLiteral:
	stringLit
		{
		$$ = newStringLiteralParts($1, yyS[yypt].span)
		}
	| StringLiteral stringLit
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
	ColumnName eq ExprOrDefault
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
	updateKwd TableOptimizerHintsOpt PriorityOpt IgnoreOpt TableRef set AssignmentList WhereClauseOpt OrderByClauseOpt LimitClauseOpt ReturningClauseOpt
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
	| updateKwd TableOptimizerHintsOpt PriorityOpt IgnoreOpt TableRefs set AssignmentList WhereClauseOpt ReturningClauseOpt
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
	deleteKwd TableOptimizerHintsOpt PriorityOpt QuickOpt IgnoreOpt from TableName PartitionNameListOpt IndexHintListOpt WhereClauseOpt OrderByClauseOpt LimitClauseOpt ReturningClauseOpt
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
	| deleteKwd TableOptimizerHintsOpt PriorityOpt QuickOpt IgnoreOpt TableNameList from TableRefs WhereClauseOpt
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
	| deleteKwd TableOptimizerHintsOpt PriorityOpt QuickOpt IgnoreOpt from TableNameList using TableRefs WhereClauseOpt OrderByClauseOpt LimitClauseOpt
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
	jsonTable '(' Expression ',' stringLit columns '(' JSONTableColumnList ')' ')'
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
	Identifier forKwd ordinality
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
	| Identifier Type exists JSONTablePath JSONTableBehaviorsOpt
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
	| nested JSONTableNestedPath columns '(' JSONTableColumnList ')'
		{
		column := $2.(*ast.JSONTableColumn)
		column.Columns = $5.([]*ast.JSONTableColumn)
		column.SetSpan(yyVAL.span)
		$$ = column
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/json-table-functions.html */
JSONTablePath:
	pathKwd stringLit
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
	| stringLit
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
	JSONTableBehavior on emptyKwd
		{
		behavior := $1.(*ast.JSONTableBehavior)
		behavior.On = ast.JSONTableBehaviorOnEmpty
		behavior.SetSpan(yyVAL.span)
		$$ = behavior
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/json-table-functions.html */
JSONTableOnError:
	JSONTableBehavior on errorKwd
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
	null
		{

		behavior := &ast.JSONTableBehavior{}
		behavior.Kind = ast.JSONTableBehaviorNull
		$$ = behavior
		}
	| errorKwd
		{

		behavior := &ast.JSONTableBehavior{}
		behavior.Kind = ast.JSONTableBehaviorError
		$$ = behavior
		}
	| defaultKwd SignedLiteral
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
	| partition '(' PartitionNameList ')'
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
	create OrReplaceOpt TablePersistenceOpt tableKwd IfNotExistsOpt TableName CreateTableBody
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
	| ignore AsOpt CreateTableSelectOpt
		{
		parts := $3.(*createTableParts)
		parts.onDuplicate = ast.OnDuplicateKeyHandlingIgnore
		$$ = parts
		}
	| replaceKwd AsOpt CreateTableSelectOpt
		{
		parts := $3.(*createTableParts)
		parts.onDuplicate = ast.OnDuplicateKeyHandlingReplace
		$$ = parts
		}
	| as CreateTableSelectOpt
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
	| collate CollationName
		{
		$$ = $2.(string)
		}
	;

StringList:
	stringLit
		{
		$$ = []*pkast.BaseLiteralExpr{typeLiteral(yylex, pkast.LiteralString, $1, yyS[yypt].span)}
		}
	| StringList ',' stringLit
		{
		$$ = append($1.([]*pkast.BaseLiteralExpr), typeLiteral(yylex, pkast.LiteralString, $3, yyS[yypt].span))
		}
	;

StringName:
	stringLit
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
	use DBName
		{

		stmt := &ast.UseStmt{}
		stmt.Database = syntaxIdent(yylex, $2.(string), yyS[yypt].span)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

PurgeStmt:
	purge BinaryOrMaster logs
		{

		stmt := &ast.PurgeStmt{}
		stmt.Binary = $2.(bool)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

BinaryOrMaster:
	binaryType
		{
		$$ = true
		}
	| master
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
	engine StringName
		{

		option := &ast.TableOption{}
		option.Tp = ast.TableOptionEngine
		option.StrValue = $2.(string)
		$$ = option

		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| engine eq StringName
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
	| DefaultOpt collate EqOpt CollationName
		{

		option := &ast.TableOption{}
		option.Tp = ast.TableOptionCollate
		option.StrValue = $4.(string)
		$$ = option

		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| autoIncrement EqOpt LengthNum
		{

		option := &ast.TableOption{}
		option.Tp = ast.TableOptionAutoIncrement
		option.UintValue = $3.(uint64)
		$$ = option

		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| comment EqOpt stringLit
		{

		option := &ast.TableOption{}
		option.Tp = ast.TableOptionComment
		option.StrValue = $3
		$$ = option

		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| avgRowLength EqOpt LengthNum
		{

		option := &ast.TableOption{}
		option.Tp = ast.TableOptionAvgRowLength
		option.UintValue = $3.(uint64)
		$$ = option

		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| connection EqOpt stringLit
		{

		option := &ast.TableOption{}
		option.Tp = ast.TableOptionConnection
		option.StrValue = $3
		$$ = option

		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| checksum EqOpt LengthNum
		{

		option := &ast.TableOption{}
		option.Tp = ast.TableOptionCheckSum
		option.UintValue = $3.(uint64)
		$$ = option

		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| password EqOpt stringLit
		{

		option := &ast.TableOption{}
		option.Tp = ast.TableOptionPassword
		option.StrValue = $3
		$$ = option

		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| compression EqOpt stringLit
		{

		option := &ast.TableOption{}
		option.Tp = ast.TableOptionCompression
		option.StrValue = $3
		$$ = option

		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| keyBlockSize EqOpt LengthNum
		{

		option := &ast.TableOption{}
		option.Tp = ast.TableOptionKeyBlockSize
		option.UintValue = $3.(uint64)
		$$ = option

		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| maxRows EqOpt LengthNum
		{

		option := &ast.TableOption{}
		option.Tp = ast.TableOptionMaxRows
		option.UintValue = $3.(uint64)
		$$ = option

		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| minRows EqOpt LengthNum
		{

		option := &ast.TableOption{}
		option.Tp = ast.TableOptionMinRows
		option.UintValue = $3.(uint64)
		$$ = option

		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| delayKeyWrite EqOpt LengthNum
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
	| statsPersistent EqOpt StatsPersistentVal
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
	| shardRowIDBits EqOpt LengthNum
		{

		option := &ast.TableOption{}
		option.Tp = ast.TableOptionShardRowID
		option.UintValue = $3.(uint64)
		$$ = option

		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| packKeys EqOpt StatsPersistentVal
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
	defaultKwd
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
	| TableOptionList %prec higherThanComma
	;

CreateTableOptionList:
	TableOptionList %prec lowerThanComma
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
	| period forKwd Identifier '(' ColumnName ',' ColumnName ')'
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
	| ColumnName serialType ColumnOptionListOpt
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
	| window
		{
		$$ = syntaxName(syntaxIdent(yylex, $1, yyS[yypt].span))
		}
	| rank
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
	| primary
	;

ColumnOption:
	not null
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionNotNull
		$$ = option

		$$.(*ast.ColumnOption).SetSpan(yyVAL.span)
		}
	| null
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionNull
		$$ = option

		$$.(*ast.ColumnOption).SetSpan(yyVAL.span)
		}
	| autoIncrement
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionAutoIncrement
		$$ = option

		$$.(*ast.ColumnOption).SetSpan(yyVAL.span)
		}
	| PrimaryOpt key
		{

		// KEY is normally a synonym for INDEX. The key attribute PRIMARY KEY
		// can also be specified as just KEY when given in a column definition.
		// See http://dev.mysql.com/doc/refman/5.7/en/create-table.html
		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionPrimaryKey
		$$ = option

		$$.(*ast.ColumnOption).SetSpan(yyVAL.span)
		}
	| unique %prec lowerThanKey
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionUniqKey
		$$ = option

		$$.(*ast.ColumnOption).SetSpan(yyVAL.span)
		}
	| unique key
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionUniqKey
		$$ = option

		$$.(*ast.ColumnOption).SetSpan(yyVAL.span)
		}
	| defaultKwd DefaultValueExpr
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionDefaultValue
		option.Expr = $2
		$$ = option

		$$.(*ast.ColumnOption).SetSpan(yyVAL.span)
		}
	| on updateKwd CurrentTimeFunction
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionOnUpdate
		option.Expr = $3
		$$ = option

		$$.(*ast.ColumnOption).SetSpan(yyVAL.span)
		}
	| comment stringLit
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionComment
		option.Expr = stringLiteral(yylex, $2, yyS[yypt].span)
		$$ = option

		$$.(*ast.ColumnOption).SetSpan(yyVAL.span)
		}
	| check '(' Expression ')'
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionCheck
		option.Expr = $3
		$$ = option

		$$.(*ast.ColumnOption).SetSpan(yyVAL.span)
		}
	| GeneratedAlwaysOpt as '(' Expression ')' GeneratedColumnStorageOpt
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
	| collate CollationName
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionCollate
		option.StrValue = $2.(string)
		$$ = option

		$$.(*ast.ColumnOption).SetSpan(yyVAL.span)
		}
	| visible
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionVisible
		$$ = option

		$$.(*ast.ColumnOption).SetSpan(yyVAL.span)
		}
	| invisible
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionInvisible
		$$ = option

		$$.(*ast.ColumnOption).SetSpan(yyVAL.span)
		}
	| srid LengthNum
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
	| generated always
	;

/* EMPTY */
GeneratedColumnStorageOpt:
	/* EMPTY */
		{
		$$ = false
		}
	| virtual
		{
		$$ = false
		}
	| stored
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
	primary key IndexNameOpt IndexTypeOpt '(' IndexColNameList ')' IndexOptionListOpt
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
	| fulltext KeyOrIndexOpt IndexNameOpt '(' IndexColNameList ')' IndexOptionListOpt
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
	| spatial KeyOrIndexOpt IndexNameOpt '(' IndexColNameList ')' IndexOptionListOpt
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
	| unique KeyOrIndexOpt IndexNameOpt IndexTypeOpt '(' IndexKeyPartList ')' IndexOptionListOpt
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
	| foreign key IndexNameOpt '(' IndexColNameList ')' ReferDef
		{

		constraint := &ast.Constraint{}
		constraint.Tp = ast.ConstraintForeignKey
		constraint.BaseConstraint.Keys = $5.([]pkast.IndexKeyPartNode)
		constraint.BaseConstraint.Refer = $7.(*ast.ReferenceDef)
		constraint.IndexName = $3.(lex.Ident)
		$$ = constraint
		}
	| check '(' Expression ')'
		{

		$3.SetSpan(yyS[yypt-1].span)
		constraint := &ast.Constraint{}
		constraint.Tp = ast.ConstraintCheck
		constraint.BaseConstraint.Expr = $3.(ast.ExprNode)
		$$ = constraint
		}
	;

ReferDef:
	references TableName '(' IndexColNameList ')' ReferentialActionsOpt
		{
		referenceDef := $6.(*ast.ReferenceDef)
		referenceDef.Table = $2.(*ast.TableName)
		referenceDef.Columns = $4.([]pkast.IndexKeyPartNode)
		referenceDef.SetSpan(yyVAL.span)
		$$ = referenceDef
		}
	;

ReferentialActionsOpt:
	%prec lowerThanOn
		{

		referenceDef := &ast.ReferenceDef{}
		referenceDef.OnDelete = &ast.OnDeleteOpt{}
		referenceDef.OnUpdate = &ast.OnUpdateOpt{}
		$$ = referenceDef
		}
	| on deleteKwd ReferentialAction OnUpdateOpt
		{

		onDelete := &ast.OnDeleteOpt{}
		onDelete.ReferOpt = $3.(ast.ReferOptionType)

		onDelete.SetSpan(loc.Cover(yyS[yypt-3].span, yyS[yypt-1].span))
		referenceDef := &ast.ReferenceDef{}
		referenceDef.OnDelete = onDelete
		referenceDef.OnUpdate = $4.(*ast.OnUpdateOpt)
		$$ = referenceDef
		}
	| on updateKwd ReferentialAction OnDeleteOpt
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
	%prec lowerThanOn
		{
		$$ = &ast.OnDeleteOpt{}
		}
	| on deleteKwd ReferentialAction
		{

		onDelete := &ast.OnDeleteOpt{}
		onDelete.ReferOpt = $3.(ast.ReferOptionType)

		onDelete.SetSpan(yyVAL.span)
		$$ = onDelete
		}
	;

OnUpdateOpt:
	%prec lowerThanOn
		{
		$$ = &ast.OnUpdateOpt{}
		}
	| on updateKwd ReferentialAction
		{

		onUpdate := &ast.OnUpdateOpt{}
		onUpdate.ReferOpt = $3.(ast.ReferOptionType)

		onUpdate.SetSpan(yyVAL.span)
		$$ = onUpdate
		}
	;

ReferentialAction:
	restrict
		{
		$$ = ast.ReferOptionRestrict
		}
	| cascade
		{
		$$ = ast.ReferOptionCascade
		}
	| set null
		{
		$$ = ast.ReferOptionSetNull
		}
	| no action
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
	| cast '(' Expression as CastType ')'
		{

		expr := &ast.FuncCastExpr{}
		expr.Expr = $3
		expr.Type = syntaxTypeNode(yylex, $5.(*ast.TypeName), yyS[yypt-1].span)
		expr.FunctionType = ast.CastFunction
		$$ = expr
		}
	| builtinCast '(' Expression as CastType ')'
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
	currentTs
	| localTime
	| localTs
	| builtinNow
	;

CurrentTimeKeyword:
	currentTs
	| localTime
	| localTs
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
	intLit
		{
		$$ = numericLiteral(yylex, $1, yyS[yypt].span)
		}
	| floatLit
		{
		$$ = numericLiteral(yylex, $1, yyS[yypt].span)
		}
	| decLit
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
	| with check option
		{
		$$ = model.CheckOptionCascaded
		}
	| with cascaded check option
		{
		$$ = model.CheckOptionCascaded
		}
	| with local check option
		{
		$$ = model.CheckOptionLocal
		}
	;

// Table alterations
// ALTER TABLE statement
// See https://dev.mysql.com/doc/refman/5.7/en/alter-table.html
AlterTableStmt:
	alter IgnoreOpt tableKwd TableName AlterTableSpecList
		{

		stmt := &ast.AlterTableStmt{}
		stmt.Table = $4.(*ast.TableName)
		stmt.Specs = $5.([]*ast.AlterTableSpec)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| alter IgnoreOpt tableKwd TableName analyze partition PartitionNameList BucketsOpt
		{

		stmt := &ast.AnalyzeTableStmt{}
		stmt.TableNames = []*ast.TableName{$4.(*ast.TableName)}
		stmt.PartitionNames = $7.([]lex.Ident)
		stmt.MaxNumBuckets = $8.(uint64)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| alter IgnoreOpt tableKwd TableName analyze partition PartitionNameList index IndexNameListOpt BucketsOpt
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
	| with NUM buckets
		{
		$$ = getUint64FromNUM($2)
		}
	;

ExchangePartitionValidationOpt:
	/* EMPTY */
		{
		$$ = false
		}
	| without validation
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
	| convert to CharsetOrCharacterSet defaultKwd CollationClauseOpt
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
	| convert to CharsetOrCharacterSet CharsetName CollationClauseOpt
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
	| add ColumnKeywordOpt ColumnDef ColumnPositionOpt
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableAddColumns
		spec.NewColumns = []*ast.ColumnDef{$3.(*ast.ColumnDef)}
		spec.Position = $4.(*ast.ColumnPosition)
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| add ColumnKeywordOpt '(' ColumnDefList ')'
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableAddColumns
		spec.NewColumns = $4.([]*ast.ColumnDef)
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| add Constraint
		{

		constraint := $2.(*ast.Constraint)
		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableAddConstraint
		spec.Constraint = constraint
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| add partition PartitionDefinitionListOpt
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
	| add partition partitions NUM
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableAddPartitions
		spec.Num = getUint64FromNUM($4)
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| coalesce partition NUM
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableCoalescePartitions
		spec.Num = getUint64FromNUM($3)
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| drop ColumnKeywordOpt ColumnName RestrictOrCascadeOpt
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableDropColumn
		spec.OldColumnName = namePointer($3.(ast.QualifiedName))
		spec.ReferOpt = $4.(ast.ReferOptionType)
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| drop primary key
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableDropPrimaryKey
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| drop partition Identifier
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableDropPartition
		spec.Name = syntaxIdent(yylex, $3, yyS[yypt].span)
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| truncate partition Identifier
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableTruncatePartition
		spec.Name = syntaxIdent(yylex, $3, yyS[yypt].span)
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| exchange partition Identifier with tableKwd TableName ExchangePartitionValidationOpt
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableExchangePartition
		spec.Name = syntaxIdent(yylex, $3, yyS[yypt-4].span)
		spec.NewTable = $6.(*ast.TableName)
		spec.WithoutValidation = $7.(bool)
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| reorganize partition PartitionNameList into '(' PartitionDefinitionList ')'
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableReorganizePartition
		spec.PartitionNames = $3.([]lex.Ident)
		spec.PartDefinitions = $6.([]*ast.PartitionDefinition)
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| reorganize partition all into '(' PartitionDefinitionList ')'
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableReorganizePartition
		spec.PartDefinitions = $6.([]*ast.PartitionDefinition)
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| remove partitioning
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
	| discard tablespace
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableDiscardTablespace
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| import_ tablespace
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableImportTablespace
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| drop KeyOrIndex Identifier
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableDropIndex
		spec.Name = syntaxIdent(yylex, $3, yyS[yypt].span)
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| drop foreign key IfExistsOpt Symbol
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableDropForeignKey
		spec.Name = syntaxIdent(yylex, $5.(string), yyS[yypt].span)
		spec.IfExists = $4.(bool)
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| disable keys
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableDisableKeys
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| enable keys
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableEnableKeys
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| modify ColumnKeywordOpt ColumnDef ColumnPositionOpt
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableModifyColumn
		spec.NewColumns = []*ast.ColumnDef{$3.(*ast.ColumnDef)}
		spec.Position = $4.(*ast.ColumnPosition)
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| change ColumnKeywordOpt ColumnName ColumnDef ColumnPositionOpt
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableChangeColumn
		spec.OldColumnName = namePointer($3.(ast.QualifiedName))
		spec.NewColumns = []*ast.ColumnDef{$4.(*ast.ColumnDef)}
		spec.Position = $5.(*ast.ColumnPosition)
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| alter ColumnKeywordOpt ColumnName set defaultKwd SignedLiteral
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableAlterColumn
		spec.OldColumnName = namePointer($3.(ast.QualifiedName))
		spec.Default = $6
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| alter ColumnKeywordOpt ColumnName drop defaultKwd
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableAlterColumn
		spec.OldColumnName = namePointer($3.(ast.QualifiedName))
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| rename to TableName
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableRenameTable
		spec.NewTable = $3.(*ast.TableName)
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| rename TableName
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableRenameTable
		spec.NewTable = $2.(*ast.TableName)
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| rename as TableName
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableRenameTable
		spec.NewTable = $3.(*ast.TableName)
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| rename KeyOrIndex Identifier to Identifier
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableRenameIndex
		spec.FromKey = syntaxIdent(yylex, $3, yyS[yypt-2].span)
		spec.ToKey = syntaxIdent(yylex, $5, yyS[yypt].span)
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| rename column ColumnName to ColumnName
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
	| algorithm EqOpt AlterAlgorithm
		{

		// Parse it and ignore it. Just for compatibility.
		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableAlgorithm
		spec.Algorithm = $3.(ast.AlterAlgorithm)
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	| force
		{

		// Parse it and ignore it. Just for compatibility.
		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableForce
		$$ = spec

		$$.(*ast.AlterTableSpec).SetSpan(yyVAL.span)
		}
	;

AlterAlgorithm:
	defaultKwd
		{
		$$ = ast.AlterAlgorithmDefault
		}
	| copyKwd
		{
		$$ = ast.AlterAlgorithmCopy
		}
	| inplace
		{
		$$ = ast.AlterAlgorithmInplace
		}
	| instant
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
	lock eq none
		{
		$$ = ast.LockTypeNone
		}
	| lock eq defaultKwd
		{
		$$ = ast.LockTypeDefault
		}
	| lock eq shared
		{
		$$ = ast.LockTypeShared
		}
	| lock eq exclusive
		{
		$$ = ast.LockTypeExclusive
		}
	;

KeyOrIndex:
	key
	| index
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
	| column
	;

ColumnPositionOpt:
		{

		position := &ast.ColumnPosition{}
		position.Tp = ast.ColumnPositionNone
		$$ = position
		}
	| first
		{

		position := &ast.ColumnPosition{}
		position.Tp = ast.ColumnPositionFirst
		$$ = position

		$$.(*ast.ColumnPosition).SetSpan(yyVAL.span)
		}
	| after ColumnName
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
	| constraint
		{
		$$ = nil
		}
	| constraint Symbol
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
	rename tableKwd TableToTableList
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
	TableName to TableName
		{

		tableRename := &ast.TableRename{}
		tableRename.Table = $1.(*ast.TableName)
		tableRename.NewTable = $3.(*ast.TableName)
		$$ = tableRename

		$$.(*ast.TableRename).SetSpan(yyVAL.span)
		}
	;

DatabaseKeyword:
	database
	;

// Object drops
DropTableStmt:
	drop TablePersistenceOpt TableOrTables TableNameList RestrictOrCascadeOpt
		{

		stmt := &ast.DropTableStmt{}
		stmt.Tables = $4.([]*ast.TableName)
		stmt.Temporary = $2.(bool)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| drop TablePersistenceOpt TableOrTables ifKwd exists TableNameList RestrictOrCascadeOpt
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
	drop view TableNameList RestrictOrCascadeOpt
		{

		stmt := &ast.DropTableStmt{}
		stmt.Tables = $3.([]*ast.TableName)
		stmt.IsView = true
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| drop view ifKwd exists TableNameList RestrictOrCascadeOpt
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
	drop function IfExistsOpt TableName
		{

		stmt := &ast.DropFunctionStmt{}
		stmt.IfExists = $3.(bool)
		stmt.Name = $4.(*ast.TableName)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

DropProcedureStmt:
	drop procedure IfExistsOpt TableName
		{

		stmt := &ast.DropProcedureStmt{}
		stmt.IfExists = $3.(bool)
		stmt.Name = $4.(*ast.TableName)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

DropTriggerStmt:
	drop trigger IfExistsOpt TableName
		{

		stmt := &ast.DropTriggerStmt{}
		stmt.IfExists = $3.(bool)
		stmt.Name = $4.(*ast.TableName)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

DropEventStmt:
	drop event IfExistsOpt TableName
		{

		stmt := &ast.DropEventStmt{}
		stmt.IfExists = $3.(bool)
		stmt.Name = $4.(*ast.TableName)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

DropUserStmt:
	drop user UsernameList
		{

		stmt := &ast.DropUserStmt{}
		stmt.IsDropRole = false
		stmt.IfExists = false
		stmt.UserList = $3.([]*auth.UserIdentity)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| drop user ifKwd exists UsernameList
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
	create UniqueOpt index Identifier CreateIndexTypeOpt on TableName '(' IndexKeyPartList ')' IndexOptionListOpt LockClauseOpt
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
	| unique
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
	create OrReplaceOpt ViewAlgorithmOpt DefinerClauseOpt ViewSQLSecurityOpt view ViewName ViewFieldListOpt as ViewSelect ViewCheckOptionOpt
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
	alter ViewAlgorithmOpt DefinerClauseOpt ViewSQLSecurityOpt view ViewName ViewFieldListOpt as ViewSelect ViewCheckOptionOpt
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
	create OrReplaceOpt ViewAlgorithmOpt DefinerClauseOpt ViewSQLSecurityOpt function IfNotExistsOpt RoutineName FuncParams returns row typeSym of TableName RoutineCharacteristicListOpt SpStmtOpt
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
	| create OrReplaceOpt ViewAlgorithmOpt DefinerClauseOpt ViewSQLSecurityOpt function IfNotExistsOpt RoutineName FuncParams returns Type RoutineCharacteristicListOpt SpStmtOpt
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
	| create OrReplaceOpt ViewAlgorithmOpt DefinerClauseOpt ViewSQLSecurityOpt function IfNotExistsOpt TableName returns UDFReturnType soname stringLit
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
	| create aggregate function IfNotExistsOpt TableName returns UDFReturnType soname stringLit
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
	stringType
		{
		$$ = ast.NewTypeName("CHAR")
		}
	| Type
		{
		$$ = $1.(*ast.TypeName)
		}
	;

CreateProcedureStmt:
	create OrReplaceOpt ViewAlgorithmOpt DefinerClauseOpt ViewSQLSecurityOpt procedure IfNotExistsOpt RoutineName FuncParams RoutineCharacteristicListOpt SpStmtOpt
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
	returnKwd Expression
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
	| or replaceKwd
		{
		$$ = true
		}
	;

ViewAlgorithmOpt:
	/* EMPTY */
		{
		$$ = (*model.ViewAlgorithm)(nil)
		}
	| algorithm eq undefined
		{
		v := model.AlgorithmUndefined
		$$ = &v
		}
	| algorithm eq merge
		{
		v := model.AlgorithmMerge
		$$ = &v
		}
	| algorithm eq temptable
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
	| definer eq Username
		{
		$$ = $3
		}
	;

ViewSQLSecurityOpt:
	/* EMPTY */
		{
		$$ = (*model.ViewSecurity)(nil)
		}
	| sql security definer
		{
		v := model.SecurityDefiner
		$$ = &v
		}
	| sql security invoker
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
	/* EMPTY */ begin
		{
		$$ = &ast.BeginStmt{}
		$$.SetSpan(yyVAL.span)
		}
	| begin not atomic SpStmtListOpt end
		{

		stmt := &ast.BeginEndStmt{}
		stmt.NotAtomic = true
		stmt.List = $4.([]ast.StmtNode)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| start transaction
		{
		$$ = &ast.BeginStmt{}
		$$.SetSpan(yyVAL.span)
		}
	| start transaction with consistent snapshot
		{
		$$ = &ast.BeginStmt{}
		$$.SetSpan(yyVAL.span)
		}
	;

CommitStmt:
	commit TransactionWorkOpt TransactionChainReleaseOpt
		{

		stmt := &ast.CommitStmt{}
		stmt.TransactionOptions = $3.(ast.TransactionOptions)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

TransactionWorkOpt:
	/* EMPTY */
	| work
	;

TransactionChainOpt:
	/* EMPTY */
		{
		$$ = nil
		}
	| and chain
		{
		value := true
		$$ = &value
		}
	| and no chain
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
	| release
		{
		value := true
		$$ = &value
		}
	| no release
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
	rollback TransactionWorkOpt TransactionChainReleaseOpt
		{

		stmt := &ast.RollbackStmt{}
		stmt.TransactionOptions = $3.(ast.TransactionOptions)

		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	| rollback TransactionWorkOpt to SavepointOpt identifier
		{

		stmt := &ast.RollbackStmt{}
		stmt.SavepointName = syntaxIdent(yylex, $5, yyS[yypt].span)

		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	;

SavepointOpt:
	/* EMPTY */
	| savepoint
	;

SavepointStmt:
	savepoint identifier
		{

		stmt := &ast.SavepointStmt{}
		stmt.Name = syntaxIdent(yylex, $2, yyS[yypt].span)

		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	;

ReleaseSavepointStmt:
	release savepoint identifier
		{

		stmt := &ast.ReleaseSavepointStmt{}
		stmt.Name = syntaxIdent(yylex, $3, yyS[yypt].span)

		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	;

XAStmt:
	xa start XAIdent XAStartExtraOpt
		{

		stmt := &ast.XAStmt{}
		stmt.Command = "START"
		stmt.XID = $3.(string)
		stmt.Extra = $4.(string)
		$$ = stmt

		$$.(*ast.XAStmt).SetSpan(yyVAL.span)
		}
	| xa begin XAIdent XAStartExtraOpt
		{

		stmt := &ast.XAStmt{}
		stmt.Command = "BEGIN"
		stmt.XID = $3.(string)
		stmt.Extra = $4.(string)
		$$ = stmt

		$$.(*ast.XAStmt).SetSpan(yyVAL.span)
		}
	| xa end XAIdent XAEndExtraOpt
		{

		stmt := &ast.XAStmt{}
		stmt.Command = "END"
		stmt.XID = $3.(string)
		stmt.Extra = $4.(string)
		$$ = stmt

		$$.(*ast.XAStmt).SetSpan(yyVAL.span)
		}
	| xa prepare XAIdent
		{

		stmt := &ast.XAStmt{}
		stmt.Command = "PREPARE"
		stmt.XID = $3.(string)
		$$ = stmt

		$$.(*ast.XAStmt).SetSpan(yyVAL.span)
		}
	| xa commit XAIdent XACommitExtraOpt
		{

		stmt := &ast.XAStmt{}
		stmt.Command = "COMMIT"
		stmt.XID = $3.(string)
		stmt.Extra = $4.(string)
		$$ = stmt

		$$.(*ast.XAStmt).SetSpan(yyVAL.span)
		}
	| xa rollback XAIdent
		{

		stmt := &ast.XAStmt{}
		stmt.Command = "ROLLBACK"
		stmt.XID = $3.(string)
		$$ = stmt

		$$.(*ast.XAStmt).SetSpan(yyVAL.span)
		}
	| xa recover
		{

		stmt := &ast.XAStmt{}
		stmt.Command = "RECOVER"
		$$ = stmt

		$$.(*ast.XAStmt).SetSpan(yyVAL.span)
		}
	;

XAIdent:
	stringLit
		{
		$$ = $1
		}
	;

XAStartExtraOpt:
		{
		/* EMPTY */
		$$ = ""
		}
	| join
		{
		$$ = "JOIN"
		}
	| resume
		{
		$$ = "RESUME"
		}
	;

XAEndExtraOpt:
		{
		/* EMPTY */
		$$ = ""
		}
	| suspend
		{
		$$ = "SUSPEND"
		}
	| suspend forKwd migrate
		{
		$$ = "SUSPEND FOR MIGRATE"
		}
	;

XACommitExtraOpt:
		{
		/* EMPTY */
		$$ = ""
		}
	| one phase
		{
		$$ = "ONE PHASE"
		}
	;

ExplainKeyword:
	explain
	| describe
	| desc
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
	| ExplainKeyword extended ExplainableStmt
		{

		stmt := &ast.ExplainStmt{}
		stmt.Stmt = $3
		stmt.Format = "row"
		stmt.Extended = true
		stmt.Schema = lex.Ident{Span: loc.InvalidSpan()}
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| ExplainKeyword partitions ExplainableStmt
		{

		stmt := &ast.ExplainStmt{}
		stmt.Stmt = $3
		stmt.Format = "row"
		stmt.Partitions = true
		stmt.Schema = lex.Ident{Span: loc.InvalidSpan()}
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| ExplainKeyword forKwd connection NUM
		{

		stmt := &ast.ExplainForStmt{}
		stmt.Format = "row"
		stmt.ConnectionID = getUint64FromNUM($4)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| ExplainKeyword format eq ExplainFormat forKwd connection NUM
		{

		stmt := &ast.ExplainForStmt{}
		stmt.Format = $4
		stmt.ConnectionID = getUint64FromNUM($7)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| ExplainKeyword format eq ExplainFormat ExplainTarget
		{
		stmt := $5.(*ast.ExplainStmt)
		stmt.Format = $4
		$$ = stmt
		stmt.SetSpan(yyVAL.span)
		}
	| ExplainKeyword analyze ExplainTargetNoInto
		{
		stmt := $3.(*ast.ExplainStmt)
		stmt.Format = "row"
		stmt.Analyze = true
		$$ = stmt
		stmt.SetSpan(yyVAL.span)
		}
	| ExplainKeyword analyze format eq ExplainFormat ExplainTargetNoInto
		{
		stmt := $6.(*ast.ExplainStmt)
		stmt.Format = $5
		stmt.Analyze = true
		$$ = stmt
		stmt.SetSpan(yyVAL.span)
		}
	| analyze ExplainableStmt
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
	| analyze format eq ExplainFormat ExplainableStmt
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
	| into SpName ExplainableStmt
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
	| forKwd database Identifier ExplainableStmt
		{

		stmt := &ast.ExplainStmt{}
		stmt.Stmt = $4
		stmt.Schema = syntaxIdent(yylex, $3, yyS[yypt-1].span)
		$$ = stmt
		}
	| into SpName forKwd database Identifier ExplainableStmt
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
	| forKwd database Identifier ExplainableStmt
		{

		stmt := &ast.ExplainStmt{}
		stmt.Stmt = $4
		stmt.Schema = syntaxIdent(yylex, $3, yyS[yypt-1].span)
		$$ = stmt
		}
	;

ExplainFormat:
	stringLit
		{
		$$ = $1
		}
	| jsonType
		{
		$$ = strings.ToLower($1)
		}
	| traditional
		{
		$$ = strings.ToLower($1)
		}
	| tree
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
	intLit
	;

AnalyzeTableStmt:
	analyze NoWriteToBinLogAliasOpt tableKwd TableNameList AnalyzePersistentOpt
		{
		stmt := $5.(*ast.AnalyzeTableStmt)
		stmt.TableNames = $4.([]*ast.TableName)
		stmt.NoWriteToBinLog = $2.(bool)
		$$ = stmt
		$$.SetSpan(yyVAL.span)
		}
	| analyze NoWriteToBinLogAliasOpt tables TableNameList AnalyzePersistentOpt
		{
		stmt := $5.(*ast.AnalyzeTableStmt)
		stmt.TableNames = $4.([]*ast.TableName)
		stmt.NoWriteToBinLog = $2.(bool)
		$$ = stmt
		$$.SetSpan(yyVAL.span)
		}
	| analyze NoWriteToBinLogAliasOpt tableKwd TableName index IndexNameListOpt
		{

		stmt := &ast.AnalyzeTableStmt{}
		stmt.TableNames = []*ast.TableName{$4.(*ast.TableName)}
		stmt.IndexNames = $6.([]lex.Ident)
		stmt.IndexFlag = true
		stmt.NoWriteToBinLog = $2.(bool)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| analyze NoWriteToBinLogAliasOpt tableKwd TableName partition PartitionNameList BucketsOpt
		{

		stmt := &ast.AnalyzeTableStmt{}
		stmt.TableNames = []*ast.TableName{$4.(*ast.TableName)}
		stmt.PartitionNames = $6.([]lex.Ident)
		stmt.MaxNumBuckets = $7.(uint64)
		stmt.NoWriteToBinLog = $2.(bool)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| analyze NoWriteToBinLogAliasOpt tableKwd TableName partition PartitionNameList index IndexNameListOpt BucketsOpt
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
	backup lock TableName
		{

		stmt := &ast.BackupStmt{}
		stmt.Table = $3.(*ast.TableName)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| backup unlock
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
	| persistent forKwd all
		{

		stmt := &ast.AnalyzeTableStmt{}
		stmt.Persistent = true
		stmt.PersistentAll = true
		$$ = stmt
		}
	| persistent forKwd columns AnalyzeColumnList indexes AnalyzeIndexList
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
	all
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
	all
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
	check tableKwd TableNameList TableMaintenanceOptionListOpt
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
	repair LocalOpt tableKwd TableNameList TableMaintenanceOptionListOpt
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
	optimize LocalOpt tableKwd TableNameList
		{

		stmt := &ast.TableMaintenanceStmt{}
		stmt.Tp = ast.TableMaintenanceOptimize
		stmt.Tables = $4.([]*ast.TableName)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

ChecksumTableStmt:
	checksum tableKwd TableNameList TableMaintenanceOptionListOpt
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
	| forKwd upgrade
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
	/* EMPTY */ %prec empty
		{

		modifiers := &ast.OptBinary{}
		modifiers.IsBinary = false
		modifiers.Charset = lex.Ident{}
		$$ = modifiers
		}
	| binaryType TypeCharsetClauseOpt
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
	character set
	| charsetKwd
	;

// Access control
// Grant statement
// See https://dev.mysql.com/doc/refman/5.7/en/grant.html
GrantStmt:
	grant PrivElemList on ObjectTypeOpt PrivLevel to UserSpecList WithGrantOptionOpt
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
	revoke PrivElemList on ObjectTypeOpt PrivLevel from UserSpecList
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
	grant RolenameList to UsernameList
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
	| with grant option
		{
		$$ = true
		}
	| with maxQueriesPerHour NUM
		{
		$$ = false
		}
	| with maxUpdatesPerHour NUM
		{
		$$ = false
		}
	| with maxConnectionsPerHour NUM
		{
		$$ = false
		}
	| with maxUserConnections NUM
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
	all
		{
		$$ = mysql.AllPriv
		}
	| all privileges
		{
		$$ = mysql.AllPriv
		}
	| alter
		{
		$$ = mysql.AlterPriv
		}
	| create
		{
		$$ = mysql.CreatePriv
		}
	| create user
		{
		$$ = mysql.CreateUserPriv
		}
	| trigger
		{
		$$ = mysql.TriggerPriv
		}
	| deleteKwd
		{
		$$ = mysql.DeletePriv
		}
	| drop
		{
		$$ = mysql.DropPriv
		}
	| process
		{
		$$ = mysql.ProcessPriv
		}
	| execute
		{
		$$ = mysql.ExecutePriv
		}
	| index
		{
		$$ = mysql.IndexPriv
		}
	| insertKwd
		{
		$$ = mysql.InsertPriv
		}
	| selectKwd
		{
		$$ = mysql.SelectPriv
		}
	| super
		{
		$$ = mysql.SuperPriv
		}
	| show databases
		{
		$$ = mysql.ShowDBPriv
		}
	| updateKwd
		{
		$$ = mysql.UpdatePriv
		}
	| grant option
		{
		$$ = mysql.GrantPriv
		}
	| references
		{
		$$ = mysql.ReferencesPriv
		}
	| replication slave
		{
		$$ = mysql.PrivilegeType(0)
		}
	| replication client
		{
		$$ = mysql.PrivilegeType(0)
		}
	| usage
		{
		$$ = mysql.PrivilegeType(0)
		}
	| reload
		{
		$$ = mysql.PrivilegeType(0)
		}
	| create temporary tables
		{
		$$ = mysql.PrivilegeType(0)
		}
	| lock tables
		{
		$$ = mysql.PrivilegeType(0)
		}
	| create view
		{
		$$ = mysql.CreateViewPriv
		}
	| show view
		{
		$$ = mysql.ShowViewPriv
		}
	| create role
		{
		$$ = mysql.CreateRolePriv
		}
	| drop role
		{
		$$ = mysql.DropRolePriv
		}
	| create routine
		{
		$$ = mysql.PrivilegeType(0)
		}
	| alter routine
		{
		$$ = mysql.PrivilegeType(0)
		}
	| event
		{
		$$ = mysql.PrivilegeType(0)
		}
	;

ObjectTypeOpt:
	/* EMPTY */
		{
		$$ = ast.ObjectTypeNone
		}
	| tableKwd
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
	revoke RolenameList from UsernameList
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
	load data LocalOpt infile stringLit DuplicateOpt into tableKwd TableName FileCharsetClauseOpt FieldsOpt LinesOpt IgnoreLinesOpt ParenthesizedColumnNameOrUserVariableListOpt LoadDataSetSpecOpt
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
	| ignore NUM lines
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
	| local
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
	fields
	| columns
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
	terminated by stringLit
		{

		fieldItem := &ast.FieldItem{}
		fieldItem.Type = ast.Terminated
		fieldItem.Value = $3
		$$ = fieldItem
		}
	| optionally enclosed by stringLit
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
	| enclosed by stringLit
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
	| escaped by stringLit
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
	| lines StartingOpt LinesTerminatedOpt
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
	| starting by stringLit
		{
		$$ = $3
		}
	;

LinesTerminatedOpt:
	/* EMPTY */
		{
		$$ = "\n"
		}
	| terminated by stringLit
		{
		$$ = $3
		}
	;

LoadDataSetSpecOpt:
	/* EMPTY */
		{
		$$ = nil
		}
	| set LoadDataSetList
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
	ColumnRef eq ExprOrDefault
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
	unlock TableKeyword
		{
		$$ = &ast.UnlockTableStmt{}
		$$.SetSpan(yyVAL.span)
		}
	;

LockTablesStmt:
	lock TableKeyword TableLockList
		{
		$$ = &ast.LockTableStmt{}
		$$.SetSpan(yyVAL.span)
		}
	;

TableKeyword:
	tables
	| tableKwd
	;

TableLock:
	TableName LockType
	;

CreateRoleStmt:
	create role IfNotExistsOpt RoleSpecList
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
	alter user IfExistsOpt UserSpecList
		{

		stmt := &ast.AlterUserStmt{}
		stmt.IfExists = $3.(bool)
		stmt.Specs = $4.([]*ast.UserSpec)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| alter user IfExistsOpt user '(' ')' identified by AuthString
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
	| with ConnectionOptionList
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
	maxQueriesPerHour NUM
		{

		resourceOption := &ast.ResourceOption{}
		resourceOption.Type = ast.MaxQueriesPerHour
		resourceOption.Count = $2.(int64)
		$$ = resourceOption
		}
	| maxUpdatesPerHour NUM
		{

		resourceOption := &ast.ResourceOption{}
		resourceOption.Type = ast.MaxUpdatesPerHour
		resourceOption.Count = $2.(int64)
		$$ = resourceOption
		}
	| maxConnectionsPerHour NUM
		{

		resourceOption := &ast.ResourceOption{}
		resourceOption.Type = ast.MaxConnectionsPerHour
		resourceOption.Count = $2.(int64)
		$$ = resourceOption
		}
	| maxUserConnections NUM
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
	| require none
		{

		tlsOption := &ast.TslOption{}
		tlsOption.Type = ast.TslNone

		$$ = []*ast.TslOption{tlsOption}
		}
	| require ssl
		{

		tlsOption := &ast.TslOption{}
		tlsOption.Type = ast.Ssl

		$$ = []*ast.TslOption{tlsOption}
		}
	| require x509
		{

		tlsOption := &ast.TslOption{}
		tlsOption.Type = ast.X509

		$$ = []*ast.TslOption{tlsOption}
		}
	| require RequireList
		{
		$$ = $2
		}
	;

RequireList:
	RequireListElement
		{
		$$ = []*ast.TslOption{$1.(*ast.TslOption)}
		}
	| RequireListElement and RequireList
		{
		l := $3.([]*ast.TslOption)
		l = append(l, $1.(*ast.TslOption))
		$$ = l
		}
	;

RequireListElement:
	issuer stringLit
		{

		tlsOption := &ast.TslOption{}
		tlsOption.Type = ast.Issuer
		tlsOption.Value = $2
		$$ = tlsOption
		}
	| subject stringLit
		{

		tlsOption := &ast.TslOption{}
		tlsOption.Type = ast.Subject
		tlsOption.Value = $2
		$$ = tlsOption
		}
	| cipher stringLit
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
	account unlock
		{

		passwordOrLockOption := &ast.PasswordOrLockOption{}
		passwordOrLockOption.Type = ast.Unlock
		$$ = passwordOrLockOption
		}
	| account lock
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
	| PasswordExpire interval NUM day
		{

		passwordOrLockOption := &ast.PasswordOrLockOption{}
		passwordOrLockOption.Type = ast.PasswordExpireInterval
		passwordOrLockOption.Count = $3.(int64)
		$$ = passwordOrLockOption
		}
	| PasswordExpire never
		{

		passwordOrLockOption := &ast.PasswordOrLockOption{}
		passwordOrLockOption.Type = ast.PasswordExpireNever
		$$ = passwordOrLockOption
		}
	| PasswordExpire defaultKwd
		{

		passwordOrLockOption := &ast.PasswordOrLockOption{}
		passwordOrLockOption.Type = ast.PasswordExpireDefault
		$$ = passwordOrLockOption
		}
	;

PasswordExpire:
	password expire ClearPasswordExpireOptions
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
	| identified by AuthString
		{

		authOption := &ast.AuthOption{}
		authOption.AuthString = $3.(string)
		authOption.ByAuthString = true
		$$ = authOption
		}
	| identified with StringName
		{

		authOption := &ast.AuthOption{}
		authOption.AuthPlugin = $3.(string)
		$$ = authOption
		}
	| identified with StringName by AuthString
		{

		authOption := &ast.AuthOption{}
		authOption.AuthPlugin = $3.(string)
		authOption.AuthString = $5.(string)
		authOption.ByAuthString = true
		$$ = authOption
		}
	| identified with StringName as HashString
		{

		authOption := &ast.AuthOption{}
		authOption.AuthPlugin = $3.(string)
		authOption.HashString = $5.(string)
		authOption.HashStringPresent = true
		$$ = authOption
		}
	| identified by password HashString
		{

		authOption := &ast.AuthOption{}
		authOption.HashString = $4.(string)
		$$ = authOption
		}
	;

HashString:
	stringLit
		{
		$$ = $1
		}
	;

// Account Management Statements
// https://dev.mysql.com/doc/refman/5.7/en/account-management-sql.html
CreateUserStmt:
	create user IfNotExistsOpt UserSpecList RequireClauseOpt ConnectionOptionsOpt PasswordOrLockOptionListOpt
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
	drop role RolenameList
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
	| drop role ifKwd exists RolenameList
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
	| restrict
		{
		$$ = ast.ReferOptionRestrict
		}
	| cascade
		{
		$$ = ast.ReferOptionCascade
		}
	;

TableOrTables:
	tableKwd
	| tables
	;

BinlogStmt:
	binlog stringLit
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
	create DatabaseKeyword IfNotExistsOpt DBName DatabaseOptionListOpt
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
	alter DatabaseKeyword DBName DatabaseOptionList
		{

		stmt := &ast.AlterDatabaseStmt{}
		stmt.Name = syntaxIdent(yylex, $3.(string), yyS[yypt-1].span)
		stmt.AlterDefaultDatabase = false
		stmt.Options = $4.([]*ast.DatabaseOption)

		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	| alter DatabaseKeyword DatabaseOptionList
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
	drop DatabaseKeyword IfExistsOpt DBName
		{

		stmt := &ast.DropDatabaseStmt{}
		stmt.IfExists = $3.(bool)
		stmt.Name = syntaxIdent(yylex, $4.(string), yyS[yypt].span)

		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	;

DropIndexStmt:
	drop index IfExistsOpt Identifier on TableName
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
	create OrReplaceOpt TablePersistenceOpt sequence IfNotExistsOpt TableName SequenceOptionListOpt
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
	drop sequence IfExistsOpt TableNameList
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
	as IntegerType NumericTypeOptionListOpt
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
	| increment by SequenceSignedInt
		{
		option := makeSequenceOption(ast.SequenceOptionIncrement, $3)
		option.SetSpan(yyVAL.span)
		$$ = option
		}
	| increment EqOpt SequenceSignedInt
		{
		option := makeSequenceOption(ast.SequenceOptionIncrement, $3)
		option.SetSpan(yyVAL.span)
		$$ = option
		}
	| minvalue EqOpt SequenceBoundValue
		{
		option := makeSequenceOption(ast.SequenceOptionMinValue, $3)
		option.SetSpan(yyVAL.span)
		$$ = option
		}
	| no minvalue
		{

		option := &ast.SequenceOption{}
		option.Tp = ast.SequenceOptionNoMinValue
		$$ = option

		$$.(*ast.SequenceOption).SetSpan(yyVAL.span)
		}
	| nominvalue
		{

		option := &ast.SequenceOption{}
		option.Tp = ast.SequenceOptionNoMinValue
		$$ = option

		$$.(*ast.SequenceOption).SetSpan(yyVAL.span)
		}
	| maxValue EqOpt SequenceBoundValue
		{
		option := makeSequenceOption(ast.SequenceOptionMaxValue, $3)
		option.SetSpan(yyVAL.span)
		$$ = option
		}
	| no maxValue
		{

		option := &ast.SequenceOption{}
		option.Tp = ast.SequenceOptionNoMaxValue
		$$ = option

		$$.(*ast.SequenceOption).SetSpan(yyVAL.span)
		}
	| nomaxvalue
		{

		option := &ast.SequenceOption{}
		option.Tp = ast.SequenceOptionNoMaxValue
		$$ = option

		$$.(*ast.SequenceOption).SetSpan(yyVAL.span)
		}
	| start with SequenceStartValue
		{
		option := makeSequenceOption(ast.SequenceOptionStart, $3)
		option.SetSpan(yyVAL.span)
		$$ = option
		}
	| start EqOpt SequenceStartValue
		{
		option := makeSequenceOption(ast.SequenceOptionStart, $3)
		option.SetSpan(yyVAL.span)
		$$ = option
		}
	| cache EqOpt SequenceSignedInt
		{
		option := makeSequenceOption(ast.SequenceOptionCache, $3)
		option.SetSpan(yyVAL.span)
		$$ = option
		}
	| nocache
		{

		option := &ast.SequenceOption{}
		option.Tp = ast.SequenceOptionNoCache
		$$ = option

		$$.(*ast.SequenceOption).SetSpan(yyVAL.span)
		}
	| cycle
		{

		option := &ast.SequenceOption{}
		option.Tp = ast.SequenceOptionCycle
		$$ = option

		$$.(*ast.SequenceOption).SetSpan(yyVAL.span)
		}
	| no cycle
		{

		option := &ast.SequenceOption{}
		option.Tp = ast.SequenceOptionNoCycle
		$$ = option

		$$.(*ast.SequenceOption).SetSpan(yyVAL.span)
		}
	| nocycle
		{

		option := &ast.SequenceOption{}
		option.Tp = ast.SequenceOptionNoCycle
		$$ = option

		$$.(*ast.SequenceOption).SetSpan(yyVAL.span)
		}
	;

SequenceSignedInt:
	intLit
		{
		value, err := sequenceSignedInt(yylex, $1, false, yyS[yypt].span)
		if err != nil {
			yyAppendErr(yylex, yyErrorf(yylex, "%v", err))
			return 1
		}
		$$ = value
		}
	| '+' intLit
		{
		value, err := sequenceSignedInt(yylex, $2, false, loc.Span{Start: yyS[yypt-1].span.Start, End: yyS[yypt].span.End})
		if err != nil {
			yyAppendErr(yylex, yyErrorf(yylex, "%v", err))
			return 1
		}
		$$ = value
		}
	| '-' intLit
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
	intLit
		{
		$$ = numericLiteral(yylex, $1, yyS[yypt].span)
		}
	| '+' intLit
		{
		$$ = numericLiteral(yylex, $2, loc.Span{Start: yyS[yypt-1].span.Start, End: yyS[yypt].span.End})
		}
	| '-' intLit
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
	| undo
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
	procedure analyse '(' ExpressionListOpt ')'
		{

		procedureAnalyseClause := &ast.ProcedureAnalyseClause{}
		procedureAnalyseClause.Args = $4
		$$ = procedureAnalyseClause

		$$.(*ast.ProcedureAnalyseClause).SetSpan(yyVAL.span)
		}
	;

FromDual:
	from dual
	;

WithClause:
	with WithList
		{

		withClause := &ast.WithClause{}
		withClause.BaseWithClause.CTEs = $2.([]ast.CTENode)

		withClause.SetSpan(yyVAL.span)
		$$ = withClause
		}
	| with recursive WithList WithCycleOpt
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
	| cycle ColumnList restrict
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
	Identifier ParenthesizedColumnListOpt as CTEBody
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
	selectKwd SelectStmtOptions SelectStmtFieldList SelectIntoOpt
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
	SelectStmtBasic from TableRefsClause WhereClauseOpt GroupByClauseOpt HavingClauseOpt WindowClauseOpt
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
	| as Identifier
		{
		$$ = $2
		yyVAL.span = yyS[yypt].span
		}
	| stringLit
		{
		$$ = $1
		}
	| as stringLit
		{
		$$ = $2
		yyVAL.span = yyS[yypt].span
		}
	| as WindowFuncAliasName
		{
		$$ = $2
		yyVAL.span = yyS[yypt].span
		}
	;

/* Window function keywords are non-reserved in MariaDB and may name aliases. */
WindowFuncAliasName:
	lead
		{
		$$ = $1
		}
	| rank
		{
		$$ = $1
		}
	| lag
		{
		$$ = $1
		}
	| ntile
		{
		$$ = $1
		}
	| firstValue
		{
		$$ = $1
		}
	| lastValue
		{
		$$ = $1
		}
	| rowNumber
		{
		$$ = $1
		}
	| denseRank
		{
		$$ = $1
		}
	| cumeDist
		{
		$$ = $1
		}
	| percentRank
		{
		$$ = $1
		}
	| nthValue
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
	TableRef %prec lowerThanSetKeyword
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
	| lateral '(' SelectStmt ')' TableAsName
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
	| lateral '(' SetOprStmt ')' TableAsName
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
	TableRef InnerJoinOperator TableRef %prec conditionlessJoin /* Use %prec to evaluate production TableRef before cross join */
		{
		j := yyGetParser(yylex).addCrossJoin($1.(ast.ResultSetNode), $3.(ast.ResultSetNode))
		j.SetSpan(yyVAL.span)
		$$ = j
		}
	| TableRef InnerJoinOperator TableRef on Expression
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
	| TableRef InnerJoinOperator TableRef using '(' ColumnNameList ')'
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
	| TableRef JoinType OuterOpt join TableRef on Expression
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
	| TableRef JoinType OuterOpt join TableRef using '(' ColumnNameList ')'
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
	| TableRef natural join TableRef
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
	| TableRef natural inner join TableRef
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
	| TableRef natural JoinType OuterOpt join TableRef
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
	| TableRef straightJoin TableRef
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
	| TableRef straightJoin TableRef on Expression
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
	| TableRef straightJoin TableRef using '(' ColumnNameList ')'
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
	left
		{
		$$ = pkast.JoinTypeLeft
		}
	| right
		{
		$$ = pkast.JoinTypeRight
		}
	;

OuterOpt:
	/* EMPTY */
		{

		}
	| outer
	;

InnerJoinOperator:
	join
	| cross join
	| inner join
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
	builtinAddDate
	| builtinSubDate
	| builtinUser
	;

/* Stored routine names may shadow a built-in function token, unlike table names. */
RoutineName:
	TableName
	| builtinSysDate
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
	values
		{
		$$ = yyGetParser(yylex).startOffset(&yyS[yypt])
		}
	;

TableStmt:
	tableKwd TableName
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
	row '(' ExpressionList ')'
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
	%prec empty
		{
		$$ = false
		}
	| quick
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
	| as Identifier
		{

		tableSource := &ast.TableSource{}
		tableSource.BaseTableSource.Alias = syntaxIdent(yylex, $2, yyS[yypt].span)
		$$ = tableSource
		}
	;

IndexHintType:
	use KeyOrIndex
		{
		$$ = ast.HintUse
		}
	| ignore KeyOrIndex
		{
		$$ = ast.HintIgnore
		}
	| force KeyOrIndex
		{
		$$ = ast.HintForce
		}
	;

IndexHintScopeOpt:
	/* EMPTY */
		{
		$$ = ast.HintForScan
		}
	| forKwd join
		{
		$$ = ast.HintForJoin
		}
	| forKwd order by
		{
		$$ = ast.HintForOrderBy
		}
	| forKwd group by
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
	| primary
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
	where Expression
		{
		$$ = $2
		}
	;

GroupByClause:
	group by ByList GroupByWithOpt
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
	/* EMPTY */ %prec empty
		{
		$$ = 0
		}
	| with rollup
		{
		$$ = 1
		}
	| with cube
		{
		$$ = 2
		}
	| with cascaded check option
		{
		$$ = 3
		}
	| with local check option
		{
		$$ = 4
		}
	;

HavingClauseOpt:
	/* EMPTY */
		{
		$$ = nil
		}
	| having Expression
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
	| ifKwd exists
		{
		$$ = true
		}
	;

IfNotExistsOpt:
	/* EMPTY */
		{
		$$ = false
		}
	| ifKwd not exists
		{
		$$ = true
		}
	;

IgnoreOpt:
	/* EMPTY */
		{
		$$ = false
		}
	| ignore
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
	keyBlockSize EqOpt LengthNum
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
	| typeSym btree
		{

		option := &ast.IndexOption{}
		option.Tp = model.IndexTypeBtree
		$$ = option

		$$.(*ast.IndexOption).SetSpan(yyVAL.span)
		}
	| typeSym hash
		{

		option := &ast.IndexOption{}
		option.Tp = model.IndexTypeHash
		$$ = option

		$$.(*ast.IndexOption).SetSpan(yyVAL.span)
		}
	| typeSym rtree
		{

		option := &ast.IndexOption{}
		option.Tp = model.IndexTypeRtree
		$$ = option

		$$.(*ast.IndexOption).SetSpan(yyVAL.span)
		}
	| comment stringLit
		{

		option := &ast.IndexOption{}
		option.Comment = $2
		$$ = option

		$$.(*ast.IndexOption).SetSpan(yyVAL.span)
		}
	;

IndexType:
	using btree
		{
		$$ = model.IndexTypeBtree
		}
	| using hash
		{
		$$ = model.IndexTypeHash
		}
	| using rtree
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
	| typeSym btree
		{
		$$ = model.IndexTypeBtree
		}
	| typeSym hash
		{
		$$ = model.IndexTypeHash
		}
	| typeSym rtree
		{
		$$ = model.IndexTypeRtree
		}
	;

OrderByClause:
	order by ByList
		{
		$$ = syntaxOrderBy($3.([]*syntaxByItem), yyVAL.span)
		}
	;

WithinGroupOrderBy:
	order by ByItem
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
	| BitExpr lsh BitExpr %prec lsh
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
	| BitExpr rsh BitExpr %prec rsh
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
	| BitExpr '+' interval Expression TimeUnit %prec '+'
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
	| BitExpr '-' interval Expression TimeUnit %prec '+'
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
	| BitExpr div BitExpr %prec div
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
	| BitExpr mod BitExpr %prec mod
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
	| SimpleExpr %prec empty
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
	| asc
		{
		$$ = false
		}
	| desc
		{
		$$ = true
		}
	;

LimitClauseOpt:
	/* EMPTY */
		{
		$$ = nil
		}
	| limit LimitOption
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
	| paramMarker
		{
		$$ = yyGetParser(yylex).newParamMarkerExpr(yyS[yypt].span)
		}
	;

SelectLimitOpt:
	/* EMPTY */
		{
		$$ = nil
		}
	| limit LimitOption
		{

		limit := &ast.Limit{}
		limit.BaseLimit.Count = $2.(ast.ExprNode)

		limit.SetSpan(yyVAL.span)
		$$ = limit
		}
	| limit LimitOption ',' LimitOption
		{

		limit := &ast.Limit{}
		limit.BaseLimit.Offset = $2.(ast.ExprNode)
		limit.BaseLimit.Count = $4.(ast.ExprNode)

		limit.SetSpan(yyVAL.span)
		$$ = limit
		}
	| limit LimitOption offset LimitOption
		{

		limit := &ast.Limit{}
		limit.BaseLimit.Offset = $4.(ast.ExprNode)
		limit.BaseLimit.Count = $2.(ast.ExprNode)

		limit.SetSpan(yyVAL.span)
		$$ = limit
		}
	;

SelectStmtOptions:
	TableOptimizerHintsOpt SelectOptionListOpt %prec empty
		{
		state := $2.(*selectOptionState)
		if $1 != nil {
			state.options.TableHints = $1.([]*ast.OptimizerHint)
		}
		$$ = state
		}
	;

SelectOptionListOpt:
	SelectOptionListNoCacheOpt %prec empty
	| SelectOptionListNoCacheOpt sqlCache SelectOptionListNoCacheOpt
		{
		state := mergeSelectOptionStates($1.(*selectOptionState), $3.(*selectOptionState))
		state.options.SQLCache = true
		$$ = state
		}
	| SelectOptionListNoCacheOpt sqlNoCache SelectOptionListNoCacheOpt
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
	all
		{
		$$ = "ALL"
		}
	| DistinctKeyword
		{
		$$ = "DISTINCT"
		}
	| lowPriority
		{
		$$ = "LOW_PRIORITY"
		}
	| highPriority
		{
		$$ = "HIGH_PRIORITY"
		}
	| delayed
		{
		$$ = "DELAYED"
		}
	| sqlSmallResult
		{
		$$ = "SQL_SMALL_RESULT"
		}
	| sqlBigResult
		{
		$$ = "SQL_BIG_RESULT"
		}
	| sqlBufferResult
		{
		$$ = "SQL_BUFFER_RESULT"
		}
	| sqlCalcFoundRows
		{
		$$ = "SQL_CALC_FOUND_ROWS"
		}
	| straightJoin
		{
		$$ = "STRAIGHT_JOIN"
		}
	;

TableOptimizerHintsOpt:
		{
		/* EMPTY */
		$$ = nil
		}
	| hintBegin TableOptimizerHintList hintEnd
		{
		$$ = $2
		}
	| hintBegin error hintEnd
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
	maxExecutionTime '(' NUM ')'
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
	/* EMPTY */ %prec empty
		{
		$$ = nil
		}
	| SelectLockClause
	;

SelectLockClause:
	forKwd updateKwd LockedTableListOpt SelectLockWaitOpt
		{

		lock := &ast.SelectLockInfo{}
		lock.Type = ast.SelectLockForUpdate
		lock.Tables = $3.([]*ast.TableName)
		lock.WaitPolicy = $4.(ast.SelectLockWaitPolicy)
		$$ = lock
		}
	| forKwd share LockedTableListOpt SelectLockWaitOpt
		{

		lock := &ast.SelectLockInfo{}
		lock.Type = ast.SelectLockForShare
		lock.Tables = $3.([]*ast.TableName)
		lock.WaitPolicy = $4.(ast.SelectLockWaitPolicy)
		$$ = lock
		}
	| lock in share mode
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
	| of TableNameList
		{
		$$ = $2.([]*ast.TableName)
		}
	;

SelectLockWaitOpt:
		{
		/* EMPTY */
		$$ = ast.SelectLockWaitDefault
		}
	| nowait
		{
		$$ = ast.SelectLockWaitNoWait
		}
	| skip locked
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
	union SetOprQuantifierOpt
		{
		var tp ast.SetOprType
		tp = ast.Union
		if !$2.(bool) {
			tp = ast.UnionAll
		}
		$$ = &tp
		}
	| except SetOprQuantifierOpt
		{
		var tp ast.SetOprType
		tp = ast.Except
		if !$2.(bool) {
			tp = ast.ExceptAll
		}
		$$ = &tp
		}
	| intersect SetOprQuantifierOpt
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
	limit LimitOption
		{

		limit := &ast.Limit{}
		limit.BaseLimit.Count = $2.(ast.ExprNode)

		limit.SetSpan(yyVAL.span)
		$$ = limit
		}
	| limit LimitOption ',' LimitOption
		{

		limit := &ast.Limit{}
		limit.BaseLimit.Offset = $2.(ast.ExprNode)
		limit.BaseLimit.Count = $4.(ast.ExprNode)

		limit.SetSpan(yyVAL.span)
		$$ = limit
		}
	| limit LimitOption offset LimitOption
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
	set VariableAssignmentListOpt
		{

		stmt := &ast.SetStmt{}
		stmt.Variables = $2.([]*ast.VariableAssignment)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	/* https://dev.mysql.com/doc/refman/8.0/en/set-variable.html */
	| set persist VariableAssignmentListOpt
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
	| set persistOnly VariableAssignmentListOpt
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
	| set password eq PasswordValue
		{

		stmt := &ast.SetPwdStmt{}
		stmt.Password = $4.(string)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| set password forKwd Username eq PasswordValue
		{

		stmt := &ast.SetPwdStmt{}
		stmt.User = $4.(*auth.UserIdentity)
		stmt.Password = $6.(string)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| set global transaction TransactionChars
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
	| set session transaction TransactionChars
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
	| set transaction TransactionChars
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
	set statement StatementAssignmentList forKwd Statement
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
	Identifier eq SetExpr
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
	set role SetRoleOption
		{
		$$ = $3.(*ast.SetRoleStmt)
		$$.SetSpan(yyVAL.span)
		}
	;

SetDefaultRoleStmt:
	set defaultKwd role SetDefaultRoleOption to UsernameList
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
	none
		{

		stmt := &ast.SetRoleStmt{}
		stmt.SetRoleOpt = ast.SetRoleNone
		stmt.RoleList = nil
		$$ = stmt
		}
	| all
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
	all except RolenameList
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
	| defaultKwd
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
	isolation level IsolationLevel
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
	| read write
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
	| read only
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
	repeatable read
		{
		$$ = ast.RepeatableRead
		}
	| read committed
		{
		$$ = ast.ReadCommitted
		}
	| read uncommitted
		{
		$$ = ast.ReadUncommitted
		}
	| serializable
		{
		$$ = ast.Serializable
		}
	;

SetExpr:
	on
		{
		$$ = stringLiteral(yylex, "ON", yyS[yypt].span)
		}
	| ExprOrDefault
	;

SetAssignmentEq:
	eq
	| assignmentEq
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
	| global Identifier SetAssignmentEq SetExpr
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
	| session Identifier SetAssignmentEq SetExpr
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
	| local Identifier SetAssignmentEq SetExpr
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
	| doubleAtIdentifier SetAssignmentEq SetExpr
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
	| singleAtIdentifier eq Expression
		{

		assignment := &ast.VariableAssignment{}
		assignment.Target = syntaxAtVariableTarget(yylex, $1, yyS[yypt-2].span)
		assignment.Value = $3
		$$ = assignment

		$$.(*ast.VariableAssignment).SetSpan(yyVAL.span)
		}
	| singleAtIdentifier assignmentEq Expression
		{

		assignment := &ast.VariableAssignment{}
		assignment.Target = syntaxAtVariableTarget(yylex, $1, yyS[yypt-2].span)
		assignment.Value = $3
		$$ = assignment

		$$.(*ast.VariableAssignment).SetSpan(yyVAL.span)
		}
	| names CharsetName
		{

		assignment := &ast.VariableAssignment{}
		assignment.Kind = ast.VariableAssignmentNames
		assignment.Value = stringLiteral(yylex, charsetName($2.(lex.Ident)), yyS[yypt].span)
		$$ = assignment

		$$.(*ast.VariableAssignment).SetSpan(yyVAL.span)
		}
	| names defaultKwd
		{

		assignment := &ast.VariableAssignment{}
		assignment.Kind = ast.VariableAssignmentNames
		assignment.Value = &ast.DefaultExpr{}
		$$ = assignment

		$$.(*ast.VariableAssignment).Value.SetSpan(yyS[yypt].span)
		$$.(*ast.VariableAssignment).SetSpan(yyVAL.span)
		}
	| names CharsetName collate defaultKwd
		{

		assignment := &ast.VariableAssignment{}
		assignment.Kind = ast.VariableAssignmentNames
		assignment.Value = stringLiteral(yylex, charsetName($2.(lex.Ident)), yyS[yypt-2].span)
		$$ = assignment

		$$.(*ast.VariableAssignment).SetSpan(yyVAL.span)
		}
	| names CharsetName collate StringName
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
	| CharsetOrCharacterSet defaultKwd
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
	| binaryType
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
	| binaryType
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
	doubleAtIdentifier
		{

		target := syntaxSystemVariableTarget(yylex, $1, yyS[yypt].span)
		expr := &ast.VariableExpr{}
		expr.Target = target
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	;

UserVariable:
	singleAtIdentifier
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
	| StringName singleAtIdentifier
		{
		$$ = &auth.UserIdentity{Username: $1.(string), Hostname: strings.TrimPrefix($2, "@")}
		}
	| currentUser EmptyParensOpt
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
	stringLit
		{
		$$ = $1
		}
	| password '(' AuthString ')'
		{
		$$ = $3.(string)
		}
	;

AuthString:
	stringLit
		{
		$$ = $1
		}
	;

RoleNameString:
	stringLit
		{
		$$ = $1
		}
	| identifier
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
	| StringName singleAtIdentifier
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
	show ShowTargetFilterable ShowLikeOrWhereOpt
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
	| show create view TableName
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowCreateView
		stmt.Table = $4.(*ast.TableName)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| show create database IfNotExistsOpt DBName
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowCreateDatabase
		stmt.IfNotExists = $4.(bool)
		stmt.Database = syntaxIdent(yylex, $5.(string), yyS[yypt].span)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| show create tableKwd TableName
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowCreateTable
		stmt.Table = $4.(*ast.TableName)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| show create procedure TableName
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowCreateProcedure
		stmt.Table = $4.(*ast.TableName)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| show create function TableName
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowCreateFunction
		stmt.Table = $4.(*ast.TableName)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| show create trigger TableName
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowCreateTrigger
		stmt.Table = $4.(*ast.TableName)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| show create event TableName
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowCreateEvent
		stmt.Table = $4.(*ast.TableName)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| show create user Username
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowCreateUser
		stmt.User = $4.(*auth.UserIdentity)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| show grants
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowGrants
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| show grants forKwd Username UsingRolesOpt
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
	| show master status
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowMasterStatus
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| show replica status
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowReplicaStatus
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| show replicas
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowReplicas
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| show binaryType log status
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowBinaryLogStatus
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| show binaryType logs
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowBinaryLogs
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| show FullOpt processlist
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowProcessList
		stmt.Full = $2.(bool)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| show profiles
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowProfiles
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| show profile ShowProfileTypesOpt ShowProfileArgsOpt SelectLimitOpt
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
	| show privileges
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowPrivileges
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| show warnings SelectLimitOpt
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowWarnings

		if $3 != nil {
			stmt.Limit = $3.(*ast.Limit)
		}
		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	| show identSQLErrors SelectLimitOpt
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
	cpu
		{
		$$ = ast.ProfileTypeCPU
		}
	| memory
		{
		$$ = ast.ProfileTypeMemory
		}
	| block io
		{
		$$ = ast.ProfileTypeBlockIo
		}
	| context switchesSym
		{
		$$ = ast.ProfileTypeContextSwitch
		}
	| pageSym faultsSym
		{
		$$ = ast.ProfileTypePageFaults
		}
	| ipc
		{
		$$ = ast.ProfileTypeIpc
		}
	| swaps
		{
		$$ = ast.ProfileTypeSwaps
		}
	| source
		{
		$$ = ast.ProfileTypeSource
		}
	| all
		{
		$$ = ast.ProfileTypeAll
		}
	;

ShowProfileArgsOpt:
	/* EMPTY */
		{
		$$ = nil
		}
	| forKwd query NUM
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
	| using RolenameList
		{
		$$ = $2.([]*auth.RoleIdentity)
		}
	;

ShowIndexKeyword:
	index
	| indexes
	| keys
	;

FromOrIn:
	from
	| in
	;

ShowTargetFilterable:
	engines
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowEngines
		$$ = stmt
		}
	| databases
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
	| collation
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowCollation
		$$ = stmt
		}
	| procedure status
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowProcedureStatus
		$$ = stmt
		}
	| FullOpt tables ShowDatabaseNameOpt
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowTables
		stmt.Database = $3.(lex.Ident)
		stmt.Full = $1.(bool)
		$$ = stmt
		}
	| open tables ShowDatabaseNameOpt
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowOpenTables
		stmt.Database = $3.(lex.Ident)
		$$ = stmt
		}
	| tableKwd status ShowDatabaseNameOpt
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
	| FullOpt columns ShowTableTarget ShowDatabaseNameOpt
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowColumns
		stmt.Table = $3.(*ast.TableName)
		stmt.Database = $4.(lex.Ident)
		stmt.Full = $1.(bool)
		$$ = stmt
		}
	| FullOpt fields ShowTableTarget ShowDatabaseNameOpt
		{

		// SHOW FIELDS is a synonym for SHOW COLUMNS.
		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowColumns
		stmt.Table = $3.(*ast.TableName)
		stmt.Database = $4.(lex.Ident)
		stmt.Full = $1.(bool)
		$$ = stmt
		}
	| ShowScopeOpt variables
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowVariables
		stmt.GlobalScope = $1.(bool)
		$$ = stmt
		}
	| ShowScopeOpt status
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowStatus
		stmt.GlobalScope = $1.(bool)
		$$ = stmt
		}
	| triggers ShowDatabaseNameOpt
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowTriggers
		stmt.Database = $2.(lex.Ident)
		$$ = stmt
		}
	| function status
		{

		// This statement is similar to SHOW PROCEDURE STATUS but for stored functions.
		// See http://dev.mysql.com/doc/refman/5.7/en/show-function-status.html
		// We do not support neither stored functions nor stored procedures.
		// So we reuse show procedure status process logic.
		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowProcedureStatus
		$$ = stmt
		}
	| events ShowDatabaseNameOpt
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowEvents
		stmt.Database = $2.(lex.Ident)
		$$ = stmt
		}
	| plugins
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
	| like SimpleExpr
		{

		expr := &ast.PatternLikeExpr{}
		expr.Pattern = $2
		expr.Escape = '\\'
		$$ = expr

		$$.(*ast.PatternLikeExpr).SetSpan(yyVAL.span)
		}
	| where Expression
		{
		$$ = $2
		}
	;

ShowScopeOpt:
	/* EMPTY */
		{
		$$ = false
		}
	| global
		{
		$$ = true
		}
	| session
		{
		$$ = false
		}
	| local
		{
		$$ = false
		}
	;

// Expressions
Expression:
	singleAtIdentifier assignmentEq Expression %prec assignmentEq
		{

		expr := &ast.VariableExpr{}
		expr.Target = syntaxAtVariableTarget(yylex, $1, yyS[yypt-2].span)
		expr.Value = $3
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| Expression LogOr Expression %prec pipes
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
	| Expression xor Expression %prec xor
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
	| Expression LogAnd Expression %prec andand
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
	| not Expression %prec not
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
	| BoolPri IsOrNotOp trueKwd %prec is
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
	| BoolPri IsOrNotOp falseKwd %prec is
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
	| BoolPri IsOrNotOp unknown %prec is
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
	| BoolPri IsOrNotOp jsonType IsJSONTypeOpt IsJSONUniqueKeysOpt %prec is
		{

		expr := &ast.IsJSONExpr{}
		expr.Expr = $1
		expr.Not = !$2.(bool)
		expr.Type = $4
		expr.UniqueKeys = $5
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| BoolPri %prec empty
	;

/* MariaDB 12.3: https://mariadb.com/docs/server/reference/sql-structure/operators/comparison-operators/is-json */
IsJSONTypeOpt:
	/* EMPTY */ %prec empty
		{
		$$ = ""
		}
	| value
		{
		$$ = "VALUE"
		}
	| arrayKwd
		{
		$$ = "ARRAY"
		}
	| objectKwd
		{
		$$ = "OBJECT"
		}
	| scalarKwd
		{
		$$ = "SCALAR"
		}
	;

/* MariaDB 12.3: https://mariadb.com/docs/server/reference/sql-structure/operators/comparison-operators/is-json */
IsJSONUniqueKeysOpt:
	/* EMPTY */ %prec empty
		{
		$$ = ""
		}
	| with unique
		{
		$$ = "WITH UNIQUE KEYS"
		}
	| with unique keys
		{
		$$ = "WITH UNIQUE KEYS"
		}
	| without unique
		{
		$$ = "WITHOUT UNIQUE KEYS"
		}
	| without unique keys
		{
		$$ = "WITHOUT UNIQUE KEYS"
		}
	;

MaxValueOrExpression:
	/* EMPTY */ maxValue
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
	pipesAsOr
	| or
	;

LogAnd:
	andand
	| and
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
	when Expression then Expression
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
	| elseKwd Expression
		{
		$$ = $2
		}
	;

CastType:
	binaryType FieldLenOpt
		{
		typeName := ast.NewTypeName("BINARY")
		typeName.Modifiers = typeModifiers($2.(*pkast.BaseLiteralExpr))
		$$ = typeName
		}
	| charType FieldLenOpt CharacterTypeModifiersOpt
		{
		typeName := ast.NewTypeName("CHAR")
		typeName.Modifiers = typeModifiers($2.(*pkast.BaseLiteralExpr))
		typeName.Charset = $3.(*ast.OptBinary).Charset
		typeName.Binary = $3.(*ast.OptBinary).IsBinary
		$$ = typeName
		}
	| varcharType FieldLen CharacterTypeModifiersOpt
		{
		typeName := ast.NewTypeName("VARCHAR")
		typeName.Modifiers = typeModifiers($2.(*pkast.BaseLiteralExpr))
		typeName.Charset = $3.(*ast.OptBinary).Charset
		typeName.Binary = $3.(*ast.OptBinary).IsBinary
		$$ = typeName
		}
	| dateType
		{
		$$ = ast.NewTypeName("DATE")
		}
	| CastDatetimeType
	| decimalType NumericPrecisionOpt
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
	| timeType CastPrecisionOpt
		{
		$$ = temporalCastType(mysql.TypeDuration, $2.(*pkast.BaseLiteralExpr))
		}
	| interval daySecond CastPrecisionOpt
		{
		typeName := ast.NewTypeName("INTERVAL DAY_SECOND")
		typeName.Modifiers = typeModifiers($3.(*pkast.BaseLiteralExpr))
		$$ = typeName
		}
	| intType
		{
		$$ = ast.NewTypeName("INT")
		}
	| integerType
		{
		$$ = ast.NewTypeName("INTEGER")
		}
	| signed IntegerKeywordOpt
		{
		$$ = ast.NewTypeName("SIGNED")
		}
	| unsigned IntegerKeywordOpt
		{
		$$ = ast.NewTypeName("UNSIGNED")
		}
	| jsonType
		{
		$$ = ast.NewTypeName("JSON")
		}
	| yearType
		{
		$$ = ast.NewTypeName("YEAR")
		}
	;

CastDatetimeType:
	datetimeType CastPrecisionOpt
		{
		$$ = temporalCastType(mysql.TypeDatetime, $2.(*pkast.BaseLiteralExpr))
		}
	;

CastPrecisionOpt:
	/* EMPTY */ %prec empty
		{
		$$ = (*pkast.BaseLiteralExpr)(nil)
		}
	| '(' LengthNum ')'
		{
		$$ = typeLiteral(yylex, pkast.LiteralInteger, fmt.Sprintf("%d", $2.(uint64)), yyS[yypt-1].span)
		}
	;

CastTimeZone:
	at local
		{

		castTimeZone := &ast.CastTimeZone{}
		castTimeZone.Local = true
		$$ = castTimeZone
		}
	| at timeType zone stringLit
		{

		castTimeZone := &ast.CastTimeZone{}
		castTimeZone.Expr = stringLiteral(yylex, $4, yyS[yypt].span)
		$$ = castTimeZone
		}
	| at timeType zone interval stringLit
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
	| lowPriority
		{
		$$ = mysql.LowPriority
		}
	| highPriority
		{
		$$ = mysql.HighPriority
		}
	| delayed
		{
		$$ = mysql.DelayedPriority
		}
	;

WindowClauseOpt:
	/* EMPTY */
		{
		$$ = nil
		}
	| window WindowDefinitionList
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
	WindowName as WindowSpec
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
	| partition by ByList
		{
		$$ = syntaxPartitionBy($3.([]*syntaxByItem), yyVAL.span)
		}
	;

WindowOrderByClauseOpt:
	/* EMPTY */
		{
		$$ = nil
		}
	| order by ByList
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
	unbounded preceding
		{

		bound := &ast.FrameBound{}
		bound.BaseWindowFrameBound.Type = ast.Preceding
		bound.BaseWindowFrameBound.Unbounded = true

		bound.SetSpan(yyVAL.span)
		$$ = bound
		}
	| NumLiteral preceding
		{

		bound := &ast.FrameBound{}
		bound.BaseWindowFrameBound.Type = ast.Preceding
		bound.BaseWindowFrameBound.Expr = $1.(ast.ExprNode)

		bound.SetSpan(yyVAL.span)
		$$ = bound
		}
	| StringLiteral preceding
		{

		bound := &ast.FrameBound{}
		bound.BaseWindowFrameBound.Type = ast.Preceding
		bound.BaseWindowFrameBound.Expr = finalizeStringLiteral(yylex, $1.(*stringLiteralParts))
		bound.ExprOffset = yyS[yypt-1].offset

		bound.SetSpan(yyVAL.span)
		$$ = bound
		}
	| paramMarker preceding
		{

		bound := &ast.FrameBound{}
		bound.BaseWindowFrameBound.Type = ast.Preceding
		bound.BaseWindowFrameBound.Expr = yyGetParser(yylex).newParamMarkerExpr(yyS[yypt-1].span)

		bound.SetSpan(yyVAL.span)
		$$ = bound
		}
	| interval Expression TimeUnit preceding
		{

		bound := &ast.FrameBound{}
		bound.BaseWindowFrameBound.Type = ast.Preceding
		bound.BaseWindowFrameBound.Expr = $2
		bound.BaseWindowFrameBound.Unit = syntaxIdent(yylex, $3, yyS[yypt-1].span)

		bound.SetSpan(yyVAL.span)
		$$ = bound
		}
	| current row
		{

		bound := &ast.FrameBound{}
		bound.BaseWindowFrameBound.Type = ast.CurrentRow

		bound.SetSpan(yyVAL.span)
		$$ = bound
		}
	;

WindowFrameBetween:
	between WindowFrameBound and WindowFrameBound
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
	| unbounded following
		{

		bound := &ast.FrameBound{}
		bound.BaseWindowFrameBound.Type = ast.Following
		bound.BaseWindowFrameBound.Unbounded = true

		bound.SetSpan(yyVAL.span)
		$$ = bound
		}
	| NumLiteral following
		{

		bound := &ast.FrameBound{}
		bound.BaseWindowFrameBound.Type = ast.Following
		bound.BaseWindowFrameBound.Expr = $1.(ast.ExprNode)

		bound.SetSpan(yyVAL.span)
		$$ = bound
		}
	| StringLiteral following
		{

		bound := &ast.FrameBound{}
		bound.BaseWindowFrameBound.Type = ast.Following
		bound.BaseWindowFrameBound.Expr = finalizeStringLiteral(yylex, $1.(*stringLiteralParts))
		bound.ExprOffset = yyS[yypt-1].offset

		bound.SetSpan(yyVAL.span)
		$$ = bound
		}
	| paramMarker following
		{

		bound := &ast.FrameBound{}
		bound.BaseWindowFrameBound.Type = ast.Following
		bound.BaseWindowFrameBound.Expr = yyGetParser(yylex).newParamMarkerExpr(yyS[yypt-1].span)

		bound.SetSpan(yyVAL.span)
		$$ = bound
		}
	| interval Expression TimeUnit following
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
	over WindowNameOrSpec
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
	rowNumber '(' ')' OverClause
		{

		expr := &ast.WindowFuncExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-3].span)
		expr.Spec = $4.(ast.WindowSpec)
		$$ = expr

		$$.(ast.ExprNode).SetSpan(yyVAL.span)
		}
	| rank '(' ')' OverClause
		{

		expr := &ast.WindowFuncExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-3].span)
		expr.Spec = $4.(ast.WindowSpec)
		$$ = expr

		$$.(ast.ExprNode).SetSpan(yyVAL.span)
		}
	| denseRank '(' ')' OverClause
		{

		expr := &ast.WindowFuncExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-3].span)
		expr.Spec = $4.(ast.WindowSpec)
		$$ = expr

		$$.(ast.ExprNode).SetSpan(yyVAL.span)
		}
	| cumeDist '(' ')' OverClause
		{

		expr := &ast.WindowFuncExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-3].span)
		expr.Spec = $4.(ast.WindowSpec)
		$$ = expr

		$$.(ast.ExprNode).SetSpan(yyVAL.span)
		}
	| percentRank '(' ')' OverClause
		{

		expr := &ast.WindowFuncExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-3].span)
		expr.Spec = $4.(ast.WindowSpec)
		$$ = expr

		$$.(ast.ExprNode).SetSpan(yyVAL.span)
		}
	| ntile '(' Expression ')' OverClause
		{

		expr := &ast.WindowFuncExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-4].span)
		expr.BaseCallExpr.Args = []ast.ExprNode{$3}
		expr.Spec = $5.(ast.WindowSpec)
		$$ = expr

		$$.(ast.ExprNode).SetSpan(yyVAL.span)
		}
	| lead '(' Expression LeadLagOffsetAndDefaultOpt ')' NullTreatmentOpt OverClause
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
	| lag '(' Expression LeadLagOffsetAndDefaultOpt ')' NullTreatmentOpt OverClause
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
	| firstValue '(' Expression ')' NullTreatmentOpt OverClause
		{

		expr := &ast.WindowFuncExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-5].span)
		expr.BaseCallExpr.Args = []ast.ExprNode{$3}
		expr.IgnoreNull = $5.(bool)
		expr.Spec = $6.(ast.WindowSpec)
		$$ = expr

		$$.(ast.ExprNode).SetSpan(yyVAL.span)
		}
	| lastValue '(' Expression ')' LastValueSuffixOpt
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
	| lastValue '(' Expression ',' ExpressionList ')'
		{

		// MariaDB scalar LAST_VALUE without OVER: evaluates all arguments and returns the last.
		args := append([]ast.ExprNode{$3}, $5...)
		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-5].span)
		expr.BaseCallExpr.Args = args
		$$ = expr

		$$.(ast.ExprNode).SetSpan(yyVAL.span)
		}
	| nthValue '(' Expression ',' Expression ')' FromFirstLastOpt NullTreatmentOpt OverClause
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
	| respectNulls
		{
		$$ = false
		}
	| ignoreNulls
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
	| respectNulls OverClause
		{
		$$ = &lastValueWindow{spec: $2.(ast.WindowSpec)}
		}
	| ignoreNulls OverClause
		{
		$$ = &lastValueWindow{spec: $2.(ast.WindowSpec), ignoreNull: true}
		}
	;

FromFirstLastOpt:
	/* EMPTY */
		{
		$$ = false
		}
	| from first
		{
		$$ = false
		}
	| from last
		{
		$$ = true
		}
	;

WindowFrameExclusionOpt:
	/* EMPTY */
		{
		$$ = nil
		}
	| exclude current row
		{

		frame := &ast.FrameClause{}
		frame.BaseWindowFrameClause.Exclusion = pkast.WindowFrameExcludeCurrentRow
		frame.ExclusionOffset = yyS[yypt-2].offset
		$$ = frame
		}
	| exclude group
		{

		frame := &ast.FrameClause{}
		frame.BaseWindowFrameClause.Exclusion = pkast.WindowFrameExcludeGroup
		frame.ExclusionOffset = yyS[yypt-1].offset
		$$ = frame
		}
	| exclude ties
		{

		frame := &ast.FrameClause{}
		frame.BaseWindowFrameClause.Exclusion = pkast.WindowFrameExcludeTies
		frame.ExclusionOffset = yyS[yypt-1].offset
		$$ = frame
		}
	| exclude no others
		{

		frame := &ast.FrameClause{}
		frame.BaseWindowFrameClause.Exclusion = pkast.WindowFrameExcludeNoOthers
		frame.ExclusionOffset = yyS[yypt-2].offset
		$$ = frame
		}
	;

WindowFrameUnits:
	rows
		{
		$$ = ast.FrameType(ast.Rows)
		}
	| rangeKwd
		{
		$$ = ast.FrameType(ast.Ranges)
		}
	| groups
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
	| window
		{

		var name ast.QualifiedName = syntaxName(syntaxIdent(yylex, $1, yyS[yypt].span))
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.ColumnRef{}
		expr.BaseColumnRef.Name = name

		expr.SetSpan(resultSpan)
		$$ = (*ast.ColumnRef)(expr)
		}
	| rank %prec empty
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
	| interval Expression TimeUnit '+' Expression %prec interval
		{

		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, "DATE_ADD", loc.InvalidSpan())
		expr.BaseCallExpr.Args = []ast.ExprNode{$5, $2}
		expr.Unit = syntaxIdent(yylex, $3, yyS[yypt-3].span)
		expr.IntervalFirst = true
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| cube '(' ExpressionListOpt ')'
		{

		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-3].span)
		expr.BaseCallExpr.Args = $3
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| rollup '(' ExpressionListOpt ')'
		{

		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-3].span)
		expr.BaseCallExpr.Args = $3
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| SimpleExpr collate StringName %prec neg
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
	| match '(' ColumnNameList ')' against '(' BitExpr MatchAgainstOpt ')'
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
	| paramMarker
		{
		$$ = yyGetParser(yylex).newParamMarkerExpr(yyS[yypt].span)
		}
	| Variable
	| SumExpr
	| '!' SimpleExpr %prec neg
		{

		expr := &ast.UnaryOperationExpr{}
		expr.BaseUnaryExpr.Op = pkast.Operator(opcode.Not)
		expr.BaseUnaryExpr.Expr = $2
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| '~' SimpleExpr %prec neg
		{

		expr := &ast.UnaryOperationExpr{}
		expr.BaseUnaryExpr.Op = pkast.Operator(opcode.BitNeg)
		expr.BaseUnaryExpr.Expr = $2
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| '-' SimpleExpr %prec neg
		{

		expr := &ast.UnaryOperationExpr{}
		expr.BaseUnaryExpr.Op = pkast.Operator(opcode.Minus)
		expr.BaseUnaryExpr.Expr = $2
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| '+' SimpleExpr %prec neg
		{

		expr := &ast.UnaryOperationExpr{}
		expr.BaseUnaryExpr.Op = pkast.Operator(opcode.Plus)
		expr.BaseUnaryExpr.Expr = $2
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| SimpleExpr pipes SimpleExpr
		{

		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, ast.Concat, loc.InvalidSpan())
		expr.BaseCallExpr.Args = []ast.ExprNode{$1, $3}
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| not2 SimpleExpr %prec neg
		{

		expr := &ast.UnaryOperationExpr{}
		expr.BaseUnaryExpr.Op = pkast.Operator(opcode.Not)
		expr.BaseUnaryExpr.Expr = $2
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| SubSelect %prec empty /* Complete nested query parentheses before treating the subquery as a scalar. */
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
	| row '(' ExpressionList ',' Expression ')'
		{

		values := append($3, $5)
		expr := &ast.RowExpr{}
		expr.BaseRowExpr.Items = values
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| exists SubSelect
		{

		sq := $2.(*ast.SubqueryExpr)
		expr := &ast.ExistsSubqueryExpr{}
		expr.Sel = sq
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| binaryType SimpleExpr %prec neg
		{

		// See https://dev.mysql.com/doc/refman/5.7/en/cast-functions.html#operator_binary
		expr := &ast.FuncCastExpr{}
		expr.Expr = $2
		expr.Type = syntaxTypeNode(yylex, ast.NewTypeName("BINARY"), yyS[yypt-1].span)
		expr.FunctionType = ast.CastBinaryOperator
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| builtinCast '(' Expression as CastType ')'
		{

		/* See https://dev.mysql.com/doc/refman/5.7/en/cast-functions.html#function_cast */
		expr := &ast.FuncCastExpr{}
		expr.Expr = $3
		expr.Type = syntaxTypeNode(yylex, $5.(*ast.TypeName), yyS[yypt-1].span)
		expr.FunctionType = ast.CastFunction
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| builtinCast '(' Expression CastTimeZone as CastDatetimeType ')'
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
	| caseKwd ExpressionOpt WhenClauseList ElseOpt end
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
	| convert '(' Expression ',' CastType ')'
		{

		// See https://dev.mysql.com/doc/refman/5.7/en/cast-functions.html#function_convert
		expr := &ast.FuncCastExpr{}
		expr.Expr = $3
		expr.Type = syntaxTypeNode(yylex, $5.(*ast.TypeName), yyS[yypt-1].span)
		expr.FunctionType = ast.CastConvertFunction
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| convert '(' Expression using CharsetName ')'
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
	| defaultKwd '(' ColumnRef ')'
		{

		expr := &ast.DefaultExpr{}
		expr.Name = $3.(*ast.ColumnRef).Name
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| values '(' ColumnRef ')' %prec lowerThanInsertValues
		{

		expr := &ast.ValuesExpr{}
		expr.Column = $3.(*ast.ColumnRef)
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| value '(' ColumnRef ')'
		{

		expr := &ast.ValuesExpr{}
		expr.Column = $3.(*ast.ColumnRef)
		expr.Singular = true
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| ColumnRef jss stringLit
		{

		pathLiteral := stringLiteral(yylex, $3, yyS[yypt].span)
		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, ast.JSONExtract, loc.InvalidSpan())
		expr.BaseCallExpr.Args = []ast.ExprNode{$1, pathLiteral}
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| ColumnRef juss stringLit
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
	distinct
	| distinctRow
	;

SetQuantifier:
	all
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
	| DistinctKeyword all
		{
		$$ = true
		}
	;

FunctionNameConflict:
	ascii
	| charsetKwd
	| coalesce
	| collation
	| dateType
	| database
	| day
	| hour
	| ifKwd
	| format
	| left
	| log
	| microsecond
	| minute
	| month
	| builtinNow
	| quarter
	| repeat
	| replaceKwd
	| reverse
	| right
	| rowCount
	| second
	| timeType
	| timestampType
	| truncate
	| user
	| week
	| yearType
	| uuidType
	;

EmptyParensOpt:
		{

		}
	| '(' ')'
		{

		}
	;

FunctionNameWithOptionalParens:
	currentUser
	| currentDate
	| currentRole
	| utcDate
	;

FunctionNameDatetimePrecision:
	currentTime
	| currentTs
	| localTime
	| localTs
	| utcTime
	| utcTimestamp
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
	| interval '(' Expression ',' ExpressionList ')'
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
	| builtinUser '(' ExpressionListOpt ')'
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
	| builtinCurDate '(' ')'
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
	| charType '(' ExpressionList ')'
		{

		nilVal := syntaxLiteral(yylex, pkast.LiteralNull, "null", loc.InvalidSpan())
		args := $3
		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, ast.CharFunc, yyS[yypt-3].span)
		expr.BaseCallExpr.Args = append(args, nilVal)
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| charType '(' ExpressionList using CharsetName ')'
		{

		charset := stringLiteral(yylex, charsetName($5.(lex.Ident)), yyS[yypt-1].span)
		args := $3
		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, ast.CharFunc, yyS[yypt-5].span)
		expr.BaseCallExpr.Args = append(args, charset)
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| dateType stringLit
		{

		literal := stringLiteral(yylex, $2, yyS[yypt].span)
		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, ast.DateLiteral, yyS[yypt-1].span)
		expr.BaseCallExpr.Args = []ast.ExprNode{literal}
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| timeType stringLit
		{

		literal := stringLiteral(yylex, $2, yyS[yypt].span)
		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, ast.TimeLiteral, yyS[yypt-1].span)
		expr.BaseCallExpr.Args = []ast.ExprNode{literal}
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| timestampType stringLit
		{

		literal := stringLiteral(yylex, $2, yyS[yypt].span)
		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, ast.TimestampLiteral, yyS[yypt-1].span)
		expr.BaseCallExpr.Args = []ast.ExprNode{literal}
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| insertKwd '(' ExpressionListOpt ')'
		{

		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, ast.InsertFunc, yyS[yypt-3].span)
		expr.BaseCallExpr.Args = $3
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| mod '(' BitExpr ',' BitExpr ')'
		{

		expr := &ast.BinaryOperationExpr{}
		expr.BaseBinaryExpr.Op = pkast.Operator(opcode.Mod)
		expr.BaseBinaryExpr.Left = $3
		expr.BaseBinaryExpr.Right = $5
		$$ = expr
		}
	| password '(' ExpressionListOpt ')'
		{

		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, ast.PasswordFunc, yyS[yypt-3].span)
		expr.BaseCallExpr.Args = $3
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	;

FunctionCallNonKeyword:
	weightString '(' Expression WeightStringAsOpt WeightStringLevelOpt ')'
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
	| weightString '(' Expression ',' WeightStringParam ',' WeightStringParam ',' WeightStringParam ')'
		{

		expr := &ast.WeightStringExpr{}
		expr.Expr = $3
		expr.Params = []ast.ExprNode{$5, $7, $9}
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| builtinCurTime '(' FuncDatetimePrecListOpt ')'
		{

		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-3].span)
		expr.BaseCallExpr.Args = $3.([]ast.ExprNode)
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| builtinSysDate '(' FuncDatetimePrecListOpt ')'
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
	| FunctionNameDateArithMultiForms '(' Expression ',' interval Expression TimeUnit ')'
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
	| FunctionNameDateArith '(' Expression ',' interval Expression TimeUnit ')'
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
	| builtinExtract '(' TimeUnit from Expression ')'
		{

		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-5].span)
		expr.BaseCallExpr.Args = []ast.ExprNode{$5}
		expr.Unit = syntaxIdent(yylex, $3, yyS[yypt-3].span)
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| getFormat '(' GetFormatSelector ',' Expression ')'
		{

		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-5].span)
		expr.BaseCallExpr.Args = []ast.ExprNode{$5}
		expr.FormatSelector = syntaxIdent(yylex, $3, yyS[yypt-3].span)
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| builtinPosition '(' BitExpr in Expression ')'
		{

		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-5].span)
		expr.BaseCallExpr.Args = []ast.ExprNode{$3, $5}
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| builtinSubstring '(' Expression ',' Expression ')'
		{

		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-5].span)
		expr.BaseCallExpr.Args = []ast.ExprNode{$3, $5}
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| builtinSubstring '(' Expression from Expression ')'
		{

		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-5].span)
		expr.BaseCallExpr.Args = []ast.ExprNode{$3, $5}
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| builtinSubstring '(' Expression ',' Expression ',' Expression ')'
		{

		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-7].span)
		expr.BaseCallExpr.Args = []ast.ExprNode{$3, $5, $7}
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| builtinSubstring '(' Expression from Expression forKwd Expression ')'
		{

		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-7].span)
		expr.BaseCallExpr.Args = []ast.ExprNode{$3, $5, $7}
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| timestampAdd '(' TimestampUnit ',' Expression ',' Expression ')'
		{

		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-7].span)
		expr.BaseCallExpr.Args = []ast.ExprNode{$5, $7}
		expr.Unit = syntaxIdent(yylex, $3, yyS[yypt-5].span)
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| timestampDiff '(' TimestampUnit ',' Expression ',' Expression ')'
		{

		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-7].span)
		expr.BaseCallExpr.Args = []ast.ExprNode{$5, $7}
		expr.Unit = syntaxIdent(yylex, $3, yyS[yypt-5].span)
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| builtinTrim '(' Expression ')'
		{

		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-3].span)
		expr.BaseCallExpr.Args = []ast.ExprNode{$3}
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| builtinTrim '(' Expression from Expression ')'
		{

		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-5].span)
		expr.BaseCallExpr.Args = []ast.ExprNode{$5, $3}
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| builtinTrim '(' TrimDirection from Expression ')'
		{

		nilVal := syntaxLiteral(yylex, pkast.LiteralNull, "null", loc.InvalidSpan())
		expr := &ast.FuncCallExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-5].span)
		expr.BaseCallExpr.Args = []ast.ExprNode{$5, nilVal}
		expr.TrimDirection = $3.(ast.TrimDirectionType)
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| builtinTrim '(' TrimDirection Expression from Expression ')'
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
	| as charType '(' WeightStringLength ')'
		{

		expr := &ast.WeightStringExpr{}
		expr.CastType = ast.WeightStringCastChar
		expr.Length = $4.(uint64)
		$$ = expr
		}
	| as binaryType '(' WeightStringLength ')'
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
	| level WeightStringLevelList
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
	| level UnsignedInteger '-' UnsignedInteger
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
	| asc
		{
		$$ = 1
		}
	| desc
		{
		$$ = 2
		}
	| reverse
		{
		$$ = 4
		}
	| asc reverse
		{
		$$ = 1 | 4
		}
	| desc reverse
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
	| hexLit
		{
		value, err := hexInteger(yyDollar[1].ident, true)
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
	hexLit
		{
		value, err := hexInteger(yyDollar[1].ident, false)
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
	| hexLit
		{
		value, err := hexInteger(yyDollar[1].ident, true)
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
	dateType
		{
		$$ = strings.ToUpper($1)
		}
	| datetimeType
		{
		$$ = strings.ToUpper($1)
		}
	| timeType
		{
		$$ = strings.ToUpper($1)
		}
	| timestampType
		{
		$$ = strings.ToUpper($1)
		}
	;

FunctionNameDateArith:
	builtinDateAdd
	| builtinDateSub
	;

FunctionNameDateArithMultiForms:
	builtinAddDate
	| builtinSubDate
	;

TrimDirection:
	both
		{
		$$ = ast.TrimBoth
		}
	| leading
		{
		$$ = ast.TrimLeading
		}
	| trailing
		{
		$$ = ast.TrimTrailing
		}
	;

SumExpr:
	avg '(' AggregateQuantifierOpt Expression ')' OverClauseOpt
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
	| builtinBitAnd '(' Expression ')' OverClauseOpt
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
	| builtinBitAnd '(' all Expression ')' OverClauseOpt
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
	| builtinBitOr '(' Expression ')' OverClauseOpt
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
	| builtinBitOr '(' all Expression ')' OverClauseOpt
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
	| builtinBitXor '(' Expression ')' OverClauseOpt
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
	| builtinBitXor '(' all Expression ')' OverClauseOpt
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
	| builtinCount '(' DistinctKeyword ExpressionList ')' OverClauseOpt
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
	| builtinCount '(' all Expression ')' OverClauseOpt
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
	| builtinCount '(' Expression ')' OverClauseOpt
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
	| builtinCount '(' '*' ')' OverClauseOpt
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
	| builtinGroupConcat '(' AggregateQuantifierOpt ExpressionList OrderByClauseOpt GroupConcatSeparatorOpt SelectLimitOpt ')' OverClauseOpt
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
	| builtinJSONArrayAgg '(' AggregateQuantifierOpt Expression OrderByClauseOpt SelectLimitOpt ')' OverClauseOpt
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
	| builtinMax '(' AggregateQuantifierOpt Expression ')' OverClauseOpt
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
	| builtinMin '(' AggregateQuantifierOpt Expression ')' OverClauseOpt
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
	| builtinSum '(' AggregateQuantifierOpt Expression ')' OverClauseOpt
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
	| builtinStddevPop '(' AggregateQuantifierOpt Expression ')' OverClauseOpt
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
	| builtinStddevSamp '(' AggregateQuantifierOpt Expression ')' OverClauseOpt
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
	| builtinVarPop '(' AggregateQuantifierOpt Expression ')' OverClauseOpt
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
	| builtinVarSamp '(' AggregateQuantifierOpt Expression ')' OverClauseOpt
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
	| separator stringLit
		{
		$$ = stringLiteral(yylex, $2, yyS[yypt].span)
		}
	;

FunctionCallGeneric:
	identifier '(' ExpressionListOpt ')' %prec lowerThanWithin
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
	| identifier '(' ExpressionListOpt ')' OverClause
		{

		expr := &ast.WindowFuncExpr{}
		expr.BaseCallExpr.Name = functionName(yylex, $1, yyS[yypt-4].span)
		expr.BaseCallExpr.Args = $3
		expr.Spec = $5.(ast.WindowSpec)
		$$ = expr

		$$.(ast.ExprNode).SetSpan(yyVAL.span)
		}
	| identifier '(' ExpressionListOpt ')' within group '(' WithinGroupOrderBy ')' OverClause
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
	| '(' intLit ')'
		{
		expr := numericLiteral(yylex, $2, yyS[yypt-1].span)
		$$ = expr
		}
	;

TimeUnit:
	microsecond
		{
		$$ = strings.ToUpper($1)
		}
	| second
		{
		$$ = strings.ToUpper($1)
		}
	| minute
		{
		$$ = strings.ToUpper($1)
		}
	| hour
		{
		$$ = strings.ToUpper($1)
		}
	| day
		{
		$$ = strings.ToUpper($1)
		}
	| week
		{
		$$ = strings.ToUpper($1)
		}
	| month
		{
		$$ = strings.ToUpper($1)
		}
	| quarter
		{
		$$ = strings.ToUpper($1)
		}
	| yearType
		{
		$$ = strings.ToUpper($1)
		}
	| secondMicrosecond
		{
		$$ = strings.ToUpper($1)
		}
	| minuteMicrosecond
		{
		$$ = strings.ToUpper($1)
		}
	| minuteSecond
		{
		$$ = strings.ToUpper($1)
		}
	| hourMicrosecond
		{
		$$ = strings.ToUpper($1)
		}
	| hourSecond
		{
		$$ = strings.ToUpper($1)
		}
	| hourMinute
		{
		$$ = strings.ToUpper($1)
		}
	| dayMicrosecond
		{
		$$ = strings.ToUpper($1)
		}
	| daySecond
		{
		$$ = strings.ToUpper($1)
		}
	| dayMinute
		{
		$$ = strings.ToUpper($1)
		}
	| dayHour
		{
		$$ = strings.ToUpper($1)
		}
	| yearMonth
		{
		$$ = strings.ToUpper($1)
		}
	;

TimestampUnit:
	microsecond
		{
		$$ = strings.ToUpper($1)
		}
	| second
		{
		$$ = strings.ToUpper($1)
		}
	| minute
		{
		$$ = strings.ToUpper($1)
		}
	| hour
		{
		$$ = strings.ToUpper($1)
		}
	| day
		{
		$$ = strings.ToUpper($1)
		}
	| week
		{
		$$ = strings.ToUpper($1)
		}
	| month
		{
		$$ = strings.ToUpper($1)
		}
	| quarter
		{
		$$ = strings.ToUpper($1)
		}
	| yearType
		{
		$$ = strings.ToUpper($1)
		}
	| identifier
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
	identifier
	| UnReservedKeyword
	| NotKeywordToken
	;

ExpressionList:
	Expression %prec lowerThanComma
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
	intLit
		{
		expr := numericLiteral(yylex, $1, yyS[yypt].span)
		$$ = []ast.ExprNode{expr}
		}
	;

BoolPri:
	BoolPri IsOrNotOp null %prec is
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
	| BoolPri CompareOp PredicateExpr %prec eq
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
	| BoolPri CompareOp AnyOrAll SubSelect %prec eq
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
	| BoolPri CompareOp AnyOrAll '(' ValuesStmt ')' %prec eq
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
	| BoolPri CompareOp singleAtIdentifier assignmentEq PredicateExpr %prec assignmentEq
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
	ge
		{
		$$ = opcode.GE
		}
	| '>'
		{
		$$ = opcode.GT
		}
	| le
		{
		$$ = opcode.LE
		}
	| '<'
		{
		$$ = opcode.LT
		}
	| neq
		{
		$$ = opcode.NE
		}
	| neqSynonym
		{
		$$ = opcode.NE
		}
	| eq
		{
		$$ = opcode.EQ
		}
	| nulleq
		{
		$$ = opcode.NullEQ
		}
	;

BetweenOrNotOp:
	between
		{
		$$ = true
		}
	| not between
		{
		$$ = false
		}
	;

IsOrNotOp:
	is
		{
		$$ = true
		}
	| is not
		{
		$$ = false
		}
	;

InOrNotOp:
	in
		{
		$$ = true
		}
	| not in
		{
		$$ = false
		}
	;

LikeOrNotOp:
	like
		{
		$$ = true
		}
	| not like
		{
		$$ = false
		}
	;

RegexpOrNotOp:
	RegexpKeyword
		{
		$$ = true
		}
	| not RegexpKeyword
		{
		$$ = false
		}
	;

AnyOrAll:
	any
		{
		$$ = false
		}
	| some
		{
		$$ = false
		}
	| all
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
	| BitExpr BetweenOrNotOp BitExpr and PredicateExpr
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
	| BitExpr LikeOrNotOp Expression LikeEscapeOpt %prec like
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
	| BitExpr RegexpOrNotOp Expression %prec regexpKwd
		{

		expr := &ast.PatternRegexpExpr{}
		expr.Expr = $1
		expr.Pattern = $3
		expr.Not = !$2.(bool)
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	/* https://dev.mysql.com/doc/refman/8.0/en/json-search-functions.html#operator_member-of */
	| BitExpr memberKwd of '(' SimpleExpr ')' %prec memberKwd
		{

		expr := &ast.MemberOfExpr{}
		expr.Value = $1
		expr.Array = $5
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	/* https://dev.mysql.com/doc/refman/8.0/en/string-functions.html#operator_sounds-like */
	| BitExpr sounds like BitExpr %prec sounds
		{

		expr := &ast.SoundsLikeExpr{}
		expr.Expr = $1
		expr.Pattern = $4
		$$ = expr

		$$.SetSpan(yyVAL.span)
		}
	| BitExpr %prec empty
	;

RegexpKeyword:
	regexpKwd
	| rlike
	;

LikeEscapeOpt:
	%prec empty
		{
		$$ = (ast.ExprNode)(nil)
		}
	| escape SimpleExpr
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
	| in natural language mode
		{
		$$ = 0
		}
	| in booleanType mode
		{
		$$ = 1
		}
	| with query expansion
		{
		$$ = 2
		}
	| in natural language mode with query expansion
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
	geometryType
		{
		$$ = ast.NewTypeName("GEOMETRY")
		}
	| pointType
		{
		$$ = ast.NewTypeName("POINT")
		}
	| lineStringType
		{
		$$ = ast.NewTypeName("LINESTRING")
		}
	| polygonType
		{
		$$ = ast.NewTypeName("POLYGON")
		}
	| multiPointType
		{
		$$ = ast.NewTypeName("MULTIPOINT")
		}
	| multiLineStringType
		{
		$$ = ast.NewTypeName("MULTILINESTRING")
		}
	| multiPolygonType
		{
		$$ = ast.NewTypeName("MULTIPOLYGON")
		}
	| geometryCollectionType
		{
		$$ = ast.NewTypeName("GEOMETRYCOLLECTION")
		}
	;

SpatialFunctionName:
	geometryType
	| pointType
	| lineStringType
	| polygonType
	| multiPointType
	| multiLineStringType
	| multiPolygonType
	| geometryCollectionType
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
	tinyIntType
		{
		$$ = mysql.TypeTiny
		}
	| smallIntType
		{
		$$ = mysql.TypeShort
		}
	| mediumIntType
		{
		$$ = mysql.TypeInt24
		}
	| intType
		{
		$$ = mysql.TypeLong
		}
	| int1Type
		{
		$$ = mysql.TypeTiny
		}
	| int2Type
		{
		$$ = mysql.TypeShort
		}
	| int3Type
		{
		$$ = mysql.TypeInt24
		}
	| int4Type
		{
		$$ = mysql.TypeLong
		}
	| int8Type
		{
		$$ = mysql.TypeLonglong
		}
	| integerType
		{
		$$ = mysql.TypeLong
		}
	| bigIntType
		{
		$$ = mysql.TypeLonglong
		}
	| long
		{
		// MariaDB accepts bare LONG as a column type (BIGINT).
		$$ = mysql.TypeLonglong
		}
	;

BooleanType:
	boolType
		{
		$$ = mysql.TypeTiny
		}
	| booleanType
		{
		$$ = mysql.TypeTiny
		}
	;

IntegerKeywordOpt:
		{

		}
	| integerType
	| intType
	;

FixedPointType:
	decimalType
		{
		$$ = mysql.TypeNewDecimal
		}
	| numericType
		{
		$$ = mysql.TypeNewDecimal
		}
	;

FloatingPointType:
	floatType
		{
		$$ = mysql.TypeFloat
		}
	| realType
		{
		if yyGetParser(yylex).lexer.GetSQLMode().HasRealAsFloatMode() {
			$$ = mysql.TypeFloat
		} else {
			$$ = mysql.TypeDouble
		}
		}
	| doubleType
		{
		$$ = mysql.TypeDouble
		}
	| doubleType precisionType
		{
		$$ = mysql.TypeDouble
		}
	;

BitValueType:
	bitType
		{
		$$ = mysql.TypeBit
		}
	;

StringType:
	charType FieldLen CharacterTypeModifiersOpt
		{
		typeName := ast.NewTypeName("CHAR")
		typeName.Modifiers = typeModifiers($2.(*pkast.BaseLiteralExpr))
		typeName.Charset = $3.(*ast.OptBinary).Charset
		typeName.Binary = $3.(*ast.OptBinary).IsBinary
		$$ = typeName
		}
	| charType CharacterTypeModifiersOpt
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
	| binaryType FieldLenOpt
		{
		typeName := ast.NewTypeName("BINARY")
		typeName.Modifiers = typeModifiers($2.(*pkast.BaseLiteralExpr))
		$$ = typeName
		}
	| varbinaryType FieldLen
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
	| enum '(' StringList ')' TypeCharsetClauseOpt
		{
		$$ = ast.NewTypeName("ENUM")
		$$.(*ast.TypeName).Modifiers = typeModifiers($3.([]*pkast.BaseLiteralExpr)...)
		$$.(*ast.TypeName).Charset = $5.(lex.Ident)
		}
	| set '(' StringList ')' TypeCharsetClauseOpt
		{
		$$ = ast.NewTypeName("SET")
		$$.(*ast.TypeName).Modifiers = typeModifiers($3.([]*pkast.BaseLiteralExpr)...)
		$$.(*ast.TypeName).Charset = $5.(lex.Ident)
		}
	| jsonType
		{
		$$ = ast.NewTypeName("JSON")
		}
	| uuidType
		{
		$$ = ast.NewTypeName("UUID")
		}
	| inet4Type
		{
		$$ = ast.NewTypeName("INET4")
		}
	| inet6Type
		{
		$$ = ast.NewTypeName("INET6")
		}
	;

Varchar:
	varcharType
	;

BlobType:
	tinyblobType
		{
		$$ = ast.NewTypeName("TINYBLOB")
		}
	| blobType FieldLenOpt
		{
		typeName := ast.NewTypeName("BLOB")
		typeName.Modifiers = typeModifiers($2.(*pkast.BaseLiteralExpr))
		$$ = typeName
		}
	| mediumblobType
		{
		$$ = ast.NewTypeName("MEDIUMBLOB")
		}
	| longblobType
		{
		$$ = ast.NewTypeName("LONGBLOB")
		}
	;

TextType:
	tinytextType
		{
		$$ = ast.NewTypeName("TINYTEXT")
		}
	| textType FieldLenOpt
		{
		typeName := ast.NewTypeName("TEXT")
		typeName.Modifiers = typeModifiers($2.(*pkast.BaseLiteralExpr))
		$$ = typeName
		}
	| mediumtextType
		{
		$$ = ast.NewTypeName("MEDIUMTEXT")
		}
	| longtextType
		{
		$$ = ast.NewTypeName("LONGTEXT")
		}
	| long varcharType
		{
		$$ = ast.NewTypeName("MEDIUMTEXT")
		}
	| long byteType
		{
		$$ = ast.NewTypeName("LONGTEXT")
		}
	;

DateAndTimeType:
	dateType
		{
		$$ = ast.NewTypeName("DATE")
		}
	| datetimeType FieldLenOpt
		{
		typeName := ast.NewTypeName("DATETIME")
		typeName.Modifiers = typeModifiers($2.(*pkast.BaseLiteralExpr))
		$$ = typeName
		}
	| timestampType FieldLenOpt
		{
		typeName := ast.NewTypeName("TIMESTAMP")
		typeName.Modifiers = typeModifiers($2.(*pkast.BaseLiteralExpr))
		$$ = typeName
		}
	| timeType FieldLenOpt
		{
		typeName := ast.NewTypeName("TIME")
		typeName.Modifiers = typeModifiers($2.(*pkast.BaseLiteralExpr))
		$$ = typeName
		}
	| yearType YearLenOpt NumericTypeOptionListOpt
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
	/* EMPTY */ %prec empty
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
	/* EMPTY */ %prec empty
		{
		$$ = (*pkast.BaseLiteralExpr)(nil)
		}
	| FieldLen
		{
		$$ = $1.(*pkast.BaseLiteralExpr)
		}
	| '(' decLit ')'
		{
		$$ = (*pkast.BaseLiteralExpr)(nil)
		}
	;

NumericTypeOption:
	unsigned
		{

		typeOpt := &ast.TypeOpt{}
		typeOpt.IsUnsigned = true
		$$ = typeOpt
		}
	| signed
		{

		typeOpt := &ast.TypeOpt{}
		typeOpt.IsUnsigned = false
		$$ = typeOpt
		}
	| zerofill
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
	/* EMPTY */ %prec empty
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
	| binaryType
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
	prepare Identifier from PrepareSQL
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
	/* EMPTY */ stringLit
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
	execute Identifier ExecuteUsingOpt
		{

		stmt := &ast.ExecuteStmt{}
		stmt.Name = syntaxIdent(yylex, $2, yyS[yypt-1].span)
		stmt.UsingVars = $3.([]ast.ExprNode)

		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	| execute immediate Expression ExecuteUsingOpt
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
	| using ExecuteUsingList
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
	DeallocateKeyword prepare Identifier
		{

		stmt := &ast.DeallocateStmt{}
		stmt.Name = syntaxIdent(yylex, $3, yyS[yypt].span)

		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	;

DeallocateKeyword:
	deallocate
	| drop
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
	truncate TableOpt TableName
		{

		stmt := &ast.TruncateTableStmt{}
		stmt.Table = $3.(*ast.TableName)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

RowFormat:
	rowFormat EqOpt defaultKwd
		{
		$$ = ast.RowFormatDefault
		}
	| rowFormat EqOpt dynamic
		{
		$$ = ast.RowFormatDynamic
		}
	| rowFormat EqOpt fixed
		{
		$$ = ast.RowFormatFixed
		}
	| rowFormat EqOpt compressed
		{
		$$ = ast.RowFormatCompressed
		}
	| rowFormat EqOpt redundant
		{
		$$ = ast.RowFormatRedundant
		}
	| rowFormat EqOpt compact
		{
		$$ = ast.RowFormatCompact
		}
	| rowFormat EqOpt tokudbDefault
		{
		$$ = ast.TokuDBRowFormatDefault
		}
	| rowFormat EqOpt tokudbFast
		{
		$$ = ast.TokuDBRowFormatFast
		}
	| rowFormat EqOpt tokudbSmall
		{
		$$ = ast.TokuDBRowFormatSmall
		}
	| rowFormat EqOpt tokudbZlib
		{
		$$ = ast.TokuDBRowFormatZlib
		}
	| rowFormat EqOpt tokudbQuickLZ
		{
		$$ = ast.TokuDBRowFormatQuickLZ
		}
	| rowFormat EqOpt tokudbLzma
		{
		$$ = ast.TokuDBRowFormatLzma
		}
	| rowFormat EqOpt tokudbSnappy
		{
		$$ = ast.TokuDBRowFormatSnappy
		}
	| rowFormat EqOpt tokudbUncompressed
		{
		$$ = ast.TokuDBRowFormatUncompressed
		}
	;

TableOpt:
	/* EMPTY */
		{

		}
	| tableKwd
	;

LockType:
	read
	| read local
	| write
	;

TableLockList:
	TableLock
	| TableLockList ',' TableLock
	;

// Kill Statement
// See https://dev.mysql.com/doc/refman/5.7/en/kill.html
KillStmt:
	kill KillTargetOpt Expression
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
	/* EMPTY */ %prec empty
		{
		$$ = false
		}
	| connection
		{
		$$ = false
		}
	| query
		{
		$$ = true
		}
	;

// Replication and administration statements.
// Each production follows the syntax documented by MySQL 8.0/8.4 and
// MariaDB; the corresponding manual page is linked above the rule.
/* https://dev.mysql.com/doc/refman/8.0/en/start-slave.html */
ReplicaControlStmt:
	start slave ReplicaStartSuffix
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
	| start replica ReplicaStartSuffix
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
	| stop slave ReplicaStopSuffix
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
	| stop replica ReplicaStopSuffix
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
	| start all slaves ReplicaThreadOpt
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
	| start all replicas ReplicaThreadOpt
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
	| stop all slaves ReplicaThreadOpt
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
	| stop all replicas ReplicaThreadOpt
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
	| stringLit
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
	ioThread
		{
		$$ = "IO_THREAD"
		}
	| sqlThread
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
	until ReplicaUntilFileOptions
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
	| until sqlBeforeGTIDs eq stringLit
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
	| until sqlAfterGTIDs eq stringLit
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
	| until sqlAfterMTSGaps
		{

		suffix := &ast.ReplicaSuffix{}
		suffix.UntilAfterGaps = true
		$$ = suffix
		}
	/* https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/replication-statements/start-replica */
	| until masterGTIDPos eq stringLit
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
	user eq stringLit ReplicaPasswordOpt ReplicaDefaultAuthOpt ReplicaPluginDirOpt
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
	| password eq stringLit ReplicaDefaultAuthOpt ReplicaPluginDirOpt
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
	| defaultAuth eq stringLit ReplicaPluginDirOpt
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
	| pluginDir eq stringLit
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
	| password eq stringLit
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
	| defaultAuth eq stringLit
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
	| pluginDir eq stringLit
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
	forKwd channel stringLit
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
	| forKwd channel stringLit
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
	change master ReplicationLiteralMode ReplicaConnectionNameOpt to ReplicationOptionList ReplicaChannelOpt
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
	| change replication source ReplicationLiteralMode to ReplicationOptionList ReplicaChannelOpt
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
		yylex.(*Scanner).replicationNumbers = true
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
	ReplicationStringOptionName eq stringLit
		{

		var name lex.Ident = syntaxIdent(yylex, $1, yyS[yypt-2].span)
		var value ast.ExprNode = stringLiteral(yylex, $3, yyS[yypt].span)

		replicationOption := &ast.ReplicationOption{}
		replicationOption.Name = name
		replicationOption.Expr = value
		$$ = (*ast.ReplicationOption)(replicationOption)

		$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| ReplicationTLSCipherSuitesOptionName eq ReplicationStringOrNullValue
		{

		var name lex.Ident = syntaxIdent(yylex, $1, yyS[yypt-2].span)
		var value ast.ExprNode = $3

		replicationOption := &ast.ReplicationOption{}
		replicationOption.Name = name
		replicationOption.Expr = value
		$$ = (*ast.ReplicationOption)(replicationOption)

		$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| ReplicationNumericOptionName eq ReplicationUnsignedValue
		{

		var name lex.Ident = syntaxIdent(yylex, $1, yyS[yypt-2].span)
		var value ast.ExprNode = $3

		replicationOption := &ast.ReplicationOption{}
		replicationOption.Name = name
		replicationOption.Expr = value
		$$ = (*ast.ReplicationOption)(replicationOption)

		$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| sourceHeartbeatPeriod eq ReplicationNumber
		{

		var name lex.Ident = syntaxIdent(yylex, $1, yyS[yypt-2].span)
		var value ast.ExprNode = $3

		replicationOption := &ast.ReplicationOption{}
		replicationOption.Name = name
		replicationOption.Expr = value
		$$ = (*ast.ReplicationOption)(replicationOption)

		$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| ReplicationBooleanOptionName eq ReplicationUnsignedValue
		{

		var name lex.Ident = syntaxIdent(yylex, $1, yyS[yypt-2].span)
		var value ast.ExprNode = $3

		replicationOption := &ast.ReplicationOption{}
		replicationOption.Name = name
		replicationOption.Expr = value
		$$ = (*ast.ReplicationOption)(replicationOption)

		$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| requireRowFormat eq ReplicationBinaryValue
		{

		var name lex.Ident = syntaxIdent(yylex, $1, yyS[yypt-2].span)
		var value ast.ExprNode = $3

		replicationOption := &ast.ReplicationOption{}
		replicationOption.Name = name
		replicationOption.Expr = value
		$$ = (*ast.ReplicationOption)(replicationOption)

		$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| ReplicationStrictBinaryOptionName eq ReplicationStrictBinaryValue
		{

		var name lex.Ident = syntaxIdent(yylex, $1, yyS[yypt-2].span)
		var value ast.ExprNode = $3

		replicationOption := &ast.ReplicationOption{}
		replicationOption.Name = name
		replicationOption.Expr = value
		$$ = (*ast.ReplicationOption)(replicationOption)

		$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| ReplicationIDListOptionName eq '(' ReplicationIDListOpt ')'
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
	| requireTablePrimaryKeyCheck eq ReplicationPrimaryKeyCheckValue
		{

		var name lex.Ident = syntaxIdent(yylex, $1, yyS[yypt-2].span)
		var value ast.ExprNode = $3

		replicationOption := &ast.ReplicationOption{}
		replicationOption.Name = name
		replicationOption.Expr = value
		$$ = (*ast.ReplicationOption)(replicationOption)

		$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| assignGTIDsToAnonymousTransactions eq ReplicationAssignGTIDValue
		{

		var name lex.Ident = syntaxIdent(yylex, $1, yyS[yypt-2].span)
		var value ast.ExprNode = $3

		replicationOption := &ast.ReplicationOption{}
		replicationOption.Name = name
		replicationOption.Expr = value
		$$ = (*ast.ReplicationOption)(replicationOption)

		$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| privilegeChecksUser eq ReplicationPrivilegeValue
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
	| ReplicationStringDefaultOptionName eq ReplicationStringOrDefaultValue
		{

		var name lex.Ident = syntaxIdent(yylex, $1, yyS[yypt-2].span)
		var value ast.ExprNode = $3

		replicationOption := &ast.ReplicationOption{}
		replicationOption.Name = name
		replicationOption.Expr = value
		$$ = (*ast.ReplicationOption)(replicationOption)

		$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| ReplicationNumericDefaultOptionName eq ReplicationUnsignedOrDefaultValue
		{

		var name lex.Ident = syntaxIdent(yylex, $1, yyS[yypt-2].span)
		var value ast.ExprNode = $3

		replicationOption := &ast.ReplicationOption{}
		replicationOption.Name = name
		replicationOption.Expr = value
		$$ = (*ast.ReplicationOption)(replicationOption)

		$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| masterHeartbeatPeriod eq ReplicationNumberOrDefaultValue
		{

		var name lex.Ident = syntaxIdent(yylex, $1, yyS[yypt-2].span)
		var value ast.ExprNode = $3

		replicationOption := &ast.ReplicationOption{}
		replicationOption.Name = name
		replicationOption.Expr = value
		$$ = (*ast.ReplicationOption)(replicationOption)

		$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| ReplicationMariaBooleanDefaultOptionName eq ReplicationBoolOrDefaultValue
		{

		var name lex.Ident = syntaxIdent(yylex, $1, yyS[yypt-2].span)
		var value ast.ExprNode = $3

		replicationOption := &ast.ReplicationOption{}
		replicationOption.Name = name
		replicationOption.Expr = value
		$$ = (*ast.ReplicationOption)(replicationOption)

		$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| ReplicationMariaBooleanOptionName eq ReplicationBoolValue
		{

		var name lex.Ident = syntaxIdent(yylex, $1, yyS[yypt-2].span)
		var value ast.ExprNode = $3

		replicationOption := &ast.ReplicationOption{}
		replicationOption.Name = name
		replicationOption.Expr = value
		$$ = (*ast.ReplicationOption)(replicationOption)

		$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| masterUseGTID eq ReplicationUseGTIDValue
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
	masterHost
	| sourceHost
	| masterBind
	| sourceBind
	| masterUser
	| sourceUser
	| masterPassword
	| sourcePassword
	| sourceSSLCA
	| sourceSSLCAPath
	| sourceSSLCert
	| sourceSSLCipher
	| sourceSSLKey
	| sourceSSLCRL
	| sourceSSLCRLPath
	| masterTLSVersion
	| sourceTLSVersion
	| masterPublicKeyPath
	| sourcePublicKeyPath
	| networkNamespace
	| masterCompressionAlgorithms
	| sourceCompressionAlgorithms
	;

/* https://dev.mysql.com/doc/refman/8.0/en/change-master-to.html */
/* https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/replication-statements/change-master-to */
ReplicationStringDefaultOptionName:
	masterSSLCA
	| masterSSLCAPath
	| masterSSLCert
	| masterSSLCipher
	| masterSSLKey
	| masterSSLCRL
	| masterSSLCRLPath
	;

/* https://dev.mysql.com/doc/refman/8.4/en/change-replication-source-to.html */
/* https://dev.mysql.com/doc/refman/8.0/en/change-master-to.html */
ReplicationTLSCipherSuitesOptionName:
	masterTLSCipherSuites
	| sourceTLSCipherSuites
	;

/* https://dev.mysql.com/doc/refman/8.4/en/change-replication-source-to.html */
/* https://dev.mysql.com/doc/refman/8.0/en/change-master-to.html */
ReplicationNumericOptionName:
	masterPort
	| sourcePort
	| sourceConnectRetry
	| sourceRetryCount
	| masterDelay
	| sourceDelay
	| masterZstdCompressionLevel
	| sourceZstdCompressionLevel
	;

/* https://dev.mysql.com/doc/refman/8.0/en/change-master-to.html */
/* https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/replication-statements/change-master-to */
ReplicationNumericDefaultOptionName:
	masterConnectRetry
	| masterRetryCount
	;

/* https://dev.mysql.com/doc/refman/8.4/en/change-replication-source-to.html */
/* https://dev.mysql.com/doc/refman/8.0/en/change-master-to.html */
ReplicationBooleanOptionName:
	sourceSSL
	| sourceSSLVerifyServerCert
	| masterAutoPosition
	| sourceAutoPosition
	| getMasterPublicKey
	| getSourcePublicKey
	;

/* https://dev.mysql.com/doc/refman/8.0/en/change-master-to.html */
/* https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/replication-statements/change-master-to */
ReplicationMariaBooleanDefaultOptionName:
	masterSSL
	| masterSSLVerifyServerCert
	;

/* https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/replication-statements/change-master-to */
/* https://github.com/MariaDB/server/blob/12.3/sql/lex.h */
ReplicationMariaBooleanOptionName:
	masterDemoteToSlave
	| masterDemoteToReplica
	;

/* https://dev.mysql.com/doc/refman/8.4/en/change-replication-source-to.html */
ReplicationStrictBinaryOptionName:
	gtidOnly
	| sourceConnectionAutoFailover
	;

/* https://dev.mysql.com/doc/refman/8.4/en/change-replication-source-to.html */
/* https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/replication-statements/change-master-to */
ReplicationIDListOptionName:
	ignoreServerIDs
	| doDomainIDs
	| ignoreDomainIDs
	;

/* https://dev.mysql.com/doc/refman/8.4/en/change-replication-source-to.html */
ReplicationStringOrNullValue:
	stringLit
		{
		$$ = stringLiteral(yylex, $1, yyS[yypt].span)
		}
	| null
		{
		$$ = syntaxLiteral(yylex, pkast.LiteralNull, "null", yyS[yypt].span)
		}
	;

/* https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/replication-statements/change-master-to */
ReplicationStringOrDefaultValue:
	stringLit
		{
		$$ = stringLiteral(yylex, $1, yyS[yypt].span)
		}
	| defaultKwd
		{
		$$ = &ast.DefaultExpr{}
		}
	;

/* https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/replication-statements/change-master-to */
ReplicationNumberOrDefaultValue:
	ReplicationNumber
	| defaultKwd
		{
		$$ = &ast.DefaultExpr{}
		}
	;

/* https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/replication-statements/change-master-to */
ReplicationUnsignedOrDefaultValue:
	ReplicationUnsignedValue
	| defaultKwd
		{
		$$ = &ast.DefaultExpr{}
		}
	;

/* https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/replication-statements/change-master-to */
ReplicationBoolOrDefaultValue:
	ReplicationBoolValue
	| defaultKwd
		{
		$$ = &ast.DefaultExpr{}
		}
	;

/* https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/replication-statements/change-master-to */
ReplicationBoolValue:
	ReplicationUnsignedValue
	| trueKwd
		{
		$$ = syntaxLiteral(yylex, pkast.LiteralBoolean, "true", yyS[yypt].span)
		}
	| falseKwd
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
		$$ = replicationUnsignedNumber(yyDollar[1].ident, yyS[yypt].span)
		}
	/* MariaDB additionally accepts a leading '+'.
   https://github.com/MariaDB/server/blob/12.3/sql/sql_yacc.yy
   https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/replication-statements/change-master-to */
	| '+' NumLiteral
		{

		expr := &ast.UnaryOperationExpr{}
		expr.BaseUnaryExpr.Op = pkast.Operator(opcode.Plus)
		expr.BaseUnaryExpr.Expr = replicationUnsignedNumber(yyDollar[2].ident, yyS[yypt].span)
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
	hexLit
		{
		value, err := replicationHexNumber($1, yyDollar[1].ident, yyS[yypt].span)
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
	streamKwd
		{

		replicationOptionValue := &ast.ReplicationOptionValue{}
		replicationOptionValue.Keyword = "STREAM"
		$$ = replicationOptionValue

		$$.(*ast.ReplicationOptionValue).SetSpan(yyVAL.span)
		}
	| on
		{

		replicationOptionValue := &ast.ReplicationOptionValue{}
		replicationOptionValue.Keyword = "ON"
		$$ = replicationOptionValue

		$$.(*ast.ReplicationOptionValue).SetSpan(yyVAL.span)
		}
	| off
		{

		replicationOptionValue := &ast.ReplicationOptionValue{}
		replicationOptionValue.Keyword = "OFF"
		$$ = replicationOptionValue

		$$.(*ast.ReplicationOptionValue).SetSpan(yyVAL.span)
		}
	| generateKwd
		{

		replicationOptionValue := &ast.ReplicationOptionValue{}
		replicationOptionValue.Keyword = "GENERATE"
		$$ = replicationOptionValue

		$$.(*ast.ReplicationOptionValue).SetSpan(yyVAL.span)
		}
	;

/* https://dev.mysql.com/doc/refman/8.4/en/change-replication-source-to.html */
ReplicationAssignGTIDValue:
	off
		{

		replicationOptionValue := &ast.ReplicationOptionValue{}
		replicationOptionValue.Keyword = "OFF"
		$$ = replicationOptionValue

		$$.(*ast.ReplicationOptionValue).SetSpan(yyVAL.span)
		}
	| local
		{

		replicationOptionValue := &ast.ReplicationOptionValue{}
		replicationOptionValue.Keyword = "LOCAL"
		$$ = replicationOptionValue

		$$.(*ast.ReplicationOptionValue).SetSpan(yyVAL.span)
		}
	| stringLit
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
	| null
		{
		$$ = syntaxLiteral(yylex, pkast.LiteralNull, "null", yyS[yypt].span)
		}
	;

/* https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/replication-statements/change-master-to */
ReplicationUseGTIDValue:
	no
		{

		replicationOptionValue := &ast.ReplicationOptionValue{}
		replicationOptionValue.Keyword = "NO"
		$$ = replicationOptionValue

		$$.(*ast.ReplicationOptionValue).SetSpan(yyVAL.span)
		}
	| currentPos
		{

		replicationOptionValue := &ast.ReplicationOptionValue{}
		replicationOptionValue.Keyword = "CURRENT_POS"
		$$ = replicationOptionValue

		$$.(*ast.ReplicationOptionValue).SetSpan(yyVAL.span)
		}
	| slavePos
		{

		replicationOptionValue := &ast.ReplicationOptionValue{}
		replicationOptionValue.Keyword = "SLAVE_POS"
		$$ = replicationOptionValue

		$$.(*ast.ReplicationOptionValue).SetSpan(yyVAL.span)
		}
	/* https://github.com/MariaDB/server/blob/12.3/sql/lex.h */ /* https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/replication-statements/change-master-to */
	| replicaPos
		{

		replicationOptionValue := &ast.ReplicationOptionValue{}
		replicationOptionValue.Keyword = "REPLICA_POS"
		$$ = replicationOptionValue

		$$.(*ast.ReplicationOptionValue).SetSpan(yyVAL.span)
		}
	| defaultKwd
		{
		$$ = &ast.DefaultExpr{}
		}
	;

/* https://dev.mysql.com/doc/refman/8.4/en/change-replication-source-to.html */
/* https://dev.mysql.com/doc/refman/8.0/en/change-master-to.html */
ReplicationFileOption:
	ReplicationLogFileOptionName eq stringLit
		{

		var name lex.Ident = syntaxIdent(yylex, $1, yyS[yypt-2].span)
		var value ast.ExprNode = stringLiteral(yylex, $3, yyS[yypt].span)

		replicationOption := &ast.ReplicationOption{}
		replicationOption.Name = name
		replicationOption.Expr = value
		$$ = (*ast.ReplicationOption)(replicationOption)

		$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| masterLogPos eq ReplicationUnsignedNumber
		{

		var name lex.Ident = syntaxIdent(yylex, $1, yyS[yypt-2].span)
		var value ast.ExprNode = $3

		replicationOption := &ast.ReplicationOption{}
		replicationOption.Name = name
		replicationOption.Expr = value
		$$ = (*ast.ReplicationOption)(replicationOption)

		$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| sourceLogPos eq ReplicationUnsignedNumber
		{

		var name lex.Ident = syntaxIdent(yylex, $1, yyS[yypt-2].span)
		var value ast.ExprNode = $3

		replicationOption := &ast.ReplicationOption{}
		replicationOption.Name = name
		replicationOption.Expr = value
		$$ = (*ast.ReplicationOption)(replicationOption)

		$$.(*ast.ReplicationOption).SetSpan(yyVAL.span)
		}
	| relayLogPos eq ReplicationUnsignedValue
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
	masterLogFile
	| sourceLogFile
	| relayLogFile
	;

/* https://dev.mysql.com/doc/refman/8.0/en/reset.html */
ResetStmt:
	reset ResetOptionList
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
	| reset persist
		{

		stmt := &ast.ResetStmt{}
		stmt.Tp = ast.ResetPersist
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| reset persist ResetPersistName
		{

		stmt := &ast.ResetStmt{}
		stmt.Tp = ast.ResetPersist
		stmt.PersistName = $3.(ast.QualifiedName)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| reset persist ifKwd exists ResetPersistName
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
	master
		{

		stmt := &ast.ResetStmt{}
		stmt.Tp = ast.ResetMaster
		$$ = stmt

		$$.(*ast.ResetStmt).SetSpan(yyVAL.span)
		}
	| master to NUM
		{

		stmt := &ast.ResetStmt{}
		stmt.Tp = ast.ResetMaster
		stmt.Args = []ast.ExprNode{numericLiteral(yylex, $3, yyS[yypt].span)}
		$$ = stmt

		$$.(*ast.ResetStmt).SetSpan(yyVAL.span)
		}
	/* https://dev.mysql.com/doc/refman/8.0/en/reset-slave.html */
	| slave ResetAllOpt ChannelOpt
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
	| replica ResetAllOpt ChannelOpt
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
	| binaryType logs and gtids
		{

		stmt := &ast.ResetStmt{}
		stmt.Tp = ast.ResetBinaryLogsAndGTIDs
		$$ = stmt

		$$.(*ast.ResetStmt).SetSpan(yyVAL.span)
		}
	| binaryType logs and gtids to NUM
		{

		stmt := &ast.ResetStmt{}
		stmt.Tp = ast.ResetBinaryLogsAndGTIDs
		stmt.Args = []ast.ExprNode{numericLiteral(yylex, $6, yyS[yypt].span)}
		$$ = stmt

		$$.(*ast.ResetStmt).SetSpan(yyVAL.span)
		}
	/* https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/reset */
	| query cache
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
	| all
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
	| defaultKwd '.' Identifier
		{
		$$ = syntaxName(syntaxIdent(yylex, "default", yyS[yypt-2].span), syntaxIdent(yylex, $3, yyS[yypt].span))
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/shutdown.html */
ShutdownStmt:
	shutdown
		{
		$$ = &ast.ShutdownStmt{}
		$$.SetSpan(yyVAL.span)
		}
	/* https://mariadb.com/docs/server/reference/sql-statements/administrative-sql-statements/shutdown */
	| shutdown wait forKwd all slaves
		{

		stmt := &ast.ShutdownStmt{}
		stmt.WaitForAllSlaves = true
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| shutdown wait forKwd all replicas
		{

		stmt := &ast.ShutdownStmt{}
		stmt.WaitForAllSlaves = true
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/handler.html */
HandlerStmt:
	handler TableName open HandlerAliasOpt
		{

		stmt := &ast.HandlerStmt{}
		stmt.Tp = ast.HandlerOpen
		stmt.Table = $2.(*ast.TableName)
		stmt.Alias = $4.(lex.Ident)
		stmt.Index = lex.Ident{Span: loc.InvalidSpan()}
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| handler Identifier close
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
	| handler Identifier read HandlerDirection HandlerWhereOpt HandlerLimitOpt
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
	| handler Identifier read Identifier HandlerRKeyFunction HandlerWhereOpt HandlerLimitOpt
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
	| handler Identifier read Identifier HandlerRKeyMode '(' ExpressionList ')' HandlerWhereOpt HandlerLimitOpt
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
	| as Identifier
		{
		$$ = syntaxIdent(yylex, $2, yyS[yypt].span)
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/handler.html */
HandlerDirection:
	first
		{
		$$ = ast.HandlerReadFirst
		}
	| next
		{
		$$ = ast.HandlerReadNext
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/handler.html */
HandlerRKeyFunction:
	first
		{
		$$ = ast.HandlerReadFirst
		}
	| next
		{
		$$ = ast.HandlerReadNext
		}
	| prev
		{
		$$ = ast.HandlerReadPrev
		}
	| last
		{
		$$ = ast.HandlerReadLast
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/handler.html */
HandlerRKeyMode:
	eq
		{
		$$ = pkast.OperatorEQ
		}
	| ge
		{
		$$ = pkast.OperatorGE
		}
	| le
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
	| limit LimitOption
		{

		limit := &ast.Limit{}
		limit.BaseLimit.Count = $2.(ast.ExprNode)

		limit.SetSpan(yyVAL.span)
		$$ = limit
		}
	| limit LimitOption ',' LimitOption
		{

		limit := &ast.Limit{}
		limit.BaseLimit.Offset = $2.(ast.ExprNode)
		limit.BaseLimit.Count = $4.(ast.ExprNode)

		limit.SetSpan(yyVAL.span)
		$$ = limit
		}
	| limit LimitOption offset LimitOption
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
	| where Expression
		{
		$$ = $2
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/cache-index.html */
CacheIndexStmt:
	cache index CacheIndexTableList in CacheIndexName
		{

		stmt := &ast.CacheIndexStmt{}
		stmt.Tables = $3.([]*ast.CacheIndexTable)
		stmt.Target = $5.(*ast.CacheIndexTarget)

		stmt.SetSpan(yyVAL.span)
		$$ = stmt
		}
	/* https://dev.mysql.com/doc/refman/8.0/en/cache-index.html */
	| cache index TableName AdminPartition CacheIndexListOpt in CacheIndexName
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
	partition '(' PartitionNameList ')'
		{
		$$ = $3.([]lex.Ident)
		}
	| partition '(' all ')'
		{
		$$ = []lex.Ident{}
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/cache-index.html */
CacheIndexName:
	defaultKwd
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
	load index into cache LoadIndexTableList
		{

		stmt := &ast.LoadIndexStmt{}
		stmt.Tables = $5.([]*ast.LoadIndexTable)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	/* https://dev.mysql.com/doc/refman/8.0/en/load-index.html */
	| load index into cache TableName AdminPartition CacheIndexListOpt LoadIndexIgnoreLeavesOpt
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
	| ignore leaves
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
	| primary
		{
		$$ = "PRIMARY"
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/load-xml.html */
LoadXMLStmt:
	load xml LoadXMLPriorityOpt LocalOpt infile stringLit DuplicateOpt into tableKwd TableName PartitionNameListOpt FileCharsetClauseOpt LoadXMLRowTagOpt LoadXMLIgnoreLinesOpt ParenthesizedColumnNameOrUserVariableListOpt LoadDataSetSpecOpt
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
	| lowPriority
		{
		$$ = "LOW_PRIORITY"
		}
	| concurrent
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
	| ignore NUM lines
		{

		loadXMLStmt := &ast.LoadXMLStmt{}
		loadDataStmt := ast.LoadDataStmt{}
		loadDataStmt.IgnoreLines = getUint64FromNUM($2)
		loadXMLStmt.LoadDataStmt = loadDataStmt
		loadXMLStmt.HasIgnoreLines = true
		$$ = loadXMLStmt
		}
	| ignore NUM rows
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
	| rows identified by stringLit
		{

		loadXMLTagInfo := &ast.LoadXMLTagInfo{}
		loadXMLTagInfo.RowTag = $4
		loadXMLTagInfo.HasRowTag = true
		$$ = loadXMLTagInfo
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/rename-user.html */
RenameUserStmt:
	rename user RenameUserPairList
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
	Username to Username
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
	import_ tableKwd from StringList
		{

		stmt := &ast.ImportTableStmt{}
		stmt.Paths = typeStringValues($4.([]*pkast.BaseLiteralExpr))
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/install-plugin.html */
InstallPluginStmt:
	install plugin Identifier soname stringLit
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
	uninstall plugin Identifier
		{

		stmt := &ast.UninstallPluginStmt{}
		stmt.Name = syntaxIdent(yylex, $3, yyS[yypt].span)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/install-component.html */
InstallComponentStmt:
	install component StringList
		{

		stmt := &ast.InstallComponentStmt{}
		stmt.URIs = typeStringValues($3.([]*pkast.BaseLiteralExpr))
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| install component StringList set ComponentSetValueList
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
	uninstall component StringList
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
	global Identifier eq SetExpr
		{

		componentSetValue := &ast.ComponentSetValue{}
		componentSetValue.Scope = "GLOBAL"
		componentSetValue.Name = $2
		componentSetValue.Value = $4
		$$ = componentSetValue

		$$.(*ast.ComponentSetValue).SetSpan(yyVAL.span)
		}
	| persist Identifier eq SetExpr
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
	clone local data directory EqOpt stringLit
		{

		stmt := &ast.CloneStmt{}
		stmt.Local = true
		stmt.DataDir = $6
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| clone instance from Username ':' NUM identified by stringLit CloneSSLOpt
		{

		stmt := &ast.CloneStmt{}
		stmt.User = $4.(*auth.UserIdentity)
		stmt.Port = getUint64FromNUM($6)
		stmt.Password = $9
		stmt.SSL = $10.(string)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| clone instance from Username ':' NUM identified by stringLit data directory EqOpt stringLit CloneSSLOpt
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
	| require ssl
		{
		$$ = "REQUIRE SSL"
		}
	| require no ssl
		{
		$$ = "REQUIRE NO SSL"
		}
	;

/* https://dev.mysql.com/doc/refman/8.0/en/get-diagnostics.html */
GetDiagnosticsStmt:
	get DiagnosticsAreaOpt diagnostics DiagnosticsInfo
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
	| current
		{
		$$ = false
		}
	| stacked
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
	| condition DiagnosticsConditionNumber DiagnosticsConditionItemList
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
	DiagnosticsTarget eq Identifier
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
	DiagnosticsTarget eq DiagnosticsConditionItemName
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
	| rowNumber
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
	| singleAtIdentifier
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
	| full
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
	flush NoWriteToBinLogAliasOpt FlushOption
		{
		stmt := $3.(*ast.FlushStmt)
		stmt.NoWriteToBinLog = $2.(bool)
		$$ = stmt
		$$.SetSpan(yyVAL.span)
		}
	;

FlushOption:
	privileges
		{

		stmt := &ast.FlushStmt{}
		stmt.Tp = ast.FlushPrivileges
		$$ = stmt

		$$.(ast.Node).SetSpan(yyVAL.span)
		}
	| status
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
	| noWriteToBinLog
		{
		$$ = true
		}
	| local
		{
		$$ = true
		}
	;

TableNameListOpt:
	%prec empty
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
	| with read lock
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
	identifier
		{
		$$ = syntaxIdent(yylex, $1, yyS[yypt].span)
		}
	| account
		{
		$$ = syntaxIdent(yylex, $1, yyS[yypt].span)
		}
	| always
		{
		$$ = syntaxIdent(yylex, $1, yyS[yypt].span)
		}
	| backup
		{
		$$ = syntaxIdent(yylex, $1, yyS[yypt].span)
		}
	| close
		{
		$$ = syntaxIdent(yylex, $1, yyS[yypt].span)
		}
	| format
		{
		$$ = syntaxIdent(yylex, $1, yyS[yypt].span)
		}
	| invisible
		{
		$$ = syntaxIdent(yylex, $1, yyS[yypt].span)
		}
	| open
		{
		$$ = syntaxIdent(yylex, $1, yyS[yypt].span)
		}
	| options
		{
		$$ = syntaxIdent(yylex, $1, yyS[yypt].span)
		}
	| remove
		{
		$$ = syntaxIdent(yylex, $1, yyS[yypt].span)
		}
	| role
		{
		$$ = syntaxIdent(yylex, $1, yyS[yypt].span)
		}
	| query
		{
		$$ = syntaxIdent(yylex, $1, yyS[yypt].span)
		}
	| names
		{
		$$ = syntaxIdent(yylex, $1, yyS[yypt].span)
		}
	| password
		{
		$$ = syntaxIdent(yylex, $1, yyS[yypt].span)
		}
	| security
		{
		$$ = syntaxIdent(yylex, $1, yyS[yypt].span)
		}
	| server
		{
		$$ = syntaxIdent(yylex, $1, yyS[yypt].span)
		}
	| soname
		{
		$$ = syntaxIdent(yylex, $1, yyS[yypt].span)
		}
	| upgrade
		{
		$$ = syntaxIdent(yylex, $1, yyS[yypt].span)
		}
	| visible
		{
		$$ = syntaxIdent(yylex, $1, yyS[yypt].span)
		}
	| wrapper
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
	| not atomic
		{
		$$ = true
		}
	;

SpBeginStmt:
	SpLabelPrefixOpt begin SpAtomicOpt SpStmtListOpt end SpLabelSuffixOpt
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
	ifKwd Expression then SpStmtListOpt SpElseIfClauseListOpt SpElseOpt end ifKwd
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
	| SpElseIfClauseListOpt elseif Expression then SpStmtListOpt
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
	| elseKwd SpStmtListOpt
		{
		$$ = $2
		}
	;

SpCaseStmt:
	caseKwd ExpressionOpt SpWhenClauseList SpCaseElseOpt end caseKwd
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
	when Expression then SpStmtListOpt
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
	| elseKwd SpStmtListOpt
		{
		$$ = $2
		}
	;

SpWhileStmt:
	SpLabelPrefixOpt while Expression do SpStmtListOpt end while SpLabelSuffixOpt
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
	SpLabelPrefixOpt repeat SpStmtListOpt until Expression end repeat SpLabelSuffixOpt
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
	SpLabelPrefixOpt loop SpStmtListOpt end loop SpLabelSuffixOpt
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
	forKwd identifier in Expression rangeDots Expression do SpStmtListOpt end forKwd
		{

		stmt := &ast.ForStmt{}
		stmt.Variable = syntaxIdent(yylex, $2, yyS[yypt-8].span)
		stmt.LowerBound = $4
		stmt.UpperBound = $6
		stmt.List = $8.([]ast.StmtNode)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| forKwd identifier in '(' SelectStmt ')' do SpStmtListOpt end forKwd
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
	leave SpLabelName
		{

		stmt := &ast.LeaveStmt{}
		stmt.Label = $2.(lex.Ident)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

SpIterateStmt:
	iterate SpLabelName
		{

		stmt := &ast.IterateStmt{}
		stmt.Label = $2.(lex.Ident)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

SpOpenStmt:
	open identifier
		{

		stmt := &ast.OpenStmt{}
		stmt.Name = syntaxIdent(yylex, $2, yyS[yypt].span)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

SpCloseStmt:
	close identifier
		{

		stmt := &ast.CloseStmt{}
		stmt.Name = syntaxIdent(yylex, $2, yyS[yypt].span)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

SpFetchStmt:
	fetch Identifier into SpLocalNameList
		{

		targets := $4.([]*ast.VariableTarget)
		stmt := &ast.FetchStmt{}
		stmt.Name = syntaxIdent(yylex, $2, yyS[yypt-2].span)
		stmt.Targets = targets
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| fetch from Identifier into SpLocalNameList
		{

		targets := $5.([]*ast.VariableTarget)
		stmt := &ast.FetchStmt{}
		stmt.Name = syntaxIdent(yylex, $3, yyS[yypt-2].span)
		stmt.HasFrom = true
		stmt.Targets = targets
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| fetch next from Identifier into SpLocalNameList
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
	| singleAtIdentifier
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
	/* EMPTY */ %prec empty
		{
		$$ = nil
		}
	| SelectIntoClause
	;

SelectIntoClause:
	into SpNameList
		{

		targets := $2.([]*ast.VariableTarget)
		intoClause := &ast.SelectIntoStatement{}
		intoClause.Tp = ast.SelectIntoVarList
		intoClause.Targets = targets
		$$ = intoClause

		$$.(*ast.SelectIntoStatement).SetSpan(yyVAL.span)
		}
	| into outfile stringLit SelectIntoOutfileOptions
		{
		intoClause := $4.(*ast.SelectIntoStatement)
		intoClause.FileName = $3
		intoClause.SetSpan(yyVAL.span)
		$$ = intoClause
		}
	| into dumpfile stringLit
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
	declare SpVarNameList Type SpDeclareDefaultOpt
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
	| declare SpVarNameList SpRowType SpDeclareDefaultOpt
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
	| declare SpVarNameList typeSym of ColumnName SpDeclareDefaultOpt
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
	| declare SpVarNameList row typeSym of ColumnName SpDeclareDefaultOpt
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
	| declare identifier condition forKwd SpConditionValue
		{

		stmt := &ast.DeclareConditionStmt{}
		stmt.Name = syntaxIdent(yylex, $2, yyS[yypt-3].span)
		stmt.Condition = $5.(*ast.HandlerCondition)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| declare identifier cursor forKwd SelectStmt
		{

		stmt := &ast.DeclareCursorStmt{}
		stmt.Name = syntaxIdent(yylex, $2, yyS[yypt-3].span)
		stmt.Select = $5.(ast.QueryNode)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| declare identifier cursor forKwd ProcedureAnalyseStmt
		{

		stmt := &ast.DeclareCursorStmt{}
		stmt.Name = syntaxIdent(yylex, $2, yyS[yypt-3].span)
		stmt.Select = $5.(ast.QueryNode)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| declare SpHandlerAction handler forKwd SpConditionValueList SpStmt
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
	identifier
		{
		$$ = syntaxIdent(yylex, $1, yyS[yypt].span)
		}
	| query
		{
		$$ = syntaxIdent(yylex, $1, yyS[yypt].span)
		}
	| names
		{
		$$ = syntaxIdent(yylex, $1, yyS[yypt].span)
		}
	| role
		{
		$$ = syntaxIdent(yylex, $1, yyS[yypt].span)
		}
	| password
		{
		$$ = syntaxIdent(yylex, $1, yyS[yypt].span)
		}
	| count
		{
		$$ = syntaxIdent(yylex, $1, yyS[yypt].span)
		}
	;

SpRowType:
	row '(' SpRowFieldList ')'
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
	| defaultKwd Expression
		{
		$$ = $2
		}
	;

SpHandlerAction:
	continueKwd
		{
		$$ = ast.HandlerContinue
		}
	| exit
		{
		$$ = ast.HandlerExit
		}
	| undo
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
	sqlState value stringLit
		{

		handlerCondition := &ast.HandlerCondition{}
		handlerCondition.Type = ast.HandlerConditionSQLState
		handlerCondition.SQLState = $3
		$$ = handlerCondition
		}
	| sqlState stringLit
		{

		handlerCondition := &ast.HandlerCondition{}
		handlerCondition.Type = ast.HandlerConditionSQLState
		handlerCondition.SQLState = $2
		$$ = handlerCondition
		}
	| intLit
		{
		$$ = ast.NewErrnoHandlerCondition($1)
		}
	| identifier
		{

		handlerCondition := &ast.HandlerCondition{}
		handlerCondition.Type = ast.HandlerConditionName
		handlerCondition.Value = syntaxIdent(yylex, $1, yyS[yypt].span)
		$$ = handlerCondition
		}
	| sqlWarning
		{

		handlerCondition := &ast.HandlerCondition{}
		handlerCondition.Type = ast.HandlerConditionSQLWarning
		$$ = handlerCondition
		}
	| not found
		{

		handlerCondition := &ast.HandlerCondition{}
		handlerCondition.Type = ast.HandlerConditionNotFound
		$$ = handlerCondition
		}
	| sqlException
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
	| set SpSignalInfoItemList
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
	identifier eq Expression
		{

		signalInfoItem := &ast.SignalInfoItem{}
		signalInfoItem.Name = syntaxIdent(yylex, $1, yyS[yypt-2].span)
		signalInfoItem.Value = $3.(ast.ExprNode)
		$$ = signalInfoItem
		}
	;

SpSignalStmt:
	signal SpConditionValue SpSignalInfoItemListOpt
		{

		stmt := &ast.SignalStmt{}
		stmt.Condition = $2.(*ast.HandlerCondition)
		stmt.InfoItems = $3.([]*ast.SignalInfoItem)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

SpResignalStmt:
	resignal SpConditionValueOpt SpSignalInfoItemListOpt
		{

		stmt := &ast.ResignalStmt{}
		stmt.Condition = $2.(*ast.HandlerCondition)
		stmt.InfoItems = $3.([]*ast.SignalInfoItem)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

SpStartTransactionStmt:
	start transaction
		{
		$$ = &ast.BeginStmt{}
		$$.SetSpan(yyVAL.span)
		}
	| start transaction with consistent snapshot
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
	call RoutineName
		{

		stmt := &ast.CallStmt{}
		stmt.Name = $2.(*ast.TableName)
		stmt.Args = []ast.ExprNode{}
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| call RoutineName '(' ExpressionListOpt ')'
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
	| eq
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
	do ExpressionList
		{

		stmt := &ast.DoStmt{}
		stmt.Exprs = $2
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

AlterFunctionStmt:
	alter function TableName RoutineCharacteristicListOpt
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
	alter procedure TableName RoutineCharacteristicListOpt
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
	create OrReplaceOpt ViewAlgorithmOpt DefinerClauseOpt ViewSQLSecurityOpt trigger IfNotExistsOpt TableName TriggerTime TriggerEvent TriggerUpdateColumnsOpt on TableName forKwd each row TriggerOrderOpt SpStmtOpt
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
	create OrReplaceOpt ViewAlgorithmOpt DefinerClauseOpt ViewSQLSecurityOpt event IfNotExistsOpt TableName EventSchedule EventOnCompletionOpt EventStatusOpt EventCommentOpt do SpStmtOpt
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
	alter ViewAlgorithmOpt DefinerClauseOpt ViewSQLSecurityOpt event TableName AlterEventClausesOpt EventDoOpt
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
	| on completion preserve
		{

		stmt := &ast.AlterEventStmt{}
		stmt.OnCompletion = true
		stmt.Preserve = true
		$$ = stmt

		$$.(ast.Node).SetSpan(yyVAL.span)
		}
	| on completion not preserve
		{

		stmt := &ast.AlterEventStmt{}
		stmt.OnCompletion = true
		stmt.Preserve = false
		$$ = stmt

		$$.(ast.Node).SetSpan(yyVAL.span)
		}
	| enable
		{

		stmt := &ast.AlterEventStmt{}
		stmt.Status = ast.EventStatusEnable
		$$ = stmt

		$$.(ast.Node).SetSpan(yyVAL.span)
		}
	| disable %prec empty
		{

		stmt := &ast.AlterEventStmt{}
		stmt.Status = ast.EventStatusDisable
		$$ = stmt

		$$.(ast.Node).SetSpan(yyVAL.span)
		}
	| disable on slave
		{

		stmt := &ast.AlterEventStmt{}
		stmt.Status = ast.EventStatusDisableOnSlave
		$$ = stmt

		$$.(ast.Node).SetSpan(yyVAL.span)
		}
	| comment stringLit
		{

		stmt := &ast.AlterEventStmt{}
		stmt.Comment = $2
		stmt.CommentSpecified = true
		$$ = stmt

		$$.(ast.Node).SetSpan(yyVAL.span)
		}
	| rename to TableName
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
	| do SpStmtOpt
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
	| in Identifier Type
		{

		param := &ast.FuncParam{}
		param.Name = syntaxIdent(yylex, $2, yyS[yypt-1].span)
		param.Type = $3.(*ast.TypeName)
		param.Dir = ast.FuncParamDirIn
		$$ = param
		}
	| out Identifier Type
		{

		param := &ast.FuncParam{}
		param.Name = syntaxIdent(yylex, $2, yyS[yypt-1].span)
		param.Type = $3.(*ast.TypeName)
		param.Dir = ast.FuncParamDirOut
		$$ = param
		}
	| inout Identifier Type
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
	language sql
		{

		characteristics := &ast.RoutineCharacteristics{}
		characteristics.Language = "SQL"
		characteristics.LanguageSpecified = true
		$$ = characteristics
		}
	| deterministic
		{

		characteristics := &ast.RoutineCharacteristics{}
		characteristics.Deterministic = true
		characteristics.DeterministicSpecified = true
		$$ = characteristics
		}
	| not deterministic
		{

		characteristics := &ast.RoutineCharacteristics{}
		characteristics.Deterministic = false
		characteristics.DeterministicSpecified = true
		$$ = characteristics
		}
	| contains sql
		{

		characteristics := &ast.RoutineCharacteristics{}
		characteristics.DataAccess = ast.RoutineDataAccessContainsSQL
		characteristics.DataAccessSpecified = true
		$$ = characteristics
		}
	| no sql
		{

		characteristics := &ast.RoutineCharacteristics{}
		characteristics.DataAccess = ast.RoutineDataAccessNoSQL
		characteristics.DataAccessSpecified = true
		$$ = characteristics
		}
	| reads sql data
		{

		characteristics := &ast.RoutineCharacteristics{}
		characteristics.DataAccess = ast.RoutineDataAccessReadsSQLData
		characteristics.DataAccessSpecified = true
		$$ = characteristics
		}
	| modifies sql data
		{

		characteristics := &ast.RoutineCharacteristics{}
		characteristics.DataAccess = ast.RoutineDataAccessModifiesSQLData
		characteristics.DataAccessSpecified = true
		$$ = characteristics
		}
	| sql security definer
		{

		characteristics := &ast.RoutineCharacteristics{}
		characteristics.Security = model.SecurityDefiner
		characteristics.SecuritySpecified = true
		$$ = characteristics
		}
	| sql security invoker
		{

		characteristics := &ast.RoutineCharacteristics{}
		characteristics.Security = model.SecurityInvoker
		characteristics.SecuritySpecified = true
		$$ = characteristics
		}
	| comment stringLit
		{

		characteristics := &ast.RoutineCharacteristics{}
		characteristics.Comment = $2
		characteristics.CommentSpecified = true
		$$ = characteristics
		}
	;

TriggerTime:
	before
		{
		$$ = "BEFORE"
		}
	| after
		{
		$$ = "AFTER"
		}
	;

TriggerEvent:
	insertKwd
		{
		$$ = "INSERT"
		}
	| updateKwd
		{
		$$ = "UPDATE"
		}
	| deleteKwd
		{
		$$ = "DELETE"
		}
	;

TriggerUpdateColumnsOpt:
		{
		/* EMPTY */
		$$ = ([]ast.QualifiedName)(nil)
		}
	| of ColumnNameList
		{
		$$ = $2.([]ast.QualifiedName)
		}
	;

TriggerOrderOpt:
		{
		/* EMPTY */
		$$ = ([]interface{})(nil)
		}
	| follows Identifier
		{
		$$ = []interface{}{"FOLLOWS", syntaxIdent(yylex, $2, yyS[yypt].span)}
		}
	| precedes Identifier
		{
		$$ = []interface{}{"PRECEDES", syntaxIdent(yylex, $2, yyS[yypt].span)}
		}
	;

EventSchedule:
	on schedule at Expression
		{

		schedule := &ast.EventSchedule{}
		schedule.At = $4.(ast.ExprNode)
		$$ = schedule
		}
	| on schedule every Expression TimeUnit EventStartsOpt EventEndsOpt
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
	| starts Expression
		{
		$$ = $2.(ast.ExprNode)
		}
	;

EventEndsOpt:
		{
		/* EMPTY */
		$$ = (ast.ExprNode)(nil)
		}
	| ends Expression
		{
		$$ = $2.(ast.ExprNode)
		}
	;

EventStatusOpt:
		{
		/* EMPTY */
		$$ = ast.EventStatusDefault
		}
	| enable
		{
		$$ = ast.EventStatusEnable
		}
	| disable
		{
		$$ = ast.EventStatusDisable
		}
	| disable on slave
		{
		$$ = ast.EventStatusDisableOnSlave
		}
	;

EventOnCompletionOpt:
		{
		/* EMPTY */
		$$ = (*bool)(nil)
		}
	| on completion preserve
		{
		b := true
		$$ = &b
		}
	| on completion not preserve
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
	| comment stringLit
		{
		s := $2
		$$ = &s
		}
	;

CreateTablespaceStmt:
	create UndoOpt tablespace Identifier TablespaceOptionListOpt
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
	drop server IfExistsOpt Identifier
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
	| options '(' ServerOptionList ')'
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
	ServerOptionName stringLit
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
	| database
		{
		$$ = "DATABASE"
		}
	;

DropTablespaceStmt:
	drop UndoOpt tablespace Identifier
		{

		stmt := &ast.DropTablespaceStmt{}
		stmt.Undo = $2.(bool)
		stmt.Name = syntaxIdent(yylex, $4, yyS[yypt].span)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| drop UndoOpt tablespace Identifier TablespaceOption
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
	add datafile stringLit
		{

		option := &ast.TablespaceOption{}
		option.Tp = ast.TablespaceOptionDataFile
		option.Str = $3
		option.Engine = lex.Ident{Span: loc.InvalidSpan()}
		$$ = option

		$$.(*ast.TablespaceOption).SetSpan(yyVAL.span)
		}
	| fileBlockSize EqOpt LengthNum
		{

		option := &ast.TablespaceOption{}
		option.Tp = ast.TablespaceOptionFileBlockSize
		option.Val = $3.(uint64)
		option.Engine = lex.Ident{Span: loc.InvalidSpan()}
		$$ = option

		$$.(*ast.TablespaceOption).SetSpan(yyVAL.span)
		}
	| extentSize EqOpt LengthNum
		{

		option := &ast.TablespaceOption{}
		option.Tp = ast.TablespaceOptionExtentSize
		option.Val = $3.(uint64)
		option.Engine = lex.Ident{Span: loc.InvalidSpan()}
		$$ = option

		$$.(*ast.TablespaceOption).SetSpan(yyVAL.span)
		}
	| initialSize EqOpt LengthNum
		{

		option := &ast.TablespaceOption{}
		option.Tp = ast.TablespaceOptionInitialSize
		option.Val = $3.(uint64)
		option.Engine = lex.Ident{Span: loc.InvalidSpan()}
		$$ = option

		$$.(*ast.TablespaceOption).SetSpan(yyVAL.span)
		}
	| autoextendSize EqOpt LengthNum
		{

		option := &ast.TablespaceOption{}
		option.Tp = ast.TablespaceOptionAutoextendSize
		option.Val = $3.(uint64)
		option.Engine = lex.Ident{Span: loc.InvalidSpan()}
		$$ = option

		$$.(*ast.TablespaceOption).SetSpan(yyVAL.span)
		}
	| maxSize EqOpt LengthNum
		{

		option := &ast.TablespaceOption{}
		option.Tp = ast.TablespaceOptionMaxSize
		option.Val = $3.(uint64)
		option.Engine = lex.Ident{Span: loc.InvalidSpan()}
		$$ = option

		$$.(*ast.TablespaceOption).SetSpan(yyVAL.span)
		}
	| nodegroup EqOpt LengthNum
		{

		option := &ast.TablespaceOption{}
		option.Tp = ast.TablespaceOptionNodegroup
		option.Val = $3.(uint64)
		option.Engine = lex.Ident{Span: loc.InvalidSpan()}
		$$ = option

		$$.(*ast.TablespaceOption).SetSpan(yyVAL.span)
		}
	| wait
		{

		option := &ast.TablespaceOption{}
		option.Tp = ast.TablespaceOptionWait
		option.Engine = lex.Ident{Span: loc.InvalidSpan()}
		$$ = option

		$$.(*ast.TablespaceOption).SetSpan(yyVAL.span)
		}
	| no wait
		{

		option := &ast.TablespaceOption{}
		option.Tp = ast.TablespaceOptionNoWait
		option.Engine = lex.Ident{Span: loc.InvalidSpan()}
		$$ = option

		$$.(*ast.TablespaceOption).SetSpan(yyVAL.span)
		}
	| comment EqOpt stringLit
		{

		option := &ast.TablespaceOption{}
		option.Tp = ast.TablespaceOptionComment
		option.Str = $3
		option.Engine = lex.Ident{Span: loc.InvalidSpan()}
		$$ = option

		$$.(*ast.TablespaceOption).SetSpan(yyVAL.span)
		}
	| engine EqOpt Identifier
		{

		option := &ast.TablespaceOption{}
		option.Tp = ast.TablespaceOptionEngine
		option.Engine = syntaxIdent(yylex, $3, yyS[yypt].span)
		$$ = option

		$$.(*ast.TablespaceOption).SetSpan(yyVAL.span)
		}
	;

CreateServerStmt:
	create server Identifier foreign data wrapper stringLit ServerOptionListOpt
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
	alter server Identifier ServerOptionListOpt
		{

		stmt := &ast.AlterServerStmt{}
		stmt.Name = syntaxIdent(yylex, $3, yyS[yypt-1].span)
		stmt.Options = $4.([]*ast.ServerOption)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	;

AlterTablespaceStmt:
	alter UndoOpt tablespace Identifier TablespaceOptionListOpt
		{

		stmt := &ast.AlterTablespaceStmt{}
		stmt.Undo = $2.(bool)
		stmt.Name = syntaxIdent(yylex, $4, yyS[yypt-1].span)
		stmt.RenameTo = lex.Ident{Span: loc.InvalidSpan()}
		stmt.Options = $5.([]*ast.TablespaceOption)
		$$ = stmt

		$$.SetSpan(yyVAL.span)
		}
	| alter UndoOpt tablespace Identifier rename to Identifier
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
	| vcpu EqOpt VCPUList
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
	| threadPriority EqOpt intLit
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
	| enable
		{
		$$ = ast.ResourceGroupStateEnable
		}
	| disable
		{
		$$ = ast.ResourceGroupStateDisable
		}
	;

CreateResourceGroupStmt:
	create resource group Identifier typeSym EqOpt ResourceGroupType VCPUListOpt ThreadPriorityOpt ResourceGroupStateOpt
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
	alter resource group Identifier VCPUListOpt ThreadPriorityOpt ResourceGroupStateOpt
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
	| force
		{
		$$ = true
		}
	;

DropResourceGroupStmt:
	drop resource group Identifier ForceOpt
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
	initialSize EqOpt LengthNum
		{

		option := &ast.LogfileGroupOption{}
		option.Tp = ast.LogfileGroupOptionInitialSize
		option.Val = $3.(uint64)
		option.Engine = lex.Ident{Span: loc.InvalidSpan()}
		$$ = option

		$$.(*ast.LogfileGroupOption).SetSpan(yyVAL.span)
		}
	| undoBufferSize EqOpt LengthNum
		{

		option := &ast.LogfileGroupOption{}
		option.Tp = ast.LogfileGroupOptionUndoBufferSize
		option.Val = $3.(uint64)
		option.Engine = lex.Ident{Span: loc.InvalidSpan()}
		$$ = option

		$$.(*ast.LogfileGroupOption).SetSpan(yyVAL.span)
		}
	| redoBufferSize EqOpt LengthNum
		{

		option := &ast.LogfileGroupOption{}
		option.Tp = ast.LogfileGroupOptionRedoBufferSize
		option.Val = $3.(uint64)
		option.Engine = lex.Ident{Span: loc.InvalidSpan()}
		$$ = option

		$$.(*ast.LogfileGroupOption).SetSpan(yyVAL.span)
		}
	| nodegroup EqOpt LengthNum
		{

		option := &ast.LogfileGroupOption{}
		option.Tp = ast.LogfileGroupOptionNodegroup
		option.Val = $3.(uint64)
		option.Engine = lex.Ident{Span: loc.InvalidSpan()}
		$$ = option

		$$.(*ast.LogfileGroupOption).SetSpan(yyVAL.span)
		}
	| wait
		{

		option := &ast.LogfileGroupOption{}
		option.Tp = ast.LogfileGroupOptionWait
		option.Engine = lex.Ident{Span: loc.InvalidSpan()}
		$$ = option

		$$.(*ast.LogfileGroupOption).SetSpan(yyVAL.span)
		}
	| comment EqOpt stringLit
		{

		option := &ast.LogfileGroupOption{}
		option.Tp = ast.LogfileGroupOptionComment
		option.Str = $3
		option.Engine = lex.Ident{Span: loc.InvalidSpan()}
		$$ = option

		$$.(*ast.LogfileGroupOption).SetSpan(yyVAL.span)
		}
	| engine EqOpt Identifier
		{

		option := &ast.LogfileGroupOption{}
		option.Tp = ast.LogfileGroupOptionEngine
		option.Engine = syntaxIdent(yylex, $3, yyS[yypt].span)
		$$ = option

		$$.(*ast.LogfileGroupOption).SetSpan(yyVAL.span)
		}
	;

CreateLogfileGroupStmt:
	create logfile group Identifier add undofile stringLit LogfileGroupOptionListOpt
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
	alter logfile group Identifier add undofile stringLit LogfileGroupOptionListOpt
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
	drop logfile group Identifier LogfileGroupOptionListOpt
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
	| DefaultOpt collate EqOpt CollationName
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
	| temporary
		{
		$$ = true
		}
	;

DefaultOpt:
	%prec lowerThanCharsetKwd
		{

		}
	| defaultKwd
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
	partition by LinearOpt key '(' ColumnNameListOpt ')' PartitionNumOpt PartitionDefinitionListOpt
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
	| partition by LinearOpt hash '(' Expression ')' PartitionNumOpt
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
	| partition by rangeKwd '(' Expression ')' PartitionNumOpt SubPartitionOpt PartitionDefinitionListOpt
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
	| partition by rangeKwd columns '(' ColumnNameList ')' PartitionNumOpt SubPartitionOpt PartitionDefinitionListOpt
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
	| linear
		{
		$$ = $1
		}
	;

SubPartitionOpt:
	/* EMPTY */
		{
		$$ = nil
		}
	| subpartition by LinearOpt hash '(' Expression ')' SubPartitionNumOpt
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
	| subpartition by LinearOpt key '(' ColumnNameListOpt ')' SubPartitionNumOpt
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
	| subpartitions NUM
		{
		$$ = $2
		}
	;

PartitionNumOpt:
	/* EMPTY */
		{
		$$ = nil
		}
	| partitions NUM
		{
		$$ = $2
		}
	;

PartitionDefinitionListOpt:
	/* EMPTY */ %prec lowerThanCreateTableSelect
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
	| partition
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
	comment EqOpt stringLit
		{

		option := &ast.TableOption{}
		option.Tp = ast.TableOptionComment
		option.StrValue = $3
		$$ = option

		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| engine EqOpt Identifier
		{

		option := &ast.TableOption{}
		option.Tp = ast.TableOptionEngine
		option.StrValue = $3
		$$ = option

		$$.(*ast.TableOption).SetSpan(yyVAL.span)
		}
	| tablespace EqOpt Identifier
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
	| values less than maxValue
		{
		expr := &ast.MaxValueExpr{}
		expr.SetSpan(yyS[yypt].span)
		$$ = expr
		}
	| values less than '(' MaxValueOrExpressionList ')'
		{
		$$ = $5
		}
	;

DuplicateOpt:
	/* EMPTY */
		{
		$$ = ast.OnDuplicateKeyHandlingError
		}
	| ignore
		{
		$$ = ast.OnDuplicateKeyHandlingIgnore
		}
	| replaceKwd
		{
		$$ = ast.OnDuplicateKeyHandlingReplace
		}
	;

AsOpt:
	/* EMPTY */
		{

		}
	| as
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
	| SubSelect %prec createTableSelect
		{
		$$ = &createTableParts{query: setOprQueryFromSubSelect($1.(*ast.SubqueryExpr))}
		}
	;

LikeTableWithOrWithoutParen:
	like TableName
		{
		$$ = $2
		}
	| '(' like TableName ')'
		{
		$$ = $3
		}
	;

UnReservedKeyword:
	action
	| ascii
	| autoIncrement
	| after
	| always
	| avg
	| backup
	| begin
	| bitType
	| boolType
	| booleanType
	| btree
	| rtree
	| byteType
	| cleanup
	| charsetKwd %prec charsetKwd
	| columns
	| commit
	| compact
	| compressed
	| consistent
	| current
	| data
	| dateType %prec lowerThanStringLitToken
	| datetimeType
	| day
	| deallocate
	| do
	| duplicate
	| dynamic
	| end
	| engine
	| engines
	| enum
	| identSQLErrors
	| escape
	| execute
	| fields
	| first
	| fixed
	| flush
	| following
	| format
	| full
	| global
	| hash
	| hour
	| less
	| local
	| last
	| names
	| offset
	| password %prec lowerThanEq
	| prepare
	| quick
	| redundant
	| role
	| rollback
	| session
	| signed
	| snapshot
	| start
	| status
	| open
	| subpartitions
	| subpartition
	| tables
	| tablespace
	| textType
	| than
	| timeType %prec lowerThanStringLitToken
	| timestampType %prec lowerThanStringLitToken
	| transaction
	| truncate
	| unbounded
	| unknown
	| value
	| warnings
	| yearType
	| mode
	| week
	| any
	| some
	| user
	| identified
	| uuidType
	| inet4Type
	| inet6Type
	| collation
	| comment
	| avgRowLength
	| connection
	| checksum
	| chain
	| compression
	| keyBlockSize
	| master
	| maxRows
	| minRows
	| national
	| rowFormat
	| quarter
	| grants
	| triggers
	| delayKeyWrite
	| isolation
	| jsonType
	| serialType
	| repeatable
	| respect
	| committed
	| uncommitted
	| only
	| serializable
	| level
	| variables
	| sqlCache
	| indexes
	| processlist
	| sqlNoCache
	| disable
	| enable
	| reverse
	| privileges
	| no
	| binlog
	| function
	| view
	| modify
	| events
	| partitions
	| none
	| nulls
	| super
	| exclusive
	| statsPersistent
	| rowCount
	| coalesce
	| month
	| process
	| profile
	| profiles
	| microsecond
	| minute
	| plugins
	| preceding
	| query
	| queries
	| second
	| separator
	| share
	| shared
	| slow
	| maxConnectionsPerHour
	| maxQueriesPerHour
	| maxUpdatesPerHour
	| maxUserConnections
	| replication
	| client
	| slave
	| reload
	| temporary
	| routine
	| event
	| algorithm
	| definer
	| invoker
	| merge
	| temptable
	| undefined
	| security
	| cascaded
	| recover
	| cipher
	| subject
	| issuer
	| x509
	| never
	| expire
	| account
	| cpu
	| memory
	| block
	| io
	| context
	| switchesSym
	| pageSym
	| faultsSym
	| ipc
	| swaps
	| source
	| sqlBufferResult
	| before
	| logs
	| log
	| purge
	| buckets
	| at
	| completion
	| contains
	| deterministic
	| each
	| ends
	| every
	| follows
	| language
	| modifies
	| of
	| precedes
	| preserve
	| reads
	| returns
	| returnKwd
	| schedule
	| starts
	| atomic
	| close
	| condition
	| continueKwd
	| cursor
	| declare
	| elseif
	| exit
	| fetch
	| found
	| handler
	| iterate
	| leave
	| loop
	| resignal
	| signal
	| sqlException
	| sqlState
	| sqlWarning
	| undo
	| until
	| while
	| nowait
	| skip
	| locked
	| rollup
	| work
	| release
	| savepoint
	| sequence
	| increment
	| minvalue
	| cache
	| cycle
	| nomaxvalue
	| nominvalue
	| nocycle
	| nocache
	| aggregate
	| soname
	| stringType
	| xa
	| resume
	| migrate
	| suspend
	| one
	| phase
	| cube
	| server
	| datafile
	| wrapper
	| options
	| fileBlockSize
	| extentSize
	| initialSize
	| autoextendSize
	| maxSize
	| nodegroup
	| wait
	| resource
	| logfile
	| vcpu
	| undoBufferSize
	| redoBufferSize
	| threadPriority
	| undofile
	| typeSym
	| systemSym
	| reorganize
	| exchange
	| discard
	| import_
	| validation
	| without
	| remove
	| partitioning
	| outfile
	| dumpfile
	| repair
	| optimize
	| upgrade
	| visible
	| invisible
	| traditional
	| tree
	| pathKwd
	| nested
	| ordinality
	| emptyKwd
	| extended
	| immediate
	| persistent
	| statement
	| within
	| persist
	| persistOnly
	| channel
	| directory
	| ioThread
	| leaves
	| memberKwd
	| next
	| plugin
	| prev
	| replicas
	| slaves
	| sqlThread
	| xml
	| arrayKwd
	| objectKwd
	| scalarKwd
	| concurrent
	| exclude
	| ties
	| others
	| masterHost
	| sourceHost
	| masterBind
	| sourceBind
	| masterUser
	| sourceUser
	| masterPassword
	| sourcePassword
	| masterPort
	| sourcePort
	| masterConnectRetry
	| sourceConnectRetry
	| masterRetryCount
	| sourceRetryCount
	| masterDelay
	| sourceDelay
	| masterSSL
	| sourceSSL
	| masterSSLCA
	| sourceSSLCA
	| masterSSLCAPath
	| sourceSSLCAPath
	| masterSSLCert
	| sourceSSLCert
	| masterSSLCipher
	| sourceSSLCipher
	| masterSSLKey
	| sourceSSLKey
	| masterSSLVerifyServerCert
	| sourceSSLVerifyServerCert
	| masterSSLCRL
	| sourceSSLCRL
	| masterSSLCRLPath
	| sourceSSLCRLPath
	| masterTLSVersion
	| sourceTLSVersion
	| masterTLSCipherSuites
	| sourceTLSCipherSuites
	| masterPublicKeyPath
	| sourcePublicKeyPath
	| getMasterPublicKey
	| getSourcePublicKey
	| masterHeartbeatPeriod
	| sourceHeartbeatPeriod
	| masterCompressionAlgorithms
	| sourceCompressionAlgorithms
	| masterZstdCompressionLevel
	| sourceZstdCompressionLevel
	| masterAutoPosition
	| sourceAutoPosition
	| sourceConnectionAutoFailover
	| requireRowFormat
	| requireTablePrimaryKeyCheck
	| assignGTIDsToAnonymousTransactions
	| privilegeChecksUser
	| gtidOnly
	| networkNamespace
	| ignoreServerIDs
	| doDomainIDs
	| ignoreDomainIDs
	| masterUseGTID
	| masterDemoteToSlave
	| masterDemoteToReplica
	| masterLogFile
	| sourceLogFile
	| masterLogPos
	| sourceLogPos
	| relayLogFile
	| relayLogPos
	| masterGTIDPos
	| sqlBeforeGTIDs
	| sqlAfterGTIDs
	| sqlAfterMTSGaps
	| defaultAuth
	| pluginDir
	| currentPos
	| slavePos
	| replicaPos
	| streamKwd
	| generateKwd
	| off
	| analyse
	| geometryType
	| pointType
	| lineStringType
	| polygonType
	| multiPointType
	| multiLineStringType
	| multiPolygonType
	| geometryCollectionType
	| srid
	| zone
	| period
	;

NotKeywordToken:
	addDate
	| bitAnd
	| bitOr
	| bitXor
	| cast
	| copyKwd
	| count
	| curTime
	| dateAdd
	| dateSub
	| extract
	| getFormat
	| groupConcat
	| inplace
	| instant
	| internal
	| min
	| max
	| maxExecutionTime
	| now
	| recent
	| position
	| subDate
	| substring
	| sum
	| std
	| stddev
	| stddevPop
	| stddevSamp
	| variance
	| varPop
	| varSamp
	| timestampAdd
	| timestampDiff
	| tokudbDefault
	| tokudbFast
	| tokudbLzma
	| tokudbQuickLZ
	| tokudbSnappy
	| tokudbSmall
	| tokudbUncompressed
	| tokudbZlib
	| top
	| trim
	| next_row_id
	| weightString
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
	| as Identifier InsertRowAliasColumnsOpt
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
	| into
	;

%%
