package main

import (
	"bytes"
	"io"
	"strings"
	"testing"
	"testing/iotest"

	"github.com/mia0x75/myparser/parser"
)

const cliUsage = "Usage of myparser:\n  -dialect string\n    \ttarget dialect: union, mysql or mariadb (default \"union\")\n  -json\n    \temit a JSON result instead of restored SQL\n  -sql string\n    \tSQL statement to parse\n"

type cliReadProbe struct {
	reader io.Reader
	reads  int
}

func (r *cliReadProbe) Read(p []byte) (int, error) {
	r.reads++
	return r.reader.Read(p)
}

func checkCLI(t *testing.T, args []string, stdin io.Reader, wantCode int, wantOut, wantErr string) {
	t.Helper()
	var stdout, stderr bytes.Buffer
	code := run(args, stdin, &stdout, &stderr)
	if code != wantCode || stdout.String() != wantOut || stderr.String() != wantErr {
		t.Fatalf("run(%q) = exit %d, stdout %q, stderr %q; want exit %d, stdout %q, stderr %q", args, code, stdout.String(), stderr.String(), wantCode, wantOut, wantErr)
	}
}

func TestCLIInputSources(t *testing.T) {
	t.Parallel()
	for _, tc := range []struct {
		name     string
		args     []string
		stdin    string
		want     string
		wantRead bool
	}{
		{"flag", []string{"-sql", " \nSELECT 1;\t"}, "", "SELECT 1\n", false},
		{"positional", []string{"SELECT", "2"}, "", "SELECT 2\n", false},
		{"stdin", nil, " \nSELECT 3;\t", "SELECT 3\n", true},
		{"flag_priority", []string{"-sql", "SELECT 1", "SELECT 2"}, "SELECT 3", "SELECT 1\n", false},
		{"positional_priority", []string{"SELECT 2"}, "SELECT 3", "SELECT 2\n", false},
		{"empty_flag_to_positional", []string{"-sql", "  ", "SELECT 2"}, "SELECT 3", "SELECT 2\n", false},
		{"empty_flag_to_stdin", []string{"-sql", "  "}, "SELECT 3", "SELECT 3\n", true},
		{"empty_positional_to_stdin", []string{"  "}, "SELECT 3", "SELECT 3\n", true},
		{"end_of_flags", []string{"--", "SELECT", "1"}, "SELECT 3", "SELECT 1\n", false},
		{"flag_after_positional_is_sql", []string{"SELECT 1", "-json"}, "", "SELECT 1-`json`\n", false},
	} {
		t.Run(tc.name, func(t *testing.T) {
			t.Parallel()
			input := &cliReadProbe{reader: strings.NewReader(tc.stdin)}
			checkCLI(t, tc.args, input, 0, tc.want, "")
			if (input.reads > 0) != tc.wantRead {
				t.Fatalf("stdin reads = %d, want consumed %t", input.reads, tc.wantRead)
			}
		})
	}
}

func TestCLIUsage(t *testing.T) {
	t.Parallel()
	const noSQL = "provide SQL via -sql, a positional argument, or stdin\n"
	for _, tc := range []struct {
		name  string
		args  []string
		stdin io.Reader
		want  string
	}{
		{"nil_input", nil, nil, noSQL},
		{"blank_input", nil, strings.NewReader(" \t\n"), noSQL},
		{"read_error", nil, iotest.ErrReader(io.ErrUnexpectedEOF), noSQL},
		{"partial_read_error", nil, io.MultiReader(strings.NewReader("SELECT 1"), iotest.ErrReader(io.ErrUnexpectedEOF)), noSQL},
		{"unknown_flag", []string{"-unknown"}, nil, "flag provided but not defined: -unknown\n" + cliUsage},
		{"missing_flag_value", []string{"-sql"}, nil, "flag needs an argument: -sql\n" + cliUsage},
		{"invalid_boolean", []string{"-json=bad"}, nil, "invalid boolean value \"bad\" for -json: parse error\n" + cliUsage},
		{"help", []string{"-h"}, nil, cliUsage},
		{"unsupported_dialect", []string{"-dialect", "MOCK_DIALECT", "-sql", "SELECT 1"}, nil, "unsupported dialect \"MOCK_DIALECT\": expected union, mysql or mariadb\n"},
		{"input_checked_before_dialect", []string{"-dialect", "MOCK_DIALECT"}, nil, noSQL},
	} {
		t.Run(tc.name, func(t *testing.T) {
			t.Parallel()
			checkCLI(t, tc.args, tc.stdin, 2, "", tc.want)
		})
	}
}

