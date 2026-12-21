package charset

import (
	"errors"
	"math/rand"
	"reflect"
	"regexp"
	"strings"
	"testing"

	"github.com/mia0x75/myparser/mysql"
)

func testValidCharset(t *testing.T, charset string, collation string, expect bool) {
	b := ValidCharsetAndCollation(charset, collation)
	if b != expect {
		t.Fatalf("got %#v, want %#v", b, expect)
	}
}

func TestValidCharset(t *testing.T) {
	tests := []struct {
		cs   string
		co   string
		succ bool
	}{
		{"utf8", "utf8_general_ci", true},
		{"", "utf8_general_ci", true},
		{"utf8mb4", "utf8mb4_bin", true},
		{"latin1", "latin1_bin", true},
		{"utf8", "utf8_invalid_ci", false},
		{"utf16", "utf16_bin", true},
		{"gb2312", "gb2312_chinese_ci", true},
		{"gb18030", "gb18030_chinese_ci", true},
		{"utf8mb3", "utf8mb3_general_ci", false},
		{"UTF8", "UTF8_BIN", true},
		{"UTF8", "utf8_bin", true},
		{"UTF8MB4", "utf8mb4_bin", true},
		{"UTF8MB4", "UTF8MB4_bin", true},
		{"UTF8MB4", "UTF8MB4_general_ci", true},
		{"utf8mb4", "utf8mb4_uca1400_ai_ci", true},
		{"Utf8", "uTf8_bIN", true},
	}
	for _, tt := range tests {
		testValidCharset(t, tt.cs, tt.co, tt.succ)
	}
}

func TestGetAllCharsets(t *testing.T) {
	original := charsetInfos
	t.Cleanup(func() { charsetInfos = original })
	charset := &Charset{"test", "test_bin", nil, "Test", 5}
	charsetInfos = append(charsetInfos, charset)
	descs := GetAllCharsets()
	if len(descs) != len(charsetInfos)-1 {
		t.Fatalf("got %#v, want %#v", len(descs), len(charsetInfos)-1)
	}
}

// Charset metadata getters must hand out copies: mutating one result may
// not change later lookups or what the parser records in its ASTs.
func TestGettersReturnCopies(t *testing.T) {
	byName, err := GetCollationByName(CollationUTF8MB4)
	if err != nil {
		t.Fatal(err)
	}
	byName.CharsetName = "mutated"
	byName.IsDefault = false

	cs, co, err := GetCharsetInfoByID(46)
	if err != nil {
		t.Fatal(err)
	}
	if cs != "utf8mb4" || co != CollationUTF8MB4 {
		t.Fatalf("GetCharsetInfoByID = %q/%q after collation mutation, want utf8mb4/%s", cs, co, CollationUTF8MB4)
	}

	for _, collation := range GetCollations() {
		if collation.Name == CollationUTF8MB4 {
			collation.Name = "mutated"
		}
	}
	if cs, co, err = GetCharsetInfoByID(46); err != nil || cs != "utf8mb4" || co != CollationUTF8MB4 {
		t.Fatalf("GetCharsetInfoByID = %q/%q, %v after slice mutation, want utf8mb4/%s", cs, co, err, CollationUTF8MB4)
	}

	descs := GetAllCharsets()
	descs[0].Name = "mutated"
	desc, err := GetCharsetDesc("utf8")
	if err != nil || desc.Name != "utf8" {
		t.Fatalf("GetCharsetDesc = %+v, %v after description mutation, want utf8", desc, err)
	}
}

func testGetDefaultCollation(t *testing.T, charset string, expectCollation string, succ bool) {
	b, err := GetDefaultCollation(charset)
	if !succ {
		if err == nil {
			t.Fatal("got nil, want error")
		}
		return
	}
	if b != expectCollation {
		t.Fatalf("got %#v, want %#v", b, expectCollation)
	}
}

func TestGetDefaultCollation(t *testing.T) {
	tests := []struct {
		cs   string
		co   string
		succ bool
	}{
		{"utf8", "utf8_bin", true},
		{"UTF8", "utf8_bin", true},
		{"utf8mb4", "utf8mb4_bin", true},
		{"ascii", "ascii_bin", true},
		{"binary", "binary", true},
		{"latin1", "latin1_bin", true},
		{"latin2", "latin2_general_ci", true},
		{"gb18030", "gb18030_chinese_ci", true},
		{"invalid_cs", "", false},
		{"", "utf8_bin", false},
	}
	for _, tt := range tests {
		testGetDefaultCollation(t, tt.cs, tt.co, tt.succ)
	}
}

