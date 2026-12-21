package charset

import (
	"reflect"
	"testing"

	"golang.org/x/text/encoding"
	"golang.org/x/text/encoding/charmap"
	"golang.org/x/text/encoding/simplifiedchinese"
	"golang.org/x/text/encoding/unicode"
)

func TestLookupContract(t *testing.T) {
	for _, tc := range []struct {
		name, label, canonical string
		encoding               encoding.Encoding
	}{
		{"utf8", "utf8", "utf-8", encoding.Nop},
		{"utf8mb4", "UtF8Mb4", "utf-8", encoding.Nop},
		{"html_utf8_alias", "unicode-1-1-utf-8", "utf-8", encoding.Nop},
		{"ascii_whitespace", "\t\n\r\f UTF-8 \t\n\r\f", "utf-8", encoding.Nop},
		{"binary", "BINARY", "binary", encoding.Nop},
		{"ascii_is_windows1252", "ascii", "windows-1252", charmap.Windows1252},
		{"latin1_is_windows1252", "latin1", "windows-1252", charmap.Windows1252},
		{"gbk", "GBK", "gbk", simplifiedchinese.GBK},
		{"gb2312_is_gbk", "gb2312", "gbk", simplifiedchinese.GBK},
		{"utf16_default_endian", "utf-16", "utf-16le", unicode.UTF16(unicode.LittleEndian, unicode.IgnoreBOM)},
		{"empty", "", "", nil},
		{"only_whitespace", "\t\n\r\f ", "", nil},
		{"unknown", "MOCK_UNKNOWN", "", nil},
		{"metadata_only", "filename", "", nil},
		{"vertical_tab_is_not_trimmed", "\vutf8", "", nil},
		{"nbsp_is_not_trimmed", "\u00a0utf8", "", nil},
		{"internal_space", "utf 8", "", nil},
	} {
		t.Run(tc.name, func(t *testing.T) {
			got, name := Lookup(tc.label)
			if name != tc.canonical || !reflect.DeepEqual(got, tc.encoding) {
				t.Fatalf("Lookup(%q) = %v/%q, want %v/%q", tc.label, got, name, tc.encoding, tc.canonical)
			}
		})
	}
}

func TestLookupConversionContract(t *testing.T) {
	for _, tc := range []struct{ name, label, text, bytes string }{
		{"utf8", "utf8mb4", "A用户", "A\xe7\x94\xa8\xe6\x88\xb7"},
		{"binary_preserves_bytes", "binary", "\x00\xff\x80A", "\x00\xff\x80A"},
		{"ascii_alias_euro", "ascii", "€", "\x80"},
		{"latin1_alias_euro", "latin1", "€", "\x80"},
		{"gbk", "GBK", "中文", "\xd6\xd0\xce\xc4"},
		{"gb2312_alias", "gb2312", "中文", "\xd6\xd0\xce\xc4"},
		{"utf16_little_endian", "utf-16", "A€", "\x41\x00\xac\x20"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			enc, _ := Lookup(tc.label)
			if enc == nil {
				t.Fatal("missing encoding")
			}
			got, err := enc.NewEncoder().String(tc.text)
			if err != nil || got != tc.bytes {
				t.Fatalf("encoded = %x, %v, want %x", got, err, tc.bytes)
			}
			got, err = enc.NewDecoder().String(tc.bytes)
			if err != nil || got != tc.text {
				t.Fatalf("decoded = %q, %v, want %q", got, err, tc.text)
			}
		})
	}
	t.Run("unrepresentable", func(t *testing.T) {
		enc, _ := Lookup("latin1")
		if enc == nil {
			t.Fatal("missing encoding")
		}
		if _, err := enc.NewEncoder().String("用户"); err == nil {
			t.Fatal("Windows-1252 alias silently accepted an unrepresentable character")
		}
	})
}
