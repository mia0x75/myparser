package opcode

import (
	"bytes"
	"errors"
	"io"
	"strings"
	"testing"

	"github.com/mia0x75/myparser/format"
	pkast "github.com/mia0x75/parserkit/ast"
	pkformat "github.com/mia0x75/parserkit/format"
)

func TestT(t *testing.T) {
	op := Plus
	if op.String() != "plus" {
		t.Fatalf("invalid op code")
	}

	if len(Ops) != len(opsLiteral) {
		t.Error("inconsistent count ops and opsliteral")
	}
	var buf bytes.Buffer
	for op := range Ops {
		op.Format(&buf)
		if buf.String() != opsLiteral[op] {
			t.Error("format op fail", op)
		}
		buf.Reset()
	}

	op = 0
	if got := op.String(); got != "Op(0)" {
		t.Fatalf("unknown opcode String() = %q", got)
	}
}

func TestOpRestore(t *testing.T) {
	var sb strings.Builder
	if err := Plus.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &sb)); err != nil {
		t.Fatal(err)
	}
	if got := sb.String(); got != opsLiteral[Plus] {
		t.Fatalf("Restore: got %#v, want %#v", got, opsLiteral[Plus])
	}

	// Invalid opcode must return an error, not panic.
	sb.Reset()
	if err := Op(0).Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &sb)); err == nil {
		t.Fatal("expected error for invalid opcode")
	}
}

func TestUnknownOpcode(t *testing.T) {
	for _, tc := range []struct {
		name string
		op   Op
		want string
	}{
		{"zero", 0, "Op(0)"},
		{"negative", -1, "Op(-1)"},
		{"high", 1024, "Op(1024)"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			if got := tc.op.String(); got != tc.want {
				t.Errorf("String() = %q, want %q", got, tc.want)
			}
			var out strings.Builder
			tc.op.Format(&out)
			if got := out.String(); got != tc.want {
				t.Errorf("Format() = %q, want %q", got, tc.want)
			}
			out.Reset()
			if err := tc.op.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &out)); err == nil {
				t.Fatal("Restore() accepted an unknown opcode")
			}
			if out.Len() != 0 {
				t.Fatalf("Restore() wrote %q for an unknown opcode", out.String())
			}
		})
	}
}