func TestGetCharsetDesc(t *testing.T) {
	tests := []struct {
		cs     string
		result string
		succ   bool
	}{
		{"utf8", "utf8", true},
		{"UTF8", "utf8", true},
		{"utf8mb4", "utf8mb4", true},
		{"ascii", "ascii", true},
		{"binary", "binary", true},
		{"latin1", "latin1", true},
		{"latin2", "latin2", true},
		{"gb18030", "gb18030", true},
		{"invalid_cs", "", false},
		{"", "utf8_bin", false},
	}
	for _, tt := range tests {
		desc, err := GetCharsetDesc(tt.cs)
		if !tt.succ {
			if err == nil {
				t.Fatal("got nil, want error")
			}
		} else {
			if desc.Name != tt.result {
				t.Fatalf("got %#v, want %#v", desc.Name, tt.result)
			}
		}
	}
}

func TestGetCollationByName(t *testing.T) {
	for _, collation := range collations {
		coll, err := GetCollationByName(collation.Name)
		if err != nil {
			t.Fatal(err)
		}
		if !reflect.DeepEqual(coll, collation) {
			t.Fatalf("got %#v, want %#v", coll, collation)
		}
	}

	_, err := GetCollationByName("non_exist")
	if err == nil || !regexp.MustCompile(`\[ddl:1273\]Unknown collation: 'non_exist'`).MatchString(err.Error()) {
		t.Fatalf("got %#v, want match for %#v", err, "\\[ddl:1273\\]Unknown collation: 'non_exist'")
	}
}

func BenchmarkGetCharsetDesc(b *testing.B) {
	b.ResetTimer()
	charsets := []string{CharsetUTF8, CharsetUTF8MB4, CharsetASCII, CharsetLatin1, CharsetBin}
	index := rand.Intn(len(charsets))
	cs := charsets[index]

	for i := 0; i < b.N; i++ {
		_, _ = GetCharsetDesc(cs)
	}
}

func TestDefaultCharsetContract(t *testing.T) {
	cs, co := GetDefaultCharsetAndCollate()
	if cs != "utf8mb4" || co != "utf8mb4_bin" {
		t.Fatalf("defaults = %q/%q, want utf8mb4/utf8mb4_bin", cs, co)
	}
	if cs != mysql.DefaultCharset || co != mysql.DefaultCollationName {
		t.Fatal("charset defaults disagree with the dialect defaults")
	}
	if CharsetBin != "binary" || CollationBin != "binary" || !ValidCharsetAndCollation(CharsetBin, CollationBin) {
		t.Fatal("binary type markers no longer select the binary charset/collation")
	}
}

func TestCharsetQueryContract(t *testing.T) {
	for _, tc := range []struct {
		name, input, charset, collation string
		id, maxlen                      int
	}{
		{"utf8", "uTf8", "utf8", "utf8_bin", 83, 3},
		{"utf8mb4", "UTF8MB4", "utf8mb4", "utf8mb4_bin", 46, 4},
		{"ascii", "ASCII", "ascii", "ascii_bin", 65, 1},
		{"latin1", "LATIN1", "latin1", "latin1_bin", 47, 1},
		{"binary", "BINARY", "binary", "binary", 63, 1},
	} {
		t.Run(tc.name, func(t *testing.T) {
			cs, co, err := GetCharsetInfo(tc.input)
			if err != nil || cs != tc.charset || co != tc.collation {
				t.Fatalf("info = %q/%q, %v, want %s/%s", cs, co, err, tc.charset, tc.collation)
			}
			if got, err := GetDefaultCollation(tc.input); err != nil || got != tc.collation {
				t.Fatalf("default collation = %q, %v, want %s", got, err, tc.collation)
			}
			desc, err := GetCharsetDesc(tc.input)
			if err != nil || desc == nil || desc.Name != tc.charset || desc.DefaultCollation != tc.collation || desc.Maxlen != tc.maxlen {
				t.Fatalf("description = %+v, %v", desc, err)
			}
			cs, co, err = GetCharsetInfoByID(tc.id)
			if err != nil || cs != tc.charset || co != tc.collation {
				t.Fatalf("info by ID = %q/%q, %v", cs, co, err)
			}
			if !ValidCharsetAndCollation(tc.input, strings.ToUpper(tc.collation)) || !ValidCharsetAndCollation(tc.input, "") {
				t.Fatal("case-insensitive or omitted-collation validation failed")
			}
		})
	}
	t.Run("filename", func(t *testing.T) {
		cs, co, err := GetCharsetInfo("FiLeNaMe")
		if err != nil || cs != "filename" || co != "filename" {
			t.Fatalf("filename info = %q/%q, %v", cs, co, err)
		}
		if co, err := GetDefaultCollation("FILENAME"); err != nil || co != "filename" {
			t.Fatalf("filename default = %q, %v", co, err)
		}
		if desc, err := GetCharsetDesc("filename"); err == nil || desc != nil || ValidCharsetAndCollation("filename", "") {
			t.Fatal("filename must remain a query special case, outside catalog validation")
		}
	})
	for _, tc := range []struct {
		name, cs, co string
		want         bool
	}{
		{"empty_defaults_to_utf8", "", "utf8_bin", true},
		{"both_empty", "", "", true},
		{"empty_is_not_utf8mb4", "", "utf8mb4_bin", false},
		{"mismatch", "utf8", "latin1_bin", false},
		{"unknown_charset", "MOCK_UNKNOWN", "", false},
		{"unknown_collation", "utf8", "MOCK_UNKNOWN", false},
		{"no_charset_trimming", " utf8", "utf8_bin", false},
		{"no_collation_trimming", "utf8", "utf8_bin ", false},
		{"utf8mb3_excluded", "utf8mb3", "", false},
	} {
		t.Run(tc.name, func(t *testing.T) {
			if got := ValidCharsetAndCollation(tc.cs, tc.co); got != tc.want {
				t.Fatalf("validation = %v, want %v", got, tc.want)
			}
		})
	}
}

