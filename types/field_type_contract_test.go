package types_test

import (
	"strings"
	"testing"

	"github.com/mia0x75/myparser/format"
	"github.com/mia0x75/myparser/mysql"
	"github.com/mia0x75/myparser/types"
)

func TestTypesFieldTypeClone(t *testing.T) {
	ft := types.NewFieldType(mysql.TypeEnum)
	ft.Elems = []string{"Red", "Green"}
	ft.Flag = mysql.UnsignedFlag
	clone := ft.Clone()
	if clone == ft || !ft.Equal(clone) || clone.Flen != -1 || clone.Decimal != -1 {
		t.Fatal("Clone or unspecified defaults changed")
	}
	clone.Flen = 12
	if ft.Flen != -1 || ft.Equal(clone) {
		t.Fatal("scalar clone fields share state or equality ignores length")
	}
	clone.Elems[0] = "Blue"
	if ft.Elems[0] != "Blue" {
		t.Fatal("MySQL shallow Elems ownership changed")
	}
	clone = ft.Clone()
	clone.Flag |= mysql.NotNullFlag
	if !ft.Equal(clone) {
		t.Fatal("equality began comparing irrelevant flags")
	}
	clone.Flag &^= mysql.UnsignedFlag
	if ft.Equal(clone) {
		t.Fatal("equality lost unsigned flag")
	}
	geo := types.NewFieldType(mysql.TypeGeometry)
	geo.GeometryType = "POINT"
	if geo.CompactStr() != "point" {
		t.Fatal("concrete geometry name lost")
	}
	cast := types.NewFieldType(mysql.TypeDatetime)
	cast.CastTypeName = "DATETIME"
	cast.CastPrecision = "99999999999999999999"
	clone = cast.Clone()
	clone.CastPrecision = "3"
	if cast.Equal(clone) {
		t.Fatal("cast precision ignored by equality")
	}
	cast.Init(mysql.TypeLong)
	if cast.CastTypeName != "" || cast.CastPrecision != "" || cast.Flen != -1 || cast.Decimal != -1 {
		t.Fatal("Init retained cast metadata")
	}
}

func TestTypesFieldTypeInference(t *testing.T) {
	for _, tc := range []struct {
		name          string
		value         any
		tp            byte
		length, scale int
		unsigned      bool
	}{
		{"null", nil, mysql.TypeNull, 0, 0, false},
		{"boolean", true, mysql.TypeLonglong, 1, 0, false},
		{"integer", int64(-12), mysql.TypeLonglong, 3, 0, false},
		{"unsigned", uint64(123), mysql.TypeLonglong, 3, 0, true},
		{"utf8_bytes", "ÄBC", mysql.TypeVarString, 4, -1, false},
		{"bytes", []byte("abc"), mysql.TypeBlob, 3, -1, false},
		{"bit", types.BinaryLiteral{1, 2}, mysql.TypeBit, 16, 0, true},
		{"hex", types.HexLiteral{1, 2}, mysql.TypeVarString, 2, 0, true},
		{"decimal", contractDecimal(t, "-12.3400"), mysql.TypeNewDecimal, 8, 4, false},
	} {
		t.Run(tc.name, func(t *testing.T) {
			var ft types.FieldType
			types.DefaultTypeForValue(tc.value, &ft)
			if ft.Tp != tc.tp || ft.Flen != tc.length || ft.Decimal != tc.scale || mysql.HasUnsignedFlag(ft.Flag) != tc.unsigned {
				t.Fatalf("inferred = %#v", ft)
			}
			if tc.name == "boolean" && ft.Flag&mysql.IsBooleanFlag == 0 {
				t.Fatal("boolean flag lost")
			}
			if tc.name == "bytes" && (ft.Charset != "binary" || ft.Collate != "binary" || !types.IsBinaryStr(&ft)) {
				t.Fatal("binary string inference lost")
			}
		})
	}
	for _, tc := range []struct {
		name   string
		value  any
		tp     byte
		length int
	}{{"null", nil, mysql.TypeVarString, -1}, {"integer", int64(12), mysql.TypeLonglong, -1}, {"string", "abc", mysql.TypeVarString, -1}, {"unknown", struct{}{}, mysql.TypeVarString, -1}} {
		t.Run("param_"+tc.name, func(t *testing.T) {
			var ft types.FieldType
			types.DefaultParamTypeForValue(tc.value, &ft)
			if ft.Tp != tc.tp || ft.Flen != tc.length {
				t.Fatalf("parameter = %#v", ft)
			}
		})
	}
}

