package types_test

import (
	"testing"

	"github.com/mia0x75/myparser/types"
)

func TestTypesEnum(t *testing.T) {
	elems := []string{"Red", "Green", "2"}
	for _, tc := range []struct {
		name, input, want string
		value             uint64
	}{{"fold", "gREEN", "Green", 2}, {"numeric_name", "2", "2", 3}, {"numeric_fallback", "0x2", "Green", 2}} {
		t.Run(tc.name, func(t *testing.T) {
			v, err := types.ParseEnumName(elems, tc.input)
			if err != nil || v.String() != tc.want || v.Value != tc.value || v.ToNumber() != float64(tc.value) {
				t.Fatalf("enum = %#v, %v", v, err)
			}
		})
	}
	v, err := types.ParseEnumValue(elems, 1)
	if err != nil || v.Name != "Red" || v.Value != 1 {
		t.Fatalf("value = %#v, %v", v, err)
	}
	for _, tc := range []struct {
		name  string
		value uint64
	}{{"zero", 0}, {"outside", 4}} {
		t.Run(tc.name, func(t *testing.T) {
			if _, err := types.ParseEnumValue(elems, tc.value); err == nil {
				t.Fatal("enum range accepted")
			}
		})
	}
	if _, err := types.ParseEnumName(elems, "missing"); err == nil {
		t.Fatal("unknown enum accepted")
	}
}
