package parser_test

import (
	"io/fs"
	"path/filepath"
	"strings"
	"testing"
)

func TestParserTestsLiveInTestsPackage(t *testing.T) {
	err := filepath.WalkDir("../parser", func(path string, entry fs.DirEntry, err error) error {
		if err != nil {
			return err
		}
		if !entry.IsDir() && strings.HasSuffix(entry.Name(), "_test.go") {
			t.Errorf("parser test must live in tests/: %s", path)
		}
		return nil
	})
	if err != nil {
		t.Fatal(err)
	}
}
