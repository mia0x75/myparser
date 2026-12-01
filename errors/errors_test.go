package errors

import (
	stderrors "errors"
	"fmt"
	"path/filepath"
	"reflect"
	"runtime"
	"strconv"
	"strings"
	"testing"

	"github.com/mia0x75/parserkit/diagnostic"
	"github.com/mia0x75/parserkit/loc"
)

func TestOrdinaryErrors(t *testing.T) {
	root := New("root")
	for _, tc := range []struct {
		name string
		err  error
		want string
	}{
		{"new", root, "root"},
		{"formatted", Errorf("item %d: %s %%", 3, "value"), "item 3: value %"},
		{"annotated", Annotate(root, "step"), "step: root"},
		{"formatted_annotation", Annotatef(root, "step %d", 2), "step 2: root"},
		{"empty_annotation", Annotate(root, ""), ": root"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			if tc.err.Error() != tc.want || fmt.Sprintf("%s", tc.err) != tc.want ||
				fmt.Sprintf("%v", tc.err) != tc.want || fmt.Sprintf("%q", tc.err) != strconv.Quote(tc.want) {
				t.Fatalf("error text or formatting changed for %q", tc.want)
			}
		})
	}
	plain := Errorf("plain %d", 1)
	if Cause(plain) != plain || Cause(root) != root || Cause(nil) != nil {
		t.Fatal("ordinary root identity changed")
	}
	wrapped := Annotatef(Annotate(root, "inner"), "outer %d", 2)
	if Cause(wrapped) != root || !stderrors.Is(wrapped, root) {
		t.Fatal("annotation lost the root error")
	}
	if Annotate(nil, "step") != nil || Annotatef(nil, "step %d", 1) != nil ||
		Trace(nil) != nil || AddStack(nil) != nil || ErrorStack(nil) != "" {
		t.Fatal("nil input policy changed")
	}
}

func TestStackCallerAttribution(t *testing.T) {
	for _, tc := range []struct {
		name string
		head string
		make func() (string, int, error)
	}{
		{"new", "message", func() (string, int, error) {
			_, file, line, _ := runtime.Caller(0)
			return file, line + 1, New("message")
		}},
		{"errorf", "message 1", func() (string, int, error) {
			_, file, line, _ := runtime.Caller(0)
			return file, line + 1, Errorf("message %d", 1)
		}},
		{"errorf_wrapped", "wrapped", func() (string, int, error) {
			_, file, line, _ := runtime.Caller(0)
			return file, line + 1, Errorf("%w", stderrors.New("wrapped"))
		}},
		{"add_stack", "message", func() (string, int, error) {
			_, file, line, _ := runtime.Caller(0)
			return file, line + 1, AddStack(stderrors.New("message"))
		}},
		{"annotate", "message\nstep", func() (string, int, error) {
			_, file, line, _ := runtime.Caller(0)
			return file, line + 1, Annotate(stderrors.New("message"), "step")
		}},
		{"annotatef", "message\nstep 1", func() (string, int, error) {
			_, file, line, _ := runtime.Caller(0)
			return file, line + 1, Annotatef(stderrors.New("message"), "step %d", 1)
		}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			file, line, err := tc.make()
			fn := runtime.FuncForPC(reflect.ValueOf(tc.make).Pointer()).Name()
			prefix := tc.head + "\n" + fn + "\n\t" + file + ":" + strconv.Itoa(line)
			if got := ErrorStack(err); !strings.HasPrefix(got, prefix) {
				t.Fatalf("stack = %q, want prefix %q", got, prefix)
			}
		})
	}
	traced := Trace(stderrors.New("traced"))
	tracePrefix := "traced\n" + runtime.FuncForPC(reflect.ValueOf(Trace).Pointer()).Name() + "\n\t"
	if !strings.HasPrefix(ErrorStack(traced), tracePrefix) {
		t.Fatal("Trace's existing first frame changed")
	}
}

