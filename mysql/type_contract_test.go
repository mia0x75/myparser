package mysql_test

import (
	"fmt"
	"testing"

	p "github.com/mia0x75/myparser/mysql"
)

func TestBaseTypeCodes(t *testing.T) {
	for _, tt := range []struct {
		name      string
		got, want byte
	}{
		{"decimal", p.TypeDecimal, 0}, {"tiny", p.TypeTiny, 1}, {"short", p.TypeShort, 2}, {"long", p.TypeLong, 3}, {"float", p.TypeFloat, 4}, {"double", p.TypeDouble, 5}, {"null", p.TypeNull, 6}, {"timestamp", p.TypeTimestamp, 7}, {"longlong", p.TypeLonglong, 8}, {"int24", p.TypeInt24, 9}, {"date", p.TypeDate, 10}, {"duration", p.TypeDuration, 11}, {"datetime", p.TypeDatetime, 12}, {"year", p.TypeYear, 13}, {"new date", p.TypeNewDate, 14}, {"varchar", p.TypeVarchar, 15}, {"bit", p.TypeBit, 16}, {"json", p.TypeJSON, 245}, {"new decimal", p.TypeNewDecimal, 246}, {"enum", p.TypeEnum, 247}, {"set", p.TypeSet, 248}, {"tiny blob", p.TypeTinyBlob, 249}, {"medium blob", p.TypeMediumBlob, 250}, {"long blob", p.TypeLongBlob, 251}, {"blob", p.TypeBlob, 252}, {"var string", p.TypeVarString, 253}, {"string", p.TypeString, 254}, {"geometry", p.TypeGeometry, 255}, {"unspecified", p.TypeUnspecified, 0},
	} {
		t.Run(tt.name, func(t *testing.T) {
			if tt.got != tt.want {
				t.Fatalf("type ID = %d, want %d", tt.got, tt.want)
			}
		})
	}
	if p.MaxUint24 != 16777215 || p.MaxInt24 != 8388607 || p.MinInt24 != -8388608 {
		t.Fatal("24-bit bounds changed")
	}
}

func TestBaseFieldFlags(t *testing.T) {
	for _, tt := range []struct {
		name       string
		flag, want uint
		has        func(uint) bool
	}{
		{"not null", p.NotNullFlag, 1, p.HasNotNullFlag}, {"primary", p.PriKeyFlag, 2, p.HasPriKeyFlag}, {"unique key", p.UniqueKeyFlag, 4, p.HasUniKeyFlag}, {"multiple key", p.MultipleKeyFlag, 8, p.HasMultipleKeyFlag}, {"unsigned", p.UnsignedFlag, 32, p.HasUnsignedFlag}, {"zerofill", p.ZerofillFlag, 64, p.HasZerofillFlag}, {"binary", p.BinaryFlag, 128, p.HasBinaryFlag}, {"auto increment", p.AutoIncrementFlag, 512, p.HasAutoIncrementFlag}, {"timestamp", p.TimestampFlag, 1024, p.HasTimestampFlag}, {"no default", p.NoDefaultValueFlag, 4096, p.HasNoDefaultValueFlag}, {"on update", p.OnUpdateNowFlag, 8192, p.HasOnUpdateNowFlag}, {"parse JSON", p.ParseToJSONFlag, 262144, p.HasParseToJSONFlag}, {"boolean", p.IsBooleanFlag, 524288, p.HasIsBooleanFlag}, {"prevent null", p.PreventNullInsertFlag, 1048576, p.HasPreventNullInsertFlag},
	} {
		t.Run(tt.name, func(t *testing.T) {
			if tt.flag != tt.want {
				t.Fatalf("flag = %d, want %d", tt.flag, tt.want)
			}
			for bit := 0; bit < 32; bit++ {
				mask := uint(1) << bit
				if got := tt.has(mask); got != (mask == tt.want) {
					t.Fatalf("mask %s: got %t", fmt.Sprint(mask), got)
				}
			}
			if tt.has(0) || !tt.has(^uint(0)) || tt.has(^tt.want) {
				t.Fatal("flag isolation failed")
			}
		})
	}
	if p.BlobFlag != 16 || p.EnumFlag != 256 || p.SetFlag != 2048 || p.PartKeyFlag != 16384 || p.NumFlag != 32768 || p.GroupFlag != 32768 || p.UniqueFlag != 65536 || p.BinCmpFlag != 131072 || p.HasCharsetIntroducerFlag != 2097152 {
		t.Fatal("remaining field flag values changed")
	}
}
