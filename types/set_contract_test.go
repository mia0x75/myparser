package types_test

import (
	"testing"

	"github.com/mia0x75/myparser/types"
)

func TestTypesSet(t *testing.T) {
	elems := []string{"Red", "Green", "Blue"}
	for _, tc := range []struct {
		name, input, want string
		value             uint64
	}{{"ordered_deduplicated", "blue,RED,red", "Red,Blue", 5}, {"numeric", "0x3", "Red,Green", 3}, {"empty", "", "", 0}, {"zero", "0", "", 0}} {
		t.Run(tc.name, func(t *testing.T) {
			v, err := types.ParseSetName(elems, tc.input)
			if err != nil || v.String() != tc.want || v.Value != tc.value || v.ToNumber() != float64(tc.value) {
				t.Fatalf("set = %#v, %v", v, err)
			}
		})
	}
	v, err := types.ParseSetValue(elems, 6)
	if err != nil || v.Name != "Green,Blue" || v.Value != 6 {
		t.Fatalf("value = %#v, %v", v, err)
	}
	if _, err := types.ParseSetValue(elems, 8); err == nil {
		t.Fatal("out-of-range set bit accepted")
	}
	if _, err := types.ParseSetName(elems, "Red,missing"); err == nil {
		t.Fatal("unknown set member accepted")
	}
	wide := make([]string, 64)
	wide[63] = "High"
	v, err = types.ParseSetValue(wide, 1<<63)
	if err != nil || v.Name != "High" || v.Value != 1<<63 {
		t.Fatalf("high bit = %#v, %v", v, err)
	}
}