func TestStackReuse(t *testing.T) {
	root := New("root")
	if Trace(root) != root || AddStack(root) != root {
		t.Fatal("existing stack was replaced")
	}
	for _, tc := range []struct {
		name string
		err  error
	}{
		{"annotate", Annotate(root, "step")},
		{"annotatef", Annotatef(root, "step")},
	} {
		t.Run(tc.name, func(t *testing.T) {
			if Trace(tc.err) != tc.err || AddStack(tc.err) != tc.err {
				t.Fatal("annotation recaptured an existing stack")
			}
			if got, want := ErrorStack(tc.err), ErrorStack(root)+"\nstep"; got != want {
				t.Fatalf("stack = %q, want %q", got, want)
			}
		})
	}
}

func TestFrameAndStackTraceFormatting(t *testing.T) {
	var pcs [1]uintptr
	if runtime.Callers(1, pcs[:]) != 1 {
		t.Fatal("no caller frame")
	}
	fn := runtime.FuncForPC(pcs[0] - 1)
	file, line := fn.FileLine(pcs[0] - 1)
	frame := Frame(pcs[0])
	base := filepath.Base(file)
	position := base + ":" + strconv.Itoa(line)
	full := fn.Name() + "\n\t" + file + ":" + strconv.Itoa(line)
	for _, tc := range []struct {
		name   string
		format string
		value  any
		want   string
	}{
		{"file", "%s", frame, base},
		{"line", "%d", frame, strconv.Itoa(line)},
		{"function", "%n", frame, "TestFrameAndStackTraceFormatting"},
		{"position", "%v", frame, position},
		{"full_file", "%+s", frame, fn.Name() + "\n\t" + file},
		{"full_frame", "%+v", frame, full},
		{"stack_files", "%s", StackTrace{frame, frame}, "[" + base + " " + base + "]"},
		{"stack_positions", "%v", StackTrace{frame}, "[" + position + "]"},
		{"stack_full", "%+v", StackTrace{frame, frame}, "\n" + full + "\n" + full},
		{"stack_empty", "%v", StackTrace{}, "[]"},
		{"stack_nil", "%s", StackTrace(nil), "[]"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			if got := fmt.Sprintf(tc.format, tc.value); got != tc.want {
				t.Fatalf("format = %q, want %q", got, tc.want)
			}
		})
	}
}

type legacyError struct{ cause error }

func (e *legacyError) Error() string { return "legacy" }
func (e *legacyError) Cause() error  { return e.cause }

type dualProtocolError struct{ standard, legacy error }

func (e *dualProtocolError) Error() string { return "dual" }
func (e *dualProtocolError) Unwrap() error { return e.standard }
func (e *dualProtocolError) Cause() error  { return e.legacy }

func TestCauseProtocols(t *testing.T) {
	root := stderrors.New("root")
	other := stderrors.New("other")
	joined := stderrors.Join(root, other)
	nilStandard := &dualProtocolError{legacy: other}
	nilLegacy := &legacyError{}
	for _, tc := range []struct {
		name string
		err  error
		want error
	}{
		{"nil", nil, nil},
		{"root", root, root},
		{"standard", fmt.Errorf("standard: %w", root), root},
		{"legacy", &legacyError{root}, root},
		{"mixed", &legacyError{fmt.Errorf("standard: %w", &legacyError{root})}, root},
		{"standard_precedence", &dualProtocolError{root, other}, root},
		{"nil_standard_precedence", nilStandard, nilStandard},
		{"nil_legacy", nilLegacy, nilLegacy},
		{"joined", joined, joined},
		{"wrapped_joined", Annotate(fmt.Errorf("standard: %w", joined), "step"), joined},
	} {
		t.Run(tc.name, func(t *testing.T) {
			if got := Cause(tc.err); got != tc.want {
				t.Fatalf("Cause() = %v (%T), want %v (%T)", got, got, tc.want, tc.want)
			}
		})
	}
}

type typedError struct{ message string }

func (e *typedError) Error() string { return e.message }

