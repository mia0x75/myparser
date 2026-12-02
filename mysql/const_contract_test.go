package mysql_test

import (
	"errors"
	"fmt"
	"reflect"
	"strings"
	"testing"

	"github.com/mia0x75/myparser/format"
	p "github.com/mia0x75/myparser/mysql"
)

func TestBaseCompatibilityConstants(t *testing.T) {
	commands := []byte{p.ComSleep, p.ComQuit, p.ComInitDB, p.ComQuery, p.ComFieldList, p.ComCreateDB, p.ComDropDB, p.ComRefresh, p.ComShutdown, p.ComStatistics, p.ComProcessInfo, p.ComConnect, p.ComProcessKill, p.ComDebug, p.ComPing, p.ComTime, p.ComDelayedInsert, p.ComChangeUser, p.ComBinlogDump, p.ComTableDump, p.ComConnectOut, p.ComRegisterSlave, p.ComStmtPrepare, p.ComStmtExecute, p.ComStmtSendLongData, p.ComStmtClose, p.ComStmtReset, p.ComSetOption, p.ComStmtFetch, p.ComDaemon, p.ComBinlogDumpGtid, p.ComResetConnection, p.ComEnd}
	names := []string{"Sleep", "Quit", "Init DB", "Query", "Field List", "Create DB", "Drop DB", "Refresh", "Shutdown", "Statistics", "Processlist", "Connect", "Kill", "Debug", "Ping", "Time", "Delayed Insert", "Change User", "Binlog Dump", "Table Dump", "Connect out", "Register Slave", "Prepare", "Execute", "Long Data", "Close stmt", "Reset stmt", "Set option", "Fetch", "Daemon", "Binlog Dump", "Reset connect"}
	for i, command := range commands {
		t.Run(fmt.Sprint(i), func(t *testing.T) {
			if command != byte(i) {
				t.Fatalf("command = %d, want %d", command, i)
			}
			if i < len(names) && p.Command2Str[command] != names[i] {
				t.Fatalf("command label = %q", p.Command2Str[command])
			}
		})
	}
	if len(p.Command2Str) != 32 || p.OKHeader != 0 || p.ErrHeader != 255 || p.EOFHeader != 254 || p.LocalInFileHeader != 251 || p.TypeNoCache != 255 {
		t.Fatal("header/command compatibility changed")
	}
	for n := 0; n < 65536; n++ {
		if p.HasCursorExistsFlag(uint16(n)) != (n&64 != 0) {
			t.Fatalf("cursor status %d", n)
		}
	}
	clients := []uint32{p.ClientLongPassword, p.ClientFoundRows, p.ClientLongFlag, p.ClientConnectWithDB, p.ClientNoSchema, p.ClientCompress, p.ClientODBC, p.ClientLocalFiles, p.ClientIgnoreSpace, p.ClientProtocol41, p.ClientInteractive, p.ClientSSL, p.ClientIgnoreSigpipe, p.ClientTransactions, p.ClientReserved, p.ClientSecureConnection, p.ClientMultiStatements, p.ClientMultiResults, p.ClientPSMultiResults, p.ClientPluginAuth, p.ClientConnectAtts, p.ClientPluginAuthLenencClientData}
	for i, v := range clients {
		if v != uint32(1)<<i {
			t.Fatalf("client bit %d = %d", i, v)
		}
	}
	if p.AuthName != "mysql_native_password" || p.SystemDB != "mysql" || p.ServerVersion != "5.7.25-log" || p.PrimaryKeyName != "PRIMARY" {
		t.Fatal("MySQL identity constants changed")
	}
}