func TestCharsetErrorsContract(t *testing.T) {
	for _, tc := range []struct{ name, input, defaultError, queryError string }{
		{"empty", "", "Unknown charset ", "Unknown charset "},
		{"unknown", "MOCK_UNKNOWN", "Unknown charset mock_unknown", "Unknown charset MOCK_UNKNOWN"},
		{"no_trimming", " UTF8 ", "Unknown charset  utf8 ", "Unknown charset  UTF8 "},
	} {
		t.Run(tc.name, func(t *testing.T) {
			co, err := GetDefaultCollation(tc.input)
			if err == nil || err.Error() != tc.defaultError || co != "" {
				t.Fatalf("default = %q, %v, want %q", co, err, tc.defaultError)
			}
			cs, co, err := GetCharsetInfo(tc.input)
			if err == nil || err.Error() != tc.queryError || cs != "" || co != "" {
				t.Fatalf("info = %q/%q, %v, want %q", cs, co, err, tc.queryError)
			}
			desc, err := GetCharsetDesc(tc.input)
			if err == nil || err.Error() != tc.queryError || desc != nil {
				t.Fatalf("description = %+v, %v, want %q", desc, err, tc.queryError)
			}
		})
	}
	for _, tc := range []struct {
		name string
		id   int
		want string
	}{
		{"negative", -1, "Unknown charset id -1"},
		{"zero", 0, "Unknown charset id 0"},
		{"unknown", 65535, "Unknown charset id 65535"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			cs, co, err := GetCharsetInfoByID(tc.id)
			if err == nil || err.Error() != tc.want || cs != "" || co != "" {
				t.Fatalf("ID query = %q/%q, %v, want %q", cs, co, err, tc.want)
			}
		})
	}
	t.Run("unknown_collation", func(t *testing.T) {
		collation, err := GetCollationByName("MOCK_UNKNOWN")
		var typed *mysql.Error
		if collation != nil || !errors.As(err, &typed) || !ErrUnknownCollation.Equal(err) || ErrCollationCharsetMismatch.Equal(err) {
			t.Fatalf("collation error = %+v, %v, want typed unknown-collation error", collation, err)
		}
		if typed.Class() != mysql.ClassDDL || typed.Code() != 1273 || err.Error() != "[ddl:1273]Unknown collation: 'MOCK_UNKNOWN'" {
			t.Fatalf("unknown collation classification/text = %v", err)
		}
	})
	t.Run("mismatch_error", func(t *testing.T) {
		err := ErrCollationCharsetMismatch.GenWithStackByArgs("latin1_bin", "utf8")
		if !ErrCollationCharsetMismatch.Equal(err) || ErrUnknownCollation.Equal(err) ||
			err.Error() != "[ddl:1253]COLLATION 'latin1_bin' is not valid for CHARACTER SET 'utf8'" {
			t.Fatalf("mismatch error classification/text = %v", err)
		}
	})
}