func TestErrorfWraps(t *testing.T) {
	root := &typedError{"typed root"}
	other := stderrors.New("other")
	t.Run("single", func(t *testing.T) {
		err := Errorf("step %d: %w", 2, root)
		var found *typedError
		if err.Error() != "step 2: typed root" || !stderrors.Is(err, root) ||
			!stderrors.As(err, &found) || found != root || Cause(err) != root {
			t.Fatalf("Errorf lost single wrapped error: %v", err)
		}
	})
	t.Run("multiple", func(t *testing.T) {
		err := Errorf("both: %w / %w", root, other)
		var found *typedError
		if err.Error() != "both: typed root / other" || !stderrors.Is(err, root) ||
			!stderrors.Is(err, other) || !stderrors.As(err, &found) || found != root {
			t.Fatalf("Errorf lost joined errors: %v", err)
		}
		branch := Cause(err)
		if branch == root || branch == other || !stderrors.Is(branch, root) || !stderrors.Is(branch, other) {
			t.Fatal("Cause selected a branch of a multi-error")
		}
	})
}

type countingStringer struct{ calls int }

func (s *countingStringer) String() string {
	s.calls++
	return "formatted"
}

func TestNilAnnotationSkipsFormatting(t *testing.T) {
	value := &countingStringer{}
	if Annotatef(nil, "%s", value) != nil || value.calls != 0 {
		t.Fatalf("nil annotation called formatter %d times", value.calls)
	}
	root := stderrors.New("root")
	if got := Annotatef(root, "%s", value); got.Error() != "formatted: root" || value.calls != 1 {
		t.Fatalf("non-nil annotation = %v, formatter calls = %d", got, value.calls)
	}
}

func TestStackThroughStandardWrap(t *testing.T) {
	root := New("root")
	legacy := &legacyError{root}
	if Trace(legacy) != legacy || AddStack(legacy) != legacy {
		t.Error("legacy stack reuse changed")
	}
	wrapped := fmt.Errorf("standard: %w", root)
	if Trace(wrapped) != wrapped || AddStack(wrapped) != wrapped {
		t.Error("standard wrapper caused a duplicate stack capture")
	}
	for _, tc := range []struct {
		name string
		err  error
	}{
		{"annotate", Annotate(wrapped, "step")},
		{"annotatef", Annotatef(wrapped, "step")},
	} {
		t.Run(tc.name, func(t *testing.T) {
			if got := ErrorStack(tc.err); got != "standard: root\nstep" {
				t.Fatalf("annotation captured another stack: %q", got)
			}
			if Cause(tc.err) != root || !stderrors.Is(tc.err, root) {
				t.Fatal("annotation lost its root")
			}
		})
	}
}

func TestDiagnosticContract(t *testing.T) {
	root := &typedError{"scanner failure"}
	for _, tc := range []struct {
		name, code, message string
		span                loc.Span
		cause               error
	}{
		{"known", "42000", "syntax\nerror", loc.Span{Start: 3, End: 7}, root},
		{"unknown", "1292", "unchanged", loc.InvalidSpan(), root},
		{"empty", "", "", loc.Span{}, nil},
	} {
		t.Run(tc.name, func(t *testing.T) {
			d := Diagnostic(tc.code, tc.message, tc.span, tc.cause)
			if d.Severity != diagnostic.SeverityError || d.Code != tc.code || d.Message != tc.message ||
				d.Span != tc.span || d.Cause != tc.cause || d.Error() != tc.message {
				t.Fatalf("diagnostic metadata or message changed: %#v", d)
			}
			wrapped := Annotate(d, "step")
			for _, candidate := range []error{d, wrapped, fmt.Errorf("context: %w", wrapped),
				stderrors.Join(stderrors.New("other"), wrapped)} {
				found, ok := AsDiagnostic(candidate)
				if !ok || found != d {
					t.Fatalf("diagnostic pointer lost in %T", candidate)
				}
				if tc.cause != nil && !stderrors.Is(candidate, tc.cause) {
					t.Fatal("diagnostic cause lost")
				}
			}
		})
	}
	for _, candidate := range []error{nil, New("plain")} {
		if found, ok := AsDiagnostic(candidate); found != nil || ok {
			t.Fatalf("AsDiagnostic(%v) = %v, %v", candidate, found, ok)
		}
	}
	var typedNil *diagnostic.Diagnostic
	if found, ok := AsDiagnostic(typedNil); found != nil || !ok {
		t.Fatalf("typed-nil match = %v, %v", found, ok)
	}
}
