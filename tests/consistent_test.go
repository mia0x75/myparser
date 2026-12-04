package parser_test

import (
	io0 "io"

	"os"
	"path"
	"runtime"
	"slices"
	"sort"
	"strings"
	"testing"
)

func TestKeywordConsistent(t *testing.T) {
	_, filename, _, _ := runtime.Caller(0)
	parserFilename := path.Join(path.Dir(filename), "..", "parser", "grammar.y")
	parserFile, err := os.Open(parserFilename)
	if err != nil {
		t.Fatalf("expected nil, got %#v", err)
	}
	data, err := io0.ReadAll(parserFile)
	if err != nil {
		t.Fatalf("expected nil, got %#v", err)
	}
	content := string(data)

	keywords := extractTokenNames(content, "// Reserved Keywords", "// Virtual Tokens")
	for k, v := range keywordAliases {
		if k == v {
			t.Fatalf("expected true")
		}
		if keywordTokens[k] != keywordTokens[v] {
			t.Fatalf("got %#v, want %#v", keywordTokens[k], keywordTokens[v])
		}
	}
	keywordCount := len(keywords)
	if len(keywordTokens)-len(keywordAliases) != keywordCount-len(windowFunctionTokens) {
		t.Fatalf("got %#v, want %#v", len(keywordTokens)-len(keywordAliases), keywordCount-len(windowFunctionTokens))
	}

	classified := make(map[string]bool)
	for _, marker := range []string{"\nUnreservedKeyword:", "\nNotKeywordToken:"} {
		for _, name := range extractIdentifiersFromCollectionDef(content, marker) {
			position := sort.SearchStrings(keywords, name)
			if position == len(keywords) || keywords[position] != name || classified[name] {
				t.Fatalf("keyword %q is undeclared or has duplicate categories", name)
			}
			classified[name] = true
		}
	}
}

func extractMiddle(str, startMarker, endMarker string) string {
	startIdx := strings.Index(str, startMarker)
	if startIdx == -1 {
		return ""
	}
	str = str[startIdx+len(startMarker):]
	before0, _, ok := strings.Cut(str, endMarker)
	if !ok {
		return ""
	}
	return before0
}

func extractTokenNames(content, startMarker, endMarker string) []string {
	section := extractMiddle(content, startMarker, endMarker)
	lines := strings.Split(section, "\n")
	var names []string
	for _, line := range lines {
		t := strings.TrimSpace(line)
		if t == "" || strings.HasPrefix(t, "//") {
			continue
		}
		if strings.HasPrefix(t, "/*") {
			if i := strings.Index(t, "*/"); i >= 0 {
				t = strings.TrimSpace(t[i+2:])
			}
		}
		if !strings.Contains(t, "\"") {
			continue
		}
		fields := strings.Fields(t)
		if len(fields) > 0 && fields[0] == "%token" {
			fields = fields[1:]
		}
		if len(fields) > 0 && strings.HasPrefix(fields[0], "<") {
			fields = fields[1:]
		}
		if len(fields) == 0 {
			continue
		}
		names = append(names, fields[0])
	}
	sort.Strings(names)
	return names
}

func TestExtractTokenNamesDeclarationGroups(t *testing.T) {
	content := `// Reserved Keywords
%token <text> selectKeyword 1 /* "SELECT" */
// Nonreserved Keywords
// Keyword tokens
%token <text> accountKeyword 2 /* "ACCOUNT" */
windowKeyword 3 /* "WINDOW" */
%token <text> countFunction 4
// Virtual Tokens
%token invalidToken 5 /* "lexer error" */
`
	got := extractTokenNames(content, "// Reserved Keywords", "// Virtual Tokens")
	want := []string{"accountKeyword", "selectKeyword", "windowKeyword"}
	if !slices.Equal(got, want) {
		t.Fatalf("got %q, want %q", got, want)
	}
}

func extractIdentifiersFromCollectionDef(content, startMarker string) []string {
	keywordSection := extractMiddle(content, startMarker, "\n\n")
	parts := strings.Split(keywordSection, "|")
	var names []string
	for _, part := range parts {
		part = strings.TrimSpace(part)
		if i := strings.Index(part, "%prec"); i >= 0 {
			part = strings.TrimSpace(part[:i])
		}
		fields := strings.Fields(part)
		if len(fields) == 0 {
			continue
		}
		names = append(names, fields[0])
	}
	sort.Strings(names)
	return names
}