func TestCLIResults(t *testing.T) {
	t.Parallel()
	for _, tc := range []struct {
		name, sql, dialect string
		code               int
		stdout, stderr     string
	}{
		{"union_multiple", "SELECT 1; SELECT 2", "union", 0, "SELECT 1\nSELECT 2\n", ""},
		{"strict_multiple", "SELECT 1; SELECT 2", "mysql", 1, "", "error: [parser:1149]You have an error in your SQL syntax; check the manual that corresponds to your MySQL server version for the right syntax to use\n"},
		{"syntax", "SELECT (", "union", 1, "", "error: line 1 column 8 near \"\" \n"},
		{"union_warning", "SELECT /*+ BKA(t1) */ 1", "union", 0, "SELECT 1\n", "warning: line 1 column 21 near \"BKA(t1) */ 1\" \n"},
		{"strict_warning", "SELECT /*+ BKA(t1) */ 1", "mysql", 0, "SELECT 1\n", ""},
		{"mysql_scalar_issue", "SELECT LAST_VALUE(NULL,e)", "mysql", 3, "", "issue: mysql compatibility issue at line 1 column 7 near \"LAST_VALUE\": LAST_VALUE without OVER is a MariaDB-only scalar function\n"},
		{"mariadb_scalar", "SELECT LAST_VALUE(NULL,e)", "mariadb", 0, "SELECT LAST_VALUE(NULL, `e`)\n", ""},
		{"mysql_sequence", "CREATE SEQUENCE s", "mysql", 0, "CREATE SEQUENCE `s`\n", ""},
		{"mariadb_sequence", "CREATE SEQUENCE s", "mariadb", 0, "CREATE SEQUENCE `s`\n", ""},
		{"window_enabled", "SELECT ROW_NUMBER() OVER ()", "union", 0, "SELECT ROW_NUMBER() OVER ()\n", ""},
	} {
		t.Run(tc.name, func(t *testing.T) {
			t.Parallel()
			checkCLI(t, []string{"-dialect", tc.dialect, "-sql", tc.sql}, nil, tc.code, tc.stdout, tc.stderr)
		})
	}
}

func TestCLIJSON(t *testing.T) {
	t.Parallel()
	for _, tc := range []struct {
		name string
		args []string
		code int
		want string
	}{
		{"trimmed_input", []string{"-sql", "  SELECT 1;  "}, 0, `{"sql":"SELECT 1;","dialect":"union","restored":["SELECT 1"]}`},
		{"ordered_statements", []string{"-sql", "SELECT 1; SELECT 2"}, 0, `{"sql":"SELECT 1; SELECT 2","dialect":"union","restored":["SELECT 1","SELECT 2"]}`},
		{"normalized_dialect", []string{"-dialect", " MySQL ", "-sql", "SELECT 1"}, 0, `{"sql":"SELECT 1","dialect":"mysql","restored":["SELECT 1"]}`},
		{"parse_error", []string{"-sql", "SELECT ("}, 1, `{"sql":"SELECT (","dialect":"union","parse_error":"line 1 column 8 near \"\" "}`},
		{"warning", []string{"-sql", "SELECT /*+ BKA(t1) */ 1"}, 0, `{"sql":"SELECT /*+ BKA(t1) */ 1","dialect":"union","restored":["SELECT 1"],"warnings":["line 1 column 21 near \"BKA(t1) */ 1\" "]}`},
		{"issue", []string{"-dialect", "mysql", "-sql", "SELECT LAST_VALUE(NULL,e)"}, 3, `{"sql":"SELECT LAST_VALUE(NULL,e)","dialect":"mysql","issues":["mysql compatibility issue at line 1 column 7 near \"LAST_VALUE\": LAST_VALUE without OVER is a MariaDB-only scalar function"]}`},
		{"ordered_issues", []string{"-dialect", "mysql", "-sql", "SELECT LAST_VALUE(NULL,e), LAST_VALUE(NULL,f)"}, 3, `{"sql":"SELECT LAST_VALUE(NULL,e), LAST_VALUE(NULL,f)","dialect":"mysql","issues":["mysql compatibility issue at line 1 column 7 near \"LAST_VALUE\": LAST_VALUE without OVER is a MariaDB-only scalar function","mysql compatibility issue at line 1 column 27 near \"LAST_VALUE\": LAST_VALUE without OVER is a MariaDB-only scalar function"]}`},
	} {
		t.Run(tc.name, func(t *testing.T) {
			t.Parallel()
			checkCLI(t, append([]string{"-json"}, tc.args...), nil, tc.code, tc.want+"\n", "")
		})
	}
}

