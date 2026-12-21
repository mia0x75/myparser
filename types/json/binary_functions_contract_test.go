package json_test

import (
	"bytes"
	"errors"
	"testing"

	"github.com/mia0x75/myparser/mysql"
	j "github.com/mia0x75/myparser/types/json"
)

func TestJSONStrings(t *testing.T) {
	t.Parallel()
	for _, tc := range []struct{ name, input, text, quote, unquote string }{
		{"plain", `"text"`, `"text"`, `"text"`, "text"},
		{"literal escape", `"\\n"`, `"\\n"`, `"\\n"`, "\n"},
		{"outer quotes", `"\"text\""`, `"\"text\""`, `"\"text\""`, "text"},
		{"unicode escape", `"\\u0041"`, `"\\u0041"`, `"\\u0041"`, "A"},
		{"unknown escape", `"\\q"`, `"\\q"`, `"\\q"`, "q"},
		{"html", `"<>&"`, `"\u003c\u003e\u0026"`, `"<>&"`, "<>&"},
		{"controls", `"\n\t\r\u0000"`, `"\n\t\r\u0000"`, `"\n\t\r\x00"`, "\n\t\r\x00"},
		{"line separators", `"\u2028\u2029"`, `"\u2028\u2029"`, `"\u2028\u2029"`, "\u2028\u2029"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			v := contractParse(t, tc.input)
			contractText(t, v, tc.text)
			if got := v.Quote(); got != tc.quote {
				t.Fatalf("Quote = %q, want %q", got, tc.quote)
			}
			if got, err := v.Unquote(); err != nil || got != tc.unquote {
				t.Fatalf("Unquote = %q, %v; want %q", got, err, tc.unquote)
			}
		})
	}
	if _, err := contractParse(t, `"\\"`).Unquote(); err == nil {
		t.Fatal("incomplete compatibility escape accepted")
	}
	if got, err := contractParse(t, `[1,true]`).Unquote(); err != nil || got != `[1, true]` {
		t.Fatalf("nonstring Unquote = %q, %v", got, err)
	}
}

func TestJSONKeys(t *testing.T) {
	t.Parallel()
	v := contractParse(t, `{"b":1,"":2,"a":3}`)
	keys, err := v.GetKeys()
	if err != nil {
		t.Fatal(err)
	}
	if v.GetElemCount() != 3 || keys.GetElemCount() != 3 {
		t.Fatal("object/key count changed")
	}
	contractText(t, keys, `["", "a", "b"]`)
	keys, err = contractParse(t, `{}`).GetKeys()
	if err != nil {
		t.Fatal(err)
	}
	contractText(t, keys, `[]`)
}

func TestJSONExtract(t *testing.T) {
	t.Parallel()
	for _, tc := range []struct {
		name, input, want string
		paths             []string
		found             bool
	}{
		{"root", `{"a":1}`, `{"a": 1}`, []string{"$"}, true},
		{"missing", `{"a":1}`, "", []string{"$.b"}, false},
		{"none", `1`, "", nil, false},
		{"wildcard", `{"a":[1,2]}`, `[1, 2]`, []string{"$.a[*]"}, true},
		{"single wildcard match", `[7]`, `7`, []string{"$[*]"}, true},
		{"multiple paths", `{"a":1}`, `[1, 1]`, []string{"$.a", "$.a"}, true},
		{"missing among multiple", `{"a":1}`, `[1]`, []string{"$.missing", "$.a"}, true},
		{"nested wildcards", `{"a":[{"b":[1,2]},{"b":[3]}]}`, `[1, 2, 3]`, []string{"$.a[*].b[*]"}, true},
		{"recursive", `{"a":1,"b":{"a":2}}`, `[1, 2]`, []string{"$**.a"}, true},
		{"scalar index zero", `7`, `7`, []string{"$[0]"}, true},
		{"scalar nonzero", `7`, "", []string{"$[1]"}, false},
		{"scalar wildcard", `7`, "", []string{"$[*]"}, false},
	} {
		t.Run(tc.name, func(t *testing.T) {
			got, found := contractParse(t, tc.input).Extract(contractPaths(t, tc.paths...))
			if found != tc.found {
				t.Fatalf("found = %v, want %v", found, tc.found)
			}
			if found {
				contractText(t, got, tc.want)
			}
		})
	}
}