func TestBasePrivileges(t *testing.T) {
	for _, tt := range []struct {
		name        string
		priv        p.PrivilegeType
		want        uint32
		column, set string
	}{
		{"Create", p.CreatePriv, 2, "Create_priv", "Create"}, {"Select", p.SelectPriv, 4, "Select_priv", "Select"}, {"Insert", p.InsertPriv, 8, "Insert_priv", "Insert"}, {"Update", p.UpdatePriv, 16, "Update_priv", "Update"}, {"Delete", p.DeletePriv, 32, "Delete_priv", "Delete"}, {"Show Databases", p.ShowDBPriv, 64, "Show_db_priv", ""}, {"Super", p.SuperPriv, 128, "Super_priv", ""}, {"Create User", p.CreateUserPriv, 256, "Create_user_priv", ""}, {"Trigger", p.TriggerPriv, 512, "Trigger_priv", ""}, {"Drop", p.DropPriv, 1024, "Drop_priv", "Drop"}, {"Process", p.ProcessPriv, 2048, "Process_priv", ""}, {"Grant Option", p.GrantPriv, 4096, "Grant_priv", "Grant"}, {"References", p.ReferencesPriv, 8192, "References_priv", ""}, {"Alter", p.AlterPriv, 16384, "Alter_priv", "Alter"}, {"Execute", p.ExecutePriv, 32768, "Execute_priv", "Execute"}, {"Index", p.IndexPriv, 65536, "Index_priv", "Index"}, {"Create View", p.CreateViewPriv, 131072, "Create_view_priv", "Create View"}, {"Show View", p.ShowViewPriv, 262144, "Show_view_priv", "Show View"}, {"Create Role", p.CreateRolePriv, 524288, "Create_role_priv", "Create Role"}, {"Drop Role", p.DropRolePriv, 1048576, "Drop_role_priv", "Drop Role"},
	} {
		t.Run(tt.name, func(t *testing.T) {
			if uint32(tt.priv) != tt.want || p.Priv2Str[tt.priv] != tt.name || p.Priv2UserCol[tt.priv] != tt.column || p.Col2PrivType[tt.column] != tt.priv || p.Priv2SetStr[tt.priv] != tt.set {
				t.Fatalf("privilege %d: label %q, column %q, set %q", tt.priv, p.Priv2Str[tt.priv], p.Priv2UserCol[tt.priv], p.Priv2SetStr[tt.priv])
			}
		})
	}
	for _, tt := range []struct {
		name      string
		got, want []p.PrivilegeType
	}{
		{"global", p.AllGlobalPrivs, []p.PrivilegeType{4, 8, 16, 32, 2, 1024, 2048, 4096, 8192, 16384, 64, 128, 32768, 65536, 256, 512, 131072, 262144, 524288, 1048576}},
		{"database", p.AllDBPrivs, []p.PrivilegeType{4, 8, 16, 32, 2, 1024, 4096, 16384, 32768, 65536, 131072, 262144}},
		{"table", p.AllTablePrivs, []p.PrivilegeType{4, 8, 16, 32, 2, 1024, 4096, 16384, 65536}},
		{"column", p.AllColumnPrivs, []p.PrivilegeType{4, 8, 16}},
	} {
		t.Run(tt.name, func(t *testing.T) {
			if !reflect.DeepEqual(tt.got, tt.want) {
				t.Fatalf("scope = %v, want %v", tt.got, tt.want)
			}
		})
	}
	if p.AllPriv != 2097152 || p.AllPrivMask != 2097151 || p.SetStr2Priv["Grant"] != 4096 || p.SetStr2Priv["select"] != 0 || p.SetStr2Priv["Create Role"] != 0 {
		t.Fatal("privilege sentinel/reverse mapping changed")
	}
}

