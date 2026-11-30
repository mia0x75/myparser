package main

import (
	"bytes"
	"encoding/json"
	"fmt"
	"go/ast"
	"go/format"
	"go/parser"
	"go/token"
	"os"
	"os/exec"
	"path/filepath"
	"sort"
	"strings"
)

type Repo struct {
	Name         string     `json:"name"`
	Root         string     `json:"root"`
	StatusBefore string     `json:"status_before"`
	StatusAfter  string     `json:"status_after"`
	TrackedCount int        `json:"tracked_go_file_count"`
	ParserFiles  []File     `json:"parser_files"`
	TestsFiles   []TestFile `json:"tests_files"`
	Errors       []string   `json:"errors"`
}
type File struct {
	Path      string     `json:"path"`
	Package   string     `json:"package"`
	Types     []Decl     `json:"types"`
	Functions []Decl     `json:"functions"`
	Methods   []Method   `json:"methods"`
	Constants []ConstGen `json:"const_declarations"`
	Variables []Decl     `json:"var_declarations"`
	Calls     []Call     `json:"calls"`
}
type Call struct {
	Name string `json:"name"`
	Line int    `json:"line"`
}
type Decl struct{ Name, Kind, Signature string }
type Method struct{ Name, Receiver, Signature string }
type ConstGen struct {
	Group int         `json:"group"`
	Specs []ConstSpec `json:"specs"`
}
type ConstSpec struct {
	Names          []string `json:"names"`
	Type           string   `json:"type,omitempty"`
	Values         []string `json:"values"`
	ImplicitValues bool     `json:"implicit_values,omitempty"`
}
type TestFile struct {
	Path      string `json:"path"`
	Package   string `json:"package"`
	Functions []Decl `json:"test_functions"`
}

