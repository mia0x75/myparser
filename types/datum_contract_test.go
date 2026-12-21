package types_test

import (
	"math"
	"reflect"
	"testing"
	"time"

	"github.com/mia0x75/myparser/mysql"
	"github.com/mia0x75/myparser/types"
	"github.com/mia0x75/myparser/types/json"
)

func TestTypesDatumValues(t *testing.T) {
	for _, tc := range []struct {
		name  string
		value any
		kind  byte
		want  string
	}{
		{"true", true, types.KindInt64, "1"},
		{"false", false, types.KindInt64, "0"},
		{"int", int(-12), types.KindInt64, "-12"},
		{"int64", int64(math.MinInt64), types.KindInt64, "-9223372036854775808"},
		{"uint64", uint64(math.MaxUint64), types.KindUint64, "18446744073709551615"},
		{"float32", float32(1.25), types.KindFloat32, "1.25"},
		{"float64", float64(-1.25), types.KindFloat64, "-1.25"},
		{"string", "ÄBC", types.KindString, "ÄBC"},
		{"bytes", []byte("abc"), types.KindBytes, "abc"},
		{"bit", types.BitLiteral{65}, types.KindBinaryLiteral, "A"},
		{"hex", types.HexLiteral{66}, types.KindBinaryLiteral, "B"},
		{"binary", types.BinaryLiteral{67}, types.KindBinaryLiteral, "C"},
		{"decimal", contractDecimal(t, "12.3400"), types.KindMysqlDecimal, "12.3400"},
		{"duration", types.Duration{Duration: time.Hour + time.Second, Fsp: 0}, types.KindMysqlDuration, "01:00:01"},
		{"enum", types.Enum{Name: "Green", Value: 2}, types.KindMysqlEnum, "Green"},
		{"set", types.Set{Name: "Red,Green", Value: 3}, types.KindMysqlSet, "Red,Green"},
		{"time", types.Time{Time: types.FromDate(2024, 2, 29, 12, 34, 56, 0), Type: mysql.TypeDate}, types.KindMysqlTime, "2024-02-29"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			d := types.NewDatum(tc.value)
			got, err := d.ToString()
			if err != nil || got != tc.want || d.Kind() != tc.kind {
				t.Fatalf("datum = (%d, %q, %v), want (%d, %q, nil)", d.Kind(), got, err, tc.kind, tc.want)
			}
			if !reflect.DeepEqual(types.NewDatum(d.GetValue()), d) {
				t.Fatal("GetValue lost the stored value or kind")
			}
		})
	}
	var d types.Datum
	if !d.IsNull() || d.GetValue() != nil {
		t.Fatal("zero Datum is not NULL")
	}
	d.SetValue([]any{1, "x"})
	if d.Kind() != types.KindInterface {
		t.Fatal("SetValue changed opaque slice dispatch")
	}
	nested := types.NewDatum([]any{1, "x"})
	row := nested.GetInterface()
	if !reflect.DeepEqual(row, types.MakeDatums(1, "x")) {
		t.Fatalf("nested Datum = %#v", row)
	}
	d.SetValue(struct{ N int }{7})
	if _, err := d.ToString(); err == nil {
		t.Fatal("opaque value unexpectedly formatted")
	}
	d.SetNull()
	if !d.IsNull() || d.GetValue() != nil {
		t.Fatal("SetNull retained a visible value")
	}
	got, err := types.DatumsToString([]types.Datum{types.NewDatum(nil), types.MinNotNullDatum(), types.MaxValueDatum(), types.NewDatum(2)}, true)
	if err != nil || got != "(NULL, -inf, +inf, 2)" {
		t.Fatalf("special row = %q, %v", got, err)
	}
	if _, err := types.DatumsToString(types.MakeDatums(nil), false); err == nil {
		t.Fatal("NULL formatted without special-value mode")
	}
}