func TestOperatorContract(t *testing.T) {
	cases := []struct {
		op     Op
		shared pkast.Operator
		value  int
		name   string
		sql    string
	}{
		{LogicAnd, pkast.OperatorLogicAnd, 1, "and", " AND "},
		{LeftShift, pkast.OperatorLeftShift, 2, "leftshift", "<<"},
		{RightShift, pkast.OperatorRightShift, 3, "rightshift", ">>"},
		{LogicOr, pkast.OperatorLogicOr, 4, "or", " OR "},
		{GE, pkast.OperatorGE, 5, "ge", ">="},
		{LE, pkast.OperatorLE, 6, "le", "<="},
		{EQ, pkast.OperatorEQ, 7, "eq", "="},
		{NE, pkast.OperatorNE, 8, "ne", "!="},
		{LT, pkast.OperatorLT, 9, "lt", "<"},
		{GT, pkast.OperatorGT, 10, "gt", ">"},
		{Plus, pkast.OperatorPlus, 11, "plus", "+"},
		{Minus, pkast.OperatorMinus, 12, "minus", "-"},
		{And, pkast.OperatorAnd, 13, "bitand", "&"},
		{Or, pkast.OperatorOr, 14, "bitor", "|"},
		{Mod, pkast.OperatorMod, 15, "mod", "%"},
		{Xor, pkast.OperatorXor, 16, "bitxor", "^"},
		{Div, pkast.OperatorDiv, 17, "div", "/"},
		{Mul, pkast.OperatorMul, 18, "mul", "*"},
		{Not, pkast.OperatorNot, 19, "not", "!"},
		{BitNeg, pkast.OperatorBitNeg, 20, "bitneg", "~"},
		{IntDiv, pkast.OperatorIntDiv, 21, "intdiv", "DIV"},
		{LogicXor, pkast.OperatorLogicXor, 22, "xor", " XOR "},
		{NullEQ, pkast.OperatorNullEQ, 23, "nulleq", "<=>"},
		{In, pkast.OperatorIn, 24, "in", "IN"},
		{Like, pkast.OperatorLike, 25, "like", "LIKE"},
		{Case, pkast.OperatorCase, 26, "case", "CASE"},
		{Regexp, pkast.OperatorRegexp, 27, "regexp", "REGEXP"},
		{IsNull, pkast.OperatorIsNull, 28, "isnull", "IS NULL"},
		{IsTruth, pkast.OperatorIsTruth, 29, "istrue", "IS TRUE"},
		{IsFalsity, pkast.OperatorIsFalsity, 30, "isfalse", "IS FALSE"},
	}
	if len(Ops) != len(cases) || len(opsLiteral) != len(cases) {
		t.Fatalf("operator count = %d/%d, want %d", len(Ops), len(opsLiteral), len(cases))
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			if int(tc.op) != tc.value || int(tc.shared) != tc.value || Op(tc.shared) != tc.op {
				t.Fatalf("opcode/shared values = %d/%d, want %d", tc.op, tc.shared, tc.value)
			}
			if got := tc.op.String(); got != tc.name {
				t.Errorf("String() = %q, want %q", got, tc.name)
			}
			var out strings.Builder
			tc.op.Format(&out)
			if got := out.String(); got != tc.sql {
				t.Errorf("Format() = %q, want %q", got, tc.sql)
			}
			for _, mode := range []struct {
				name  string
				flags format.RestoreFlags
				want  string
			}{
				{"zero", 0, tc.sql},
				{"uppercase", format.RestoreKeyWordUppercase, tc.sql},
				{"lowercase", format.RestoreKeyWordLowercase, strings.ToLower(tc.sql)},
			} {
				t.Run(mode.name, func(t *testing.T) {
					var restored strings.Builder
					if err := Op(tc.shared).Restore(format.NewRestoreCtx(mode.flags, &restored)); err != nil {
						t.Fatal(err)
					}
					if got := restored.String(); got != mode.want {
						t.Errorf("Restore() = %q, want %q", got, mode.want)
					}
				})
			}
		})
	}
}

type opcodeErrorWriter struct{ err error }

func (w opcodeErrorWriter) Write([]byte) (int, error) { return 0, w.err }

func TestOpRestoreWriterErrors(t *testing.T) {
	failure := errors.New("opcode writer failed")
	var typedNil *strings.Builder
	for _, tc := range []struct {
		name   string
		writer io.Writer
		want   error
	}{
		{"failed", opcodeErrorWriter{failure}, failure},
		{"short", opcodeErrorWriter{}, io.ErrShortWrite},
		{"nil", nil, pkformat.ErrNilWriter},
		{"typed nil", typedNil, pkformat.ErrNilWriter},
	} {
		t.Run(tc.name, func(t *testing.T) {
			err := Plus.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, tc.writer))
			if !errors.Is(err, tc.want) {
				t.Fatalf("Restore() error = %v, want %v", err, tc.want)
			}
		})
	}
}

func TestOperatorNameOverride(t *testing.T) {
	for _, tc := range []struct {
		name string
		op   Op
		sql  string
	}{
		{"supported", Plus, "+"},
		{"unsupported", 1024, ""},
	} {
		t.Run(tc.name, func(t *testing.T) {
			old, existed := Ops[tc.op]
			t.Cleanup(func() {
				if existed {
					Ops[tc.op] = old
				} else {
					delete(Ops, tc.op)
				}
			})
			Ops[tc.op] = "custom-name"
			if got := tc.op.String(); got != "custom-name" {
				t.Fatalf("String() = %q, want custom-name", got)
			}
			var out strings.Builder
			tc.op.Format(&out)
			want := tc.sql
			if want == "" {
				want = "custom-name"
			}
			if got := out.String(); got != want {
				t.Errorf("Format() = %q, want %q", got, want)
			}
			out.Reset()
			err := tc.op.Restore(format.NewRestoreCtx(0, &out))
			if (err != nil) != (tc.sql == "") || out.String() != tc.sql {
				t.Fatalf("Restore() = (%q, %v), want %q", out.String(), err, tc.sql)
			}
		})
	}
}
