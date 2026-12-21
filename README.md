# myparser

[![Go version](https://img.shields.io/github/go-mod/go-version/mia0x75/myparser)](https://go.dev/dl/)

Pure Go SQL syntax parser for MySQL 5.7, 8.0, 8.4, and MariaDB. It builds a
mutable AST, supports inspection and rewriting, and restores SQL. It does not
execute statements or perform full server validation.

## Install

Requires Go 1.27.3 or later. This release uses `parserkit v0.1.0` from a
sibling checkout because both repositories are maintained together.

```sh
git clone https://github.com/mia0x75/parserkit.git
git clone https://github.com/mia0x75/myparser.git
cd myparser
go test ./...
```

## Example

```go
package main

import (
	"fmt"
	"strings"

	"github.com/mia0x75/myparser/format"
	"github.com/mia0x75/myparser/parser"
)

func main() {
	p := parser.New()
	stmts, warnings, err := p.ParseWithWarnings("SELECT id FROM users WHERE id = 1")
	if err != nil {
		panic(err)
	}
	for _, warning := range warnings {
		fmt.Println(warning)
	}
	for _, stmt := range stmts {
		var sql strings.Builder
		if err := stmt.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &sql)); err != nil {
			panic(err)
		}
		fmt.Println(sql.String())
	}
}
```

Use `ParseOneStmtForDialect` to reject known incompatibilities with MySQL or
MariaDB. The combined parser is syntax-only; target-server behavior can differ.

## Development

```sh
make verify
make generate-check
```

Edit `parser/grammar.y` and regenerate with `make generate`. The parser uses
`parserkit` for shared syntax types and yacc source spans.

## License

MIT + NO CLAUDE License (MITNC-1.0). See [LICENSE](LICENSE).