func TestJSONModify(t *testing.T) {
	t.Parallel()
	if j.ModifyInsert != 1 || j.ModifyReplace != 2 || j.ModifySet != 3 || j.ContainsPathAll != "all" || j.ContainsPathOne != "one" {
		t.Fatal("public operation codes changed")
	}
	for _, tc := range []struct {
		name, input, path, want string
		mode                    j.ModifyType
	}{
		{"insert existing", `{"a":1}`, "$.a", `{"a": 1}`, j.ModifyInsert},
		{"insert new", `{"a":1}`, "$.b", `{"a": 1, "b": 9}`, j.ModifyInsert},
		{"replace existing", `{"a":1}`, "$.a", `{"a": 9}`, j.ModifyReplace},
		{"replace absent", `{"a":1}`, "$.b", `{"a": 1}`, j.ModifyReplace},
		{"set existing", `{"a":1}`, "$.a", `{"a": 9}`, j.ModifySet},
		{"set new", `{"a":1}`, "$.b", `{"a": 1, "b": 9}`, j.ModifySet},
		{"append", `[1,2]`, "$[9]", `[1, 2, 9]`, j.ModifySet},
		{"autowrap", `1`, "$[2]", `[1, 9]`, j.ModifyInsert},
		{"missing parent", `{}`, "$.a.b", `{}`, j.ModifySet},
		{"insert root", `1`, "$", `1`, j.ModifyInsert},
		{"replace root", `1`, "$", `9`, j.ModifyReplace},
		{"set root", `1`, "$", `9`, j.ModifySet},
	} {
		t.Run(tc.name, func(t *testing.T) {
			v, replacement := contractParse(t, tc.input), contractParse(t, `9`)
			before, valueBefore := bytes.Clone(v.Value), bytes.Clone(replacement.Value)
			got, err := v.Modify(contractPaths(t, tc.path), []j.BinaryJSON{replacement}, tc.mode)
			if err != nil {
				t.Fatal(err)
			}
			contractText(t, got, tc.want)
			if !bytes.Equal(v.Value, before) || !bytes.Equal(replacement.Value, valueBefore) {
				t.Fatal("Modify mutated an input")
			}
		})
	}
	v := contractParse(t, `{}`)
	got, err := v.Modify(contractPaths(t, "$.a", "$.a.b"), []j.BinaryJSON{contractParse(t, `{}`), contractParse(t, `true`)}, j.ModifySet)
	if err != nil {
		t.Fatal(err)
	}
	contractText(t, got, `{"a": {"b": true}}`)
	contractText(t, v, `{}`)
}

func TestJSONRemove(t *testing.T) {
	t.Parallel()
	for _, tc := range []struct {
		name, input, want string
		paths             []string
		wantErr           *mysql.Error
	}{
		{"object", `{"a":1,"b":2}`, `{"b": 2}`, []string{"$.a"}, nil},
		{"array shifts", `[1,2,3]`, `[3]`, []string{"$[0]", "$[0]"}, nil},
		{"missing", `{"a":1}`, `{"a": 1}`, []string{"$.b"}, nil},
		{"empty list", `1`, `1`, nil, nil},
		{"root error", `{"a":1}`, `{"a": 1}`, []string{"$"}, j.ErrJSONVacuousPath},
		{"later error keeps intermediate result", `{"a":1,"b":2}`, `{"b": 2}`, []string{"$.a", "$"}, j.ErrJSONVacuousPath},
		{"wildcard", `[1,2]`, `[1, 2]`, []string{"$[*]"}, j.ErrInvalidJSONPathWildcard},
	} {
		t.Run(tc.name, func(t *testing.T) {
			v := contractParse(t, tc.input)
			before := bytes.Clone(v.Value)
			got, err := v.Remove(contractPaths(t, tc.paths...))
			if (tc.wantErr == nil && err != nil) || (tc.wantErr != nil && !tc.wantErr.Equal(err)) {
				t.Fatalf("Remove error = %v, want %v", err, tc.wantErr)
			}
			contractText(t, got, tc.want)
			if !bytes.Equal(v.Value, before) {
				t.Fatal("Remove mutated its input")
			}
		})
	}
}

