package auth

import (
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"reflect"
	"strings"
	"testing"

	"github.com/mia0x75/myparser/format"
)

func TestEncodePassword(t *testing.T) {
	pwd := "123"
	if got, want := EncodePassword(pwd), "*23AE809DDACAF96AF0FD78ED04B6A265E05AA257"; got != want {
		t.Fatalf("got %#v, want %#v", got, want)
	}
}

func TestDecodePassword(t *testing.T) {
	want := Sha1Hash(Sha1Hash([]byte("123")))
	for _, tt := range []struct {
		name string
		pwd  string
	}{
		{name: "prefixed", pwd: EncodePassword("123")},
		{name: "without prefix", pwd: EncodePassword("123")[1:]},
	} {
		t.Run(tt.name, func(t *testing.T) {
			got, err := DecodePassword(tt.pwd)
			if err != nil {
				t.Fatal(err)
			}
			if !reflect.DeepEqual(got, want) {
				t.Fatalf("got %#v, want %#v", got, want)
			}
		})
	}
}

func TestDecodePasswordRejectsMalformedInput(t *testing.T) {
	for _, tt := range []struct {
		name string
		pwd  string
	}{
		{name: "empty", pwd: ""},
		{name: "wrong length", pwd: "*00"},
		{name: "invalid hex", pwd: "*23AE809DDACAF96AF0FD78ED04B6A265E05AA25Z"},
	} {
		t.Run(tt.name, func(t *testing.T) {
			if _, err := DecodePassword(tt.pwd); err == nil {
				t.Fatal("expected malformed password to be rejected")
			}
		})
	}
}

func TestCheckScramble(t *testing.T) {
	pwd := "abc"
	salt := []byte{85, 92, 45, 22, 58, 79, 107, 6, 122, 125, 58, 80, 12, 90, 103, 32, 90, 10, 74, 82}
	auth := []byte{24, 180, 183, 225, 166, 6, 81, 102, 70, 248, 199, 143, 91, 204, 169, 9, 161, 171, 203, 33}
	encodepwd := EncodePassword(pwd)
	hpwd, err := DecodePassword(encodepwd)
	if err != nil {
		t.Fatal(err)
	}

	res := CheckScrambledPassword(salt, hpwd, auth)
	if !res {
		t.Fatal("CheckScrambledPassword returned false")
	}
}

func TestCheckScrambledPasswordRejectsShortInput(t *testing.T) {
	if CheckScrambledPassword(nil, nil, nil) {
		t.Fatal("short scramble input must be rejected")
	}
}

func TestUserIdentityString(t *testing.T) {
	testCases := []struct {
		identity UserIdentity
		want     string
	}{
		{UserIdentity{Username: "root", Hostname: "localhost"}, "`root`@`localhost`"},
		{UserIdentity{Username: "u@v", Hostname: "h@i"}, "`u@v`@`h@i`"},
		{},
	}
	for _, tc := range testCases {
		var u *UserIdentity
		if tc.identity.Username != "" {
			u = &tc.identity
		}
		if u == nil {
			if got := u.String(); got != "" {
				t.Fatalf("nil identity: got %#v, want empty string", got)
			}
			continue
		}
		if got := u.String(); got != tc.want {
			t.Fatalf("got %#v, want %#v", got, tc.want)
		}
	}
}

func TestIdentityRestore(t *testing.T) {
	testCases := []struct {
		name string
		run  func(sb *strings.Builder) error
		want string
	}{
		{
			name: "UserIdentity current user",
			run: func(sb *strings.Builder) error {
				return (&UserIdentity{CurrentUser: true}).Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, sb))
			},
			want: "CURRENT_USER",
		},
		{
			name: "UserIdentity with hostname",
			run: func(sb *strings.Builder) error {
				return (&UserIdentity{Username: "u", Hostname: "h"}).Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, sb))
			},
			want: "`u`@`h`",
		},
		{
			name: "UserIdentity without hostname",
			run: func(sb *strings.Builder) error {
				return (&UserIdentity{Username: "u"}).Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, sb))
			},
			want: "`u`",
		},
		{
			name: "RoleIdentity with hostname",
			run: func(sb *strings.Builder) error {
				return (&RoleIdentity{Username: "r", Hostname: "h"}).Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, sb))
			},
			want: "`r`@`h`",
		},
		{
			name: "RoleIdentity without hostname",
			run: func(sb *strings.Builder) error {
				return (&RoleIdentity{Username: "r"}).Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, sb))
			},
			want: "`r`",
		},
	}
	for _, tc := range testCases {
		var sb strings.Builder
		if err := tc.run(&sb); err != nil {
			t.Fatalf("%s: %v", tc.name, err)
		}
		if got := sb.String(); got != tc.want {
			t.Fatalf("%s: got %#v, want %#v", tc.name, got, tc.want)
		}
	}
}

