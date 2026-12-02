package types_test

import (
	"bytes"
	"encoding/hex"
	"math"
	"testing"

	"github.com/mia0x75/myparser/types"
)

func contractDecimal(t *testing.T, s string) *types.MyDecimal {
	t.Helper()
	d := new(types.MyDecimal)
	if err := d.FromString([]byte(s)); err != nil {
		t.Fatalf("decimal fixture %q: %v", s, err)
	}
	return d
}

func TestTypesDecimalParsing(t *testing.T) {
	for _, tc := range []struct{ name, input, want string }{{"leading", "0012.3400", "12.3400"}, {"negative_zero", "-0.00", "0.00"}, {"fraction", ".125", "0.125"}, {"exponent", "1.25e2", "125"}, {"spaces", " \t-12.50", "-12.50"}, {"legacy_suffix", "12x", "12"}} {
		t.Run(tc.name, func(t *testing.T) {
			d := contractDecimal(t, tc.input)
			if d.String() != tc.want || string(d.ToString()) != tc.want {
				t.Fatalf("decimal = %s", d)
			}
		})
	}
	for _, tc := range []struct{ name, input string }{{"empty", ""}, {"sign", "+"}, {"letters", "abc"}} {
		t.Run(tc.name, func(t *testing.T) {
			var d types.MyDecimal
			if err := d.FromString([]byte(tc.input)); !types.ErrBadNumber.Equal(err) {
				t.Fatalf("parse error = %v", err)
			}
		})
	}
	if d := types.NewDecFromInt(math.MinInt64); d.String() != "-9223372036854775808" {
		t.Fatalf("int = %s", d)
	}
	if d := types.NewDecFromUint(math.MaxUint64); d.String() != "18446744073709551615" {
		t.Fatalf("uint = %s", d)
	}
	d := contractDecimal(t, "-12.75")
	i, err := d.ToInt()
	if i != -12 || !types.ErrTruncated.Equal(err) {
		t.Fatalf("ToInt = %d, %v", i, err)
	}
	if _, err = d.ToUint(); !types.ErrOverflow.Equal(err) {
		t.Fatalf("ToUint negative = %v", err)
	}
	f, err := d.ToFloat64()
	if err != nil || f != -12.75 {
		t.Fatalf("ToFloat64 = %g, %v", f, err)
	}
	var fromFloat types.MyDecimal
	if err := fromFloat.FromFloat64(1.25); err != nil || fromFloat.String() != "1.25" {
		t.Fatalf("FromFloat64 = %s, %v", &fromFloat, err)
	}
}

func TestTypesDecimalBinary(t *testing.T) {
	for _, tc := range []struct{ name, value, hex string }{{"positive", "123.45", "807b2d"}, {"negative", "-123.45", "7f84d2"}, {"zero", "0.00", "800000"}} {
		t.Run(tc.name, func(t *testing.T) {
			d := contractDecimal(t, tc.value)
			b, err := d.ToBin(5, 2)
			if err != nil || hex.EncodeToString(b) != tc.hex {
				t.Fatalf("ToBin = %x, %v", b, err)
			}
			literal, err := hex.DecodeString(tc.hex)
			if err != nil {
				t.Fatal(err)
			}
			before := bytes.Clone(literal)
			var decoded types.MyDecimal
			n, err := decoded.FromBin(literal, 5, 2)
			if err != nil || n != 3 || decoded.String() != tc.value || !bytes.Equal(literal, before) {
				t.Fatalf("FromBin = %s, %d, %v; input %x", &decoded, n, err, literal)
			}
			n, err = types.DecimalPeak(append([]byte{5, 2}, literal...))
			if err != nil || n != 5 {
				t.Fatalf("DecimalPeak = %d, %v", n, err)
			}
		})
	}
	a, b := contractDecimal(t, "12.3400"), contractDecimal(t, "12.34")
	ha, err := a.ToHashKey()
	if err != nil {
		t.Fatal(err)
	}
	hb, err := b.ToHashKey()
	if err != nil || !bytes.Equal(ha, hb) || a.Compare(b) != 0 {
		t.Fatalf("normalized hash = %x / %x, %v", ha, hb, err)
	}
	p, s := a.PrecisionAndFrac()
	if p != 6 || s != 4 {
		t.Fatalf("precision = %d,%d", p, s)
	}
}

func TestTypesDecimalArithmetic(t *testing.T) {
	for _, tc := range []struct {
		name, a, b, want string
		op               func(*types.MyDecimal, *types.MyDecimal, *types.MyDecimal) error
	}{
		{"add", "12.50", "2.25", "14.75", types.DecimalAdd}, {"subtract", "12.50", "2.25", "10.25", types.DecimalSub}, {"multiply", "1.25", "2.0", "2.500", types.DecimalMul}, {"mod", "12.50", "2.00", "0.50", types.DecimalMod},
	} {
		t.Run(tc.name, func(t *testing.T) {
			a, b := contractDecimal(t, tc.a), contractDecimal(t, tc.b)
			var out types.MyDecimal
			if err := tc.op(a, b, &out); err != nil || out.String() != tc.want || a.String() != tc.a || b.String() != tc.b {
				t.Fatalf("arithmetic = %s, %v; inputs %s/%s", &out, err, a, b)
			}
		})
	}
	a, b := contractDecimal(t, "1"), contractDecimal(t, "4")
	var out types.MyDecimal
	if err := types.DecimalDiv(a, b, &out, 4); err != nil || out.Compare(contractDecimal(t, "0.25")) != 0 {
		t.Fatalf("divide = %s, %v", &out, err)
	}
	if err := types.DecimalDiv(a, new(types.MyDecimal), &out, 4); !types.ErrDivByZero.Equal(err) {
		t.Fatalf("zero divisor = %v", err)
	}
	for _, tc := range []struct {
		name, input, want string
		mode              types.RoundMode
	}{{"half_up", "1.25", "1.3", types.ModeHalfEven}, {"negative", "-1.25", "-1.3", types.ModeHalfEven}, {"truncate", "1.29", "1.2", types.ModeTruncate}} {
		t.Run(tc.name, func(t *testing.T) {
			var out types.MyDecimal
			d := contractDecimal(t, tc.input)
			if err := d.Round(&out, 1, tc.mode); err != nil || out.String() != tc.want {
				t.Fatalf("Round = %s, %v", &out, err)
			}
		})
	}
	d := contractDecimal(t, "1.25")
	if err := d.Shift(2); err != nil || d.String() != "125.00" {
		t.Fatalf("Shift = %s, %v", d, err)
	}
	neg := types.DecimalNeg(d)
	if neg.String() != "-125.00" || d.String() != "125.00" {
		t.Fatal("DecimalNeg mutated input or lost sign")
	}
}
