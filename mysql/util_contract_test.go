package mysql_test

import (
	"fmt"
	"reflect"
	"testing"

	p "github.com/mia0x75/myparser/mysql"
)

func TestBaseTypeDefaults(t *testing.T) {
	normal := map[byte][2]int{1: {4, 0}, 2: {6, 0}, 3: {11, 0}, 4: {12, -1}, 5: {22, -1}, 6: {0, 0}, 7: {19, 0}, 8: {20, 0}, 9: {9, 0}, 10: {10, 0}, 11: {10, 0}, 12: {19, 0}, 13: {4, 0}, 15: {5, 0}, 16: {1, 0}, 245: {4294967295, 0}, 246: {11, 0}, 247: {-1, 0}, 248: {-1, 0}, 249: {255, 0}, 250: {16777215, 0}, 251: {4294967295, 0}, 252: {65535, 0}, 253: {5, 0}, 254: {1, 0}}
	cast := map[byte][2]int{8: {22, 0}, 10: {10, 0}, 11: {10, 0}, 12: {19, 0}, 245: {4194304, 0}, 246: {11, 0}, 254: {0, -1}}
	for n := 0; n < 256; n++ {
		t.Run(fmt.Sprint(n), func(t *testing.T) {
			tp := byte(n)
			want := [2]int{-1, -1}
			if v, ok := normal[tp]; ok {
				want = v
			}
			a, b := p.GetDefaultFieldLengthAndDecimal(tp)
			if [2]int{a, b} != want {
				t.Fatalf("column = %v, want %v", [2]int{a, b}, want)
			}
			want = [2]int{-1, -1}
			if v, ok := cast[tp]; ok {
				want = v
			}
			a, b = p.GetDefaultFieldLengthAndDecimalForCast(tp)
			if [2]int{a, b} != want {
				t.Fatalf("CAST = %v, want %v", [2]int{a, b}, want)
			}
			integer := n == 1 || n == 2 || n == 3 || n == 8 || n == 9
			if p.IsIntegerType(tp) != integer {
				t.Fatalf("integer classification for %d", n)
			}
		})
	}
	wantSizes := map[byte]int{1: 1, 2: 2, 3: 4, 4: 4, 5: 8, 7: 4, 8: 8, 9: 3, 10: 3, 11: 3, 12: 8, 13: 1, 247: 2, 248: 8, 254: 1}
	if !reflect.DeepEqual(p.DefaultLengthOfMysqlTypes, wantSizes) || !reflect.DeepEqual(p.DefaultLengthOfTimeFraction, map[int]int{0: 0, 1: 1, 2: 1, 3: 2, 4: 2, 5: 3, 6: 3}) {
		t.Fatal("compatibility sizing maps changed")
	}
}