func TestBaseSQLModes(t *testing.T) {
	modes := []struct {
		name string
		mode p.SQLMode
		bit  uint
	}{
		{"REAL_AS_FLOAT", p.ModeRealAsFloat, 1}, {"PIPES_AS_CONCAT", p.ModePipesAsConcat, 2}, {"ANSI_QUOTES", p.ModeANSIQuotes, 3}, {"IGNORE_SPACE", p.ModeIgnoreSpace, 4}, {"NOT_USED", p.ModeNotUsed, 5}, {"ONLY_FULL_GROUP_BY", p.ModeOnlyFullGroupBy, 6}, {"NO_UNSIGNED_SUBTRACTION", p.ModeNoUnsignedSubtraction, 7}, {"NO_DIR_IN_CREATE", p.ModeNoDirInCreate, 8}, {"POSTGRESQL", p.ModePostgreSQL, 9}, {"ORACLE", p.ModeOracle, 10}, {"MSSQL", p.ModeMsSQL, 11}, {"DB2", p.ModeDb2, 12}, {"MAXDB", p.ModeMaxdb, 13}, {"NO_KEY_OPTIONS", p.ModeNoKeyOptions, 14}, {"NO_TABLE_OPTIONS", p.ModeNoTableOptions, 15}, {"NO_FIELD_OPTIONS", p.ModeNoFieldOptions, 16}, {"MYSQL323", p.ModeMySQL323, 17}, {"MYSQL40", p.ModeMySQL40, 18}, {"ANSI", p.ModeANSI, 19}, {"NO_AUTO_VALUE_ON_ZERO", p.ModeNoAutoValueOnZero, 20}, {"NO_BACKSLASH_ESCAPES", p.ModeNoBackslashEscapes, 21}, {"STRICT_TRANS_TABLES", p.ModeStrictTransTables, 22}, {"STRICT_ALL_TABLES", p.ModeStrictAllTables, 23}, {"NO_ZERO_IN_DATE", p.ModeNoZeroInDate, 24}, {"NO_ZERO_DATE", p.ModeNoZeroDate, 25}, {"INVALID_DATES", p.ModeInvalidDates, 26}, {"ERROR_FOR_DIVISION_BY_ZERO", p.ModeErrorForDivisionByZero, 27}, {"TRADITIONAL", p.ModeTraditional, 28}, {"NO_AUTO_CREATE_USER", p.ModeNoAutoCreateUser, 29}, {"HIGH_NOT_PRECEDENCE", p.ModeHighNotPrecedence, 30}, {"NO_ENGINE_SUBSTITUTION", p.ModeNoEngineSubstitution, 31}, {"PAD_CHAR_TO_FULL_LENGTH", p.ModePadCharToFullLength, 32}, {"ALLOW_INVALID_DATES", p.ModeAllowInvalidDates, 33},
	}
	for _, tt := range modes {
		t.Run(tt.name, func(t *testing.T) {
			want := p.SQLMode(1) << tt.bit
			got, err := p.GetSQLMode(tt.name)
			if err != nil || got != want || tt.mode != want || p.Str2SQLMode[tt.name] != want {
				t.Fatalf("mode = %d, %v, want %d", got, err, want)
			}
		})
	}
	for _, tt := range []struct {
		name string
		bit  uint
		has  func(p.SQLMode) bool
	}{
		{"real", 1, p.SQLMode.HasRealAsFloatMode}, {"pipes", 2, p.SQLMode.HasPipesAsConcatMode}, {"quotes", 3, p.SQLMode.HasANSIQuotesMode}, {"space", 4, p.SQLMode.HasIgnoreSpaceMode}, {"group", 6, p.SQLMode.HasOnlyFullGroupBy}, {"unsigned", 7, p.SQLMode.HasNoUnsignedSubtractionMode}, {"escapes", 21, p.SQLMode.HasNoBackslashEscapesMode}, {"zero in date", 24, p.SQLMode.HasNoZeroInDateMode}, {"zero date", 25, p.SQLMode.HasNoZeroDateMode}, {"division", 27, p.SQLMode.HasErrorForDivisionByZeroMode}, {"user", 29, p.SQLMode.HasNoAutoCreateUserMode}, {"not", 30, p.SQLMode.HasHighNotPrecedenceMode}, {"padding", 32, p.SQLMode.HasPadCharToFullLengthMode}, {"invalid dates", 33, p.SQLMode.HasAllowInvalidDatesMode},
	} {
		t.Run(tt.name, func(t *testing.T) {
			for bit := uint(0); bit < 35; bit++ {
				if tt.has(p.SQLMode(1)<<bit) != (bit == tt.bit) {
					t.Fatalf("predicate bit %d", bit)
				}
			}
			if tt.has(0) || !tt.has(-1) || tt.has(^(p.SQLMode(1) << tt.bit)) {
				t.Fatal("mode isolation failed")
			}
		})
	}
	if p.SQLMode(0).HasStrictMode() || !p.SQLMode(1<<22).HasStrictMode() || !p.SQLMode(1<<23).HasStrictMode() || p.SQLMode(1<<24).HasStrictMode() {
		t.Fatal("strict modes changed")
	}
	const ansi = "REAL_AS_FLOAT,PIPES_AS_CONCAT,ANSI_QUOTES,IGNORE_SPACE,ONLY_FULL_GROUP_BY,ANSI"
	for _, tt := range []struct{ name, in, want string }{
		{"empty", ",,  ", ""}, {"case duplicate", "ansi,ANSI  ", ansi}, {"order", "ANSI_QUOTES,ansi", "ANSI_QUOTES,REAL_AS_FLOAT,PIPES_AS_CONCAT,IGNORE_SPACE,ONLY_FULL_GROUP_BY,ANSI"}, {"traditional", "traditional", "STRICT_TRANS_TABLES,STRICT_ALL_TABLES,NO_ZERO_IN_DATE,NO_ZERO_DATE,ERROR_FOR_DIVISION_BY_ZERO,NO_AUTO_CREATE_USER,NO_ENGINE_SUBSTITUTION,TRADITIONAL"}, {"spaces preserved", " ANSI_QUOTES,IGNORE_SPACE\t", " ANSI_QUOTES,IGNORE_SPACE\t"}, {"old mode", "mysql323", "MYSQL323,HIGH_NOT_PRECEDENCE"},
	} {
		t.Run(tt.name, func(t *testing.T) {
			if got := p.FormatSQLModeStr(tt.in); got != tt.want {
				t.Fatalf("format = %q, want %q", got, tt.want)
			}
		})
	}
	for _, tt := range []struct {
		name, in string
		want     p.SQLMode
		invalid  string
	}{
		{"empty", ",,", 0, ""}, {"duplicates", "ANSI_QUOTES,,ANSI_QUOTES", 8, ""}, {"prefix", "ANSI_QUOTES,BOGUS,PIPES_AS_CONCAT", 8, "BOGUS"}, {"lowercase", "ansi_quotes", 0, "ansi_quotes"}, {"space", "ANSI_QUOTES, IGNORE_SPACE", 8, " IGNORE_SPACE"},
	} {
		t.Run(tt.name, func(t *testing.T) {
			got, err := p.GetSQLMode(tt.in)
			if got != tt.want {
				t.Fatalf("mode = %d, want %d", got, tt.want)
			}
			if tt.invalid == "" {
				if err != nil {
					t.Fatal(err)
				}
				return
			}
			var sqlErr *p.SQLError
			if !errors.As(err, &sqlErr) || sqlErr.Code != 1231 || sqlErr.State != "42000" || sqlErr.Message != "Variable 'sql_mode' can't be set to the value of '"+tt.invalid+"'" {
				t.Fatalf("invalid mode error = %v", err)
			}
		})
	}
	if got, err := p.GetSQLMode(p.DefaultSQLMode); err != nil || got != 0xab400040 {
		t.Fatalf("default mode = %#x, %v", got, err)
	}
}

