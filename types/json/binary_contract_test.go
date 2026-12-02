package json_test

import (
	"bytes"
	"encoding/hex"
	stdjson "encoding/json"
	"errors"
	"math"
	"strings"
	"testing"

	j "github.com/mia0x75/myparser/types/json"
)

func contractParse(t *testing.T, text string) j.BinaryJSON {
	t.Helper()
	v, err := j.ParseBinaryFromString(text)
	if err != nil {
		t.Fatalf("parse %q: %v", text, err)
	}
	return v
}

func contractText(t *testing.T, value j.BinaryJSON, want string) {
	t.Helper()
	got, err := value.MarshalJSON()
	if err != nil || string(got) != want {
		t.Fatalf("MarshalJSON = %q, %v; want %q", got, err, want)
	}
}

func TestJSONBinaryContract(t *testing.T) {
	t.Parallel()
	for _, tc := range []struct {
		name, input, hex, text, kind string
		code                         byte
	}{
		{"null", `null`, "00", `null`, "NULL", 4},
		{"true", `true`, "01", `true`, "BOOLEAN", 4},
		{"false", `false`, "02", `false`, "BOOLEAN", 4},
		{"negative", `-1`, "ffffffffffffffff", `-1`, "INTEGER", 9},
		{"integer", `1`, "0100000000000000", `1`, "INTEGER", 9},
		{"unsigned", `9223372036854775808`, "0000000000000080", `9223372036854775808`, "UNSIGNED INTEGER", 10},
		{"float", `1.5`, "000000000000f83f", `1.5`, "DOUBLE", 11},
		{"string", `"a"`, "0161", `"a"`, "STRING", 12},
		{"empty array", `[]`, "0000000008000000", `[]`, "ARRAY", 3},
		{"empty object", `{}`, "0000000008000000", `{}`, "OBJECT", 1},
		{"array offsets and inline literal", `[1,true,"a"]`, "0300000021000000091700000004010000000c1f00000001000000000000000161", `[1, true, "a"]`, "ARRAY", 3},
		{"object key and inline literal", `{"a":true}`, "0100000014000000130000000100040100000061", `{"a": true}`, "OBJECT", 1},
	} {
		t.Run(tc.name, func(t *testing.T) {
			v := contractParse(t, tc.input)
			if v.TypeCode != tc.code || hex.EncodeToString(v.Value) != tc.hex || v.Type() != tc.kind {
				t.Fatalf("encoding = (%x, %x, %s), want (%x, %s, %s)", v.TypeCode, v.Value, v.Type(), tc.code, tc.hex, tc.kind)
			}
			contractText(t, v, tc.text)
			wire, err := hex.DecodeString(tc.hex)
			if err != nil {
				t.Fatal(err)
			}
			contractText(t, j.BinaryJSON{TypeCode: tc.code, Value: wire}, tc.text)
		})
	}
	contractText(t, contractParse(t, `{"z":0,"a":1,"a":2}`), `{"a": 2, "z": 0}`)
	if got := (j.BinaryJSON{TypeCode: 255}).Type(); got != "UNKNOWN(255)" {
		t.Fatalf("unknown Type = %q", got)
	}
}

func TestJSONOwnership(t *testing.T) {
	t.Parallel()
	for _, input := range []string{`1`, `"text"`, `[true,{"a":2}]`} {
		t.Run(input, func(t *testing.T) {
			v := contractParse(t, input)
			before := bytes.Clone(v.Value)
			copyValue := v.Copy()
			created, err := j.CreateBinary(v)
			if err != nil {
				t.Fatal(err)
			}
			for name, clone := range map[string]j.BinaryJSON{"Copy": copyValue, "CreateBinary": created} {
				if clone.TypeCode != v.TypeCode || !bytes.Equal(clone.Value, before) {
					t.Fatalf("%s changed the value", name)
				}
			}
			copyValue.Value[0] ^= 1
			if !bytes.Equal(v.Value, before) || !bytes.Equal(created.Value, before) {
				t.Fatal("Copy shares storage")
			}
			created.Value[0] ^= 2
			if !bytes.Equal(v.Value, before) {
				t.Fatal("CreateBinary shares storage")
			}
		})
	}
}

