package format_test

import (
	"errors"
	"io"
	"strings"
	"testing"

	"github.com/mia0x75/myparser/format"
	pkformat "github.com/mia0x75/parserkit/format"
)

var (
	_ func(io.Writer, string) pkformat.Formatter                  = format.IndentFormatter
	_ func(io.Writer) pkformat.Formatter                          = format.FlatFormatter
	_ func(string) string                                         = format.OutputFormat
	_ func(pkformat.RestoreFlags, io.Writer) *pkformat.RestoreCtx = format.NewRestoreCtx
)

func TestFacadeFormatterForwarding(t *testing.T) {
	for _, tc := range []struct {
		name   string
		facade func(io.Writer) pkformat.Formatter
		shared func(io.Writer) pkformat.Formatter
	}{
		{"indent", func(w io.Writer) pkformat.Formatter { return format.IndentFormatter(w, "\t") }, func(w io.Writer) pkformat.Formatter { return pkformat.IndentFormatter(w, "\t") }},
		{"flat", format.FlatFormatter, pkformat.FlatFormatter},
	} {
		t.Run(tc.name, func(t *testing.T) {
			var got, want strings.Builder
			facade, shared := tc.facade(&got), tc.shared(&want)
			for _, fragment := range []struct {
				text string
				args []any
			}{
				{"head%i\n", nil}, {"value=%d\n%utail\n", []any{3}},
			} {
				n, err := facade.Format(fragment.text, fragment.args...)
				wantN, wantErr := shared.Format(fragment.text, fragment.args...)
				if err != nil || wantErr != nil || n != wantN || got.String() != want.String() {
					t.Fatalf("facade=(%q, %d, %v), shared=(%q, %d, %v)", got.String(), n, err, want.String(), wantN, wantErr)
				}
			}
		})
	}
}

func TestFacadeOutputFormatForwarding(t *testing.T) {
	for _, input := range []string{"", "line\n", "%s", "\t\x00", "a\\b'\""} {
		if got, want := format.OutputFormat(input), pkformat.OutputFormat(input); got != want {
			t.Errorf("OutputFormat(%q) = %q, want %q", input, got, want)
		}
	}
}

type facadeErrorWriter struct{ err error }

func (w facadeErrorWriter) Write([]byte) (int, error) { return 0, w.err }

func TestFacadeRestoreWriterErrors(t *testing.T) {
	failure := errors.New("facade writer failed")
	var typedNil *strings.Builder
	for _, tc := range []struct {
		name   string
		writer io.Writer
		want   error
	}{
		{"failed", facadeErrorWriter{failure}, failure},
		{"short", facadeErrorWriter{}, io.ErrShortWrite},
		{"nil", nil, pkformat.ErrNilWriter},
		{"typed nil", typedNil, pkformat.ErrNilWriter},
	} {
		t.Run(tc.name, func(t *testing.T) {
			ctx := format.NewRestoreCtx(format.DefaultRestoreFlags, tc.writer)
			ctx.WriteName("name")
			ctx.WritePlain("ignored after failure")
			if !errors.Is(ctx.Err(), tc.want) {
				t.Fatalf("writer error = %v, want %v", ctx.Err(), tc.want)
			}
		})
	}
}