func TestCatalogRoundTrip(t *testing.T) {
	seen := make(map[string]bool)
	for _, desc := range GetAllCharsets() {
		t.Run("charset/"+desc.Name, func(t *testing.T) {
			if seen[desc.Name] || desc.Name == "" || desc.Desc == "" || desc.Maxlen < 1 {
				t.Fatalf("duplicate or incomplete description: %+v", desc)
			}
			seen[desc.Name] = true
			byName, err := GetCharsetDesc(strings.ToUpper(desc.Name))
			if err != nil || !reflect.DeepEqual(byName, desc) {
				t.Fatalf("description roundtrip = %+v, %v, want %+v", byName, err, desc)
			}
			cs, co, err := GetCharsetInfo(desc.Name)
			if err != nil || cs != desc.Name || co != desc.DefaultCollation || !ValidCharsetAndCollation(cs, co) {
				t.Fatalf("catalog charset query = %q/%q, %v", cs, co, err)
			}
			if co, err := GetDefaultCollation(desc.Name); err != nil || co != desc.DefaultCollation {
				t.Fatalf("catalog default query = %q, %v, want %s", co, err, desc.DefaultCollation)
			}
		})
	}
	ids := make(map[int]bool)
	for _, collation := range GetCollations() {
		t.Run("collation/"+collation.Name, func(t *testing.T) {
			if ids[collation.ID] || !seen[collation.CharsetName] || !ValidCharsetAndCollation(collation.CharsetName, collation.Name) {
				t.Fatalf("duplicate ID or disconnected collation: %+v", collation)
			}
			ids[collation.ID] = true
			byName, err := GetCollationByName(strings.ToUpper(collation.Name))
			if err != nil || !reflect.DeepEqual(byName, collation) {
				t.Fatalf("collation roundtrip = %+v, %v, want %+v", byName, err, collation)
			}
			cs, co, err := GetCharsetInfoByID(collation.ID)
			if err != nil || cs != collation.CharsetName || co != collation.Name {
				t.Fatalf("catalog ID query = %q/%q, %v", cs, co, err)
			}
		})
	}
	for id, name := range mysql.Collations {
		if !ids[int(id)] {
			continue
		}
		t.Run("alias/"+name, func(t *testing.T) {
			cs, co, err := GetCharsetInfoByID(int(id))
			if err != nil {
				t.Fatal(err)
			}
			got, err := GetCollationByName(name)
			if err != nil || got == nil || got.ID != int(id) || got.CharsetName != cs || got.Name != co {
				t.Fatalf("dialect alias lookup = %+v, %v, want ID %d, %s/%s", got, err, id, cs, co)
			}
		})
	}
}

func TestCharsetResultsIsolation(t *testing.T) {
	t.Run("descriptions", func(t *testing.T) {
		got := GetAllCharsets()
		if len(got) == 0 || got[0] == nil {
			t.Fatal("missing charset descriptions")
		}
		want := *got[0]
		*got[0] = Desc{Name: "MOCK_MUTATED", Desc: "MOCK_MUTATED", DefaultCollation: "MOCK_MUTATED", Maxlen: -1}
		got[0] = nil
		fresh := GetAllCharsets()
		byName, err := GetCharsetDesc(want.Name)
		if len(fresh) != len(got) || fresh[0] == nil || *fresh[0] != want || err != nil || byName == nil || *byName != want {
			t.Fatalf("returned descriptions leaked mutation: %+v, %v", byName, err)
		}
	})
	t.Run("description_by_name", func(t *testing.T) {
		got, err := GetCharsetDesc("utf8")
		if err != nil {
			t.Fatal(err)
		}
		want := *got
		*got = Desc{Name: "MOCK_MUTATED", Desc: "MOCK_MUTATED", DefaultCollation: "MOCK_MUTATED", Maxlen: -1}
		fresh, err := GetCharsetDesc("utf8")
		if err != nil || fresh == nil || *fresh != want || *GetAllCharsets()[0] != want {
			t.Fatalf("named description leaked mutation: %+v, %v", fresh, err)
		}
	})
	t.Run("collations", func(t *testing.T) {
		got := GetCollations()
		if len(got) == 0 || got[0] == nil {
			t.Fatal("missing collations")
		}
		want := *got[0]
		*got[0] = Collation{ID: -1, Name: "MOCK_MUTATED", CharsetName: "MOCK_MUTATED", IsDefault: !want.IsDefault}
		got[0] = nil
		fresh := GetCollations()
		byName, err := GetCollationByName(want.Name)
		if len(fresh) != len(got) || fresh[0] == nil || *fresh[0] != want || err != nil || byName == nil || *byName != want {
			t.Fatalf("returned collations leaked mutation: %+v, %v", byName, err)
		}
	})
	t.Run("collation_by_name", func(t *testing.T) {
		got, err := GetCollationByName("UTF8MB4_BIN")
		if err != nil {
			t.Fatal(err)
		}
		want := *got
		*got = Collation{ID: -1, Name: "MOCK_MUTATED", CharsetName: "MOCK_MUTATED", IsDefault: !want.IsDefault}
		fresh, err := GetCollationByName(want.Name)
		if err != nil || fresh == nil || *fresh != want {
			t.Fatalf("named collation leaked mutation: %+v, %v", fresh, err)
		}
		cs, co, err := GetCharsetInfoByID(want.ID)
		if err != nil || cs != "utf8mb4" || co != "utf8mb4_bin" {
			t.Fatalf("ID lookup after named mutation = %q/%q, %v", cs, co, err)
		}
	})
}
