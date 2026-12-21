package model

import (
	"encoding/json"
	"math"
	"strconv"
	"testing"
)

func TestModelEnumContract(t *testing.T) {
	for _, tc := range []struct {
		name, got, want string
		value, number   int
	}{
		{"none", StateNone.String(), "none", int(StateNone), 0},
		{"delete", StateDeleteOnly.String(), "delete only", int(StateDeleteOnly), 1},
		{"write", StateWriteOnly.String(), "write only", int(StateWriteOnly), 2},
		{"write_reorg", StateWriteReorganization.String(), "write reorganization", int(StateWriteReorganization), 3},
		{"delete_reorg", StateDeleteReorganization.String(), "delete reorganization", int(StateDeleteReorganization), 4},
		{"public", StatePublic.String(), "public", int(StatePublic), 5},
		{"unknown_state", SchemaState(255).String(), "none", 255, 255},
		{"btree", IndexTypeBtree.String(), "BTREE", int(IndexTypeBtree), 1},
		{"hash", IndexTypeHash.String(), "HASH", int(IndexTypeHash), 2},
		{"rtree", IndexTypeRtree.String(), "RTREE", int(IndexTypeRtree), 3},
		{"invalid_index", IndexTypeInvalid.String(), "", int(IndexTypeInvalid), 0},
		{"unknown_index", IndexType(99).String(), "", 99, 99},
		{"range", PartitionTypeRange.String(), "RANGE", int(PartitionTypeRange), 1},
		{"hash_partition", PartitionTypeHash.String(), "HASH", int(PartitionTypeHash), 2},
		{"list", PartitionTypeList.String(), "LIST", int(PartitionTypeList), 3},
		{"key", PartitionTypeKey.String(), "KEY", int(PartitionTypeKey), 4},
		{"unknown_partition", PartitionType(99).String(), "", 99, 99},
	} {
		t.Run(tc.name, func(t *testing.T) {
			if tc.got != tc.want || tc.value != tc.number {
				t.Fatalf("enum = %d/%q, want %d/%q", tc.value, tc.got, tc.number, tc.want)
			}
		})
	}
	for _, tc := range []struct {
		name string
		got  uint64
		want uint64
	}{
		{"ignore_truncate", FlagIgnoreTruncate, 1}, {"truncate_warning", FlagTruncateAsWarning, 2},
		{"pad", FlagPadCharToFullLength, 4}, {"insert", FlagInInsertStmt, 8},
		{"update_delete", FlagInUpdateOrDeleteStmt, 16}, {"select", FlagInSelectStmt, 32},
		{"overflow", FlagOverflowAsWarning, 64}, {"zero_date", FlagIgnoreZeroInDate, 128}, {"zero_division", FlagDividedByZeroAsWarning, 256},
	} {
		t.Run(tc.name, func(t *testing.T) {
			data, err := json.Marshal(tc.got)
			if err != nil || string(data) != strconv.FormatUint(tc.want, 10) {
				t.Fatalf("serialized flag = %s, %v, want %d", data, err, tc.want)
			}
		})
	}
	if ColumnInfoVersion0 != 0 || ColumnInfoVersion1 != 1 || TableInfoVersion0 != 0 || TableInfoVersion1 != 1 || CurrLatestTableInfoVersion != 1 {
		t.Fatal("metadata version values changed")
	}
	for _, tc := range []struct {
		name  string
		value int
		want  []string
	}{
		{"zero", 0, []string{"UNDEFINED", "DEFINER", "LOCAL"}},
		{"one", 1, []string{"MERGE", "INVOKER", "CASCADED"}},
		{"two", 2, []string{"TEMPTABLE", "DEFINER", "CASCADED"}},
		{"unknown", 99, []string{"UNDEFINED", "DEFINER", "CASCADED"}},
	} {
		t.Run("view/"+tc.name, func(t *testing.T) {
			alg, sec, opt := ViewAlgorithm(tc.value), ViewSecurity(tc.value), ViewCheckOption(tc.value)
			if alg.String() != tc.want[0] || sec.String() != tc.want[1] || opt.String() != tc.want[2] {
				t.Fatalf("view strings = %s/%s/%s, want %v", alg.String(), sec.String(), opt.String(), tc.want)
			}
		})
	}
	if AlgorithmUndefined != 0 || AlgorithmMerge != 1 || AlgorithmTemptable != 2 || SecurityDefiner != 0 || SecurityInvoker != 1 || CheckOptionLocal != 0 || CheckOptionCascaded != 1 {
		t.Fatal("view option values changed")
	}
}