// failingWriter rejects every write to exercise the restore error path.
// A short write reports no bytes and no error, which the restore writer
// must turn into io.ErrShortWrite.
type failingWriter struct {
	err   error
	short bool
	calls int
}

func (w *failingWriter) Write(p []byte) (int, error) {
	w.calls++
	if w.short {
		return 0, nil
	}
	return 0, w.err
}

func TestIdentityRestoreError(t *testing.T) {
	writeErr := errors.New("write failed")
	testCases := []struct {
		name    string
		restore func(ctx *format.RestoreCtx) error
		short   bool
		wantErr error
	}{
		{
			name: "UserIdentity current user",
			restore: func(ctx *format.RestoreCtx) error {
				return (&UserIdentity{CurrentUser: true}).Restore(ctx)
			},
			wantErr: writeErr,
		},
		{
			name: "UserIdentity current user short write",
			restore: func(ctx *format.RestoreCtx) error {
				return (&UserIdentity{CurrentUser: true}).Restore(ctx)
			},
			short:   true,
			wantErr: io.ErrShortWrite,
		},
		{
			name: "UserIdentity user",
			restore: func(ctx *format.RestoreCtx) error {
				return (&UserIdentity{Username: "u"}).Restore(ctx)
			},
			wantErr: writeErr,
		},
		{
			name: "UserIdentity user short write",
			restore: func(ctx *format.RestoreCtx) error {
				return (&UserIdentity{Username: "u"}).Restore(ctx)
			},
			short:   true,
			wantErr: io.ErrShortWrite,
		},
		{
			name: "RoleIdentity with hostname",
			restore: func(ctx *format.RestoreCtx) error {
				return (&RoleIdentity{Username: "r", Hostname: "h"}).Restore(ctx)
			},
			wantErr: writeErr,
		},
		{
			name: "RoleIdentity with hostname short write",
			restore: func(ctx *format.RestoreCtx) error {
				return (&RoleIdentity{Username: "r", Hostname: "h"}).Restore(ctx)
			},
			short:   true,
			wantErr: io.ErrShortWrite,
		},
	}
	for _, tc := range testCases {
		t.Run(tc.name, func(t *testing.T) {
			w := &failingWriter{err: writeErr, short: tc.short}
			ctx := format.NewRestoreCtx(format.DefaultRestoreFlags, w)
			err := tc.restore(ctx)
			if !errors.Is(err, tc.wantErr) {
				t.Fatalf("got error %v, want %v", err, tc.wantErr)
			}
			if err != ctx.Err() {
				t.Fatalf("got error %v, want ctx error %v", err, ctx.Err())
			}
			if w.calls != 1 {
				t.Fatalf("got %d writer calls, want 1", w.calls)
			}
		})
	}
}

func TestIdentityDiagnosticContract(t *testing.T) {
	for _, tc := range []struct {
		name string
		user *UserIdentity
		want string
	}{
		{"nil", nil, ""},
		{"empty", &UserIdentity{}, "``@``"},
		{"missing_host", &UserIdentity{Username: "u"}, "`u`@``"},
		{"missing_user", &UserIdentity{Hostname: "h"}, "``@`h`"},
		{"current", &UserIdentity{Username: "u", Hostname: "h", CurrentUser: true}, "`u`@`h`"},
		{"matched_metadata", &UserIdentity{Username: "u", Hostname: "h", AuthUsername: "other", AuthHostname: "%"}, "`u`@`h`"},
		{"special", &UserIdentity{Username: "u`@\\", Hostname: "h\n\t"}, "`u`@\\`@`h\n\t`"},
		{"unicode", &UserIdentity{Username: "用户", Hostname: "主机"}, "`用户`@`主机`"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			if got := tc.user.String(); got != tc.want {
				t.Fatalf("identity text = %q, want %q", got, tc.want)
			}
			if got := fmt.Sprintf("identity=%s", tc.user); got != "identity="+tc.want {
				t.Fatalf("formatted identity = %q, want identity=%s", got, tc.want)
			}
		})
	}
}

