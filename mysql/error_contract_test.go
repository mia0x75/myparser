package mysql_test

import (
	"encoding/json"
	"errors"
	"fmt"
	"testing"

	p "github.com/mia0x75/myparser/mysql"
)

func TestBaseSQLErrors(t *testing.T) {
	for _, tt := range []struct {
		name           string
		err            *p.SQLError
		code           uint16
		state, message string
	}{
		{"known", p.NewErr(p.ErrNoDB), 1046, "3D000", "No database selected"},
		{"template", p.NewErr(p.ErrWrongValueForVar, "sql_mode", "BOGUS"), 1231, "42000", "Variable 'sql_mode' can't be set to the value of 'BOGUS'"},
		{"syntax", p.NewErr(p.ErrParse, "near synthetic", "at line 2"), 1064, "42000", "near synthetic at line 2"},
		{"unknown", p.NewErr(65535, "synthetic", 7), 65535, "HY000", "synthetic7"},
		{"zero", p.NewErr(0, "synthetic"), 0, "HY000", "synthetic"},
		{"custom known", p.NewErrf(p.ErrNoDB, "synthetic %d", 7), 1046, "3D000", "synthetic 7"},
		{"custom unknown", p.NewErrf(65535, "synthetic %d", 7), 65535, "HY000", "synthetic 7"},
	} {
		t.Run(tt.name, func(t *testing.T) {
			if tt.err.Code != tt.code || tt.err.State != tt.state || tt.err.Message != tt.message {
				t.Fatalf("SQL error = %+v", tt.err)
			}
			want := fmt.Sprintf("ERROR %d (%s): %s", tt.code, tt.state, tt.message)
			if tt.err.Error() != want {
				t.Fatalf("error string = %q, want %q", tt.err.Error(), want)
			}
		})
	}
}

func TestBaseStructuredErrors(t *testing.T) {
	base := p.ClassParser.New(7, "synthetic %s")
	if base.Class() != 11 || base.Code() != 7 || base.Error() != "[parser:7]synthetic %s" || p.ClassOptimizer.String() != "planner" || p.ClassEvaluator.String() != "4" || p.ErrClass(987654321).String() != "987654321" {
		t.Fatal("error class/code/message changed")
	}
	generated := []struct {
		name    string
		err     error
		message string
	}{
		{"args", base.GenWithStackByArgs("value"), "[parser:7]synthetic value"},
		{"stack", base.GenWithStack("custom %d", 9), "[parser:7]custom 9"},
		{"fast", base.FastGen("fast %d", 3), "[parser:7]fast 3"},
	}
	for _, tt := range generated {
		t.Run(tt.name, func(t *testing.T) {
			var got *p.Error
			if !errors.As(tt.err, &got) || got == base || tt.err.Error() != tt.message || !base.Equal(tt.err) || base.NotEqual(tt.err) || !p.ClassParser.EqualClass(tt.err) || p.ClassParser.NotEqualClass(tt.err) {
				t.Fatalf("generated = %v", tt.err)
			}
			data, err := json.Marshal(got)
			if err != nil {
				t.Fatal(err)
			}
			var decoded p.Error
			if err := json.Unmarshal(data, &decoded); err != nil {
				t.Fatal(err)
			}
			if decoded.Error() != tt.message || decoded.Class() != 11 || decoded.Code() != 7 {
				t.Fatalf("JSON round trip = %s", data)
			}
		})
	}
	if base.Error() != "[parser:7]synthetic %s" {
		t.Fatal("generation changed base error")
	}
	data, err := json.Marshal(p.ClassParser.New(7, "sample"))
	if err != nil || string(data) != `{"class":11,"code":7,"message":"sample"}` {
		t.Fatalf("JSON = %s, %v", data, err)
	}
	for _, tt := range []struct {
		name string
		a, b error
		want bool
	}{
		{"nil", nil, nil, true}, {"one nil", base, nil, false}, {"same pointer", base, base, true}, {"wrapped identity", fmt.Errorf("context: %w", base), p.ClassParser.New(7, "different"), true}, {"different code", base, p.ClassParser.New(8, "synthetic %s"), false}, {"different class", base, p.ClassDDL.New(7, "synthetic %s"), false}, {"ordinary message", errors.New("same"), errors.New("same"), true}, {"ordinary different", errors.New("one"), errors.New("two"), false},
	} {
		t.Run(tt.name, func(t *testing.T) {
			if p.ErrorEqual(tt.a, tt.b) != tt.want || p.ErrorNotEqual(tt.a, tt.b) == tt.want || p.ErrorEqual(tt.b, tt.a) != tt.want {
				t.Fatal("error comparison changed")
			}
		})
	}
	if base.Equal(nil) || base.Equal(errors.New(base.Error())) || p.ClassParser.EqualClass(nil) || p.ClassParser.EqualClass(errors.New("ordinary")) {
		t.Fatal("class/type identity lost")
	}
	for _, input := range []string{`{`, `{"class":"bad"}`, `{"code":"bad"}`} {
		t.Run(input, func(t *testing.T) {
			var decoded p.Error
			if json.Unmarshal([]byte(input), &decoded) == nil {
				t.Fatal("invalid error JSON accepted")
			}
		})
	}
}

func TestBaseErrorConversion(t *testing.T) {
	const class p.ErrClass = 987654321
	if _, exists := p.ErrClassToMySQLCodes[class]; exists {
		t.Fatal("synthetic class already registered")
	}
	p.ErrClassToMySQLCodes[class] = map[p.ErrCode]uint16{1: 1046, 2: 65535}
	t.Cleanup(func() { delete(p.ErrClassToMySQLCodes, class) })
	for _, tt := range []struct {
		name  string
		code  p.ErrCode
		want  uint16
		state string
	}{
		{"mapped", 1, 1046, "3D000"}, {"unknown state", 2, 65535, "HY000"}, {"missing code", 3, 1105, "HY000"},
	} {
		t.Run(tt.name, func(t *testing.T) {
			source := class.New(tt.code, "synthetic message")
			got := source.ToSQLError()
			if got.Code != tt.want || got.State != tt.state || got.Message != "synthetic message" {
				t.Fatalf("conversion = %+v", got)
			}
			if source.Code() != tt.code || source.Class() != class {
				t.Fatal("conversion changed source")
			}
		})
	}
}