func TestModelDDLContract(t *testing.T) {
	for _, tc := range []struct {
		name string
		act  ActionType
		id   byte
	}{
		{"none", ActionNone, 0}, {"create schema", ActionCreateSchema, 1}, {"drop schema", ActionDropSchema, 2},
		{"create table", ActionCreateTable, 3}, {"drop table", ActionDropTable, 4}, {"add column", ActionAddColumn, 5},
		{"drop column", ActionDropColumn, 6}, {"add index", ActionAddIndex, 7}, {"drop index", ActionDropIndex, 8},
		{"add foreign key", ActionAddForeignKey, 9}, {"drop foreign key", ActionDropForeignKey, 10},
		{"truncate table", ActionTruncateTable, 11}, {"modify column", ActionModifyColumn, 12},
		{"rebase auto_increment ID", ActionRebaseAutoID, 13}, {"rename table", ActionRenameTable, 14},
		{"set default value", ActionSetDefaultValue, 15}, {"shard row ID", ActionShardRowID, 16},
		{"modify table comment", ActionModifyTableComment, 17}, {"rename index", ActionRenameIndex, 18},
		{"add partition", ActionAddTablePartition, 19}, {"drop partition", ActionDropTablePartition, 20},
		{"create view", ActionCreateView, 21}, {"modify table charset and collate", ActionModifyTableCharsetAndCollate, 22},
		{"truncate partition", ActionTruncateTablePartition, 23}, {"drop view", ActionDropView, 24},
		{"recover table", ActionRecoverTable, 25}, {"modify schema charset and collate", ActionModifySchemaCharsetAndCollate, 26},
	} {
		t.Run(tc.name, func(t *testing.T) {
			data, err := json.Marshal(tc.act)
			if byte(tc.act) != tc.id || tc.act.String() != tc.name || err != nil || string(data) != strconv.Itoa(int(tc.id)) {
				t.Fatalf("DDL action = %d/%q/%s, %v, want %d/%q", tc.act, tc.act.String(), data, err, tc.id, tc.name)
			}
		})
	}
	if ActionType(255).String() != "none" || AddIndexStr != "add index" {
		t.Fatal("DDL fallback or add-index name changed")
	}
}

func TestModelHistoryContract(t *testing.T) {
	db, table := &DBInfo{ID: 1}, &TableInfo{ID: 2}
	h := &HistoryInfo{FinishedTS: 99}
	h.AddDBInfo(7, db)
	h.AddTableInfo(8, table)
	if h.SchemaVersion != 8 || h.DBInfo != db || h.TableInfo != table || h.FinishedTS != 99 {
		t.Fatal("history must retain assigned metadata pointers and finished timestamp")
	}
	h.Clean()
	if h.SchemaVersion != 0 || h.DBInfo != nil || h.TableInfo != nil || h.FinishedTS != 99 {
		t.Fatal("history cleanup fields changed")
	}
	if NewDDLReorgMeta().EndHandle != math.MaxInt64 {
		t.Fatal("reorganization default end handle changed")
	}
}

func TestModelTimestampContract(t *testing.T) {
	for _, tc := range []struct {
		name string
		ts   uint64
		ms   int64
	}{
		{"zero", 0, 0}, {"logical_only", 262143, 0}, {"millisecond", 262144, 1},
		{"subsecond", 261881856, 999}, {"second", 262144000, 1000},
		{"physical_and_logical", (1700000000123 << 18) | 12345, 1700000000123},
	} {
		t.Run(tc.name, func(t *testing.T) {
			got := TSConvert2Time(tc.ts)
			if got.UnixMilli() != tc.ms || got.Nanosecond()%1000000 != 0 || !(&TableInfo{UpdateTS: tc.ts}).GetUpdateTime().Equal(got) {
				t.Fatalf("timestamp = %v, want physical milliseconds %d", got, tc.ms)
			}
		})
	}
}