func TestJSONConstructors(t *testing.T) {
	t.Parallel()
	for _, tc := range []struct {
		name string
		in   any
		text string
		code byte
	}{
		{"nil", nil, `null`, 4}, {"true", true, `true`, 4}, {"false", false, `false`, 4},
		{"signed", int64(-1), `-1`, 9}, {"unsigned", uint64(1), `1`, 10},
		{"float", 1.5, `1.5`, 11}, {"number integer", stdjson.Number("1"), `1`, 9},
		{"number float", stdjson.Number("1.25"), `1.25`, 11}, {"string", "text", `"text"`, 12},
		{"array", []any{int64(1), false}, `[1, false]`, 3},
		{"object", map[string]any{"b": true, "a": int64(1)}, `{"a": 1, "b": true}`, 1},
		{"typed nil array", []any(nil), `[]`, 3}, {"typed nil object", map[string]any(nil), `{}`, 1},
	} {
		t.Run(tc.name, func(t *testing.T) {
			v, err := j.CreateBinary(tc.in)
			if err != nil || v.TypeCode != tc.code {
				t.Fatalf("CreateBinary = type %x, %v; want %x", v.TypeCode, err, tc.code)
			}
			contractText(t, v, tc.text)
		})
	}
	for _, tc := range []struct {
		name string
		in   any
	}{
		{"int", int(1)}, {"bytes", []byte("x")}, {"struct", struct{}{}},
		{"nested array", []any{struct{}{}}}, {"nested object", map[string]any{"a": struct{}{}}},
		{"bad number", stdjson.Number("bad")},
	} {
		t.Run(tc.name, func(t *testing.T) {
			if _, err := j.CreateBinary(tc.in); err == nil {
				t.Fatal("unsupported constructor input succeeded")
			}
		})
	}
	for _, tc := range []struct {
		name, prefix string
		length       int
	}{{"127", "7f", 127}, {"128", "8001", 128}} {
		t.Run(tc.name, func(t *testing.T) {
			text := strings.Repeat("x", tc.length)
			v, err := j.CreateBinary(text)
			if err != nil || v.TypeCode != 12 || hex.EncodeToString(v.Value) != tc.prefix+strings.Repeat("78", tc.length) || string(v.GetString()) != text {
				t.Fatalf("string length prefix or payload changed: %x, %v", v.Value, err)
			}
		})
	}
}

func TestJSONNumbers(t *testing.T) {
	t.Parallel()
	for _, tc := range []struct {
		name string
		want int64
	}{{"-9223372036854775808", math.MinInt64}, {"9223372036854775807", math.MaxInt64}} {
		t.Run(tc.name, func(t *testing.T) {
			v := contractParse(t, tc.name)
			if v.TypeCode != 9 || v.GetInt64() != tc.want {
				t.Fatalf("signed boundary = %x, %x", v.TypeCode, v.Value)
			}
		})
	}
	v := contractParse(t, "18446744073709551615")
	if v.TypeCode != 10 || v.GetUint64() != math.MaxUint64 {
		t.Fatal("uint64 boundary lost precision")
	}
	for _, tc := range []struct {
		name string
		want float64
	}{{"18446744073709551616", 0x1p64}, {"-9223372036854775809", -0x1p63}, {"1e2", 100}} {
		t.Run(tc.name, func(t *testing.T) {
			v := contractParse(t, tc.name)
			if v.TypeCode != 11 || v.GetFloat64() != tc.want {
				t.Fatalf("float fallback = %x, %x", v.TypeCode, v.Value)
			}
		})
	}
	for _, f := range []float64{math.NaN(), math.Inf(1), math.Inf(-1)} {
		v, err := j.CreateBinary(f)
		if err != nil {
			t.Fatal(err)
		}
		_, err = v.MarshalJSON()
		var unsupported *stdjson.UnsupportedValueError
		if !errors.As(err, &unsupported) {
			t.Fatalf("nonfinite MarshalJSON = %v", err)
		}
	}
}

func TestJSONUnmarshalContract(t *testing.T) {
	t.Parallel()
	var fresh j.BinaryJSON
	if err := fresh.UnmarshalJSON([]byte(" \n [1] \t")); err != nil {
		t.Fatal(err)
	}
	contractText(t, fresh, `[1]`)
	if err := fresh.UnmarshalJSON([]byte(`{"b":false}`)); err != nil {
		t.Fatal(err)
	}
	contractText(t, fresh, `{"b": false}`)
	for _, input := range []string{"", " ", "{", `"unterminated`, "1 2", "1 garbage", "1e999"} {
		t.Run(input, func(t *testing.T) {
			if _, err := j.ParseBinaryFromString(input); err == nil || !j.ErrInvalidJSONText.Equal(err) {
				t.Fatalf("ParseBinaryFromString error = %v", err)
			}
			var value j.BinaryJSON
			if err := value.UnmarshalJSON([]byte(input)); err == nil {
				t.Fatal("UnmarshalJSON accepted invalid text")
			}
		})
	}
}
