package types_test

import (
	"math"
	"testing"

	"github.com/mia0x75/myparser/mysql"
	"github.com/mia0x75/myparser/types"
)

func TestTypesConversions(t *testing.T) {
	for _, tc := range []struct {
		name        string
		input, want int64
		bad         bool
	}{{"inside", 12, 12, false}, {"low", -129, -128, true}, {"high", 128, 127, true}, {"boundary", 127, 127, false}} {
		t.Run(tc.name, func(t *testing.T) {
			got, err := types.ConvertIntToInt(tc.input, -128, 127, mysql.TypeTiny)
			if got != tc.want || (err != nil) != tc.bad || (err != nil && !types.ErrOverflow.Equal(err)) {
				t.Fatalf("int clamp = %d, %v", got, err)
			}
		})
	}
	for _, tc := range []struct {
		name  string
		input float64
		want  int64
		bad   bool
	}{{"half", 1.5, 2, false}, {"negative_half", -1.5, -2, false}, {"rounded_high", 127.5, 127, true}, {"infinity", math.Inf(-1), -128, true}} {
		t.Run(tc.name, func(t *testing.T) {
			got, err := types.ConvertFloatToInt(tc.input, -128, 127, mysql.TypeTiny)
			if got != tc.want || (err != nil) != tc.bad {
				t.Fatalf("float clamp = %d, %v", got, err)
			}
		})
	}
	i, err := types.ConvertUintToInt(math.MaxUint64, math.MaxInt64, mysql.TypeLonglong)
	if i != math.MaxInt64 || !types.ErrOverflow.Equal(err) {
		t.Fatalf("uint-to-int = %d, %v", i, err)
	}
	u, err := types.ConvertUintToUint(256, 255, mysql.TypeTiny)
	if u != 255 || !types.ErrOverflow.Equal(err) {
		t.Fatalf("uint clamp = %d, %v", u, err)
	}
	i, err = types.ConvertFloatToInt(float64(math.MaxInt64), math.MinInt64, math.MaxInt64, mysql.TypeLonglong)
	if i != math.MaxInt64 || err != nil {
		t.Fatalf("legacy upper boundary = %d, %v", i, err)
	}
	for _, tc := range []struct {
		name  string
		value any
		want  string
	}{{"true", true, "1"}, {"false", false, "0"}, {"uint", uint64(math.MaxUint64), "18446744073709551615"}, {"float32", float32(1.25), "1.25"}, {"binary", types.BinaryLiteral{65}, "A"}, {"decimal", contractDecimal(t, "12.3400"), "12.3400"}} {
		t.Run("string_"+tc.name, func(t *testing.T) {
			got, err := types.ToString(tc.value)
			if err != nil || got != tc.want {
				t.Fatalf("ToString = %q, %v", got, err)
			}
		})
	}
	if _, err := types.ToString(struct{}{}); err == nil {
		t.Fatal("unsupported string conversion accepted")
	}
}

func TestTypesRounding(t *testing.T) {
	for _, tc := range []struct {
		name        string
		input, want float64
	}{{"positive", 1.5, 2}, {"negative", -1.5, -2}, {"small", 0.49, 0}, {"legacy_large", 4503599627370497, 4503599627370498}} {
		t.Run(tc.name, func(t *testing.T) {
			if got := types.RoundFloat(tc.input); got != tc.want {
				t.Fatalf("RoundFloat = %.0f, want %.0f", got, tc.want)
			}
		})
	}
	if types.Round(123.456, 2) != 123.46 || types.Truncate(123.456, 2) != 123.45 || types.Round(1250, -2) != 1300 || types.GetMaxFloat(5, 2) != 999.99 {
		t.Fatal("scale arithmetic changed")
	}
	f, err := types.TruncateFloat(1000, 5, 2)
	if f != 999.99 || !types.ErrOverflow.Equal(err) {
		t.Fatalf("TruncateFloat = %g, %v", f, err)
	}
	f, err = types.TruncateFloat(math.NaN(), 5, 2)
	if f != 0 || !types.ErrOverflow.Equal(err) {
		t.Fatalf("NaN truncate = %g, %v", f, err)
	}
	if types.CompareInt64(math.MinInt64, math.MaxInt64) != -1 || types.CompareUint64(math.MaxUint64, 0) != 1 || types.CompareFloat64(1.25, 1.25) != 0 || types.CompareString("abc", "abd") != -1 {
		t.Fatal("scalar ordering changed")
	}
}

