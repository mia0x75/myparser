package model

import (
	"encoding/json"
	"reflect"
	"testing"

	"github.com/mia0x75/myparser/mysql"
	"github.com/mia0x75/myparser/types"
)

func TestModelNameContract(t *testing.T) {
	for _, tc := range []struct {
		name, input, lower string
	}{
		{"empty", "", ""},
		{"ascii", "Mock_NAME", "mock_name"},
		{"unicode", "ÄBC用户", "äbc用户"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			got := NewCIStr(tc.input)
			if got.O != tc.input || got.L != tc.lower || got.String() != tc.input {
				t.Fatalf("name = %#v, want original %q and lower %q", got, tc.input, tc.lower)
			}
		})
	}
	for _, tc := range []struct {
		name, input, output string
		want                CIStr
	}{
		{"string", `"Mock_NAME"`, `{"O":"Mock_NAME","L":"mock_name"}`, CIStr{"Mock_NAME", "mock_name"}},
		{"explicit_object", `{"O":"Mock","L":"EXPLICIT"}`, `{"O":"Mock","L":"EXPLICIT"}`, CIStr{"Mock", "EXPLICIT"}},
		{"partial_object", `{"O":"Mock"}`, `{"O":"Mock","L":""}`, CIStr{"Mock", ""}},
		{"null", `null`, `{"O":"","L":""}`, CIStr{}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			var got CIStr
			if err := json.Unmarshal([]byte(tc.input), &got); err != nil || got != tc.want {
				t.Fatalf("decode = %#v, %v, want %#v", got, err, tc.want)
			}
			data, err := json.Marshal(got)
			if err != nil || string(data) != tc.output {
				t.Fatalf("encode = %s, %v, want %s", data, err, tc.output)
			}
		})
	}
	for _, input := range []string{"17", "[]", "{"} {
		t.Run("invalid/"+input, func(t *testing.T) {
			var got CIStr
			if err := json.Unmarshal([]byte(input), &got); err == nil {
				t.Fatal("invalid name JSON accepted")
			}
		})
	}
	cols := []*ColumnInfo{{Name: CIStr{"Mock_NAME", "mock_name"}}}
	if FindColumnInfo(cols, "MOCK_NAME") != cols[0] || FindColumnInfo(cols, "absent") != nil || FindColumnInfo(nil, "x") != nil {
		t.Fatal("column name lookup contract changed")
	}
}

func TestModelColumnContract(t *testing.T) {
	for _, tc := range []struct {
		name  string
		value any
		bad   bool
	}{
		{"bit_text", "01", false},
		{"bit_empty", "", false},
		{"bit_raw", "\x00\xff", false},
		{"bit_nil", nil, false},
		{"bit_invalid", 7, true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			col := &ColumnInfo{Name: CIStr{"Mock_COL", "mock_col"}, FieldType: *types.NewFieldType(mysql.TypeBit)}
			err := col.SetDefaultValue(tc.value)
			if tc.bad {
				if !types.ErrInvalidDefault.Equal(err) {
					t.Fatalf("invalid bit default error = %v", err)
				}
				return
			}
			if err != nil || !reflect.DeepEqual(col.GetDefaultValue(), tc.value) {
				t.Fatalf("bit default = %#v, %v, want %#v", col.GetDefaultValue(), err, tc.value)
			}
		})
	}
	col := &ColumnInfo{FieldType: *types.NewFieldType(mysql.TypeLong), GeneratedExprString: "mock_a + 1"}
	if err := col.SetDefaultValue(42); err != nil || col.GetDefaultValue() != 42 || !col.IsGenerated() {
		t.Fatal("non-bit default or generated expression changed")
	}
	col.GeneratedExprString = ""
	if col.IsGenerated() {
		t.Fatal("empty generated expression must not be generated")
	}
	col.Tp, col.DefaultValue, col.DefaultValueBit = mysql.TypeBit, "legacy", []byte{}
	if col.GetDefaultValue() != "" {
		t.Fatal("nonnil empty bit storage must take precedence")
	}
	col.DefaultValueBit = nil
	if col.GetDefaultValue() != "legacy" {
		t.Fatal("nil bit storage must use the legacy default")
	}
}