func TestJSONCompare(t *testing.T) {
	t.Parallel()
	for _, tc := range []struct {
		name, left, right string
		sign              int
	}{
		{"null first", `null`, `1`, -1}, {"number before string", `1`, `"a"`, -1},
		{"string before object", `"a"`, `{}`, -1}, {"object before array", `{}`, `[]`, -1},
		{"array before boolean", `[]`, `false`, -1}, {"boolean ordering", `false`, `true`, -1},
		{"numeric equality", `1`, `1.0`, 0}, {"negative unsigned", `-1`, `18446744073709551615`, -1},
		{"integer float", `2`, `1.5`, 1}, {"array prefix", `[1]`, `[1,2,3]`, -1},
		{"array lexical", `[2]`, `[1,3]`, 1}, {"canonical objects", `{"b":2,"a":1}`, `{"a":1,"b":2}`, 0},
		{"large integer tolerance", `9007199254740992`, `9007199254740993`, 0},
		{"float tolerance", `1.000000001`, `1.000000002`, 0},
	} {
		t.Run(tc.name, func(t *testing.T) {
			a, b := contractParse(t, tc.left), contractParse(t, tc.right)
			cmp, reverse := j.CompareBinary(a, b), j.CompareBinary(b, a)
			if (tc.sign == 0 && (cmp != 0 || reverse != 0)) || (tc.sign < 0 && (cmp >= 0 || reverse <= 0)) || (tc.sign > 0 && (cmp <= 0 || reverse >= 0)) {
				t.Fatalf("CompareBinary = %d, reverse %d; want sign %d", cmp, reverse, tc.sign)
			}
		})
	}
}

func TestJSONMergeContainsDepth(t *testing.T) {
	t.Parallel()
	for _, tc := range []struct {
		name, want string
		inputs     []string
	}{
		{"empty", `[]`, nil}, {"single", `1`, []string{`1`}},
		{"arrays", `[1, 2, 3]`, []string{`[1]`, `[2,3]`}},
		{"scalar autowrap", `[1, 2]`, []string{`1`, `2`}},
		{"object collision", `{"a": [1, 2], "b": 3}`, []string{`{"a":1}`, `{"a":2,"b":3}`}},
		{"mixed", `[{"a": 1}, 2, {"b": 3}]`, []string{`{"a":1}`, `2`, `{"b":3}`}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			var values []j.BinaryJSON
			for _, input := range tc.inputs {
				values = append(values, contractParse(t, input))
			}
			contractText(t, j.MergeBinary(values), tc.want)
		})
	}
	for _, tc := range []struct {
		name, source, target string
		want                 bool
	}{
		{"recursive array", `[1,[2,3]]`, `[1,3]`, true},
		{"object subset", `{"a":[1,2],"b":3}`, `{"a":[2]}`, true},
		{"missing key", `{"a":1}`, `{"b":1}`, false},
		{"object not scalar", `{"a":1}`, `1`, false},
		{"missing array value", `[1]`, `[1,2]`, false},
		{"numeric cross type", `1`, `1.0`, true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			if got := j.ContainsBinary(contractParse(t, tc.source), contractParse(t, tc.target)); got != tc.want {
				t.Fatalf("ContainsBinary = %v, want %v", got, tc.want)
			}
		})
	}
	for _, tc := range []struct {
		name string
		want int
	}{{`1`, 1}, {`{}`, 1}, {`[]`, 1}, {`[1,2]`, 2}, {`[1,{"a":[true]}]`, 4}} {
		t.Run(tc.name, func(t *testing.T) {
			if got := contractParse(t, tc.name).GetElemDepth(); got != tc.want {
				t.Fatalf("GetElemDepth = %d, want %d", got, tc.want)
			}
		})
	}
}

