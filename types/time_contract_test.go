package types_test

import (
	"math"
	"testing"
	"time"

	"github.com/mia0x75/myparser/mysql"
	"github.com/mia0x75/myparser/types"
)

func TestTypesTime(t *testing.T) {
	civil := types.FromDate(2024, 2, 29, 12, 34, 56, 123456)
	v := types.Time{Time: civil, Type: mysql.TypeDatetime, Fsp: 6}
	if v.String() != "2024-02-29 12:34:56.123456" || v.ToNumber().String() != "20240229123456.123456" {
		t.Fatalf("time = %s / %s", v.String(), v.ToNumber())
	}
	if civil.Year() != 2024 || civil.Month() != 2 || civil.Day() != 29 || civil.Hour() != 12 || civil.Minute() != 34 || civil.Second() != 56 || civil.Microsecond() != 123456 || civil.YearDay() != 60 || !civil.IsLeapYear() {
		t.Fatal("civil fields changed")
	}
	h, m, s := v.Clock()
	if h != 12 || m != 34 || s != 56 {
		t.Fatal("Clock changed")
	}
	got, err := civil.GoTime(time.UTC)
	if err != nil || !got.Equal(time.Date(2024, 2, 29, 12, 34, 56, 123456000, time.UTC)) {
		t.Fatalf("GoTime = %v, %v", got, err)
	}
	if err := v.ConvertTimeZone(time.UTC, time.FixedZone("MOCK_ZONE", 2*3600)); err != nil || v.String() != "2024-02-29 14:34:56.123456" {
		t.Fatalf("zone = %s, %v", v.String(), err)
	}
	date := types.Time{Time: civil, Type: mysql.TypeDate}
	if date.String() != "2024-02-29" || date.ToNumber().String() != "20240229" {
		t.Fatal("DATE included clock fields")
	}
	formatted, err := date.DateFormat("%Y/%m/%d %j")
	if err != nil || formatted != "2024/02/29 060" {
		t.Fatalf("DateFormat = %q, %v", formatted, err)
	}
	nano := types.FromGoTime(time.Date(2024, 2, 29, 12, 34, 56, 123456600, time.UTC))
	if nano.Microsecond() != 123457 {
		t.Fatal("microsecond rounding changed")
	}
	carry := types.FromGoTime(time.Date(2024, 2, 29, 12, 34, 56, 999999600, time.UTC))
	if carry.Second() != 56 || carry.Microsecond() != 1000000 {
		t.Fatal("MySQL unnormalized microsecond carry changed")
	}
	if types.DateDiff(civil, types.FromDate(2024, 2, 28, 0, 0, 0, 0)) != 1 || types.GetLastDay(2024, 2) != 29 || types.GetLastDay(1900, 2) != 28 {
		t.Fatal("calendar helpers changed")
	}
	start := types.Time{Time: types.FromDate(2024, 2, 28, 0, 0, 0, 0), Type: mysql.TypeDatetime}
	end := types.Time{Time: types.FromDate(2024, 3, 1, 0, 0, 0, 0), Type: mysql.TypeDatetime}
	if types.TimestampDiff("DAY", start, end) != 2 || start.Compare(end) >= 0 {
		t.Fatal("timestamp interval changed")
	}
	added := types.AddDate(0, 1, 0, time.Date(2024, 1, 31, 0, 0, 0, 0, time.UTC))
	if added.Format("2006-01-02") != "2024-02-29" {
		t.Fatalf("month end = %v", added)
	}
	for _, tc := range []struct {
		name, input string
		want        int16
	}{{"low", "69", 2069}, {"high", "70", 1970}, {"full", "2024", 2024}} {
		t.Run(tc.name, func(t *testing.T) {
			got, err := types.ParseYear(tc.input)
			if err != nil || got != tc.want {
				t.Fatalf("year = %d, %v", got, err)
			}
		})
	}
	packed, err := date.ToPackedUint()
	if err != nil {
		t.Fatal(err)
	}
	var restored types.Time
	restored.Type = mysql.TypeDate
	if err := restored.FromPackedUint(packed); err != nil || restored.String() != "2024-02-29" {
		t.Fatalf("packed = %s, %v", restored.String(), err)
	}
}

func TestTypesDuration(t *testing.T) {
	d := types.Duration{Duration: -(25*time.Hour + 2*time.Minute + 3*time.Second + 123456*time.Microsecond), Fsp: 6}
	if d.String() != "-25:02:03.123456" || d.ToNumber().String() != "-250203.123456" || d.Hour() != 25 || d.Minute() != 2 || d.Second() != 3 || d.MicroSecond() != 123456 {
		t.Fatalf("duration = %s / %s", d.String(), d.ToNumber())
	}
	a, b := types.Duration{Duration: time.Hour, Fsp: 2}, types.Duration{Duration: 30 * time.Minute, Fsp: 6}
	sum, err := a.Add(b)
	if err != nil || sum.Duration != 90*time.Minute || sum.Fsp != 6 {
		t.Fatalf("Add = %#v, %v", sum, err)
	}
	diff, err := a.Sub(b)
	if err != nil || diff.Duration != 30*time.Minute || diff.Fsp != 6 || diff.Compare(sum) >= 0 {
		t.Fatalf("Sub = %#v, %v", diff, err)
	}
	if _, err := (types.Duration{Duration: time.Duration(math.MaxInt64)}).Add(types.Duration{Duration: 1}); !types.ErrOverflow.Equal(err) {
		t.Fatalf("duration overflow = %v", err)
	}
	clamped, err := types.TruncateOverflowMySQLTime(types.MaxTime + time.Second)
	if clamped != types.MaxTime || !types.ErrTruncatedWrongVal.Equal(err) {
		t.Fatalf("duration clamp = %v, %v", clamped, err)
	}
}

func TestTypesFraction(t *testing.T) {
	for _, tc := range []struct {
		name, input string
		fsp, want   int
		carry, bad  bool
	}{{"round", "1236", 3, 124000, false, false}, {"carry", "999", 2, 0, true, false}, {"pad", "12", 6, 120000, false, false}, {"zero", "", 2, 0, false, false}, {"bad", "x", 2, 0, false, true}, {"invalid_fsp", "1", 7, 0, false, true}} {
		t.Run(tc.name, func(t *testing.T) {
			got, carry, err := types.ParseFrac(tc.input, tc.fsp)
			if got != tc.want || carry != tc.carry || (err != nil) != tc.bad {
				t.Fatalf("fraction = %d, %t, %v", got, carry, err)
			}
		})
	}
	if got, err := types.CheckFsp(-1); err != nil || got != 0 {
		t.Fatalf("unspecified fsp = %d, %v", got, err)
	}
	if _, err := types.CheckFsp(-2); err == nil {
		t.Fatal("negative fsp accepted")
	}
}