func TestIdentityRestoreContract(t *testing.T) {
	for _, tc := range []struct {
		name     string
		user     UserIdentity
		flags    format.RestoreFlags
		wantUser string
		wantRole string
	}{
		{"default", UserIdentity{Username: "u", Hostname: "h"}, format.DefaultRestoreFlags, "`u`@`h`", "`u`@`h`"},
		{"empty", UserIdentity{}, format.DefaultRestoreFlags, "``", "``"},
		{"missing_host", UserIdentity{Username: "u"}, format.DefaultRestoreFlags, "`u`", "`u`"},
		{"missing_user", UserIdentity{Hostname: "h"}, format.DefaultRestoreFlags, "``@`h`", "``@`h`"},
		{"special", UserIdentity{Username: "u`@\\", Hostname: "h\n\t"}, format.DefaultRestoreFlags, "`u``@\\`@`h\n\t`", "`u``@\\`@`h\n\t`"},
		{"current", UserIdentity{Username: "u", Hostname: "h", CurrentUser: true}, format.DefaultRestoreFlags, "CURRENT_USER", "`u`@`h`"},
		{"metadata", UserIdentity{Username: "u", Hostname: "h", AuthUsername: "other", AuthHostname: "%"}, 0, "u@h", "u@h"},
		{"case_flags", UserIdentity{Username: `u"x`, Hostname: "h"}, format.RestoreNameDoubleQuotes | format.RestoreNameUppercase, `"U""X"@"H"`, `"U""X"@"H"`},
		{"keyword_flags", UserIdentity{CurrentUser: true}, format.RestoreKeyWordLowercase, "current_user", ""},
	} {
		t.Run(tc.name, func(t *testing.T) {
			var userSQL, roleSQL strings.Builder
			if err := tc.user.Restore(format.NewRestoreCtx(tc.flags, &userSQL)); err != nil {
				t.Fatal(err)
			}
			role := &RoleIdentity{Username: tc.user.Username, Hostname: tc.user.Hostname}
			if err := role.Restore(format.NewRestoreCtx(tc.flags, &roleSQL)); err != nil {
				t.Fatal(err)
			}
			if userSQL.String() != tc.wantUser || roleSQL.String() != tc.wantRole {
				t.Fatalf("restored user/role = %q/%q, want %q/%q", userSQL.String(), roleSQL.String(), tc.wantUser, tc.wantRole)
			}
		})
	}
}

type identityWriter struct {
	err    error
	failAt int
	calls  int
}

func (w *identityWriter) Write(p []byte) (int, error) {
	w.calls++
	if w.calls == w.failAt {
		return 0, w.err
	}
	return len(p), nil
}

func TestIdentityRestoreWriterContract(t *testing.T) {
	for _, tc := range []struct {
		name    string
		restore func(*format.RestoreCtx) error
		failAt  int
	}{
		{"user", (&UserIdentity{Username: "u", Hostname: "h"}).Restore, 5},
		{"role", (&RoleIdentity{Username: "r", Hostname: "h"}).Restore, 5},
		{"current", (&UserIdentity{CurrentUser: true}).Restore, 1},
	} {
		for _, mode := range []string{"error", "short", "sticky"} {
			t.Run(tc.name+"/"+mode, func(t *testing.T) {
				writeErr := errors.New("MOCK_WRITE_ERROR")
				w := &identityWriter{err: writeErr, failAt: tc.failAt}
				want := writeErr
				if mode == "short" {
					w.err, want = nil, io.ErrShortWrite
				}
				ctx := format.NewRestoreCtx(format.DefaultRestoreFlags, w)
				if mode == "sticky" {
					w.failAt = 1
					ctx.WritePlain("prefix")
				}
				err := tc.restore(ctx)
				if !errors.Is(err, want) || err != ctx.Err() || w.calls != w.failAt {
					t.Fatalf("restore error/calls = %v/%d, want %v/%d", err, w.calls, want, w.failAt)
				}
			})
		}
	}
}