func TestJSONPeek(t *testing.T) {
	t.Parallel()
	for _, text := range []string{`null`, `1`, `18446744073709551615`, `1.5`, `"text"`, `[]`, `{"a":[1,true]}`} {
		t.Run(text, func(t *testing.T) {
			v := contractParse(t, text)
			wire := append([]byte{v.TypeCode}, v.Value...)
			withSuffix := append(bytes.Clone(wire), 255)
			if n, err := j.PeekBytesAsJSON(withSuffix); err != nil || n != len(wire) {
				t.Fatalf("PeekBytesAsJSON = %d, %v; want %d", n, err, len(wire))
			}
		})
	}
	for _, tc := range []struct {
		name string
		wire []byte
		want int
	}{
		{"integer size estimate", []byte{9}, 9}, {"literal size estimate", []byte{4}, 2},
		{"string size estimate", []byte{12, 3}, 5},
		{"array size estimate", []byte{3, 1, 0, 0, 0, 21, 0, 0, 0}, 22},
	} {
		t.Run(tc.name, func(t *testing.T) {
			if n, err := j.PeekBytesAsJSON(tc.wire); err != nil || n != tc.want {
				t.Fatalf("incomplete payload estimate = %d, %v; want %d", n, err, tc.want)
			}
		})
	}
	for _, wire := range [][]byte{nil, {255}, {3}} {
		if _, err := j.PeekBytesAsJSON(wire); err == nil {
			t.Fatalf("invalid header accepted: %x", wire)
		}
	}
}

func TestJSONErrorMappings(t *testing.T) {
	t.Parallel()
	for _, tc := range []struct {
		name, state string
		err         *mysql.Error
		code        mysql.ErrCode
	}{
		{"text", "22032", j.ErrInvalidJSONText, 3140},
		{"path", "42000", j.ErrInvalidJSONPath, 3143},
		{"data", "22032", j.ErrInvalidJSONData, 3069},
		{"wildcard", "42000", j.ErrInvalidJSONPathWildcard, 3149},
		{"root", "42000", j.ErrJSONVacuousPath, 3153},
		{"count", "42000", j.ErrWrongParamcountToNativeFct, 1582},
		{"contains path", "HY000", j.ErrInvalidJSONContainsPathType, 3150},
	} {
		t.Run(tc.name, func(t *testing.T) {
			wire := tc.err.ToSQLError()
			if tc.err.Class() != mysql.ClassJSON || tc.err.Code() != tc.code || wire.Code != uint16(tc.code) || wire.State != tc.state {
				t.Fatalf("error mapping = %v / %+v", tc.err, wire)
			}
		})
	}
	v, value := contractParse(t, `{"a":1}`), contractParse(t, `2`)
	_, err := v.Modify(nil, []j.BinaryJSON{value}, j.ModifySet)
	if !errors.Is(err, j.ErrWrongParamcountToNativeFct) {
		t.Fatalf("count error identity = %v", err)
	}
	for _, path := range []string{"$.*", "$**.a", "$.a[*]"} {
		_, err := v.Modify(contractPaths(t, path), []j.BinaryJSON{value}, j.ModifySet)
		if !errors.Is(err, j.ErrInvalidJSONPathWildcard) {
			t.Fatalf("wildcard error identity = %v", err)
		}
	}
	contractText(t, v, `{"a": 1}`)
	contractText(t, value, `2`)
}