type baseFailWriter struct{ err error }

func (w baseFailWriter) Write([]byte) (int, error) { return 0, w.err }

func TestBasePriority(t *testing.T) {
	for _, tt := range []struct {
		name       string
		value      p.PriorityEnum
		label, out string
	}{
		{"none", p.NoPriority, "NO_PRIORITY", ""}, {"low", p.LowPriority, "LOW_PRIORITY", "LOW_PRIORITY"}, {"high", p.HighPriority, "HIGH_PRIORITY", "HIGH_PRIORITY"}, {"delayed", p.DelayedPriority, "DELAYED", "DELAYED"},
	} {
		t.Run(tt.name, func(t *testing.T) {
			if p.Str2Priority(strings.ToLower(tt.label)) != tt.value || p.Priority2Str[tt.value] != tt.label {
				t.Fatal("priority mapping changed")
			}
			var b strings.Builder
			if err := tt.value.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &b)); err != nil || b.String() != tt.out {
				t.Fatalf("restore = %q, %v", b.String(), err)
			}
		})
	}
	for _, s := range []string{"", "unknown", " HIGH_PRIORITY"} {
		if p.Str2Priority(s) != 0 {
			t.Fatalf("unexpected priority for %q", s)
		}
	}
	var b strings.Builder
	unknown := p.PriorityEnum(99)
	if err := unknown.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &b)); err == nil || err.Error() != "undefined PriorityEnum Type[99]" || b.Len() != 0 {
		t.Fatalf("unknown priority: %q %v", b.String(), err)
	}
	sentinel := errors.New("synthetic writer failure")
	ctx := format.NewRestoreCtx(format.DefaultRestoreFlags, baseFailWriter{sentinel})
	priority := p.HighPriority
	if !errors.Is(priority.Restore(ctx), sentinel) {
		t.Fatal("writer error lost")
	}
	priority = p.NoPriority
	if !errors.Is(priority.Restore(ctx), sentinel) {
		t.Fatal("sticky writer error lost")
	}
}
