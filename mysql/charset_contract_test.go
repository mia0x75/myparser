package mysql_test

import (
	"testing"

	p "github.com/mia0x75/myparser/mysql"
)

func TestBaseCharsets(t *testing.T) {
	for _, tt := range []struct {
		name string
		id   uint8
		utf8 bool
	}{
		{"utf8", 33, true}, {"utf8mb4", 45, true}, {"binary", 63, false}, {"ascii", 11, false}, {"latin1", 8, false}, {"gbk", 28, false}, {"UTF8", 0, false}, {"Utf8mb4", 0, false}, {"", 0, false}, {"unknown", 0, false},
	} {
		t.Run(tt.name, func(t *testing.T) {
			if got := p.CharsetNameToID(tt.name); got != tt.id {
				t.Fatalf("collation ID = %d, want %d", got, tt.id)
			}
			if p.IsUTF8Charset(tt.name) != tt.utf8 {
				t.Fatal("UTF-8 classification changed")
			}
		})
	}
	if p.DefaultCharset != "utf8mb4" || p.DefaultCollationID != 46 || p.DefaultCollationName != "utf8mb4_bin" || p.Collations[46] != "utf8mb4_bin" || p.CollationNames["utf8mb4_bin"] != 46 || p.MaxBytesOfCharacter != 4 {
		t.Fatal("default charset/collation changed")
	}
}
