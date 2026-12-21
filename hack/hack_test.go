package hack

import (
	"bytes"
	"runtime"
	"strings"
	"testing"
	"unsafe"
)

func TestByte(t *testing.T) {
	a := "hello world"

	b := Slice(a)

	if !bytes.Equal(b, []byte("hello world")) {
		t.Fatal(string(b))
	}
}

func TestSliceContract(t *testing.T) {
	backing := strings.Join([]string{"prefix", "MOCK_TEXT", "suffix"}, "/")
	for _, tc := range []struct {
		name, input, want string
		size              int
	}{
		{"empty", "", "", 0},
		{"empty_window", backing[7:7], "", 0},
		{"ascii", "ASCII", "ASCII", 5},
		{"unicode", "用户", "用户", 6},
		{"arbitrary_bytes", "\x00\xff\x80A", "\x00\xff\x80A", 4},
		{"runtime_text", backing, "prefix/MOCK_TEXT/suffix", 23},
		{"substring", backing[7:16], "MOCK_TEXT", 9},
	} {
		t.Run(tc.name, func(t *testing.T) {
			got := Slice(tc.input)
			if string(got) != tc.want || len(got) != tc.size || cap(got) != tc.size {
				t.Fatalf("byte view = %q, len/cap %d/%d, want %q, %d/%d", got, len(got), cap(got), tc.want, tc.size, tc.size)
			}
			if tc.size > 0 && unsafe.SliceData(got) != unsafe.StringData(tc.input) {
				t.Fatal("nonempty byte view does not alias the input string window")
			}
			runtime.KeepAlive(tc.input)
		})
	}
	runtime.KeepAlive(backing)
}
