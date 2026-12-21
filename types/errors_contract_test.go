package types_test

import (
	"errors"
	"io"
	"math"
	"testing"

	parsererrors "github.com/mia0x75/myparser/errors"
	"github.com/mia0x75/myparser/mysql"
	"github.com/mia0x75/myparser/types"
)

func TestTypesErrors(t *testing.T) {
	for _, tc := range []struct {
		name  string
		root  *mysql.Error
		args  []any
		code  uint16
		state string
	}{
		{"overflow", types.ErrOverflow, []any{"BIGINT", "(1, 2)"}, 1690, "22003"},
		{"truncated", types.ErrTruncated, nil, 1265, "01000"},
		{"wrong_value", types.ErrTruncatedWrongVal, []any{"time", "MOCK_VALUE"}, 1292, "22007"},
		{"division", types.ErrDivByZero, nil, 1365, "22012"},
		{"too_long", types.ErrDataTooLong, nil, 1406, "22001"},
		{"default", types.ErrInvalidDefault, []any{"MOCK_COLUMN"}, 1067, "42000"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			err := tc.root.GenWithStackByArgs(tc.args...)
			if !tc.root.Equal(err) {
				t.Fatalf("error identity = %v", err)
			}
			e, ok := parsererrors.Cause(err).(*mysql.Error)
			if !ok {
				t.Fatalf("error cause = %T", parsererrors.Cause(err))
			}
			sql := e.ToSQLError()
			if sql.Code != tc.code || sql.State != tc.state || sql.Message == "" {
				t.Fatalf("SQL error = %#v", sql)
			}
		})
	}
	_, err := types.AddInt64(math.MaxInt64, 1)
	if !types.ErrOverflow.Equal(err) {
		t.Fatalf("generated arithmetic error = %v", err)
	}
	e, ok := parsererrors.Cause(err).(*mysql.Error)
	if !ok || e.ToSQLError().Code != 1690 {
		t.Fatalf("generated SQL error = %v", err)
	}
	other := errors.New("MOCK_ERROR")
	if types.EOFAsNil(io.EOF) != nil || parsererrors.Cause(types.EOFAsNil(other)) != other || types.EOFAsNil(nil) != nil {
		t.Fatal("EOF normalization changed")
	}
}