func TestTypesDatumOwnership(t *testing.T) {
	b := []byte("abc")
	d := types.NewBytesDatum(b)
	d.SetCollation(7)
	d.SetLength(3)
	d.SetFrac(2)
	c := d.Copy()
	c.GetBytes()[0] = 'x'
	if string(b) != "abc" || c.Collation() != 7 || c.Length() != 3 || c.Frac() != 2 {
		t.Fatal("Copy lost metadata or retained bytes")
	}
	b[1] = 'y'
	if d.GetString() != "ayc" || c.GetString() != "xbc" {
		t.Fatal("borrowed bytes or independent copy changed")
	}
	dec := contractDecimal(t, "12.34")
	d.SetMysqlDecimal(dec)
	c = d.Copy()
	c.GetMysqlDecimal().FromInt(99)
	if dec.String() != "12.34" {
		t.Fatal("Copy retained decimal storage")
	}
	opaque := &struct{ N int }{7}
	d.SetInterface(opaque)
	if d.Copy().GetInterface() != opaque {
		t.Fatal("opaque interface ownership changed")
	}
	j, err := json.ParseBinaryFromString(`{"a":1}`)
	if err != nil {
		t.Fatal(err)
	}
	d.SetMysqlJSON(j)
	c = d.Copy()
	if &d.GetMysqlJSON().Value[0] != &j.Value[0] || &c.GetMysqlJSON().Value[0] == &j.Value[0] {
		t.Fatal("JSON borrow/copy ownership changed")
	}
	d.SetBytesAsString(b)
	b[0] = 'z'
	if d.Kind() != types.KindString || d.GetString() != "zyc" {
		t.Fatal("SetBytesAsString stopped borrowing")
	}
	raw := []byte{1, 2}
	d.SetRaw(raw)
	d.Copy().GetRaw()[0] = 9
	if d.Kind() != types.KindRaw || raw[0] != 1 {
		t.Fatal("raw Copy retained storage")
	}
	d.SetAutoID(-1, mysql.UnsignedFlag)
	if d.Kind() != types.KindUint64 || d.GetUint64() != math.MaxUint64 {
		t.Fatal("unsigned auto ID changed")
	}
	d.SetAutoID(-1, 0)
	if d.Kind() != types.KindInt64 || d.GetInt64() != -1 {
		t.Fatal("signed auto ID changed")
	}
	row := types.MakeDatums([]byte("abc"), dec)
	copy := types.CopyRow(row)
	copy[0].GetBytes()[0] = 'x'
	copy[1].GetMysqlDecimal().FromInt(1)
	if row[0].GetString() != "abc" || row[1].GetMysqlDecimal().String() != "12.34" {
		t.Fatal("CopyRow retained mutable values")
	}
	text := types.NewDatum("123")
	encoded, err := text.ToMysqlJSON()
	if err != nil || encoded.String() != `"123"` {
		t.Fatalf("primitive JSON = %s, %v", encoded.String(), err)
	}
	bytes, err := text.ToBytes()
	if err != nil || string(bytes) != "123" {
		t.Fatalf("ToBytes = %q, %v", bytes, err)
	}
}

func TestTypesComputePlus(t *testing.T) {
	for _, tc := range []struct {
		name     string
		a, b     any
		kind     byte
		want     string
		overflow bool
	}{
		{"signed", int64(-3), int64(5), types.KindInt64, "2", false},
		{"mixed", uint64(5), int64(-3), types.KindUint64, "2", false},
		{"mixed_reverse", int64(-3), uint64(5), types.KindUint64, "2", false},
		{"unsigned", uint64(3), uint64(5), types.KindUint64, "8", false},
		{"float", float64(1.25), float64(2.5), types.KindFloat64, "3.75", false},
		{"overflow", int64(math.MaxInt64), int64(1), types.KindInt64, "0", true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			d, err := types.ComputePlus(types.NewDatum(tc.a), types.NewDatum(tc.b))
			got, e := d.ToString()
			if (err != nil) != tc.overflow || (err != nil && !types.ErrOverflow.Equal(err)) || e != nil || got != tc.want || d.Kind() != tc.kind {
				t.Fatalf("plus = %d %q, %v / %v", d.Kind(), got, err, e)
			}
		})
	}
	a, b := types.NewDecimalDatum(contractDecimal(t, "1.20")), types.NewDecimalDatum(contractDecimal(t, "2.345"))
	a.SetFrac(2)
	b.SetFrac(3)
	d, err := types.ComputePlus(a, b)
	if err != nil || d.GetMysqlDecimal().String() != "3.545" || d.Frac() != 3 {
		t.Fatalf("decimal plus = %#v, %v", d, err)
	}
	if _, err := types.ComputePlus(types.NewDatum("1"), types.NewDatum(2)); err == nil {
		t.Fatal("unsupported operands accepted")
	}
}