func TestTypesFieldTypeFormatting(t *testing.T) {
	ft := types.NewFieldType(mysql.TypeNewDecimal)
	ft.Flen = 9
	ft.Decimal = 2
	var b strings.Builder
	if err := ft.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &b)); err != nil || b.String() != "DECIMAL(9,2)" {
		t.Fatalf("restore = %q, %v", b.String(), err)
	}
	b.Reset()
	ft.FormatAsCastType(&b)
	if b.String() != "DECIMAL(9, 2)" || ft.CompactStr() != "decimal(9,2)" || ft.StorageLength() != 5 {
		t.Fatalf("decimal metadata = %q, %s, %d", b.String(), ft.CompactStr(), ft.StorageLength())
	}
	ft.Flag = mysql.UnsignedFlag | mysql.ZerofillFlag
	if ft.String() != "decimal(9,2) UNSIGNED ZEROFILL" || ft.InfoSchemaStr() != "decimal(9,2) unsigned" {
		t.Fatal("type flag formatting changed")
	}
	for _, tc := range []struct {
		name                        string
		tp                          byte
		eval                        types.EvalType
		numeric, hybrid, hasCharset bool
	}{
		{"integer", mysql.TypeLonglong, types.ETInt, true, false, false}, {"real", mysql.TypeDouble, types.ETReal, true, false, false}, {"decimal", mysql.TypeNewDecimal, types.ETDecimal, true, false, false}, {"date", mysql.TypeDate, types.ETDatetime, false, false, false}, {"timestamp", mysql.TypeTimestamp, types.ETTimestamp, false, false, false}, {"duration", mysql.TypeDuration, types.ETDuration, false, false, false}, {"json", mysql.TypeJSON, types.ETJson, false, false, false}, {"enum", mysql.TypeEnum, types.ETString, false, true, true}, {"varchar", mysql.TypeVarchar, types.ETString, false, false, true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			ft := types.NewFieldType(tc.tp)
			if ft.EvalType() != tc.eval || types.IsTypeNumeric(tc.tp) != tc.numeric || ft.Hybrid() != tc.hybrid || types.HasCharset(ft) != tc.hasCharset {
				t.Fatalf("classification = %#v", ft)
			}
		})
	}
	if types.TypeToStr(mysql.TypeBlob, "binary") != "blob" || types.TypeToStr(mysql.TypeVarchar, "binary") != "varbinary" {
		t.Fatal("binary type names changed")
	}
	intFT, realFT := types.NewFieldType(mysql.TypeLonglong), types.NewFieldType(mysql.TypeDouble)
	if types.AggFieldType([]*types.FieldType{intFT, realFT}).Tp != mysql.TypeDouble {
		t.Fatal("merged real type lost")
	}
	unsigned := intFT.Clone()
	unsigned.Flag = mysql.UnsignedFlag
	flag := uint(mysql.NotNullFlag | mysql.UnsignedFlag)
	if types.AggregateEvalType([]*types.FieldType{intFT, unsigned}, &flag) != types.ETDecimal || flag&mysql.UnsignedFlag != 0 || flag&mysql.BinaryFlag == 0 || flag&mysql.NotNullFlag == 0 {
		t.Fatal("mixed-sign aggregation flags changed")
	}
	if types.ETInt.IsStringKind() || !types.ETDatetime.IsStringKind() || !types.ETJson.IsStringKind() {
		t.Fatal("evaluation string categories changed")
	}
}
