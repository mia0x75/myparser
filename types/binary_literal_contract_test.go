package types_test

import (
	"encoding/hex"
	"testing"

	"github.com/mia0x75/myparser/types"
)

func TestTypesBinaryLiteral(t *testing.T) {
	for _, tc := range []struct {
		name  string
		value uint64
		width int
		want  string
	}{
		{"trim_zero", 0, -1, "00"}, {"trim", 0x1234, -1, "1234"}, {"pad", 0x1234, 4, "00001234"}, {"truncate", 0x1234, 1, "34"}, {"full", ^uint64(0), 8, "ffffffffffffffff"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			b, err := types.NewBinaryLiteralFromUint(tc.value, tc.width)
			if err != nil || hex.EncodeToString(b) != tc.want {
				t.Fatalf("literal = %x, %v", []byte(b), err)
			}
		})
	}
	for _, tc := range []struct {
		name  string
		width int
	}{{"zero", 0}, {"negative", -2}, {"wide", 9}} {
		t.Run(tc.name, func(t *testing.T) {
			if _, err := types.NewBinaryLiteralFromUint(1, tc.width); err == nil {
				t.Fatal("invalid byte size accepted")
			}
		})
	}
	for _, tc := range []struct {
		name, input, want string
		bit               bool
	}{
		{"hex_odd", "0xabc", "0abc", false}, {"hex_quoted", "X'00fF'", "00ff", false}, {"hex_empty", "x''", "", false},
		{"bit_unaligned", "0b100000001", "0101", true}, {"bit_quoted", "B'101'", "05", true}, {"bit_empty", "b''", "", true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			var b types.BinaryLiteral
			var err error
			if tc.bit {
				b, err = types.ParseBitStr(tc.input)
			} else {
				b, err = types.ParseHexStr(tc.input)
			}
			if err != nil || hex.EncodeToString(b) != tc.want {
				t.Fatalf("parse = %x, %v", []byte(b), err)
			}
		})
	}
	for _, tc := range []struct {
		name, input string
		bit         bool
	}{{"bit_digit", "0b102", true}, {"bit_prefix", "101", true}, {"hex_digit", "0xgg", false}, {"quoted_odd", "x'abc'", false}, {"empty", "", false}} {
		t.Run(tc.name, func(t *testing.T) {
			var err error
			if tc.bit {
				_, err = types.ParseBitStr(tc.input)
			} else {
				_, err = types.ParseHexStr(tc.input)
			}
			if err == nil {
				t.Fatal("invalid literal accepted")
			}
		})
	}
	b := types.BinaryLiteral{0, 5}
	if b.String() != "0x0005" || b.ToBitLiteralString(false) != "b'0000000000000101'" || b.ToBitLiteralString(true) != "b'101'" || b.ToString() != "\x00\x05" {
		t.Fatal("literal representations changed")
	}
	if b.Compare(types.BinaryLiteral{5}) != 0 || b.Compare(types.BinaryLiteral{6}) >= 0 || b.Compare(types.BinaryLiteral{1}) <= 0 {
		t.Fatal("leading-zero numeric ordering changed")
	}
	if types.BinaryLiteral(nil).ToBitLiteralString(true) != "b''" || (types.BinaryLiteral{0}).ToBitLiteralString(true) != "b'0'" {
		t.Fatal("zero bit representation changed")
	}
	bit, err := types.NewBitLiteral("0b101")
	if err != nil || hex.EncodeToString(bit) != "05" {
		t.Fatalf("NewBitLiteral = %x, %v", []byte(bit), err)
	}
	h, err := types.NewHexLiteral("0xabc")
	if err != nil || hex.EncodeToString(h) != "0abc" {
		t.Fatalf("NewHexLiteral = %x, %v", []byte(h), err)
	}
}