func TestModelCloneContract(t *testing.T) {
	t.Run("column_shallow", func(t *testing.T) {
		col := &ColumnInfo{ID: 7, DefaultValueBit: []byte("01"), Dependences: map[string]struct{}{"mock_a": {}},
			FieldType: types.FieldType{Elems: []string{"mock_elem"}}}
		clone := col.Clone()
		if clone == col || !reflect.DeepEqual(clone, col) {
			t.Fatal("column clone value or outer identity changed")
		}
		clone.ID = 8
		if col.ID != 7 || &clone.DefaultValueBit[0] != &col.DefaultValueBit[0] || &clone.Elems[0] != &col.Elems[0] {
			t.Fatal("column scalar copy or existing slice sharing changed")
		}
		clone.Dependences["mock_b"] = struct{}{}
		if _, ok := col.Dependences["mock_b"]; !ok {
			t.Fatal("column existing map sharing changed")
		}
	})
	t.Run("index_and_foreign_key", func(t *testing.T) {
		idx := &IndexInfo{Columns: []*IndexColumn{{Name: CIStr{"Mock_COL", "mock_col"}, Length: 3}}}
		clone := idx.Clone()
		if clone == idx || !reflect.DeepEqual(clone, idx) || clone.Columns[0] == idx.Columns[0] {
			t.Fatal("index clone must copy its column nodes")
		}
		clone.Columns[0].Length = 9
		clone.Columns[0] = nil
		if idx.Columns[0] == nil || idx.Columns[0].Length != 3 {
			t.Fatal("index clone leaked a column or list mutation")
		}
		fk := &FKInfo{Cols: []CIStr{{"Mock_COL", "mock_col"}}, RefCols: []CIStr{{"Mock_REF", "mock_ref"}}}
		copyFK := fk.Clone()
		if copyFK == fk || !reflect.DeepEqual(copyFK, fk) {
			t.Fatal("foreign-key clone value or outer identity changed")
		}
		copyFK.Cols[0].O, copyFK.RefCols[0].O = "changed", "changed"
		if fk.Cols[0].O != "Mock_COL" || fk.RefCols[0].O != "Mock_REF" {
			t.Fatal("foreign-key clone leaked a name-slice mutation")
		}
	})
	t.Run("database_clone_and_copy", func(t *testing.T) {
		table := &TableInfo{ID: 3, Columns: []*ColumnInfo{{ID: 4}},
			Indices:     []*IndexInfo{{Columns: []*IndexColumn{{Length: 5}}}},
			ForeignKeys: []*FKInfo{{Cols: []CIStr{{"Mock", "mock"}}, RefCols: []CIStr{{"Mock_REF", "mock_ref"}}}}, Partition: &PartitionInfo{}, View: &ViewInfo{}}
		db := &DBInfo{Tables: []*TableInfo{table}}
		clone := db.Clone()
		if clone == db || !reflect.DeepEqual(clone, db) || clone.Tables[0] == table || clone.Tables[0].Columns[0] == table.Columns[0] ||
			clone.Tables[0].Indices[0] == table.Indices[0] || clone.Tables[0].ForeignKeys[0] == table.ForeignKeys[0] {
			t.Fatal("database clone must copy table and metadata nodes")
		}
		ct := clone.Tables[0]
		if ct.Partition != table.Partition || ct.View != table.View {
			t.Fatal("table existing partition/view sharing changed")
		}
		ct.Columns[0].ID, ct.Indices[0].Columns[0].Length, ct.ForeignKeys[0].Cols[0].O = 9, 9, "changed"
		ct.Columns[0], ct.Indices[0], ct.ForeignKeys[0], clone.Tables[0] = nil, nil, nil, nil
		if db.Tables[0] != table || table.Columns[0].ID != 4 || table.Indices[0].Columns[0].Length != 5 || table.ForeignKeys[0].Cols[0].O != "Mock" {
			t.Fatal("database clone leaked a nested/list mutation")
		}
		copyDB := db.Copy()
		if copyDB == db || copyDB.Tables[0] != table {
			t.Fatal("database shallow copy must share table pointers")
		}
		copyDB.Tables[0] = nil
		if db.Tables[0] != table {
			t.Fatal("database shallow copy must copy its list container")
		}
	})
}

func TestModelTableContract(t *testing.T) {
	first := &ColumnInfo{Name: CIStr{"Mock_COL", "mock_col"}, Offset: 0, State: StatePublic,
		FieldType: types.FieldType{Flag: mysql.PriKeyFlag | mysql.AutoIncrementFlag | mysql.UnsignedFlag}}
	later := &ColumnInfo{Offset: 2, State: StatePublic}
	idx := &IndexInfo{Name: CIStr{"Mock_IDX", "mock_idx"}, Columns: []*IndexColumn{{Name: first.Name, Length: types.UnspecifiedLength}}}
	table := &TableInfo{PKIsHandle: true, Columns: []*ColumnInfo{later, {Offset: 1, State: StateWriteOnly}, first}, Indices: []*IndexInfo{idx}}
	cols := table.Cols()
	if len(cols) != 3 || cols[0] != first || cols[1] != nil || cols[2] != later {
		t.Fatalf("public columns = %#v, want offset order with a hole", cols)
	}
	if table.GetPkName() != first.Name || table.GetPkColInfo() != first || table.GetAutoIncrementColInfo() != first || !table.IsAutoIncColUnsigned() {
		t.Fatal("primary/auto-increment column lookup changed")
	}
	table.PKIsHandle = false
	if table.GetPkName() != (CIStr{}) || table.GetPkColInfo() != first {
		t.Fatal("primary-key name gate differs from column lookup")
	}
	if table.FindIndexByName("mock_idx") != idx || table.FindIndexByName("MOCK_IDX") != nil || !table.ColumnIsInIndex(first) || idx.HasPrefixIndex() {
		t.Fatal("index name/column/full-length contract changed")
	}
	idx.Columns[0].Length = 3
	if !idx.HasPrefixIndex() || table.ColumnIsInIndex(&ColumnInfo{Name: CIStr{"Absent", "absent"}}) {
		t.Fatal("prefix or absent-column index lookup changed")
	}
	empty := &TableInfo{}
	if len(empty.Cols()) != 0 || empty.GetPkColInfo() != nil || empty.GetAutoIncrementColInfo() != nil || empty.IsAutoIncColUnsigned() || empty.FindIndexByName("absent") != nil || empty.IsView() || empty.GetPartitionInfo() != nil {
		t.Fatal("empty table lookup contract changed")
	}
	table.View, table.Partition = &ViewInfo{}, &PartitionInfo{Definitions: []PartitionDefinition{{ID: 7, Name: CIStr{"Mock_PART", "mock_part"}}}}
	if !table.IsView() || table.GetPartitionInfo() != nil || table.Partition.GetNameByID(7) != "mock_part" || table.Partition.GetNameByID(8) != "" {
		t.Fatal("view or disabled partition lookup changed")
	}
	table.Partition.Enable = true
	if table.GetPartitionInfo() != table.Partition {
		t.Fatal("enabled partition must return the existing metadata")
	}
}