func TestTypesIntegerArithmetic(t *testing.T) {
	for _, tc := range []struct {
		name       string
		a, b, want int64
		bad        bool
		op         func(int64, int64) (int64, error)
	}{
		{"add", -3, 5, 2, false, types.AddInt64}, {"add_high", math.MaxInt64, 1, 0, true, types.AddInt64}, {"add_low", math.MinInt64, -1, 0, true, types.AddInt64},
		{"subtract", 3, 5, -2, false, types.SubInt64}, {"subtract_low", math.MinInt64, 1, 0, true, types.SubInt64}, {"subtract_min", 0, math.MinInt64, 0, true, types.SubInt64},
		{"multiply", -3, 5, -15, false, types.MulInt64}, {"multiply_min", math.MinInt64, 1, math.MinInt64, false, types.MulInt64}, {"multiply_overflow", math.MinInt64, -1, 0, true, types.MulInt64},
		{"divide", -7, 2, -3, false, types.DivInt64}, {"divide_overflow", math.MinInt64, -1, 0, true, types.DivInt64},
	} {
		t.Run(tc.name, func(t *testing.T) {
			got, err := tc.op(tc.a, tc.b)
			if got != tc.want || (err != nil) != tc.bad || (err != nil && !types.ErrOverflow.Equal(err)) {
				t.Fatalf("arithmetic = %d, %v", got, err)
			}
		})
	}
	for _, tc := range []struct {
		name       string
		a, b, want uint64
		bad        bool
		op         func(uint64, uint64) (uint64, error)
	}{{"add", 3, 5, 8, false, types.AddUint64}, {"add_high", math.MaxUint64, 1, 0, true, types.AddUint64}, {"subtract", 5, 3, 2, false, types.SubUint64}, {"subtract_low", 3, 5, 0, true, types.SubUint64}, {"multiply", 3, 5, 15, false, types.MulUint64}, {"multiply_high", math.MaxUint64, 2, 0, true, types.MulUint64}} {
		t.Run(tc.name, func(t *testing.T) {
			got, err := tc.op(tc.a, tc.b)
			if got != tc.want || (err != nil) != tc.bad {
				t.Fatalf("unsigned arithmetic = %d, %v", got, err)
			}
		})
	}
	for _, tc := range []struct {
		name string
		a    uint64
		b    int64
		want uint64
		bad  bool
		op   func(uint64, int64) (uint64, error)
	}{{"mixed_add", 5, -3, 2, false, types.AddInteger}, {"mixed_add_low", 2, -3, 0, true, types.AddInteger}, {"mixed_subtract", 5, -3, 8, false, types.SubUintWithInt}, {"mixed_multiply", 3, 5, 15, false, types.MulInteger}, {"mixed_multiply_low", 3, -1, 0, true, types.MulInteger}, {"mixed_divide", 7, 2, 3, false, types.DivUintWithInt}, {"mixed_divide_zero_result", 1, -2, 0, false, types.DivUintWithInt}} {
		t.Run(tc.name, func(t *testing.T) {
			got, err := tc.op(tc.a, tc.b)
			if got != tc.want || (err != nil) != tc.bad {
				t.Fatalf("mixed arithmetic = %d, %v", got, err)
			}
		})
	}
	if got, err := types.SubIntWithUint(5, 3); got != 2 || err != nil {
		t.Fatalf("signed-minus-uint = %d, %v", got, err)
	}
	if got, err := types.DivIntWithUint(-1, 2); got != 0 || err != nil {
		t.Fatalf("signed-divide-uint = %d, %v", got, err)
	}
}