func render(n any, fset *token.FileSet) string {
	var b bytes.Buffer
	if err := format.Node(&b, fset, n); err != nil {
		return "<format error: " + err.Error() + ">"
	}
	return b.String()
}
func run(root string, args ...string) ([]byte, error) {
	cmd := exec.Command("git", append([]string{"-C", root}, args...)...)
	return cmd.Output()
}
func status(root string) (string, error) {
	b, err := run(root, "status", "--porcelain", "-uall")
	return string(b), err
}
func tracked(root string) ([]string, error) {
	b, err := run(root, "ls-files", "-z", "--", "parser/*.go", "tests/*.go")
	if err != nil {
		return nil, err
	}
	var out []string
	for _, p := range strings.Split(string(b), "\x00") {
		if p != "" {
			out = append(out, p)
		}
	}
	sort.Strings(out)
	return out, nil
}
func inspect(root, path string, repo *Repo) {
	full := filepath.Join(root, filepath.FromSlash(path))
	src, err := os.ReadFile(full)
	if err != nil {
		repo.Errors = append(repo.Errors, fmt.Sprintf("%s: read: %v", path, err))
		return
	}
	fset := token.NewFileSet()
	file, err := parser.ParseFile(fset, full, src, parser.ParseComments|parser.AllErrors)
	if err != nil {
		repo.Errors = append(repo.Errors, fmt.Sprintf("%s: parse: %v", path, err))
		return
	}
	if strings.HasPrefix(path, "parser/") {
		inv := File{Path: path, Package: file.Name.Name, Types: []Decl{}, Functions: []Decl{}, Methods: []Method{}, Constants: []ConstGen{}, Variables: []Decl{}, Calls: []Call{}}
		ast.Inspect(file, func(n ast.Node) bool {
			call, ok := n.(*ast.CallExpr)
			if !ok {
				return true
			}
			if ident, ok := call.Fun.(*ast.Ident); ok {
				inv.Calls = append(inv.Calls, Call{Name: ident.Name, Line: fset.Position(ident.Pos()).Line})
			}
			return true
		})
		constGroup := 0
		for _, d := range file.Decls {
			switch d := d.(type) {
			case *ast.GenDecl:
				//nolint:staticcheck // Keep declaration-kind checks adjacent to AST collection.
				if d.Tok == token.TYPE {
					for _, s := range d.Specs {
						ts := s.(*ast.TypeSpec)
						kind := "defined"
						if ts.Assign.IsValid() {
							kind = "alias"
						}
						switch ts.Type.(type) {
						case *ast.StructType:
							kind = "struct"
						case *ast.InterfaceType:
							kind = "interface"
						}
						inv.Types = append(inv.Types, Decl{Name: ts.Name.Name, Kind: kind, Signature: render(ts, fset)})
					}
				} else if d.Tok == token.CONST {
					cg := ConstGen{Group: constGroup, Specs: []ConstSpec{}}
					constGroup++
					for _, s := range d.Specs {
						vs := s.(*ast.ValueSpec)
						cs := ConstSpec{ImplicitValues: len(vs.Values) == 0}
						if vs.Type != nil {
							cs.Type = render(vs.Type, fset)
						}
						for _, n := range vs.Names {
							cs.Names = append(cs.Names, n.Name)
						}
						for _, v := range vs.Values {
							cs.Values = append(cs.Values, render(v, fset))
						}
						cg.Specs = append(cg.Specs, cs)
					}
					inv.Constants = append(inv.Constants, cg)
				} else if d.Tok == token.VAR {
					for _, s := range d.Specs {
						vs := s.(*ast.ValueSpec)
						for index, name := range vs.Names {
							signature := "var " + name.Name
							if vs.Type != nil {
								signature += " " + render(vs.Type, fset)
							}
							if index < len(vs.Values) {
								signature += " = " + render(vs.Values[index], fset)
							}
							inv.Variables = append(inv.Variables, Decl{Name: name.Name, Kind: "variable", Signature: signature})
						}
					}
				}
			case *ast.FuncDecl:
				if d.Recv == nil {
					inv.Functions = append(inv.Functions, Decl{Name: d.Name.Name, Signature: render(d.Type, fset)})
				} else {
					var receiver string
					if len(d.Recv.List) > 0 {
						receiver = render(d.Recv.List[0].Type, fset)
					}
					inv.Methods = append(inv.Methods, Method{Name: d.Name.Name, Receiver: receiver, Signature: render(d.Type, fset)})
				}
			}
		}
		repo.ParserFiles = append(repo.ParserFiles, inv)
	} else {
		tf := TestFile{Path: path, Package: file.Name.Name, Functions: []Decl{}}
		for _, d := range file.Decls {
			if fn, ok := d.(*ast.FuncDecl); ok && fn.Recv == nil {
				n := fn.Name.Name
				if strings.HasPrefix(n, "Test") || strings.HasPrefix(n, "Benchmark") || strings.HasPrefix(n, "Fuzz") {
					tf.Functions = append(tf.Functions, Decl{Name: n, Signature: render(fn.Type, fset)})
				}
			}
		}
		repo.TestsFiles = append(repo.TestsFiles, tf)
	}
}
func main() {
	if len(os.Args) != 3 {
		fmt.Fprintln(os.Stderr, "usage: go run parser_refactor_inventory.go MY_WORKTREE PG_WORKTREE")
		os.Exit(2)
	}
	roots := []struct{ name, root string }{{"myparser", os.Args[1]}, {"pgparser", os.Args[2]}}
	result := struct {
		Repositories []Repo `json:"repositories"`
	}{}
	for _, item := range roots {
		r := Repo{
			Name:        item.name,
			Root:        item.root,
			ParserFiles: []File{},
			TestsFiles:  []TestFile{},
			Errors:      []string{},
		}
		s, err := status(item.root)
		if err != nil {
			r.Errors = append(r.Errors, "status before: "+err.Error())
		} else {
			r.StatusBefore = s
		}
		paths, err := tracked(item.root)
		if err != nil {
			r.Errors = append(r.Errors, "tracked path query: "+err.Error())
		} else {
			r.TrackedCount = len(paths)
			for _, p := range paths {
				inspect(item.root, p, &r)
			}
		}
		s, err = status(item.root)
		if err != nil {
			r.Errors = append(r.Errors, "status after: "+err.Error())
		} else {
			r.StatusAfter = s
		}
		result.Repositories = append(result.Repositories, r)
	}
	b, err := json.MarshalIndent(result, "", "  ")
	if err != nil {
		panic(err)
	}
	if err := os.WriteFile("/tmp/opencode/parser_refactor_inventory.json", b, 0644); err != nil {
		panic(err)
	}
	var report strings.Builder
	for _, r := range result.Repositories {
		types, funcs, methods, constGroups, constSpecs, testFuncs := 0, 0, 0, 0, 0, 0
		for _, f := range r.ParserFiles {
			types += len(f.Types)
			funcs += len(f.Functions)
			methods += len(f.Methods)
			constGroups += len(f.Constants)
			for _, group := range f.Constants {
				constSpecs += len(group.Specs)
			}
		}
		for _, f := range r.TestsFiles {
			testFuncs += len(f.Functions)
		}
		fmt.Fprintf(&report, "%s: tracked Go files=%d; parser files parsed=%d; tests files parsed=%d; types=%d; top-level functions=%d; methods=%d; const groups=%d; const specs=%d; test/benchmark/fuzz functions=%d; errors=%d; status unchanged=%t\n", r.Name, r.TrackedCount, len(r.ParserFiles), len(r.TestsFiles), types, funcs, methods, constGroups, constSpecs, testFuncs, len(r.Errors), r.StatusBefore == r.StatusAfter)
		for _, e := range r.Errors {
			fmt.Fprintf(&report, "ERROR: %s\n", e)
		}
	}
	if err := os.WriteFile("/tmp/opencode/parser_refactor_inventory.txt", []byte(report.String()), 0644); err != nil {
		panic(err)
	}
	fmt.Print(report.String())
}