func TestCLIDialectNames(t *testing.T) {
	t.Parallel()
	for _, tc := range []struct {
		name, input string
		want        parser.Dialect
		err         string
	}{
		{"default", "", parser.DialectUnion, ""},
		{"blank", " \t", parser.DialectUnion, ""},
		{"union", " UNION ", parser.DialectUnion, ""},
		{"mysql", " MySQL ", parser.DialectMySQL, ""},
		{"mariadb", " MariaDB ", parser.DialectMariaDB, ""},
		{"unsupported", " MOCK_DIALECT ", parser.DialectUnion, "unsupported dialect \" MOCK_DIALECT \": expected union, mysql or mariadb"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			t.Parallel()
			got, err := parseDialect(tc.input)
			message := ""
			if err != nil {
				message = err.Error()
			}
			if got != tc.want || message != tc.err {
				t.Fatalf("parseDialect(%q) = %v, %q; want %v, %q", tc.input, got, message, tc.want, tc.err)
			}
		})
	}
}

func TestCLIWriteResult(t *testing.T) {
	t.Parallel()
	for _, tc := range []struct {
		name           string
		value          result
		json           bool
		stdout, stderr string
	}{
		{"empty_text", result{}, false, "", ""},
		{"empty_json", result{}, true, "{\"sql\":\"\",\"dialect\":\"\"}\n", ""},
		{"empty_slices_omitted", result{Restored: []string{}, Warnings: []string{}, Issues: []string{}}, true, "{\"sql\":\"\",\"dialect\":\"\"}\n", ""},
		{"text_order", result{Restored: []string{"SELECT 1", "SELECT 2"}, Issues: []string{"first", "second"}, Warnings: []string{"warn1", "warn2"}, ParseError: "MOCK_ERROR"}, false, "SELECT 1\nSELECT 2\n", "issue: first\nissue: second\nwarning: warn1\nwarning: warn2\nerror: MOCK_ERROR\n"},
		{"all_json_fields", result{SQL: "MOCK_SQL", Dialect: "mysql", Restored: []string{"SELECT 1", "SELECT 2"}, Warnings: []string{"warn1", "warn2"}, Issues: []string{"first", "second"}, ParseError: "MOCK_ERROR"}, true, `{"sql":"MOCK_SQL","dialect":"mysql","restored":["SELECT 1","SELECT 2"],"warnings":["warn1","warn2"],"issues":["first","second"],"parse_error":"MOCK_ERROR"}` + "\n", ""},
		{"json_escaping", result{SQL: "<>&\n\"é", Dialect: "union"}, true, `{"sql":"\u003c\u003e\u0026\n\"é","dialect":"union"}` + "\n", ""},
	} {
		t.Run(tc.name, func(t *testing.T) {
			t.Parallel()
			var stdout, stderr bytes.Buffer
			writeResult(&stdout, &stderr, tc.value, tc.json)
			if stdout.String() != tc.stdout || stderr.String() != tc.stderr {
				t.Fatalf("writeResult = stdout %q, stderr %q; want %q, %q", stdout.String(), stderr.String(), tc.stdout, tc.stderr)
			}
		})
	}
}