func TestIdentityJSONContract(t *testing.T) {
	for _, tc := range []struct {
		name string
		user *UserIdentity
		want string
	}{
		{"nil", nil, "null"},
		{"empty", &UserIdentity{}, `{"Username":"","Hostname":"","CurrentUser":false,"AuthUsername":"","AuthHostname":""}`},
		{"metadata", &UserIdentity{Username: "u", Hostname: "h", CurrentUser: true, AuthUsername: "matched", AuthHostname: "%"}, `{"Username":"u","Hostname":"h","CurrentUser":true,"AuthUsername":"matched","AuthHostname":"%"}`},
	} {
		t.Run(tc.name, func(t *testing.T) {
			data, err := json.Marshal(tc.user)
			if err != nil {
				t.Fatal(err)
			}
			var restored *UserIdentity
			if err := json.Unmarshal(data, &restored); err != nil {
				t.Fatal(err)
			}
			if string(data) != tc.want || !reflect.DeepEqual(restored, tc.user) {
				t.Fatalf("identity JSON = %s, want %s with metadata intact", data, tc.want)
			}
		})
	}
	role := &RoleIdentity{Username: "r", Hostname: "h"}
	data, err := json.Marshal(role)
	if err != nil {
		t.Fatal(err)
	}
	if string(data) != `{"Username":"r","Hostname":"h"}` {
		t.Fatalf("role JSON changed: %s", data)
	}
}

func TestMatchedIdentityContract(t *testing.T) {
	for _, tc := range []struct {
		name string
		user *UserIdentity
		want string
	}{
		{"nil", nil, ""},
		{"empty", &UserIdentity{}, "``@``"},
		{"no_fallback", &UserIdentity{Username: "supplied", Hostname: "input"}, "``@``"},
		{"matched", &UserIdentity{Username: "supplied", Hostname: "input", CurrentUser: true, AuthUsername: "matched", AuthHostname: "%"}, "`matched`@`%`"},
		{"missing_host", &UserIdentity{AuthUsername: "matched"}, "`matched`@``"},
		{"missing_user", &UserIdentity{AuthHostname: "%"}, "``@`%`"},
		{"special", &UserIdentity{AuthUsername: "m`@\\", AuthHostname: "h\n\t"}, "`m`@\\`@`h\n\t`"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			var identity fmt.Stringer = tc.user
			matched, ok := identity.(interface{ AuthIdentityString() string })
			if !ok {
				t.Fatal("matched identity method is missing")
			}
			if got := matched.AuthIdentityString(); got != tc.want {
				t.Fatalf("matched identity = %q, want %q", got, tc.want)
			}
		})
	}
}

func TestRoleIdentityStringerContract(t *testing.T) {
	for _, tc := range []struct {
		name string
		role *RoleIdentity
		want string
	}{
		{"nil", nil, ""},
		{"empty", &RoleIdentity{}, "``@``"},
		{"missing_host", &RoleIdentity{Username: "r"}, "`r`@``"},
		{"missing_user", &RoleIdentity{Hostname: "h"}, "``@`h`"},
		{"ordinary", &RoleIdentity{Username: "r", Hostname: "h"}, "`r`@`h`"},
		{"special", &RoleIdentity{Username: "r`@\\", Hostname: "h\n\t"}, "`r`@\\`@`h\n\t`"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			var restorer interface {
				Restore(*format.RestoreCtx) error
			} = tc.role
			if text, ok := restorer.(fmt.Stringer); !ok {
				t.Error("role does not implement fmt.Stringer")
			} else if got := text.String(); got != tc.want {
				t.Errorf("role text = %q, want %q", got, tc.want)
			}
			if got := fmt.Sprint(tc.role); got != tc.want {
				t.Errorf("formatted role = %q, want %q", got, tc.want)
			}
			if got := fmt.Sprint([]*RoleIdentity{tc.role}); got != "["+tc.want+"]" {
				t.Errorf("formatted role container = %q, want [%s]", got, tc.want)
			}
		})
	}
}
