package parser_test

import (
	"reflect"
	"strings"
	"testing"

	"github.com/mia0x75/myparser/ast"
	parserpkg "github.com/mia0x75/myparser/parser"

	// Table-source, window, CTE and INSERT-alias name/syntax contracts on the
	// shared marker types. Source tokens (Raw, Quote, Span) stay independent of
	// semantic spans and of Restore output spelling.

	dformat "github.com/mia0x75/myparser/format"
	"github.com/mia0x75/myparser/mysql"

	pkast "github.com/mia0x75/parserkit/ast"
	"github.com/mia0x75/parserkit/lex"
	"github.com/mia0x75/parserkit/loc"
)

func TestTableSourceConstructionAndReuse(t *testing.T) {
	for _, tc := range []struct {
		name, from, kind string
		lateral          bool
		columns, hints   int
	}{
		{name: "plain", from: "`库`.`表`", kind: "table"},
		{name: "partition hint", from: "`库`.`表` PARTITION(`分`) AS `别` FORCE INDEX FOR ORDER BY (`索`)", kind: "table", hints: 1},
		{name: "empty hint", from: "`表` AS `别` USE INDEX ()", kind: "table", hints: 1},
		{name: "derived select", from: "(SELECT ?) AS `别` (`列`)", kind: "select", columns: 1},
		{name: "derived values", from: "(VALUES ROW(?)) AS `别` (`列`)", kind: "values", columns: 1},
		{name: "lateral select", from: "LATERAL (SELECT ?) AS `别`", kind: "select", lateral: true},
		{name: "lateral set", from: "LATERAL (SELECT ? UNION SELECT ?) AS `别`", kind: "set", lateral: true},
		{name: "json", from: "JSON_TABLE('[1]', '$' COLUMNS (`列` INT PATH '$')) AS `别`", kind: "json"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			const prefix = "SELECT ? FROM "
			sql := prefix + tc.from
			p := parserpkg.New()
			node, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			before := restoreStmt(t, node)
			if _, err := p.ParseOneStmt("SELECT ? FROM"); err == nil {
				t.Fatal("accepted missing table source")
			}
			recovered, err := p.ParseOneStmt("SELECT ?")
			if err != nil {
				t.Fatal(err)
			}
			if recovered.(*ast.SelectStmt).Fields.Items[0].Expr.(*ast.ParamMarkerExpr).Index != 0 {
				t.Fatal("parameter state was not reset")
			}
			source := locateTableSource(t, node, loc.ByteOffset(len(prefix)))
			if source.Lateral != tc.lateral || len(source.Columns) != tc.columns || len(source.IndexHints) != tc.hints {
				t.Fatalf("source=%#v", source)
			}
			if raw, err := source.Span().Slice(sql); err != nil || raw != tc.from {
				t.Fatalf("source raw=%q, want %q, error=%v", raw, tc.from, err)
			}
			kind := ""
			switch value := source.Source.(type) {
			case *ast.TableName:
				kind = "table"
				if tc.name == "partition hint" {
					if len(value.PartitionNames) != 1 || value.PartitionNames[0].Raw != "`分`" {
						t.Fatalf("partitions=%#v", value.PartitionNames)
					}
					if raw, err := value.Span().Slice(sql); err != nil || raw != "`库`.`表` PARTITION(`分`)" {
						t.Fatalf("partition table raw=%q error=%v", raw, err)
					}
				}
			case *ast.SelectStmt:
				kind = "select"
			case *ast.ValuesStmt:
				kind = "values"
			case *ast.SetOprStmt:
				kind = "set"
			case *ast.JSONTable:
				kind = "json"
			}
			if kind != tc.kind {
				t.Fatalf("source type=%T, want %s", source.Source, tc.kind)
			}
			if tc.name == "plain" {
				if source.Alias.Span.Valid() || source.Alias.Present() {
					t.Fatalf("absent alias=%#v", source.Alias)
				}
			} else if source.Alias.Name != "别" || source.Alias.Raw != "`别`" {
				t.Fatalf("alias=%#v", source.Alias)
			}
			if tc.columns != 0 && source.Columns[0].Raw != "`列`" {
				t.Fatalf("columns=%#v", source.Columns)
			}
			if got := restoreStmt(t, node); got != before {
				t.Fatalf("retained source changed: %q, want %q", got, before)
			}
		})
	}
}

// locateTableSource walks the statement and returns the MySQL TableSource
// whose span starts at the given source start offset. The offset must be the
// byte offset of the first byte of the FROM-clause source expression.
func locateTableSource(t *testing.T, stmt ast.StmtNode, start loc.ByteOffset) *ast.TableSource {
	t.Helper()
	sink := &tableSourceSink{start: start}
	if _, ok := stmt.Accept(sink); !ok {
		t.Fatalf("locate table source: traversal aborted")
	}
	if sink.found == nil {
		t.Fatalf("no table source starts at offset %d", start)
	}
	return sink.found
}

// findFromStart locates the first source in these single-source fixtures.
func findFromStart(t *testing.T, sql string) int {
	t.Helper()
	fromStart := strings.Index(sql, "FROM ")
	if fromStart < 0 {
		t.Fatalf("no FROM clause in %q", sql)
	}
	return fromStart + len("FROM ")
}

type tableSourceSink struct {
	start loc.ByteOffset
	found *ast.TableSource
}

func (v *tableSourceSink) Enter(n ast.Node) (ast.Node, bool) {
	if v.found == nil {
		if ts, ok := n.(*ast.TableSource); ok {
			span := ts.Span()
			if span.Valid() && span.Start == v.start {
				v.found = ts
			}
		}
	}
	return n, false
}

func (v *tableSourceSink) Leave(n ast.Node) (ast.Node, bool) {
	return n, true
}

var _ ast.Visitor = (*tableSourceSink)(nil)

// TestTableSourceAliasAndSourceKinds covers alias Name/Raw/Quote/Span and
// Source type for plain tables, derived SELECT, set operators, VALUES,
// LATERAL and JSON_TABLE sources.
func TestTableSourceAliasAndSourceKinds(t *testing.T) {
	for _, tc := range []struct {
		name   string
		sql    string
		from   int
		alias  lex.Ident
		source func(ast.ResultSetNode) bool
	}{
		{
			name:  "plain table",
			sql:   "SELECT * FROM `a`",
			from:  findFromStart(t, "SELECT * FROM `a`"),
			alias: lex.Ident{Span: loc.InvalidSpan()},
			source: func(rs ast.ResultSetNode) bool {
				_, ok := rs.(*ast.TableName)
				return ok
			},
		},
		{
			name:  "derived select",
			sql:   "SELECT * FROM (SELECT 1 AS x) AS s",
			from:  findFromStart(t, "SELECT * FROM (SELECT 1 AS x) AS s"),
			alias: lex.Ident{Name: "s", Raw: "s"},
			source: func(rs ast.ResultSetNode) bool {
				_, ok := rs.(*ast.SelectStmt)
				return ok
			},
		},
		{
			name:  "derived set operator",
			sql:   "SELECT * FROM (SELECT 1 UNION SELECT 2) AS u",
			from:  findFromStart(t, "SELECT * FROM (SELECT 1 UNION SELECT 2) AS u"),
			alias: lex.Ident{Name: "u", Raw: "u"},
			source: func(rs ast.ResultSetNode) bool {
				_, ok := rs.(*ast.SetOprStmt)
				return ok
			},
		},
		{
			name:  "derived values",
			sql:   "SELECT * FROM (VALUES ROW(1)) AS v",
			from:  findFromStart(t, "SELECT * FROM (VALUES ROW(1)) AS v"),
			alias: lex.Ident{Name: "v", Raw: "v"},
			source: func(rs ast.ResultSetNode) bool {
				_, ok := rs.(*ast.ValuesStmt)
				return ok
			},
		},
		{
			name:  "lateral select",
			sql:   "SELECT * FROM LATERAL (SELECT 1 AS a) d",
			from:  findFromStart(t, "SELECT * FROM LATERAL (SELECT 1 AS a) d"),
			alias: lex.Ident{Name: "d", Raw: "d"},
			source: func(rs ast.ResultSetNode) bool {
				_, ok := rs.(*ast.SelectStmt)
				return ok
			},
		},
		{
			name:  "json table",
			sql:   "SELECT * FROM JSON_TABLE('[1]', '$' COLUMNS (n INT PATH '$')) AS jt",
			from:  findFromStart(t, "SELECT * FROM JSON_TABLE('[1]', '$' COLUMNS (n INT PATH '$')) AS jt"),
			alias: lex.Ident{Name: "jt", Raw: "jt"},
			source: func(rs ast.ResultSetNode) bool {
				_, ok := rs.(*ast.JSONTable)
				return ok
			},
		},
	} {
		t.Run(tc.name, func(t *testing.T) {
			t.Parallel()
			p := parserpkg.New()
			stmt, err := p.ParseOneStmt(tc.sql)
			if err != nil {
				t.Fatal(err)
			}
			ts := locateTableSource(t, stmt, loc.ByteOffset(tc.from))
			if tc.source != nil && !tc.source(ts.Source) {
				t.Fatalf("source %T does not match expected shape", ts.Source)
			}
			wantAlias := tc.alias
			if wantAlias.Present() {
				start := strings.LastIndex(tc.sql, wantAlias.Raw)
				wantAlias.Span = loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(wantAlias.Raw))}
			}
			if ts.Alias != wantAlias {
				t.Fatalf("alias = %+v, want %+v", ts.Alias, wantAlias)
			}
			if ts.Lateral {
				if tc.name != "lateral select" {
					t.Fatalf("Lateral flag set on non-lateral case %q", tc.name)
				}
			} else if tc.name == "lateral select" {
				t.Fatal("Lateral flag lost")
			}
		})
	}
}

// TestTableSourceSpanCoversSourceToAlias verifies the shared span contract:
// the TableSource span covers its source through its alias or column list.
func TestTableSourceSpanCoversSourceToAlias(t *testing.T) {
	for _, tc := range []struct {
		name string
		sql  string
	}{
		{name: "derived with alias", sql: "SELECT * FROM (SELECT 1) AS s"},
		{name: "plain table", sql: "SELECT * FROM t"},
		{name: "plain with alias", sql: "SELECT * FROM t AS x"},
		{name: "derived with columns", sql: "SELECT * FROM (SELECT 1) t (a, b)"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			t.Parallel()
			p := parserpkg.New()
			stmt, err := p.ParseOneStmt(tc.sql)
			if err != nil {
				t.Fatal(err)
			}
			start := loc.ByteOffset(findFromStart(t, tc.sql))
			ts := locateTableSource(t, stmt, start)
			want := loc.Span{Start: start, End: loc.ByteOffset(len(tc.sql))}
			if got := ts.Span(); got != want {
				t.Fatalf("span = %v, want %v", got, want)
			}
		})
	}
}

// TestTableSourceAliasQuotedForms covers quoted aliases, ANSI_QUOTES mode,
// missing aliases, and the presence contract of a quoted empty alias.
func TestTableSourceAliasQuotedForms(t *testing.T) {
	for _, tc := range []struct {
		name   string
		sql    string
		mode   mysql.SQLMode
		alias  lex.Ident
		reject bool
	}{
		{name: "quoted dotted", sql: "SELECT * FROM `库.表` AS `别.名`",
			alias: lex.Ident{Name: "别.名", Raw: "`别.名`", Quote: lex.QuoteBacktick}},
		{name: "doubled quote", sql: `SELECT * FROM t AS "a""b.c"`, mode: mysql.ModeANSIQuotes,
			alias: lex.Ident{Name: `a"b.c`, Raw: `"a""b.c"`, Quote: lex.QuoteDouble}},
		{name: "double quote needs ansi", sql: `SELECT * FROM t AS "a""b.c"`, reject: true},
		{name: "ansi unicode", sql: `SELECT * FROM t AS "表""名"`, mode: mysql.ModeANSIQuotes,
			alias: lex.Ident{Name: `表"名`, Raw: `"表""名"`, Quote: lex.QuoteDouble}},
		{name: "unicode single", sql: "SELECT * FROM t AS '列''别'", reject: true},
		{name: "absent", sql: "SELECT * FROM t",
			alias: lex.Ident{Span: loc.InvalidSpan()}},
		{name: "quoted empty present", sql: "SELECT * FROM t AS ``",
			alias: lex.Ident{Name: "", Raw: "``", Quote: lex.QuoteBacktick}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			t.Parallel()
			p := parserpkg.New()
			p.SetSQLMode(tc.mode)
			stmt, err := p.ParseOneStmt(tc.sql)
			if tc.reject {
				if err == nil {
					t.Fatal("string literal accepted as a table alias")
				}
				return
			}
			if err != nil {
				t.Fatal(err)
			}
			fromStart := findFromStart(t, tc.sql)
			ts := locateTableSource(t, stmt, loc.ByteOffset(fromStart))
			alias := ts.Alias
			wantAlias := tc.alias
			if wantAlias.Present() {
				start := strings.LastIndex(tc.sql, wantAlias.Raw)
				wantAlias.Span = loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(wantAlias.Raw))}
			}
			if alias != wantAlias {
				t.Fatalf("alias = %+v, want %+v", alias, wantAlias)
			}
			if alias.Present() != tc.alias.Present() {
				t.Fatalf("alias presence = %v, want %v", alias.Present(), tc.alias.Present())
			}
			if tc.alias.Raw == "" {
				if alias.Span != loc.InvalidSpan() {
					t.Fatalf("absent alias span = %v, want unknown", alias.Span)
				}
				return
			}
			start := strings.Index(tc.sql, tc.alias.Raw)
			want := loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(tc.alias.Raw))}
			if alias.Span != want {
				t.Fatalf("alias span = %v, want %v", alias.Span, want)
			}
		})
	}
}

// TestTableSourceRestoreRoundtrip verifies that stmt.Restore produces a
// legal full SELECT and that its output spelling follows the quote policy
// rather than Raw.
func TestTableSourceRestoreRoundtrip(t *testing.T) {
	for _, tc := range []struct {
		name string
		sql  string
		want string
	}{
		{name: "plain with alias", sql: "SELECT * FROM t AS x",
			want: "SELECT * FROM `t` AS `x`"},
		{name: "derived with alias", sql: "SELECT * FROM (SELECT 1) s",
			want: "SELECT * FROM (SELECT 1) AS `s`"},
		{name: "derived with columns", sql: "SELECT * FROM (SELECT 1 AS a, 2 AS b) t (c, d)",
			want: "SELECT * FROM (SELECT 1 AS `a`,2 AS `b`) AS `t` (`c`, `d`)"},
		{name: "json table", sql: "SELECT * FROM JSON_TABLE('[1]', '$' COLUMNS (n INT PATH '$')) jt",
			want: "SELECT * FROM JSON_TABLE('[1]', '$' COLUMNS (`n` INT PATH '$')) AS `jt`"},
		{name: "lateral", sql: "SELECT * FROM LATERAL (SELECT 1 AS a) d",
			want: "SELECT * FROM LATERAL (SELECT 1 AS `a`) AS `d`"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			t.Parallel()
			p := parserpkg.New()
			stmt, err := p.ParseOneStmt(tc.sql)
			if err != nil {
				t.Fatal(err)
			}
			var out strings.Builder
			if err := stmt.Restore(dformat.NewRestoreCtx(dformat.DefaultRestoreFlags, &out)); err != nil {
				t.Fatalf("restore: %v", err)
			}
			if got := out.String(); got != tc.want {
				t.Fatalf("restore = %q, want %q", got, tc.want)
			}
			// Re-parse to confirm the restored output is syntactically valid.
			if _, err := p.ParseOneStmt(out.String()); err != nil {
				t.Fatalf("restored output is not parseable: %v", err)
			}
		})
	}
}

// TestCTEAndWindowNameSpans covers CTE Name/Columns/CycleColumns,
// WindowSpec Name/Ref token spans, and shared type identity.
func TestCTEAndWindowNameSpans(t *testing.T) {
	t.Parallel()
	p := parserpkg.New()
	p.EnableWindowFunc(true)

	// CTE: name span, column list spans, query is a shared result set.
	sql := "WITH c (x, y) AS (SELECT 1) SELECT * FROM c"
	stmt, err := p.ParseOneStmt(sql)
	if err != nil {
		t.Fatal(err)
	}
	with := stmt.(*ast.SelectStmt).With.(*ast.WithClause)
	if with == nil {
		t.Fatalf("With clause = nil")
	}
	core := with.CTEs[0].CTECore()
	if core.Name.Raw != "c" {
		t.Fatalf("CTE name raw = %q, want c", core.Name.Raw)
	}
	if core.Name.Span != (loc.Span{Start: 5, End: 6}) {
		t.Fatalf("CTE name span = %v, want [5:6]", core.Name.Span)
	}
	if len(core.Columns) != 2 {
		t.Fatalf("CTE columns = %+v, want two names", core.Columns)
	}
	for i, col := range core.Columns {
		start := strings.Index(sql, col.Raw)
		wantCol := loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(col.Raw))}
		if col.Span != wantCol {
			t.Fatalf("CTE column %d span = %v, want %v", i, col.Span, wantCol)
		}
	}
	if query, ok := core.Query.(*ast.SelectStmt); !ok || query == nil {
		t.Fatalf("CTE query = %T, want a non-nil SELECT", core.Query)
	}

	// A recursive CTE may omit CYCLE or retain its quoted column tokens.
	cycleSQL := "WITH RECURSIVE c (x) AS (SELECT 1 UNION ALL SELECT 2) SELECT * FROM c"
	rstmt, err := p.ParseOneStmt(cycleSQL)
	if err != nil {
		t.Fatal(err)
	}
	rwith := rstmt.(*ast.SelectStmt).With.(*ast.WithClause)
	if !rwith.IsRecursive {
		t.Fatalf("recursive flag lost: %+v", rwith)
	}
	// Non-cycle recursive CTE has empty cycle columns.
	if len(rwith.CycleColumns) != 0 {
		t.Fatalf("non-cycle recursive CTE has cycle columns: %+v", rwith.CycleColumns)
	}
	cycleSQL = "WITH RECURSIVE `公``共` (`列.一`, y) AS (SELECT 1, 2) CYCLE `列.一`, y RESTRICT SELECT * FROM `公``共`"
	rstmt, err = p.ParseOneStmt(cycleSQL)
	if err != nil {
		t.Fatal(err)
	}
	rwith = rstmt.(*ast.SelectStmt).With.(*ast.WithClause)
	assertSourceIdent(t, cycleSQL, rwith.CTEs[0].CTECore().Name, "公`共", "`公``共`", lex.QuoteBacktick, false)
	for listIndex, names := range [][]lex.Ident{rwith.CTEs[0].CTECore().Columns, rwith.CycleColumns} {
		if len(names) != 2 {
			t.Fatalf("CTE/CYCLE columns = %+v, want two", names)
		}
		for i, raw := range []string{"`列.一`", "y"} {
			name, quote := "列.一", lex.QuoteBacktick
			if i == 1 {
				name, quote = "y", lex.QuoteUnquoted
			}
			assertSourceIdent(t, cycleSQL, names[i], name, raw, quote, listIndex == 1)
		}
	}

	// Window spec: name token span and ref token span.
	windowSQL := "SELECT ROW_NUMBER() OVER w FROM t WINDOW w AS (ORDER BY a)"
	wstmt, err := p.ParseOneStmt(windowSQL)
	if err != nil {
		t.Fatal(err)
	}
	selectStmt := wstmt.(*ast.SelectStmt)
	if len(selectStmt.WindowSpecs) != 1 {
		t.Fatalf("window specs = %+v, want one", selectStmt.WindowSpecs)
	}
	spec := selectStmt.WindowSpecs[0].(*ast.WindowSpec)
	// Use LastIndex to find the WINDOW clause (not the OVER w reference).
	winStart := strings.LastIndex(windowSQL, "WINDOW ")
	winEnd := winStart + len("WINDOW ")
	if spec.Name.Raw != "w" || spec.Name.Span != (loc.Span{Start: loc.ByteOffset(winEnd), End: loc.ByteOffset(winEnd + 1)}) {
		t.Fatalf("window name = %+v, want raw w at [%d:%d]", spec.Name, winEnd, winEnd+1)
	}
	if spec.Ref.Present() {
		t.Fatalf("window ref = %+v, want absent for a definition", spec.Ref)
	}
	// Sources share a core, not their concrete dialect identity.
	if reflect.TypeFor[ast.TableSource]() == reflect.TypeFor[pkast.TableSource]() {
		t.Fatal("MySQL TableSource must retain its own outer identity")
	}
	source := &ast.TableSource{}
	var role pkast.TableSourceNode = source
	if role.TableSourceCore() != &source.BaseTableSource {
		t.Fatal("TableSource role did not return the original shared core")
	}
	if reflect.TypeFor[ast.SelectItem]() != reflect.TypeFor[pkast.SelectItem]() {
		t.Fatalf("SelectItem identity differs: %T vs %T", ast.SelectItem{}, pkast.SelectItem{})
	}
}

// TestWindowSpecRefOnlyAlias covers the OVER w form where Ref is present
// and OnlyAlias is true, and the OVER(w) form where Ref is a separate ident.
func TestWindowSpecRefOnlyAlias(t *testing.T) {
	t.Parallel()
	p := parserpkg.New()
	p.EnableWindowFunc(true)

	// OVER w: the ref is the window name itself, OnlyAlias=true.
	sql := "SELECT ROW_NUMBER() OVER w FROM t WINDOW w AS (ORDER BY a)"
	stmt, err := p.ParseOneStmt(sql)
	if err != nil {
		t.Fatal(err)
	}
	// The OVER spec is carried by the WindowFuncExpr, not by WindowSpecs.
	wfe, ok := stmt.(*ast.SelectStmt).Fields.Items[0].Expr.(*ast.WindowFuncExpr)
	if !ok {
		t.Fatalf("Fields.Items[0].Expr is %T, want *ast.WindowFuncExpr", stmt.(*ast.SelectStmt).Fields.Items[0].Expr)
	}
	if !wfe.Spec.OnlyAlias {
		t.Fatalf("OnlyAlias = false, want true for OVER w form")
	}
	assertSourceIdent(t, sql, wfe.Spec.Name, "w", "w", lex.QuoteUnquoted, false)
	if wfe.Spec.Ref.Present() || wfe.Spec.Ref.Span != loc.InvalidSpan() {
		t.Fatalf("bare OVER name has a separate ref: %+v", wfe.Spec.Ref)
	}

	// OVER(w): the ref is a separate ident in parentheses, OnlyAlias=false.
	parenSQL := "SELECT ROW_NUMBER() OVER (w) FROM t WINDOW w AS (ORDER BY a)"
	pstmt, err := p.ParseOneStmt(parenSQL)
	if err != nil {
		t.Fatal(err)
	}
	pWfe, ok := pstmt.(*ast.SelectStmt).Fields.Items[0].Expr.(*ast.WindowFuncExpr)
	if !ok {
		t.Fatalf("Fields.Items[0].Expr is %T, want *ast.WindowFuncExpr", pstmt.(*ast.SelectStmt).Fields.Items[0].Expr)
	}
	if pWfe.Spec.OnlyAlias {
		t.Fatalf("OnlyAlias = true, want false for OVER(w) form")
	}
	assertSourceIdent(t, parenSQL, pWfe.Spec.Ref, "w", "w", lex.QuoteUnquoted, false)
	if pWfe.Spec.Name.Present() || pWfe.Spec.Name.Span != loc.InvalidSpan() {
		t.Fatalf("parenthesized OVER reference has a definition name: %+v", pWfe.Spec.Name)
	}
}

func assertSourceIdent(t *testing.T, sql string, got lex.Ident, name, raw string, quote lex.QuoteStyle, last bool) {
	t.Helper()
	start := strings.Index(sql, raw)
	if last {
		start = strings.LastIndex(sql, raw)
	}
	if start < 0 {
		t.Fatalf("fixture has no token %q", raw)
	}
	want := lex.Ident{Name: name, Raw: raw, Quote: quote, Span: loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(raw))}}
	if got != want {
		t.Fatalf("identifier = %+v, want %+v", got, want)
	}
}

// TestInsertRowAliasNameAndSpan covers the INSERT row alias Name, AS span,
// and the row-alias column list qualifier preservation.
func TestInsertRowAliasNameAndSpan(t *testing.T) {
	t.Parallel()
	p := parserpkg.New()
	sql := "INSERT INTO t1 VALUES (1) AS new ON DUPLICATE KEY UPDATE b = new.b"
	stmt, err := p.ParseOneStmt(sql)
	if err != nil {
		t.Fatal(err)
	}
	ins := stmt.(*ast.InsertStmt)
	if ins.RowAlias == nil {
		t.Fatalf("RowAlias = nil, want the INSERT row alias")
	}
	alias := ins.RowAlias
	if alias.Name.Raw != "new" {
		t.Fatalf("alias name raw = %q, want new", alias.Name.Raw)
	}
	wantNameSpan := loc.Span{Start: loc.ByteOffset(strings.Index(sql, "new")), End: loc.ByteOffset(strings.Index(sql, "new") + 3)}
	if alias.Name.Span != wantNameSpan {
		t.Fatalf("alias name span = %v, want %v", alias.Name.Span, wantNameSpan)
	}
	// The row alias span covers AS through the name.
	wantASSpan := loc.Span{Start: loc.ByteOffset(strings.Index(sql, "AS")), End: loc.ByteOffset(strings.Index(sql, "AS") + 6)}
	if alias.Span != wantASSpan {
		t.Fatalf("alias span = %v, want %v (AS through name)", alias.Span, wantASSpan)
	}

	// Row-alias column list: qualified names keep their parts and spans.
	qualifiedSQL := "INSERT INTO t1 VALUES (1) AS new (a, db.b, `c`.`d`)"
	qstmt, err := p.ParseOneStmt(qualifiedSQL)
	if err != nil {
		t.Fatal(err)
	}
	qins := qstmt.(*ast.InsertStmt)
	if qins.RowAlias == nil {
		t.Fatalf("qualified RowAlias = nil")
	}
	if len(qins.RowAlias.Columns) != 3 {
		t.Fatalf("row alias columns = %+v, want three", qins.RowAlias.Columns)
	}
	for i, rawParts := range [][]string{{"a"}, {"db", "b"}, {"`c`", "`d`"}} {
		col := qins.RowAlias.Columns[i]
		if len(col.Parts) != len(rawParts) {
			t.Fatalf("row alias column %d = %+v, want %d parts", i, col, len(rawParts))
		}
		for j, raw := range rawParts {
			name, quote := raw, lex.QuoteUnquoted
			if strings.HasPrefix(raw, "`") {
				name, quote = strings.Trim(raw, "`"), lex.QuoteBacktick
			}
			assertSourceIdent(t, qualifiedSQL, col.Parts[j], name, raw, quote, true)
		}
		start := strings.Index(qualifiedSQL, strings.Join(rawParts, "."))
		if want := (loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(strings.Join(rawParts, ".")))}); col.Span != want {
			t.Fatalf("column %d span = %v, want %v", i, col.Span, want)
		}
	}
	if want := (loc.Span{Start: loc.ByteOffset(strings.Index(qualifiedSQL, "AS")), End: loc.ByteOffset(len(qualifiedSQL))}); qins.RowAlias.Span != want {
		t.Fatalf("row alias clause span = %v, want %v", qins.RowAlias.Span, want)
	}

	// MariaDB strict diagnostic must point at AS, not at the alias name.
	issues := p.CheckDialectCompatibility(stmt, sql, parserpkg.DialectMariaDB)
	if len(issues) != 1 || issues[0].Code != parserpkg.IssueMariaDBInsertRowAlias {
		t.Fatalf("MariaDB issues = %#v, want one row-alias issue", issues)
	}
	if issues[0].Highlight != "AS" {
		t.Fatalf("issue highlight = %q, want AS", issues[0].Highlight)
	}
	// MySQL must not flag the same statement.
	if mysqlIssues := p.CheckDialectCompatibility(stmt, sql, parserpkg.DialectMySQL); len(mysqlIssues) != 0 {
		t.Fatalf("MySQL issues = %#v, want none", mysqlIssues)
	}
}

// TestSharedColumnTypeCoversViewAndAnalyze verifies the shared column name
// list type is used consistently by View, AlterView and Analyze statements.
func TestSharedColumnTypeCoversViewAndAnalyze(t *testing.T) {
	t.Parallel()
	p := parserpkg.New()
	viewSQL := "CREATE OR REPLACE VIEW v (a, b) AS SELECT 1 AS a, 2 AS b"
	vstmt, err := p.ParseOneStmt(viewSQL)
	if err != nil {
		t.Fatal(err)
	}
	createView := vstmt.(*ast.CreateViewStmt)
	if len(createView.Columns) != 2 {
		t.Fatalf("view columns = %+v, want two", createView.Columns)
	}
	alterSQL := "ALTER VIEW v (a, b) AS SELECT 1 AS a, 2 AS b"
	a2stmt, err := p.ParseOneStmt(alterSQL)
	if err != nil {
		t.Fatal(err)
	}
	alterView := a2stmt.(*ast.AlterViewStmt)
	if len(alterView.Columns) != 2 {
		t.Fatalf("alter view columns = %+v, want two", alterView.Columns)
	}
	analyzeSQL := "ANALYZE TABLE t, u PERSISTENT FOR COLUMNS (a, b) INDEXES ALL"
	astmt, err := p.ParseOneStmt(analyzeSQL)
	if err != nil {
		t.Fatal(err)
	}
	analyze := astmt.(*ast.AnalyzeTableStmt)
	if len(analyze.Columns) != 2 {
		t.Fatalf("analyze columns = %+v, want two", analyze.Columns)
	}
	// Shared type identity: all three are []lex.Ident.
	for _, pair := range []struct {
		name string
		got  reflect.Type
		want reflect.Type
	}{
		{"CreateViewStmt.Columns", reflect.TypeOf(createView.Columns), reflect.TypeFor[[]lex.Ident]()},
		{"AlterViewStmt.Columns", reflect.TypeOf(alterView.Columns), reflect.TypeFor[[]lex.Ident]()},
		{"AnalyzeTableStmt.Columns", reflect.TypeOf(analyze.Columns), reflect.TypeFor[[]lex.Ident]()},
	} {
		if pair.got != pair.want {
			t.Fatalf("%s = %v, want %v", pair.name, pair.got, pair.want)
		}
	}
}

// TestParserReuseKeepsASTDataStable verifies that consecutive Parse calls
// on the same Parser instance do not mutate earlier ASTs: names, raws and
// spans survive reuse, including strings that required quote decoding.
func TestParserReuseKeepsASTDataStable(t *testing.T) {
	p := parserpkg.New()
	p.EnableWindowFunc(true)
	firstSQL := "SELECT * FROM `库`.`表``名` AS `别`"
	stmt, err := p.ParseOneStmt(firstSQL)
	if err != nil {
		t.Fatal(err)
	}
	fromStart := findFromStart(t, firstSQL)
	ts := locateTableSource(t, stmt, loc.ByteOffset(fromStart))
	originalAlias := ts.Alias
	originalAlias.Name, originalAlias.Raw = strings.Clone(originalAlias.Name), strings.Clone(originalAlias.Raw)
	originalColumns := ts.Columns
	originalColumns = append([]lex.Ident(nil), originalColumns...)
	for i := range originalColumns {
		originalColumns[i].Name, originalColumns[i].Raw = strings.Clone(originalColumns[i].Name), strings.Clone(originalColumns[i].Raw)
	}
	originalSpan := ts.Span()
	originalSQL := restoreStmt(t, stmt)
	columnSQL := "SELECT * FROM (SELECT 1,2) AS `别``名` (`列.一`,`列``二`)"
	columnStmt, err := p.ParseOneStmt(columnSQL)
	if err != nil {
		t.Fatal(err)
	}
	columnSource := locateTableSource(t, columnStmt, loc.ByteOffset(findFromStart(t, columnSQL)))
	wantColumns := []lex.Ident{
		{Name: "列.一", Raw: "`列.一`", Quote: lex.QuoteBacktick},
		{Name: "列`二", Raw: "`列``二`", Quote: lex.QuoteBacktick},
	}
	for i := range wantColumns {
		start := strings.Index(columnSQL, wantColumns[i].Raw)
		wantColumns[i].Span = loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(wantColumns[i].Raw))}
	}
	columnRestored := restoreStmt(t, columnStmt)
	// Multi-statement parse to exercise the statement-list path.
	multiSQL := "SELECT * FROM t; SELECT * FROM u"
	stmts, _, err := p.ParseWithWarnings(multiSQL)
	if err != nil {
		t.Fatal(err)
	}
	if len(stmts) != 2 {
		t.Fatalf("multi parse returned %d statements, want 2", len(stmts))
	}
	// Re-run with a different source to force buffer reuse.
	otherSQL := "SELECT * FROM `不 同`.`变 量` AS x"
	if _, err := p.ParseOneStmt(otherSQL); err != nil {
		t.Fatal(err)
	}
	// The original AST must be unchanged.
	if ts.Alias != originalAlias {
		t.Fatalf("alias changed after parser reuse: got %+v, want %+v", ts.Alias, originalAlias)
	}
	if !reflect.DeepEqual(ts.Columns, originalColumns) {
		t.Fatalf("columns changed after parser reuse: got %+v, want %+v", ts.Columns, originalColumns)
	}
	if ts.Span() != originalSpan {
		t.Fatalf("span changed after parser reuse: got %v, want %v", ts.Span(), originalSpan)
	}
	if !reflect.DeepEqual(columnSource.Columns, wantColumns) {
		t.Fatalf("column aliases changed after reuse: %+v, want %+v", columnSource.Columns, wantColumns)
	}
	assertSourceIdent(t, columnSQL, columnSource.Alias, "别`名", "`别``名`", lex.QuoteBacktick, false)
	if got := restoreStmt(t, stmt); got != originalSQL {
		t.Fatalf("table names changed after reuse: %q -> %q", originalSQL, got)
	}
	if got := restoreStmt(t, columnStmt); got != columnRestored {
		t.Fatalf("derived source changed after reuse: %q -> %q", columnRestored, got)
	}
}

// TestParameterIndexStableAcrossParses verifies that parameter markers keep
// their zero-based Index across consecutive Parse calls.
func TestParameterIndexStableAcrossParses(t *testing.T) {
	p := parserpkg.New()
	sql := "SELECT ?, SUM(a) OVER (ORDER BY a ROWS BETWEEN ? PRECEDING AND ? FOLLOWING) LIMIT ?"
	p.EnableWindowFunc(true)
	stmt, err := p.ParseOneStmt(sql)
	if err != nil {
		t.Fatal(err)
	}
	var params []*ast.ParamMarkerExpr
	stmt.Accept(parameterCollector{params: &params})
	if len(params) != 4 {
		t.Fatalf("got %d parameters, want 4", len(params))
	}
	for i, param := range params {
		if param.Index != i {
			t.Fatalf("parameter %d index = %d, want %d", i, param.Index, i)
		}
	}
	// Second parse on the same parser must not shift the first parse's indices.
	if _, err := p.ParseOneStmt("SELECT ?"); err != nil {
		t.Fatal(err)
	}
	for i, param := range params {
		if param.Index != i {
			t.Fatalf("after reuse, parameter %d index = %d, want %d", i, param.Index, i)
		}
	}
}

// TestTableSourceSourceRejectionByVisitor verifies that a TableSource with a
// source that is not a ResultSetNode is rejected by the shared Visitor.
func TestTableSourceSourceRejectionByVisitor(t *testing.T) {
	t.Parallel()
	p := parserpkg.New()
	sql := "SELECT * FROM t"
	fromStart := findFromStart(t, sql)
	stmt, err := p.ParseOneStmt(sql)
	if err != nil {
		t.Fatal(err)
	}
	ts := locateTableSource(t, stmt, loc.ByteOffset(fromStart))
	originalSource := ts.Source
	// Replace the source with a non-ResultSetNode expression via Leave.
	literal := &ast.LiteralExpr{BaseLiteralExpr: pkast.BaseLiteralExpr{Kind: pkast.LiteralInteger, Value: "1"}}
	rejector := &tableSourceSourceRejector{replacement: literal}
	_, ok := ts.Accept(rejector)
	// The shared TableSource.Accept rejects a non-ResultSet replacement.
	if ok {
		t.Fatalf("visitor accepted a non-ResultSet source replacement")
	}
	// The original source (TableName) is still a ResultSetNode; the
	// replacement was not applied.
	if ts.Source != originalSource {
		t.Fatalf("rejected replacement changed source: %T -> %T", originalSource, ts.Source)
	}
}

// tableSourceSourceRejector replaces the TableSource source with a
// non-ResultSetNode expression in Leave, which the shared Visitor must reject.
type tableSourceSourceRejector struct {
	replacement ast.ExprNode
}

func (v *tableSourceSourceRejector) Enter(n ast.Node) (ast.Node, bool) {
	return n, false
}

func (v *tableSourceSourceRejector) Leave(n ast.Node) (ast.Node, bool) {
	// Replace the source with a plain expression (not a ResultSetNode).
	// The shared TableSource.Accept must reject this and keep the old source.
	if _, isSource := n.(*ast.TableName); isSource {
		return v.replacement, true
	}
	return n, true
}

var _ ast.Visitor = (*tableSourceSourceRejector)(nil)

func TestMySQLViewConstructionAlignment(t *testing.T) {
	for _, tc := range []struct {
		name, sql, text, algorithm, security, check, username, host string
		columns                                                     []string
		alter, replace, hasCheck                                    bool
	}{
		{name: "create plain", sql: "CREATE VIEW v AS SELECT 1", text: "SELECT 1"},
		{name: "create replace", sql: "CREATE OR REPLACE VIEW v AS SELECT 1", text: "SELECT 1", replace: true},
		{name: "create merge", sql: "CREATE ALGORITHM=MERGE VIEW v AS SELECT 1", text: "SELECT 1", algorithm: "MERGE"},
		{name: "create temptable", sql: "CREATE ALGORITHM=TEMPTABLE VIEW v AS SELECT 1", text: "SELECT 1", algorithm: "TEMPTABLE"},
		{name: "create explicit undefined", sql: "CREATE ALGORITHM=UNDEFINED VIEW v AS SELECT 1", text: "SELECT 1"},
		{name: "create definer names columns", sql: "CREATE OR REPLACE ALGORITHM=MERGE DEFINER='u'@'h' SQL SECURITY INVOKER VIEW `库`.`视``图` (`A`,`é`) AS SELECT 1,2", text: "SELECT 1,2", replace: true, algorithm: "MERGE", security: "INVOKER", username: "u", host: "h", columns: []string{"A", "é"}},
		{name: "create current user", sql: "CREATE DEFINER=CURRENT_USER SQL SECURITY DEFINER VIEW v AS SELECT 1", text: "SELECT 1"},
		{name: "create local check comments", sql: "CREATE VIEW v AS SELECT 1 /*keep*/ WITH LOCAL CHECK OPTION", text: "SELECT 1 /*keep*/", hasCheck: true, check: "LOCAL"},
		{name: "create default check", sql: "CREATE VIEW v AS SELECT 1 WITH CHECK OPTION", text: "SELECT 1", hasCheck: true},
		{name: "create cascaded check", sql: "CREATE VIEW v AS SELECT 1 WITH CASCADED CHECK OPTION", text: "SELECT 1", hasCheck: true},
		{name: "create parenthesized", sql: "CREATE VIEW v AS (SELECT 1)", text: "(SELECT 1)"},
		{name: "create union", sql: "CREATE VIEW v AS SELECT 1 UNION ALL SELECT 2", text: "SELECT 1 UNION ALL SELECT 2"},
		{name: "create with", sql: "CREATE VIEW v AS WITH c AS (SELECT 1 AS n) SELECT n FROM c", text: "WITH c AS (SELECT 1 AS n) SELECT n FROM c"},
		{name: "alter plain", sql: "ALTER VIEW v AS SELECT 1", text: "SELECT 1", alter: true},
		{name: "alter merge", sql: "ALTER ALGORITHM=MERGE VIEW v AS SELECT 1", text: "SELECT 1", alter: true, algorithm: "MERGE"},
		{name: "alter definer names columns", sql: "ALTER ALGORITHM=TEMPTABLE DEFINER='u'@'h' SQL SECURITY INVOKER VIEW `库`.`视``图` (`A`,`é`) AS SELECT 1,2", text: "SELECT 1,2", alter: true, algorithm: "TEMPTABLE", security: "INVOKER", username: "u", host: "h", columns: []string{"A", "é"}},
		{name: "alter local check", sql: "ALTER VIEW v AS SELECT 1 WITH LOCAL CHECK OPTION", text: "SELECT 1", alter: true, hasCheck: true, check: "LOCAL"},
		{name: "alter cascaded check", sql: "ALTER VIEW v AS SELECT 1 WITH CASCADED CHECK OPTION", text: "SELECT 1", alter: true, hasCheck: true},
		{name: "alter parenthesized", sql: "ALTER VIEW v AS (SELECT 1)", text: "(SELECT 1)", alter: true},
		{name: "alter union", sql: "ALTER VIEW v AS SELECT 1 UNION ALL SELECT 2", text: "SELECT 1 UNION ALL SELECT 2", alter: true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parserpkg.New()
			sql := "/*é*/\n" + tc.sql
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			var view *ast.TableName
			var query ast.QueryNode
			var columns []lex.Ident
			var algorithm, security, check string
			var hasCheck, current bool
			var username, host string
			if tc.alter {
				n, ok := stmt.(*ast.AlterViewStmt)
				if !ok || n.Definer == nil {
					t.Fatalf("ALTER VIEW = %#v", stmt)
				}
				view, query, columns = n.ViewName, n.Select, n.Columns
				algorithm, security, check, hasCheck = n.Algorithm.String(), n.Security.String(), n.CheckOption.String(), n.HasCheckOption
				current, username, host = n.Definer.CurrentUser, n.Definer.Username, n.Definer.Hostname
			} else {
				n, ok := stmt.(*ast.CreateViewStmt)
				if !ok || n.Definer == nil || n.OrReplace != tc.replace {
					t.Fatalf("CREATE VIEW = %#v", stmt)
				}
				view, query, columns = n.ViewName, n.Select, n.Columns
				algorithm, security, check, hasCheck = n.Algorithm.String(), n.Security.String(), n.CheckOption.String(), n.HasCheckOption
				current, username, host = n.Definer.CurrentUser, n.Definer.Username, n.Definer.Hostname
			}
			wantAlgorithm, wantSecurity, wantCheck := tc.algorithm, tc.security, tc.check
			if wantAlgorithm == "" {
				wantAlgorithm = "UNDEFINED"
			}
			if wantSecurity == "" {
				wantSecurity = "DEFINER"
			}
			if wantCheck == "" {
				wantCheck = "CASCADED"
			}
			if algorithm != wantAlgorithm || security != wantSecurity || check != wantCheck || hasCheck != tc.hasCheck {
				t.Fatalf("view options = %s/%s/%s/%v", algorithm, security, check, hasCheck)
			}
			if current != (tc.username == "") || username != tc.username || host != tc.host {
				t.Fatalf("view definer = %v/%q/%q", current, username, host)
			}
			if view == nil || query == nil || query.Text() != tc.text {
				t.Fatalf("view/query = %#v/%#v, text=%q want %q", view, query, query.Text(), tc.text)
			}
			if raw, err := stmt.Span().Slice(sql); err != nil || raw != tc.sql {
				t.Fatalf("view span = %q (%v)", raw, err)
			}
			if raw, err := query.Span().Slice(sql); err != nil || raw == "" || strings.Contains(raw, "CHECK OPTION") {
				t.Fatalf("view query span = %q (%v)", raw, err)
			}
			if len(columns) != len(tc.columns) || (columns == nil) != (tc.columns == nil) {
				t.Fatalf("view columns = %#v", columns)
			}
			for i, name := range tc.columns {
				if columns[i].Name != name {
					t.Fatalf("view column = %#v", columns[i])
				}
				if raw, err := columns[i].Span.Slice(sql); err != nil || raw != columns[i].Raw {
					t.Fatalf("column spelling = %q (%v)", raw, err)
				}
			}
			if strings.Contains(tc.sql, "`库`") {
				parts := view.Name.Parts
				if len(parts) != 2 || parts[0].Name != "库" || parts[1].Name != "视`图" || parts[0].Quote != lex.QuoteBacktick || parts[1].Raw != "`视``图`" {
					t.Fatalf("qualified view = %#v", parts)
				}
			}
			seenQuery := false
			if _, ok := stmt.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				if node == query {
					seenQuery = true
				}
				return node, false
			}}); !ok || !seenQuery {
				t.Fatal("visitor missed view query")
			}
			before, text, span := restoreStmt(t, stmt), strings.Clone(query.Text()), query.Span()
			again, err := p.ParseOneStmt(before)
			if err != nil || reflect.TypeOf(again) != reflect.TypeOf(stmt) || restoreStmt(t, again) != before {
				t.Fatalf("view Restore/reparse = %T/%v", again, err)
			}
			if _, err := p.ParseOneStmt("CREATE VIEW broken AS"); err == nil {
				t.Fatal("accepted missing query")
			}
			if _, err := p.ParseOneStmt("ALTER VIEW later AS SELECT 9"); err != nil {
				t.Fatal(err)
			}
			if query.Text() != text || query.Span() != span || restoreStmt(t, stmt) != before {
				t.Fatal("parser reuse changed retained view query")
			}
		})
	}
	for _, tc := range []struct{ name, sql, text string }{
		{name: "suffix text without check", sql: "CREATE VIEW v AS SELECT 1; SELECT 2", text: "SELECT 1; SELECT 2"},
		{name: "suffix text with check", sql: "CREATE VIEW v AS SELECT 1 WITH CHECK OPTION; SELECT 2", text: "SELECT 1"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			stmts, _, err := parserpkg.New().ParseWithWarnings(tc.sql)
			if err != nil || len(stmts) != 2 {
				t.Fatalf("view batch = %d/%v", len(stmts), err)
			}
			n := stmts[0].(*ast.CreateViewStmt)
			if n.Select.Text() != tc.text {
				t.Fatalf("view suffix text = %q, want %q", n.Select.Text(), tc.text)
			}
		})
	}
	for _, tc := range []struct{ name, sql string }{
		{name: "invalid algorithm", sql: "CREATE ALGORITHM=INVALID VIEW v AS SELECT 1"},
		{name: "missing query", sql: "ALTER VIEW v AS"},
		{name: "incomplete check", sql: "CREATE VIEW v AS SELECT 1 WITH CHECK"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parserpkg.New()
			if _, err := p.ParseOneStmt(tc.sql); err == nil {
				t.Fatalf("accepted %s", tc.sql)
			}
			if _, err := p.ParseOneStmt("CREATE VIEW valid AS SELECT 1"); err != nil {
				t.Fatal(err)
			}
		})
	}
}

func TestMySQLLoadConstructionAlignment(t *testing.T) {
	for _, tc := range []struct {
		name, local, duplicate string
		handling               ast.OnDuplicateKeyHandlingType
	}{
		{name: "plain defaults", handling: ast.OnDuplicateKeyHandlingError},
		{name: "plain ignore", duplicate: " IGNORE", handling: ast.OnDuplicateKeyHandlingIgnore},
		{name: "plain replace", duplicate: " REPLACE", handling: ast.OnDuplicateKeyHandlingReplace},
		{name: "local defaults ignore", local: " LOCAL", handling: ast.OnDuplicateKeyHandlingIgnore},
		{name: "local explicit ignore", local: " LOCAL", duplicate: " IGNORE", handling: ast.OnDuplicateKeyHandlingIgnore},
		{name: "local replace", local: " LOCAL", duplicate: " REPLACE", handling: ast.OnDuplicateKeyHandlingReplace},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parserpkg.New()
			body := "LOAD DATA" + tc.local + " INFILE '目录/file.csv'" + tc.duplicate + " INTO TABLE `库`.`表`"
			sql := "/*é*/ " + body
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			n := stmt.(*ast.LoadDataStmt)
			if n.Path != "目录/file.csv" || n.IsLocal != (tc.local != "") || n.OnDuplicate != tc.handling || n.IgnoreLines != 0 || n.ColumnAssignments != nil || n.Columns == nil || len(n.Columns) != 0 || n.ColumnsAndUserVars == nil || len(n.ColumnsAndUserVars) != 0 {
				t.Fatalf("LOAD defaults/modifiers = %#v", n)
			}
			if !reflect.DeepEqual(n.FieldsInfo, &ast.FieldsClause{Terminated: "\t", Escaped: '\\'}) || !reflect.DeepEqual(n.LinesInfo, &ast.LinesClause{Terminated: "\n"}) {
				t.Fatalf("LOAD field/line defaults = %#v/%#v", n.FieldsInfo, n.LinesInfo)
			}
			if raw, err := n.Span().Slice(sql); err != nil || raw != body {
				t.Fatalf("LOAD span = %q/%v", raw, err)
			}
			parts := n.Table.Name.Parts
			if len(parts) != 2 || parts[0].Name != "库" || parts[1].Name != "表" {
				t.Fatalf("LOAD target = %#v", parts)
			}
			for _, part := range parts {
				if raw, err := part.Span.Slice(sql); err != nil || raw != part.Raw || part.Quote != lex.QuoteBacktick {
					t.Fatalf("LOAD table spelling = %#v/%q/%v", part, raw, err)
				}
			}
			seen := false
			if _, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				if node == n.Table {
					seen = true
				}
				return node, false
			}}); !ok || !seen {
				t.Fatal("LOAD Visitor missed target")
			}
			before := restoreStmt(t, n)
			if again, err := p.ParseOneStmt(before); err != nil || restoreStmt(t, again) != before {
				t.Fatalf("LOAD Restore/reparse = %v", err)
			}
			if _, err := p.ParseOneStmt("LOAD DATA INFILE 'broken' INTO TABLE"); err == nil {
				t.Fatal("accepted missing LOAD target")
			}
			if _, err := p.ParseOneStmt("LOAD DATA INFILE 'later' INTO TABLE later"); err != nil {
				t.Fatal(err)
			}
			if restoreStmt(t, n) != before || n.Path != "目录/file.csv" || n.OnDuplicate != tc.handling {
				t.Fatal("parser reuse changed retained LOAD")
			}
		})
	}
	for _, tc := range []struct {
		name, clause string
		fields       ast.FieldsClause
	}{
		{name: "fields omitted", fields: ast.FieldsClause{Terminated: "\t", Escaped: '\\'}},
		{name: "fields explicit tab", clause: ` FIELDS TERMINATED BY '\t'`, fields: ast.FieldsClause{Terminated: "\t", Escaped: '\\'}},
		{name: "fields multichar", clause: ` FIELDS TERMINATED BY 'ab'`, fields: ast.FieldsClause{Terminated: "ab", Escaped: '\\'}},
		{name: "columns alias unicode", clause: ` COLUMNS TERMINATED BY '终'`, fields: ast.FieldsClause{Terminated: "终", Escaped: '\\'}},
		{name: "fields empty terminated", clause: ` FIELDS TERMINATED BY ''`, fields: ast.FieldsClause{Escaped: '\\'}},
		{name: "fields enclosed", clause: ` FIELDS ENCLOSED BY '"'`, fields: ast.FieldsClause{Terminated: "\t", Escaped: '\\', Enclosed: '"'}},
		{name: "fields optional enclosed", clause: ` FIELDS OPTIONALLY ENCLOSED BY '"'`, fields: ast.FieldsClause{Terminated: "\t", Escaped: '\\', Enclosed: '"'}},
		{name: "fields empty enclosed", clause: ` FIELDS ENCLOSED BY ''`, fields: ast.FieldsClause{Terminated: "\t", Escaped: '\\'}},
		{name: "fields escaped", clause: ` FIELDS ESCAPED BY '*'`, fields: ast.FieldsClause{Terminated: "\t", Escaped: '*'}},
		{name: "fields empty escaped", clause: ` FIELDS ESCAPED BY ''`, fields: ast.FieldsClause{Terminated: "\t"}},
		{name: "fields repeats last wins", clause: ` FIELDS TERMINATED BY ',' TERMINATED BY ';' ENCLOSED BY 'x' ENCLOSED BY '' ESCAPED BY '*' ESCAPED BY ''`, fields: ast.FieldsClause{Terminated: ";"}},
		{name: "fields full csv", clause: ` FIELDS TERMINATED BY ',' ENCLOSED BY '"' ESCAPED BY '*'`, fields: ast.FieldsClause{Terminated: ",", Enclosed: '"', Escaped: '*'}},
	} {
		for _, outfile := range []bool{false, true} {
			label := "load "
			if outfile {
				label = "outfile "
			}
			t.Run(label+tc.name, func(t *testing.T) {
				sql := "LOAD DATA INFILE 'f' INTO TABLE t" + tc.clause
				if outfile {
					sql = "SELECT 1 INTO OUTFILE 'f'" + tc.clause
				}
				p := parserpkg.New()
				stmt, err := p.ParseOneStmt(sql)
				if err != nil {
					t.Fatal(err)
				}
				var fields *ast.FieldsClause
				if outfile {
					fields = stmt.(*ast.SelectStmt).Into.Fields
				} else {
					fields = stmt.(*ast.LoadDataStmt).FieldsInfo
				}
				if !reflect.DeepEqual(fields, &tc.fields) {
					t.Fatalf("shared fields = %#v, want %#v", fields, tc.fields)
				}
				before := restoreStmt(t, stmt)
				if again, err := p.ParseOneStmt(before); err != nil || restoreStmt(t, again) != before {
					t.Fatalf("shared fields Restore = %q/%v", before, err)
				}
				if _, err := p.ParseOneStmt("LOAD DATA INFILE 'other' INTO TABLE other FIELDS TERMINATED BY '#'"); err != nil {
					t.Fatal(err)
				}
				if !reflect.DeepEqual(fields, &tc.fields) || restoreStmt(t, stmt) != before {
					t.Fatal("parser reuse changed retained fields")
				}
			})
		}
	}
	for _, tc := range []struct{ name, clause, starting, terminated string }{
		{name: "lines defaults", terminated: "\n"},
		{name: "lines keyword defaults", clause: " LINES", terminated: "\n"},
		{name: "lines starting", clause: " LINES STARTING BY '头'", starting: "头", terminated: "\n"},
		{name: "lines terminated", clause: " LINES TERMINATED BY 'end'", terminated: "end"},
		{name: "lines both", clause: " LINES STARTING BY '头' TERMINATED BY '尾'", starting: "头", terminated: "尾"},
		{name: "lines empty", clause: " LINES STARTING BY '' TERMINATED BY ''"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			stmt, err := parserpkg.New().ParseOneStmt("LOAD DATA INFILE 'f' INTO TABLE t" + tc.clause)
			if err != nil {
				t.Fatal(err)
			}
			n := stmt.(*ast.LoadDataStmt)
			if !reflect.DeepEqual(n.LinesInfo, &ast.LinesClause{Starting: tc.starting, Terminated: tc.terminated}) {
				t.Fatalf("LOAD lines = %#v", n.LinesInfo)
			}
			_ = restoreStmt(t, n)
		})
	}
	for _, tc := range []struct {
		name, targets  string
		columns, users int
		ignore         uint64
		set            bool
	}{
		{name: "empty target list", targets: " ()"},
		{name: "column targets", targets: " (`列`, b)", columns: 2, ignore: 2},
		{name: "uservar targets", targets: " (@v, @w)", users: 2},
		{name: "mixed targets and assignments", targets: " (`列`, @v, b)", columns: 2, users: 1, ignore: 18446744073709551615, set: true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parserpkg.New()
			sql := "LOAD DATA INFILE 'f' INTO TABLE t CHARACTER SET utf8mb4"
			if tc.ignore == 2 {
				sql += " IGNORE 2 LINES"
			} else if tc.ignore != 0 {
				sql += " IGNORE 18446744073709551615 LINES"
			}
			sql += tc.targets
			if tc.set {
				sql += " SET b=@v, `列`=DEFAULT"
			}
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			n := stmt.(*ast.LoadDataStmt)
			if n.Columns == nil || len(n.Columns) != tc.columns || n.ColumnsAndUserVars == nil || len(n.ColumnsAndUserVars) != tc.columns+tc.users || n.IgnoreLines != tc.ignore {
				t.Fatalf("LOAD projection = %#v", n)
			}
			columns, users := 0, 0
			for _, target := range n.ColumnsAndUserVars {
				if target.ColumnName != nil {
					if len(target.ColumnName.Parts) != 1 || &n.Columns[columns].Parts[0] != &target.ColumnName.Parts[0] {
						t.Fatalf("LOAD shallow name ownership = %#v", target)
					}
					if raw, err := target.ColumnName.Parts[0].Span.Slice(sql); err != nil || raw != target.ColumnName.Parts[0].Raw {
						t.Fatalf("LOAD column source = %q/%v", raw, err)
					}
					columns++
				} else if target.UserVar != nil {
					users++
				} else {
					t.Fatal("empty LOAD target")
				}
			}
			if columns != tc.columns || users != tc.users {
				t.Fatalf("LOAD target classification = %d/%d", columns, users)
			}
			if tc.columns > 0 && n.Columns[0].Parts[0].Name != "列" {
				t.Fatalf("LOAD column order = %#v", n.Columns)
			}
			if tc.set {
				if len(n.ColumnAssignments) != 2 || n.ColumnAssignments[0] == n.ColumnAssignments[1] {
					t.Fatalf("LOAD assignment ownership = %#v", n.ColumnAssignments)
				}
				for _, a := range n.ColumnAssignments {
					if a.Target == nil || a.Expr == nil {
						t.Fatalf("LOAD assignment = %#v", a)
					}
					if raw, err := a.Span().Slice(sql); err != nil || raw == "" || strings.Contains(raw, "SET") {
						t.Fatalf("LOAD assignment span = %q/%v", raw, err)
					}
				}
			} else if n.ColumnAssignments != nil {
				t.Fatalf("absent LOAD assignments = %#v", n.ColumnAssignments)
			}
			seenUsers, seenAssignments := 0, 0
			if _, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				for _, target := range n.ColumnsAndUserVars {
					if node == target.UserVar {
						seenUsers++
					}
				}
				for _, a := range n.ColumnAssignments {
					if node == a {
						seenAssignments++
					}
				}
				return node, false
			}}); !ok || seenUsers != tc.users || seenAssignments != len(n.ColumnAssignments) {
				t.Fatalf("LOAD Visitor = %d/%d/%v", seenUsers, seenAssignments, ok)
			}
			before := restoreStmt(t, n)
			if strings.Contains(before, "CHARACTER SET") {
				t.Fatalf("ignored LOAD charset became modeled: %s", before)
			}
			if _, err := p.ParseOneStmt("LOAD DATA INFILE 'next' INTO TABLE next (@x) SET a=1"); err != nil {
				t.Fatal(err)
			}
			if restoreStmt(t, n) != before {
				t.Fatal("parser reuse changed retained LOAD targets")
			}
		})
	}
	for _, tc := range []struct {
		name, sql  string
		fieldError bool
	}{
		{name: "invalid missing file", sql: "LOAD DATA INFILE INTO TABLE t"},
		{name: "invalid missing table", sql: "LOAD DATA INFILE 'f' INTO TABLE"},
		{name: "invalid missing assignment", sql: "LOAD DATA INFILE 'f' INTO TABLE t SET a="},
		{name: "invalid multibyte enclosed", sql: "LOAD DATA INFILE 'f' INTO TABLE t FIELDS ENCLOSED BY 'é'", fieldError: true},
		{name: "invalid long enclosed", sql: "LOAD DATA INFILE 'f' INTO TABLE t FIELDS OPTIONALLY ENCLOSED BY 'ab'", fieldError: true},
		{name: "invalid long escaped", sql: "LOAD DATA INFILE 'f' INTO TABLE t FIELDS ESCAPED BY 'ab'", fieldError: true},
		{name: "invalid outfile escaped", sql: "SELECT 1 INTO OUTFILE 'f' FIELDS ESCAPED BY 'ab'", fieldError: true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parserpkg.New()
			_, err := p.ParseOneStmt(tc.sql)
			if err == nil {
				t.Fatalf("accepted %s", tc.sql)
			}
			if tc.fieldError && !strings.Contains(err.Error(), "Field separator argument is not what is expected") {
				t.Fatalf("field diagnostic = %v", err)
			}
			if _, err := p.ParseOneStmt("LOAD DATA LOCAL INFILE 'valid' INTO TABLE t"); err != nil {
				t.Fatal(err)
			}
		})
	}
}

func TestRoutineCharacteristicsConstructionAlignment(t *testing.T) {
	for _, consumer := range []struct {
		name, head, tail string
		alter            bool
	}{
		{name: "function", head: "CREATE FUNCTION `Σ`.`f`() RETURNS INT", tail: " RETURN 1"},
		{name: "row function", head: "CREATE FUNCTION `Σ`.`f`() RETURNS ROW TYPE OF `Σ`.`t`", tail: " RETURN 1"},
		{name: "procedure", head: "CREATE PROCEDURE `Σ`.`f`()", tail: " SELECT 1"},
		{name: "alter function", head: "ALTER FUNCTION `Σ`.`f`", alter: true},
		{name: "alter procedure", head: "ALTER PROCEDURE `Σ`.`f`", alter: true},
	} {
		for _, tc := range []struct {
			name, sql string
			want      ast.RoutineCharacteristics
		}{
			{name: "omitted"},
			{name: "language", sql: "LANGUAGE SQL", want: ast.RoutineCharacteristics{Language: "SQL", LanguageSpecified: true}},
			{name: "deterministic", sql: "DETERMINISTIC", want: ast.RoutineCharacteristics{Deterministic: true, DeterministicSpecified: true}},
			{name: "not deterministic", sql: "NOT DETERMINISTIC", want: ast.RoutineCharacteristics{DeterministicSpecified: true}},
			{name: "contains sql", sql: "CONTAINS SQL", want: ast.RoutineCharacteristics{DataAccess: ast.RoutineDataAccessContainsSQL, DataAccessSpecified: true}},
			{name: "no sql", sql: "NO SQL", want: ast.RoutineCharacteristics{DataAccess: ast.RoutineDataAccessNoSQL, DataAccessSpecified: true}},
			{name: "reads data", sql: "READS SQL DATA", want: ast.RoutineCharacteristics{DataAccess: ast.RoutineDataAccessReadsSQLData, DataAccessSpecified: true}},
			{name: "modifies data", sql: "MODIFIES SQL DATA", want: ast.RoutineCharacteristics{DataAccess: ast.RoutineDataAccessModifiesSQLData, DataAccessSpecified: true}},
			{name: "security definer", sql: "SQL SECURITY DEFINER", want: ast.RoutineCharacteristics{Security: 0, SecuritySpecified: true}},
			{name: "security invoker", sql: "SQL SECURITY INVOKER", want: ast.RoutineCharacteristics{Security: 1, SecuritySpecified: true}},
			{name: "unicode comment", sql: "COMMENT 'é''x'", want: ast.RoutineCharacteristics{Comment: "é'x", CommentSpecified: true}},
			{name: "empty comment", sql: "COMMENT ''", want: ast.RoutineCharacteristics{CommentSpecified: true}},
			{name: "false overrides true", sql: "DETERMINISTIC NOT DETERMINISTIC", want: ast.RoutineCharacteristics{DeterministicSpecified: true}},
			{name: "true overrides false", sql: "NOT DETERMINISTIC DETERMINISTIC", want: ast.RoutineCharacteristics{Deterministic: true, DeterministicSpecified: true}},
			{name: "zero data overrides", sql: "CONTAINS SQL READS SQL DATA MODIFIES SQL DATA NO SQL", want: ast.RoutineCharacteristics{DataAccess: ast.RoutineDataAccessNoSQL, DataAccessSpecified: true}},
			{name: "zero security overrides", sql: "SQL SECURITY INVOKER SQL SECURITY DEFINER", want: ast.RoutineCharacteristics{Security: 0, SecuritySpecified: true}},
			{name: "empty comment overrides", sql: "COMMENT 'first' COMMENT ''", want: ast.RoutineCharacteristics{CommentSpecified: true}},
			{name: "language repeated", sql: "LANGUAGE SQL LANGUAGE SQL", want: ast.RoutineCharacteristics{Language: "SQL", LanguageSpecified: true}},
			{name: "interleaved fields", sql: "COMMENT 'first' NO SQL SQL SECURITY INVOKER NOT DETERMINISTIC LANGUAGE SQL COMMENT 'é' MODIFIES SQL DATA SQL SECURITY DEFINER DETERMINISTIC", want: ast.RoutineCharacteristics{Language: "SQL", LanguageSpecified: true, Deterministic: true, DeterministicSpecified: true, DataAccess: ast.RoutineDataAccessModifiesSQLData, DataAccessSpecified: true, Security: 0, SecuritySpecified: true, Comment: "é", CommentSpecified: true}},
		} {
			t.Run(consumer.name+" "+tc.name, func(t *testing.T) {
				p := parserpkg.New()
				body := consumer.head
				if tc.sql != "" {
					body += " " + tc.sql
				}
				body += consumer.tail
				sql := "/*é*/ " + body
				stmt, err := p.ParseOneStmt(sql)
				if consumer.alter && tc.sql == "" {
					if err == nil || !strings.Contains(err.Error(), "at least one routine characteristic is required") {
						t.Fatalf("empty ALTER diagnostic = %v", err)
					}
					if _, err := p.ParseOneStmt("ALTER FUNCTION valid COMMENT ''"); err != nil {
						t.Fatal(err)
					}
					return
				}
				if err != nil {
					t.Fatal(err)
				}
				var characteristics *ast.RoutineCharacteristics
				var name *ast.TableName
				var routineBody ast.StmtNode
				switch n := stmt.(type) {
				case *ast.CreateFunctionStmt:
					characteristics, name, routineBody = n.Characteristics, n.Name, n.Body
					if (n.ReturnsRowType != nil) != (consumer.name == "row function") {
						t.Fatalf("function return shape = %#v", n)
					}
				case *ast.CreateProcedureStmt:
					characteristics, name, routineBody = n.Characteristics, n.Name, n.Body
				case *ast.AlterFunctionStmt:
					characteristics, name = n.Characteristics, n.Name
				case *ast.AlterProcedureStmt:
					characteristics, name = n.Characteristics, n.Name
				default:
					t.Fatalf("routine root = %T", stmt)
				}
				if characteristics == nil || *characteristics != tc.want || characteristics.HasAny() != (tc.sql != "") {
					t.Fatalf("routine characteristics = %#v, want %#v", characteristics, tc.want)
				}
				if raw, err := stmt.Span().Slice(sql); err != nil || raw != body {
					t.Fatalf("routine root span = %q/%v", raw, err)
				}
				if name == nil || len(name.Name.Parts) != 2 || name.Name.Parts[0].Name != "Σ" || name.Name.Parts[1].Name != "f" {
					t.Fatalf("routine name = %#v", name)
				}
				seenName, seenBody := false, false
				if _, ok := stmt.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) {
					if node == name {
						seenName = true
					}
					if routineBody != nil && node == routineBody {
						seenBody = true
					}
					return node, false
				}}); !ok || !seenName || seenBody != (routineBody != nil) {
					t.Fatalf("routine Visitor = %v/%v/%v", seenName, seenBody, ok)
				}
				before := restoreStmt(t, stmt)
				if _, err := p.ParseOneStmt(before); err != nil {
					t.Fatalf("routine Restore reparse = %v: %s", err, before)
				}
				later, err := p.ParseOneStmt("ALTER FUNCTION later COMMENT 'later'")
				if err != nil {
					t.Fatal(err)
				}
				other := later.(*ast.AlterFunctionStmt).Characteristics
				if other == characteristics || *characteristics != tc.want || restoreStmt(t, stmt) != before {
					t.Fatal("routine parse reuse changed retained characteristics")
				}
				other.Comment = "changed"
				if *characteristics != tc.want {
					t.Fatal("separate routine characteristics share storage")
				}
			})
		}
	}
	for _, tc := range []struct{ name, sql, diagnostic string }{
		{name: "missing function body", sql: "CREATE FUNCTION f() RETURNS INT COMMENT ''", diagnostic: "a function body is required"},
		{name: "missing procedure body", sql: "CREATE PROCEDURE p() DETERMINISTIC", diagnostic: "a procedure body is required"},
		{name: "function prefix guard", sql: "CREATE ALGORITHM=MERGE FUNCTION f() RETURNS INT COMMENT ''", diagnostic: "ALGORITHM and SQL SECURITY are not valid for a function"},
		{name: "procedure prefix guard", sql: "CREATE SQL SECURITY INVOKER PROCEDURE p() COMMENT ''", diagnostic: "ALGORITHM and SQL SECURITY are not valid for a procedure"},
		{name: "invalid comment", sql: "ALTER FUNCTION f COMMENT"},
		{name: "invalid language", sql: "ALTER PROCEDURE p LANGUAGE python"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parserpkg.New()
			if _, err := p.ParseOneStmt(tc.sql); err == nil || (tc.diagnostic != "" && !strings.Contains(err.Error(), tc.diagnostic)) {
				t.Fatalf("routine diagnostic = %v", err)
			}
			if _, err := p.ParseOneStmt("CREATE PROCEDURE valid() COMMENT '' SELECT 1"); err != nil {
				t.Fatal(err)
			}
		})
	}
}

func TestCreateTableConstructionAlignment(t *testing.T) {
	for _, flags := range []bool{false, true} {
		for _, tc := range []struct {
			name, body, query                      string
			columns, constraints, periods, options int
			refer, partition                       bool
			duplicate                              ast.OnDuplicateKeyHandlingType
		}{
			{name: "empty tail"},
			{name: "single column", body: "(a INT)", columns: 1},
			{name: "mixed elements", body: "(a INT, KEY k(a), b TEXT, CONSTRAINT u UNIQUE(b))", columns: 2, constraints: 2},
			{name: "constraint first", body: "(KEY k(a), a INT)", columns: 1, constraints: 1},
			{name: "period", body: "(s DATE, e DATE, PERIOD FOR p(s,e))", columns: 2, periods: 1},
			{name: "like", body: "LIKE `Σ`.`source`", refer: true},
			{name: "parenthesized like", body: "(LIKE `Σ`.`source`)", refer: true},
			{name: "query select", body: "SELECT 1", query: "select"},
			{name: "query as select", body: "AS SELECT 1", query: "select"},
			{name: "query union", body: "AS SELECT 1 UNION SELECT 2", query: "set"},
			{name: "query cte", body: "AS WITH q AS (SELECT 1) SELECT * FROM q", query: "select"},
			{name: "query parentheses", body: "AS (SELECT 1)", query: "tail"},
			{name: "query ignore", body: "IGNORE AS SELECT 1", query: "select", duplicate: ast.OnDuplicateKeyHandlingIgnore},
			{name: "query replace", body: "REPLACE AS SELECT 1", query: "select", duplicate: ast.OnDuplicateKeyHandlingReplace},
			{name: "table options", body: "(a INT) ENGINE=InnoDB COMMENT='é'", columns: 1, options: 2},
			{name: "partition only", body: "(a INT) PARTITION BY HASH(a) PARTITIONS 2", columns: 1, partition: true},
			{name: "options partition", body: "(a INT) ENGINE=InnoDB PARTITION BY HASH(a) PARTITIONS 2", columns: 1, options: 1, partition: true},
			{name: "options query", body: "(a INT) ENGINE=InnoDB IGNORE AS SELECT 1", columns: 1, options: 1, query: "select", duplicate: ast.OnDuplicateKeyHandlingIgnore},
			{name: "partition query", body: "(a INT) PARTITION BY HASH(a) PARTITIONS 2 REPLACE AS SELECT 1", columns: 1, partition: true, query: "select", duplicate: ast.OnDuplicateKeyHandlingReplace},
		} {
			name := tc.name
			if flags {
				name += " flags"
			}
			t.Run(name, func(t *testing.T) {
				p := parserpkg.New()
				body := "CREATE "
				if flags {
					body += "OR REPLACE TEMPORARY "
				}
				body += "TABLE "
				if flags {
					body += "IF NOT EXISTS "
				}
				body += "`Σ`.`T`"
				if tc.body != "" {
					body += " " + tc.body
				}
				sql := "/*é*/ " + body
				stmt, err := p.ParseOneStmt(sql)
				if err != nil {
					t.Fatal(err)
				}
				n := stmt.(*ast.CreateTableStmt)
				if n.Temporary != flags || n.OrReplace != flags || n.IfNotExists != flags || len(n.Columns) != tc.columns || len(n.Constraints) != tc.constraints || len(n.Periods) != tc.periods || len(n.Options) != tc.options || (n.ReferTable != nil) != tc.refer || (n.Partition != nil) != tc.partition || n.OnDuplicate != tc.duplicate {
					t.Fatalf("CREATE TABLE projection = %#v", n)
				}
				if (n.Columns == nil) != (tc.columns == 0) || (n.Constraints == nil) != (tc.constraints == 0) || (n.Periods == nil) != (tc.periods == 0) {
					t.Fatalf("CREATE TABLE child nilness = %#v", n)
				}
				if raw, err := n.Span().Slice(sql); err != nil || raw != body {
					t.Fatalf("CREATE TABLE span = %q/%v", raw, err)
				}
				table := n.Table.(*ast.TableName)
				if len(table.Name.Parts) != 2 || table.Name.Parts[0].Name != "Σ" || table.Name.Parts[1].Name != "T" {
					t.Fatalf("CREATE TABLE name = %#v", table)
				}
				for _, part := range table.Name.Parts {
					if raw, err := part.Span.Slice(sql); err != nil || raw != part.Raw || part.Quote != lex.QuoteBacktick {
						t.Fatalf("CREATE TABLE spelling = %#v/%q/%v", part, raw, err)
					}
				}
				if tc.refer && (n.ReferTable == table || len(n.ReferTable.Name.Parts) != 2 || n.ReferTable.Name.Parts[1].Name != "source") {
					t.Fatalf("LIKE source ownership = %#v", n.ReferTable)
				}
				switch tc.query {
				case "":
					if n.Query != nil {
						t.Fatalf("unexpected query = %T", n.Query)
					}
				case "select":
					if _, ok := n.Query.(*ast.SelectStmt); !ok {
						t.Fatalf("SELECT child = %T", n.Query)
					}
				case "set":
					if _, ok := n.Query.(*ast.SetOprStmt); !ok {
						t.Fatalf("set child = %T", n.Query)
					}
				case "tail":
					tail, ok := n.Query.(*ast.QueryTailStmt)
					if !ok || !tail.Parenthesized {
						t.Fatalf("parenthesized child = %#v", n.Query)
					}
					if _, ok := tail.Query.(*ast.SelectStmt); !ok {
						t.Fatalf("parenthesized SELECT = %T", tail.Query)
					}
				}
				children := []ast.Node{n.Table}
				for _, col := range n.Columns {
					children = append(children, col)
				}
				for _, c := range n.Constraints {
					children = append(children, c)
				}
				for _, period := range n.Periods {
					children = append(children, period)
				}
				for _, opt := range n.Options {
					children = append(children, opt)
				}
				if n.Query != nil {
					children = append(children, n.Query)
				}
				if n.ReferTable != nil {
					children = append(children, n.ReferTable)
				}
				if n.Partition != nil {
					children = append(children, n.Partition)
				}
				seen := make([]int, len(children))
				if _, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) {
					for i, child := range children {
						if node == child {
							seen[i]++
						}
					}
					return node, false
				}}); !ok {
					t.Fatal("CREATE TABLE Visitor aborted")
				}
				for i, count := range seen {
					if count != 1 {
						t.Fatalf("CREATE TABLE child %d visited %d times", i, count)
					}
				}
				before := restoreStmt(t, n)
				if _, err := p.ParseOneStmt(before); err != nil {
					t.Fatalf("CREATE TABLE Restore reparse = %v: %s", err, before)
				}
				if _, err := p.ParseOneStmt("CREATE TABLE later (z INT)"); err != nil {
					t.Fatal(err)
				}
				if restoreStmt(t, n) != before || len(n.Columns) != tc.columns || n.Table != table {
					t.Fatal("CREATE TABLE retained AST changed on reuse")
				}
			})
		}
	}
	for _, tc := range []struct{ name, sql, diagnostic string }{
		{name: "invalid table name", sql: "CREATE TABLE"},
		{name: "invalid empty definitions", sql: "CREATE TABLE t ()"},
		{name: "invalid column type", sql: "CREATE TABLE t (a)"},
		{name: "invalid missing query", sql: "CREATE TABLE t AS SELECT"},
		{name: "invalid partition", sql: "CREATE TABLE t (a INT) PARTITION BY HASH("},
		{name: "invalid period qualification", sql: "CREATE TABLE t (a DATE,b DATE,PERIOD FOR p(t.a,b))", diagnostic: "PERIOD FOR requires two unqualified column names"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parserpkg.New()
			if _, err := p.ParseOneStmt(tc.sql); err == nil || (tc.diagnostic != "" && !strings.Contains(err.Error(), tc.diagnostic)) {
				t.Fatalf("CREATE TABLE diagnostic = %v", err)
			}
			if _, err := p.ParseOneStmt("CREATE TABLE valid (a INT)"); err != nil {
				t.Fatal(err)
			}
		})
	}
}
func TestTableOptionConstructionAlignment(t *testing.T) {
	// Source-derived expectations; the parent must characterize the sealed B06 baseline.
	restore := func(t *testing.T, node ast.Node) string {
		t.Helper()
		var out strings.Builder
		if err := node.Restore(dformat.NewRestoreCtx(dformat.DefaultRestoreFlags, &out)); err != nil {
			t.Fatal(err)
		}
		return out.String()
	}
	for _, tc := range []struct {
		name, source, restored, text string
		tp                           ast.TableOptionType
		number                       uint64
	}{
		{name: "engine bare", source: "ENGINE InnoDB", restored: "ENGINE = InnoDB", tp: ast.TableOptionEngine, text: "InnoDB"},
		{name: "engine equals", source: "ENGINE = 'InnoDB'", restored: "ENGINE = InnoDB", tp: ast.TableOptionEngine, text: "InnoDB"},
		{name: "engine empty", source: "ENGINE = ''", restored: "ENGINE = ''", tp: ast.TableOptionEngine},
		{name: "charset", source: "DEFAULT CHARACTER SET = LATIN1", restored: "DEFAULT CHARACTER SET = latin1", tp: ast.TableOptionCharset, text: "latin1"},
		{name: "charset quoted", source: "CHARSET 'latin1'", restored: "DEFAULT CHARACTER SET = latin1", tp: ast.TableOptionCharset, text: "latin1"},
		{name: "collation", source: "DEFAULT COLLATE = LATIN1_BIN", restored: "DEFAULT COLLATE = latin1_bin", tp: ast.TableOptionCollate, text: "latin1_bin"},
		{name: "auto increment max", source: "AUTO_INCREMENT = 18446744073709551615", restored: "AUTO_INCREMENT = 18446744073709551615", tp: ast.TableOptionAutoIncrement, number: 18446744073709551615},
		{name: "comment decoded", source: "COMMENT = 'a''字'", restored: "COMMENT = 'a''字'", tp: ast.TableOptionComment, text: "a'字"},
		{name: "average", source: "AVG_ROW_LENGTH 8", restored: "AVG_ROW_LENGTH = 8", tp: ast.TableOptionAvgRowLength, number: 8},
		{name: "connection", source: "CONNECTION = 'x'", restored: "CONNECTION = 'x'", tp: ast.TableOptionConnection, text: "x"},
		{name: "checksum zero", source: "CHECKSUM 0", restored: "CHECKSUM = 0", tp: ast.TableOptionCheckSum},
		{name: "password empty", source: "PASSWORD ''", restored: "PASSWORD = ''", tp: ast.TableOptionPassword},
		{name: "compression", source: "COMPRESSION 'lz4'", restored: "COMPRESSION = 'lz4'", tp: ast.TableOptionCompression, text: "lz4"},
		{name: "key block", source: "KEY_BLOCK_SIZE 1024", restored: "KEY_BLOCK_SIZE = 1024", tp: ast.TableOptionKeyBlockSize, number: 1024},
		{name: "maximum rows", source: "MAX_ROWS 9", restored: "MAX_ROWS = 9", tp: ast.TableOptionMaxRows, number: 9},
		{name: "minimum rows", source: "MIN_ROWS 2", restored: "MIN_ROWS = 2", tp: ast.TableOptionMinRows, number: 2},
		{name: "delay key write", source: "DELAY_KEY_WRITE 1", restored: "DELAY_KEY_WRITE = 1", tp: ast.TableOptionDelayKeyWrite, number: 1},
		{name: "row format", source: "ROW_FORMAT = DYNAMIC", restored: "ROW_FORMAT = DYNAMIC", tp: ast.TableOptionRowFormat, number: ast.RowFormatDynamic},
		{name: "tokudb row format", source: "ROW_FORMAT TOKUDB_FAST", restored: "ROW_FORMAT = TOKUDB_FAST", tp: ast.TableOptionRowFormat, number: ast.TokuDBRowFormatFast},
		{name: "stats default", source: "STATS_PERSISTENT = DEFAULT", restored: "STATS_PERSISTENT = DEFAULT", tp: ast.TableOptionStatsPersistent, text: "DEFAULT"},
		{name: "stats zero", source: "STATS_PERSISTENT 0", restored: "STATS_PERSISTENT = 0", tp: ast.TableOptionStatsPersistent},
		{name: "stats max", source: "STATS_PERSISTENT = 18446744073709551615", restored: "STATS_PERSISTENT = 18446744073709551615", tp: ast.TableOptionStatsPersistent, number: 18446744073709551615},
		{name: "shard bits", source: "SHARD_ROW_ID_BITS 4", restored: "SHARD_ROW_ID_BITS = 4", tp: ast.TableOptionShardRowID, number: 4},
		{name: "pack default", source: "PACK_KEYS DEFAULT", restored: "PACK_KEYS = DEFAULT", tp: ast.TableOptionPackKeys, text: "DEFAULT"},
		{name: "pack zero", source: "PACK_KEYS = 0", restored: "PACK_KEYS = 0", tp: ast.TableOptionPackKeys},
		{name: "pack one", source: "PACK_KEYS 1", restored: "PACK_KEYS = 1", tp: ast.TableOptionPackKeys, number: 1},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := "/* 表选项 */ CREATE TABLE `表` (`列` INT) " + tc.source
			stmt := mustParseOne(t, sql).(*ast.CreateTableStmt)
			if len(stmt.Options) != 1 || stmt.Partition != nil {
				t.Fatalf("options=%#v partition=%#v", stmt.Options, stmt.Partition)
			}
			option := stmt.Options[0]
			if option == nil || option.Tp != tc.tp || option.StrValue != tc.text || option.UintValue != tc.number || option.Text() != "" {
				t.Fatalf("option=%#v", option)
			}
			start := strings.Index(sql, tc.source)
			if option.Span() != (loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(len(sql))}) {
				t.Fatalf("span=%v source=%q", option.Span(), tc.source)
			}
			if got := restore(t, option); got != tc.restored {
				t.Fatalf("restore=%q want=%q", got, tc.restored)
			}
			if got := restoreStmt(t, stmt); got != "CREATE TABLE `表` (`列` INT) "+tc.restored {
				t.Fatalf("statement restore=%q", got)
			}
			mustParseOne(t, restoreStmt(t, stmt))
			entered := 0
			if got, ok := option.Accept(syntaxVisitor{enter: func(n ast.Node) (ast.Node, bool) {
				entered++
				if n != option {
					t.Fatalf("visitor received %T", n)
				}
				return n, true
			}}); !ok || got != option || entered != 1 {
				t.Fatalf("leaf visitor=%T ok=%v entered=%d", got, ok, entered)
			}
		})
	}
	for _, tc := range []struct {
		name, source, restored, text string
		tp                           ast.TableOptionType
	}{
		{name: "partition comment", source: "COMMENT = 'a''字'", restored: "COMMENT = 'a''字'", text: "a'字", tp: ast.TableOptionComment},
		{name: "partition engine", source: "ENGINE = `InnoDB`", restored: "ENGINE = InnoDB", text: "InnoDB", tp: ast.TableOptionEngine},
		{name: "partition tablespace", source: "TABLESPACE `空``间`", restored: "TABLESPACE = `空``间`", text: "空`间", tp: ast.TableOptionTablespace},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := "/* 分区 */ CREATE TABLE t(a INT) PARTITION BY RANGE(a) (PARTITION `分` VALUES LESS THAN (10) " + tc.source + ")"
			stmt := mustParseOne(t, sql).(*ast.CreateTableStmt)
			if stmt.Options != nil || stmt.Partition == nil || len(stmt.Partition.Definitions) != 1 {
				t.Fatalf("table options=%#v partition=%#v", stmt.Options, stmt.Partition)
			}
			def := stmt.Partition.Definitions[0]
			if def.Name.Name != "分" || def.Name.Raw != "`分`" || def.Name.Quote != lex.QuoteBacktick || len(def.Options) != 1 {
				t.Fatalf("definition=%#v", def)
			}
			option := def.Options[0]
			if option.Tp != tc.tp || option.StrValue != tc.text || option.UintValue != 0 {
				t.Fatalf("option=%#v", option)
			}
			if raw, err := option.Span().Slice(sql); err != nil || raw != tc.source {
				t.Fatalf("option span=%q error=%v", raw, err)
			}
			if got := restore(t, option); got != tc.restored {
				t.Fatalf("restore=%q want=%q", got, tc.restored)
			}
			mustParseOne(t, restoreStmt(t, stmt))
			assertVisitorControls(t, def, func(n ast.Node) bool { return n == option })
			replacement := *option
			replacement.StrValue = "replacement"
			if _, ok := def.Accept(syntaxVisitor{enter: func(n ast.Node) (ast.Node, bool) {
				if n == option {
					return &replacement, false
				}
				return n, false
			}}); !ok || def.Options[0] != &replacement {
				t.Fatal("partition option replacement was not written back")
			}
		})
	}
	t.Run("duplicates ownership and retained reuse", func(t *testing.T) {
		const sql = "/* 原 */ CREATE TABLE t(a INT) COMMENT 'first', COMMENT 'second' PARTITION BY RANGE(a) (PARTITION p VALUES LESS THAN (1) COMMENT 'part' COMMENT 'again', PARTITION q VALUES LESS THAN (2))"
		p := parserpkg.New()
		node, err := p.ParseOneStmt(sql)
		if err != nil {
			t.Fatal(err)
		}
		stmt := node.(*ast.CreateTableStmt)
		if len(stmt.Options) != 2 || stmt.Partition == nil || len(stmt.Partition.Definitions) != 2 {
			t.Fatalf("options=%#v partition=%#v", stmt.Options, stmt.Partition)
		}
		left, right := stmt.Options[0], stmt.Options[1]
		defs := stmt.Partition.Definitions
		if left == right || left.StrValue != "first" || right.StrValue != "second" || len(defs[0].Options) != 2 || defs[1].Options != nil || defs[0].Options[0] == left {
			t.Fatalf("options=%#v definitions=%#v", stmt.Options, defs)
		}
		before, span := restoreStmt(t, stmt), left.Span()
		if _, err := p.ParseOneStmt("CREATE TABLE t(a INT) ENGINE ="); err == nil {
			t.Fatal("accepted missing engine")
		}
		other, err := p.ParseOneStmt("CREATE TABLE u(b INT) COMMENT 'other'")
		if err != nil || other.(*ast.CreateTableStmt).Options[0] == left || restoreStmt(t, stmt) != before || left.Span() != span {
			t.Fatalf("retained AST changed, error=%v", err)
		}
		assertVisitorControls(t, stmt, func(n ast.Node) bool { return n == left })
		replacement := *left
		replacement.StrValue = "changed"
		if _, ok := stmt.Accept(syntaxVisitor{enter: func(n ast.Node) (ast.Node, bool) {
			if n == left {
				return &replacement, false
			}
			return n, false
		}}); !ok || stmt.Options[0] != &replacement || right.StrValue != "second" || defs[0].Options[0].StrValue != "part" {
			t.Fatal("option ownership or replacement changed")
		}
	})
	for _, tc := range []struct {
		name string
		node ast.Node
	}{
		{name: "reject wrong option replacement", node: &ast.ColumnOption{}},
		{name: "reject nil option replacement", node: (*ast.TableOption)(nil)},
	} {
		t.Run(tc.name, func(t *testing.T) {
			option := mustParseOne(t, "CREATE TABLE t(a INT) ENGINE InnoDB").(*ast.CreateTableStmt).Options[0]
			if _, ok := option.Accept(syntaxVisitor{enter: func(ast.Node) (ast.Node, bool) { return tc.node, false }}); ok {
				t.Fatal("invalid concrete replacement was accepted")
			}
			if _, ok := option.Accept(syntaxVisitor{leave: func(n ast.Node) (ast.Node, bool) { return n, false }}); ok {
				t.Fatal("leaf rejection was ignored")
			}
		})
	}
	for _, tc := range []struct{ name, source, message string }{
		{name: "missing engine diagnostic", source: "CREATE TABLE t(a INT) ENGINE =", message: "line 1 column 30 near \"\" "},
		{name: "missing comment diagnostic", source: "CREATE TABLE t(a INT) COMMENT =", message: "line 1 column 31 near \"\" "},
		{name: "missing stats diagnostic", source: "CREATE TABLE t(a INT) STATS_PERSISTENT =", message: "line 1 column 40 near \"\" "},
		{name: "missing pack diagnostic", source: "CREATE TABLE t(a INT) PACK_KEYS =", message: "line 1 column 33 near \"\" "},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parserpkg.New()
			node, err := p.ParseOneStmt(tc.source)
			if node != nil || err == nil || err.Error() != tc.message {
				t.Fatalf("node=%T error=%v want=%q", node, err, tc.message)
			}
			// The native scanner exposes position in Message and no structured Span/SQLSTATE.
			chain, ok := err.(interface {
				Cause() error
				Unwrap() error
			})
			if !ok || reflect.TypeOf(err).String() != "*errors.withStack" {
				t.Fatalf("syntax error carrier=%T", err)
			}
			cause := chain.Cause()
			if cause == nil || chain.Unwrap() != cause || cause.Error() != tc.message {
				t.Fatalf("cause=%#v", cause)
			}
			if reflect.TypeOf(cause).String() != "*errors.errorString" {
				t.Fatalf("cause type=%T", cause)
			}
			if _, ok := cause.(*mysql.Error); ok {
				t.Fatal("syntax failure unexpectedly gained a MySQL SQLSTATE carrier")
			}
			if _, err := p.ParseOneStmt("CREATE TABLE recovered(a INT) ENGINE InnoDB"); err != nil {
				t.Fatal(err)
			}
		})
	}
}
func TestColumnConstructionAlignment(t *testing.T) {
	// Source-derived expectations; the parent must characterize the sealed B06 baseline.
	restore := func(t *testing.T, node ast.Node) string {
		t.Helper()
		var out strings.Builder
		if err := node.Restore(dformat.NewRestoreCtx(dformat.DefaultRestoreFlags, &out)); err != nil {
			t.Fatal(err)
		}
		return out.String()
	}
	checkName := func(t *testing.T, name ast.QualifiedName, sql string, raws ...string) {
		t.Helper()
		if len(name.Parts) != len(raws) {
			t.Fatalf("name=%#v want=%q", name, raws)
		}
		for i, raw := range raws {
			part := name.Parts[i]
			start := strings.Index(sql, raw)
			decoded := strings.ReplaceAll(strings.Trim(raw, "`"), "``", "`")
			if part.Name != decoded || part.Raw != raw || part.Quote != lex.QuoteBacktick || part.Span != (loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(raw))}) {
				t.Fatalf("part=%#v raw=%q", part, raw)
			}
		}
		first := strings.Index(sql, raws[0])
		last := strings.Index(sql, raws[len(raws)-1]) + len(raws[len(raws)-1])
		if name.Span != (loc.Span{Start: loc.ByteOffset(first), End: loc.ByteOffset(last)}) {
			t.Fatalf("name span=%v", name.Span)
		}
	}
	for _, tc := range []struct {
		name, typ, source, restored, expression, text string
		tp                                            ast.ColumnOptionType
	}{
		{name: "not null", typ: "INT", source: "NOT NULL", restored: "NOT NULL", tp: ast.ColumnOptionNotNull},
		{name: "explicit null", typ: "INT", source: "NULL", restored: "NULL", tp: ast.ColumnOptionNull},
		{name: "auto increment", typ: "INT", source: "AUTO_INCREMENT", restored: "AUTO_INCREMENT", tp: ast.ColumnOptionAutoIncrement},
		{name: "primary key", typ: "INT", source: "PRIMARY KEY", restored: "PRIMARY KEY", tp: ast.ColumnOptionPrimaryKey},
		{name: "key synonym", typ: "INT", source: "KEY", restored: "PRIMARY KEY", tp: ast.ColumnOptionPrimaryKey},
		{name: "unique", typ: "INT", source: "UNIQUE", restored: "UNIQUE KEY", tp: ast.ColumnOptionUniqKey},
		{name: "unique key", typ: "INT", source: "UNIQUE KEY", restored: "UNIQUE KEY", tp: ast.ColumnOptionUniqKey},
		{name: "default raw integer", typ: "INT", source: "DEFAULT 01", restored: "DEFAULT 1", tp: ast.ColumnOptionDefaultValue, expression: "integer"},
		{name: "on update", typ: "TIMESTAMP", source: "ON UPDATE CURRENT_TIMESTAMP(3)", restored: "ON UPDATE CURRENT_TIMESTAMP(3)", tp: ast.ColumnOptionOnUpdate, expression: "function"},
		{name: "comment literal", typ: "INT", source: "COMMENT 'a''字'", restored: "COMMENT 'a''字'", tp: ast.ColumnOptionComment, expression: "string"},
		{name: "column check", typ: "INT", source: "CHECK (1 > 0)", restored: "CHECK (1>0)", tp: ast.ColumnOptionCheck, expression: "binary"},
		{name: "reference", typ: "INT", source: "REFERENCES `父`(`键`)", restored: "REFERENCES `父`(`键`)", tp: ast.ColumnOptionReference, expression: "reference"},
		{name: "collation", typ: "INT", source: "COLLATE LATIN1_BIN", restored: "COLLATE latin1_bin", tp: ast.ColumnOptionCollate, text: "latin1_bin"},
		{name: "visible", typ: "INT", source: "VISIBLE", restored: "VISIBLE", tp: ast.ColumnOptionVisible},
		{name: "invisible", typ: "INT", source: "INVISIBLE", restored: "INVISIBLE", tp: ast.ColumnOptionInvisible},
		{name: "srid raw integer", typ: "POINT", source: "SRID 04326", restored: "SRID 4326", tp: ast.ColumnOptionSRID, expression: "srid"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := "/* 列选项 */ CREATE TABLE `表` (`列``名` " + tc.typ + " " + tc.source + ")"
			stmt := mustParseOne(t, sql).(*ast.CreateTableStmt)
			column := stmt.Columns[0].(*ast.ColumnDef)
			checkName(t, column.Name, sql, "`列``名`")
			if _, ok := column.Type.(*ast.TypeName); !ok || len(column.Options) != 1 {
				t.Fatalf("column=%#v", column)
			}
			option := column.Options[0]
			if option == nil || option.Tp != tc.tp || option.Stored || option.StrValue != tc.text || option.Text() != "" {
				t.Fatalf("option=%#v", option)
			}
			if raw, err := option.Span().Slice(sql); err != nil || raw != tc.source {
				t.Fatalf("option raw=%q error=%v", raw, err)
			}
			if got := restore(t, option); got != tc.restored {
				t.Fatalf("restore=%q want=%q", got, tc.restored)
			}
			if (option.Refer != nil) != (tc.expression == "reference") || (option.Expr != nil) != (tc.expression != "" && tc.expression != "reference") {
				t.Fatalf("expression=%T reference=%T", option.Expr, option.Refer)
			}
			switch tc.expression {
			case "integer", "string", "srid":
				literal, ok := option.Expr.(*ast.LiteralExpr)
				if !ok {
					t.Fatalf("literal=%T", option.Expr)
				}
				raw, value, kind, quote := "01", "1", pkast.LiteralInteger, lex.QuoteUnquoted
				if tc.expression == "string" {
					raw, value, kind, quote = "'a''字'", "a'字", pkast.LiteralString, lex.QuoteSingle
				}
				if tc.expression == "srid" {
					raw, value = "04326", "4326"
				}
				if literal.Raw != raw || literal.Value != value || literal.Kind != kind || literal.Quote != quote {
					t.Fatalf("literal=%#v", literal)
				}
				if got, err := literal.Span().Slice(sql); err != nil || got != raw {
					t.Fatalf("literal span=%q error=%v", got, err)
				}
			case "function":
				fn, ok := option.Expr.(*ast.FuncCallExpr)
				if !ok || len(fn.Args) != 1 || len(fn.Name.Parts) != 1 || fn.Name.Parts[0].Name != "CURRENT_TIMESTAMP" {
					t.Fatalf("function=%#v", option.Expr)
				}
				if raw, err := fn.Span().Slice(sql); err != nil || raw != "CURRENT_TIMESTAMP(3)" {
					t.Fatalf("function span=%q error=%v", raw, err)
				}
			case "binary":
				binary, ok := option.Expr.(*ast.BinaryOperationExpr)
				if !ok || binary.Left == nil || binary.Right == nil {
					t.Fatalf("check=%T", option.Expr)
				}
				if raw, err := binary.Span().Slice(sql); err != nil || raw != "1 > 0" {
					t.Fatalf("check span=%q error=%v", raw, err)
				}
			case "reference":
				ref, ok := option.Refer.(*ast.ReferenceDef)
				if !ok || len(ref.Columns) != 1 || ref.OnDelete == nil || ref.OnUpdate == nil || ref.OnDelete.ReferOpt != ast.ReferOptionNoOption || ref.OnUpdate.ReferOpt != ast.ReferOptionNoOption {
					t.Fatalf("reference=%#v", option.Refer)
				}
				checkName(t, ref.Table.(*ast.TableName).Name, sql, "`父`")
				checkName(t, ref.Columns[0].(*ast.IndexKeyPart).Column, sql, "`键`")
				if raw, err := ref.Span().Slice(sql); err != nil || raw != tc.source {
					t.Fatalf("reference span=%q error=%v", raw, err)
				}
			}
			if got := restoreStmt(t, stmt); got != "CREATE TABLE `表` (`列``名` "+tc.typ+" "+tc.restored+")" {
				t.Fatalf("statement restore=%q", got)
			}
			mustParseOne(t, restoreStmt(t, stmt))
			if got, ok := option.Accept(syntaxVisitor{}); !ok || got != option {
				t.Fatalf("concrete visitor=%T ok=%v", got, ok)
			}
		})
	}
	for _, tc := range []struct {
		name, prefix, storage string
		stored                bool
	}{
		{name: "generated implicit virtual", prefix: "AS"},
		{name: "generated explicit virtual", prefix: "GENERATED ALWAYS AS", storage: " VIRTUAL"},
		{name: "generated stored", prefix: "GENERATED ALWAYS AS", storage: " STORED", stored: true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			const expression = "`基` /* 中 */ + 01"
			optionSQL := tc.prefix + "( /* 前 */ " + expression + " \t )" + tc.storage
			sql := "/* 多字节前缀 */ CREATE TABLE `表` (`生成列` INT " + optionSQL + ")"
			p := parserpkg.New()
			node, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			stmt := node.(*ast.CreateTableStmt)
			option := stmt.Columns[0].(*ast.ColumnDef).Options[0]
			binary, ok := option.Expr.(*ast.BinaryOperationExpr)
			if !ok || option.Tp != ast.ColumnOptionGenerated || option.Stored != tc.stored || option.Refer != nil || option.StrValue != "" || binary.Text() != expression {
				t.Fatalf("generated=%#v expression=%#v", option, option.Expr)
			}
			start := strings.Index(sql, expression)
			if binary.Span() != (loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(expression))}) {
				t.Fatalf("expression span=%v", binary.Span())
			}
			if raw, err := option.Span().Slice(sql); err != nil || raw != optionSQL {
				t.Fatalf("option span=%q error=%v", raw, err)
			}
			left, ok := binary.Left.(*ast.ColumnRef)
			if !ok {
				t.Fatalf("left=%T", binary.Left)
			}
			checkName(t, left.Name, sql, "`基`")
			right, ok := binary.Right.(*ast.LiteralExpr)
			if !ok || right.Raw != "01" || right.Value != "1" || right.Kind != pkast.LiteralInteger {
				t.Fatalf("right=%#v", binary.Right)
			}
			if raw, err := right.Span().Slice(sql); err != nil || raw != "01" {
				t.Fatalf("right span=%q error=%v", raw, err)
			}
			storage := " VIRTUAL"
			if tc.stored {
				storage = " STORED"
			}
			if got := restore(t, option); got != "GENERATED ALWAYS AS(`基`+1)"+storage {
				t.Fatalf("generated restore=%q", got)
			}
			before, span := restoreStmt(t, stmt), binary.Span()
			if _, err := p.ParseOneStmt("CREATE TABLE broken(a INT AS ())"); err == nil {
				t.Fatal("accepted empty generated expression")
			}
			if _, err := p.ParseOneStmt("CREATE TABLE fresh(a INT AS (2) STORED)"); err != nil || binary.Text() != expression || binary.Span() != span || restoreStmt(t, stmt) != before {
				t.Fatalf("retained generated expression changed, error=%v", err)
			}
			mustParseOne(t, before)
			assertVisitorControls(t, option, func(n ast.Node) bool { return n == binary })
		})
	}
	for _, tc := range []struct {
		name, source, restored, position, old, next, value string
		tp                                                 ast.AlterTableType
		columns                                            int
		refer                                              ast.ReferOptionType
	}{
		{name: "add synthetic position", source: "ADD COLUMN `新` INT", restored: "ADD COLUMN `新` INT", tp: ast.AlterTableAddColumns, columns: 1, position: "synthetic"},
		{name: "add first", source: "ADD `新` INT FIRST", restored: "ADD COLUMN `新` INT FIRST", tp: ast.AlterTableAddColumns, columns: 1, position: "FIRST"},
		{name: "add after", source: "ADD COLUMN `新` INT AFTER `前`", restored: "ADD COLUMN `新` INT AFTER `前`", tp: ast.AlterTableAddColumns, columns: 1, position: "AFTER `前`"},
		{name: "add column list", source: "ADD (`新` INT, `另` INT)", restored: "ADD COLUMN (`新` INT, `另` INT)", tp: ast.AlterTableAddColumns, columns: 2},
		{name: "drop column", source: "DROP `旧`", restored: "DROP COLUMN `旧`", tp: ast.AlterTableDropColumn, old: "`旧`"},
		{name: "drop restrict", source: "DROP COLUMN `旧` RESTRICT", restored: "DROP COLUMN `旧` RESTRICT", tp: ast.AlterTableDropColumn, old: "`旧`", refer: ast.ReferOptionRestrict},
		{name: "drop cascade", source: "DROP COLUMN `旧` CASCADE", restored: "DROP COLUMN `旧` CASCADE", tp: ast.AlterTableDropColumn, old: "`旧`", refer: ast.ReferOptionCascade},
		{name: "modify synthetic position", source: "MODIFY `新` INT", restored: "MODIFY COLUMN `新` INT", tp: ast.AlterTableModifyColumn, columns: 1, position: "synthetic"},
		{name: "modify first", source: "MODIFY COLUMN `新` INT FIRST", restored: "MODIFY COLUMN `新` INT FIRST", tp: ast.AlterTableModifyColumn, columns: 1, position: "FIRST"},
		{name: "modify after", source: "MODIFY COLUMN `新` INT AFTER `前`", restored: "MODIFY COLUMN `新` INT AFTER `前`", tp: ast.AlterTableModifyColumn, columns: 1, position: "AFTER `前`"},
		{name: "change synthetic position", source: "CHANGE `旧` `新` INT", restored: "CHANGE COLUMN `旧` `新` INT", tp: ast.AlterTableChangeColumn, old: "`旧`", columns: 1, position: "synthetic"},
		{name: "change after", source: "CHANGE COLUMN `旧` `新` INT AFTER `前`", restored: "CHANGE COLUMN `旧` `新` INT AFTER `前`", tp: ast.AlterTableChangeColumn, old: "`旧`", columns: 1, position: "AFTER `前`"},
		{name: "alter set raw default", source: "ALTER COLUMN `旧` SET DEFAULT 01", restored: "ALTER COLUMN `旧` SET DEFAULT 1", tp: ast.AlterTableAlterColumn, old: "`旧`", value: "1"},
		{name: "alter set null default", source: "ALTER `旧` SET DEFAULT NULL", restored: "ALTER COLUMN `旧` SET DEFAULT NULL", tp: ast.AlterTableAlterColumn, old: "`旧`", value: "NULL"},
		{name: "alter set signed default", source: "ALTER `旧` SET DEFAULT -2", restored: "ALTER COLUMN `旧` SET DEFAULT -2", tp: ast.AlterTableAlterColumn, old: "`旧`", value: "-2"},
		{name: "alter drop default", source: "ALTER COLUMN `旧` DROP DEFAULT", restored: "ALTER COLUMN `旧` DROP DEFAULT", tp: ast.AlterTableAlterColumn, old: "`旧`"},
		{name: "rename qualified columns", source: "RENAME COLUMN `库`.`旧` TO `别`.`新`", restored: "RENAME COLUMN `库`.`旧` TO `别`.`新`", tp: ast.AlterTableRenameColumn, old: "`库`.`旧`", next: "`别`.`新`"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := "/* 列操作 */ ALTER TABLE `表` " + tc.source
			stmt := mustParseOne(t, sql).(*ast.AlterTableStmt)
			if len(stmt.Specs) != 1 {
				t.Fatalf("specs=%#v", stmt.Specs)
			}
			spec := stmt.Specs[0]
			if spec.Tp != tc.tp || len(spec.NewColumns) != tc.columns || (spec.NewColumns == nil) != (tc.columns == 0) || spec.ReferOpt != tc.refer || spec.Options != nil || spec.Constraint != nil || spec.NewTable != nil || spec.IfExists || spec.CharsetConvert {
				t.Fatalf("spec=%#v", spec)
			}
			if raw, err := spec.Span().Slice(sql); err != nil || raw != tc.source {
				t.Fatalf("spec span=%q error=%v", raw, err)
			}
			for i, column := range spec.NewColumns {
				raw := "`新`"
				if i == 1 {
					raw = "`另`"
				}
				checkName(t, column.Name, sql, raw)
				if column.Options == nil || len(column.Options) != 0 {
					t.Fatalf("empty column options=%#v", column.Options)
				}
				if got, err := column.Span().Slice(sql); err != nil || got != raw+" INT" {
					t.Fatalf("column span=%q error=%v", got, err)
				}
			}
			if tc.columns == 2 && spec.NewColumns[0] == spec.NewColumns[1] {
				t.Fatal("column list lost ownership")
			}
			for _, target := range []struct {
				name *ast.QualifiedName
				raw  string
			}{{name: spec.OldColumnName, raw: tc.old}, {name: spec.NewColumnName, raw: tc.next}} {
				if (target.name == nil) != (target.raw == "") {
					t.Fatalf("target=%#v want=%q", target.name, target.raw)
				}
				if target.name != nil {
					checkName(t, *target.name, sql, strings.Split(target.raw, ".")...)
				}
			}
			if tc.position == "" {
				if spec.Position != nil {
					t.Fatalf("unexpected position=%#v", spec.Position)
				}
			} else {
				position := spec.Position
				if position == nil {
					t.Fatal("missing position node")
				}
				switch tc.position {
				case "synthetic":
					if position.Tp != ast.ColumnPositionNone || position.RelativeColumn != nil || position.Span() != loc.InvalidSpan() || restore(t, position) != "" {
						t.Fatalf("synthetic position=%#v span=%v", position, position.Span())
					}
				case "FIRST":
					if position.Tp != ast.ColumnPositionFirst || position.RelativeColumn != nil {
						t.Fatalf("first=%#v", position)
					}
				default:
					if position.Tp != ast.ColumnPositionAfter || position.RelativeColumn == nil {
						t.Fatalf("after=%#v", position)
					}
					checkName(t, *position.RelativeColumn, sql, "`前`")
				}
				if tc.position != "synthetic" {
					if raw, err := position.Span().Slice(sql); err != nil || raw != tc.position || restore(t, position) != tc.position {
						t.Fatalf("position raw=%q error=%v", raw, err)
					}
				}
			}
			if (spec.Default == nil) != (tc.value == "") {
				t.Fatalf("default=%T value=%q", spec.Default, tc.value)
			}
			if spec.Default != nil {
				if got := restore(t, spec.Default); got != tc.value {
					t.Fatalf("default=%q want=%q", got, tc.value)
				}
				switch tc.value {
				case "1", "NULL":
					if _, ok := spec.Default.(*ast.LiteralExpr); !ok {
						t.Fatalf("default=%T", spec.Default)
					}
				case "-2":
					if _, ok := spec.Default.(*ast.UnaryOperationExpr); !ok {
						t.Fatalf("signed default=%T", spec.Default)
					}
				}
			}
			if got := restoreStmt(t, stmt); got != "ALTER TABLE `表` "+tc.restored {
				t.Fatalf("restore=%q", got)
			}
			mustParseOne(t, restoreStmt(t, stmt))
			if got, ok := spec.Accept(syntaxVisitor{}); !ok || got != spec {
				t.Fatalf("concrete spec visitor=%T ok=%v", got, ok)
			}
		})
	}
	t.Run("duplicates nilness ownership and retained reuse", func(t *testing.T) {
		const sql = "/* 保留 */ CREATE TABLE t(`列` INT COMMENT 'one' COMMENT 'two', `空` INT)"
		p := parserpkg.New()
		node, err := p.ParseOneStmt(sql)
		if err != nil {
			t.Fatal(err)
		}
		stmt := node.(*ast.CreateTableStmt)
		options := stmt.Columns[0].(*ast.ColumnDef).Options
		if len(options) != 2 || options[0] == options[1] || options[0].Expr == options[1].Expr || stmt.Columns[1].(*ast.ColumnDef).Options == nil || len(stmt.Columns[1].(*ast.ColumnDef).Options) != 0 {
			t.Fatalf("columns=%#v", stmt.Columns)
		}
		before, span := restoreStmt(t, stmt), options[0].Span()
		if _, err := p.ParseOneStmt("ALTER TABLE t ADD COLUMN"); err == nil {
			t.Fatal("accepted missing column")
		}
		if _, err := p.ParseOneStmt("CREATE TABLE fresh(a INT DEFAULT 1)"); err != nil || restoreStmt(t, stmt) != before || options[0].Span() != span {
			t.Fatalf("retained column changed, error=%v", err)
		}
		if restore(t, options[0]) != "COMMENT 'one'" || restore(t, options[1]) != "COMMENT 'two'" {
			t.Fatal("duplicate options lost order")
		}
	})
	t.Run("expression visitor writeback skip and rejection", func(t *testing.T) {
		stmt := mustParseOne(t, "CREATE TABLE t(a INT DEFAULT 1)").(*ast.CreateTableStmt)
		option := stmt.Columns[0].(*ast.ColumnDef).Options[0]
		original := option.Expr.(*ast.LiteralExpr)
		replacement := replaceLiteral(original, "9")
		assertVisitorControls(t, option, func(n ast.Node) bool { return n == original })
		if _, ok := option.Accept(syntaxVisitor{enter: func(n ast.Node) (ast.Node, bool) {
			if n == original {
				return replacement, false
			}
			return n, false
		}}); !ok || option.Expr != replacement || original.Value != "1" {
			t.Fatal("expression replacement lost ownership")
		}
		for _, bad := range []ast.Node{&ast.TableOption{}, (*ast.LiteralExpr)(nil)} {
			if _, ok := option.Accept(syntaxVisitor{leave: func(n ast.Node) (ast.Node, bool) {
				if n == replacement {
					return bad, true
				}
				return n, true
			}}); ok {
				t.Fatal("invalid expression replacement was accepted")
			}
		}
	})
	t.Run("reference visitor writeback skip and rejection", func(t *testing.T) {
		option := mustParseOne(t, "CREATE TABLE t(a INT REFERENCES p(id))").(*ast.CreateTableStmt).Columns[0].(*ast.ColumnDef).Options[0]
		ref := option.Refer.(*ast.ReferenceDef)
		assertVisitorControls(t, option, func(n ast.Node) bool { return n == ref })
		replacement := *ref
		if _, ok := option.Accept(syntaxVisitor{enter: func(n ast.Node) (ast.Node, bool) {
			if n == ref {
				return &replacement, false
			}
			return n, false
		}}); !ok || option.Refer != &replacement {
			t.Fatal("reference replacement was not written back")
		}
		if _, ok := option.Accept(syntaxVisitor{leave: func(n ast.Node) (ast.Node, bool) {
			if n == &replacement {
				return &ast.TableOption{}, true
			}
			return n, true
		}}); ok {
			t.Fatal("invalid reference replacement was accepted")
		}
	})
	t.Run("alter children visitor writeback skip and rejection", func(t *testing.T) {
		stmt := mustParseOne(t, "ALTER TABLE t ADD a INT FIRST").(*ast.AlterTableStmt)
		spec := stmt.Specs[0]
		column, position := spec.NewColumns[0], spec.Position
		assertVisitorControls(t, spec, func(n ast.Node) bool { return n == column })
		assertVisitorControls(t, spec, func(n ast.Node) bool { return n == position })
		columnCopy, positionCopy := *column, *position
		if _, ok := spec.Accept(syntaxVisitor{enter: func(n ast.Node) (ast.Node, bool) {
			if n == column {
				return &columnCopy, false
			}
			if n == position {
				return &positionCopy, false
			}
			return n, false
		}}); !ok || spec.NewColumns[0] != &columnCopy || spec.Position != &positionCopy {
			t.Fatal("alter children were not written back")
		}
		for _, target := range []ast.Node{&columnCopy, &positionCopy} {
			if _, ok := spec.Accept(syntaxVisitor{leave: func(n ast.Node) (ast.Node, bool) {
				if n == target {
					return &ast.TableOption{}, true
				}
				return n, true
			}}); ok {
				t.Fatal("invalid alter child replacement was accepted")
			}
		}
	})
	t.Run("alter default visitor writeback", func(t *testing.T) {
		spec := mustParseOne(t, "ALTER TABLE t ALTER a SET DEFAULT 1").(*ast.AlterTableStmt).Specs[0]
		original := spec.Default.(*ast.LiteralExpr)
		replacement := replaceLiteral(original, "8")
		assertVisitorControls(t, spec, func(n ast.Node) bool { return n == original })
		if _, ok := spec.Accept(syntaxVisitor{enter: func(n ast.Node) (ast.Node, bool) {
			if n == original {
				return replacement, false
			}
			return n, false
		}}); !ok || spec.Default != replacement {
			t.Fatal("default replacement was not written back")
		}
	})
	for _, tc := range []struct {
		name string
		node ast.Node
		bad  ast.Node
	}{
		{name: "column option rejects wrong root", node: &ast.ColumnOption{}, bad: &ast.TableOption{}},
		{name: "column option rejects nil root", node: &ast.ColumnOption{}, bad: (*ast.ColumnOption)(nil)},
		{name: "position rejects wrong root", node: &ast.ColumnPosition{}, bad: &ast.TableOption{}},
		{name: "position rejects nil root", node: &ast.ColumnPosition{}, bad: (*ast.ColumnPosition)(nil)},
		{name: "alter spec rejects wrong root", node: &ast.AlterTableSpec{}, bad: &ast.TableOption{}},
		{name: "alter spec rejects nil root", node: &ast.AlterTableSpec{}, bad: (*ast.AlterTableSpec)(nil)},
	} {
		t.Run(tc.name, func(t *testing.T) {
			if _, ok := tc.node.Accept(syntaxVisitor{enter: func(ast.Node) (ast.Node, bool) { return tc.bad, false }}); ok {
				t.Fatal("invalid concrete root replacement was accepted")
			}
		})
	}
	for _, tc := range []struct{ name, source, message string }{
		{name: "missing default diagnostic", source: "CREATE TABLE t(a INT DEFAULT)", message: "line 1 column 29 near \")\" "},
		{name: "empty generated diagnostic", source: "CREATE TABLE t(a INT AS ())", message: "line 1 column 26 near \"))\" "},
		{name: "missing add column diagnostic", source: "ALTER TABLE t ADD COLUMN", message: "line 1 column 24 near \"\" "},
		{name: "missing rename target diagnostic", source: "ALTER TABLE t RENAME COLUMN a TO", message: "line 1 column 32 near \"\" "},
		{name: "missing alter default diagnostic", source: "ALTER TABLE t ALTER a SET DEFAULT", message: "line 1 column 33 near \"\" "},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parserpkg.New()
			node, err := p.ParseOneStmt(tc.source)
			if node != nil || err == nil || err.Error() != tc.message {
				t.Fatalf("node=%T error=%v want=%q", node, err, tc.message)
			}
			// Native syntax failures carry position in Message, with no structured Span/SQLSTATE.
			chain, ok := err.(interface {
				Cause() error
				Unwrap() error
			})
			if !ok || reflect.TypeOf(err).String() != "*errors.withStack" {
				t.Fatalf("syntax error carrier=%T", err)
			}
			cause := chain.Cause()
			if cause == nil || chain.Unwrap() != cause || cause.Error() != tc.message {
				t.Fatalf("cause=%#v", cause)
			}
			if reflect.TypeOf(cause).String() != "*errors.errorString" {
				t.Fatalf("cause type=%T", cause)
			}
			if _, ok := cause.(*mysql.Error); ok {
				t.Fatal("syntax failure unexpectedly gained a MySQL SQLSTATE carrier")
			}
			if _, err := p.ParseOneStmt("ALTER TABLE recovered ADD a INT"); err != nil {
				t.Fatal(err)
			}
		})
	}
}
func TestConstraintReferenceConstructionAlignment(t *testing.T) {
	// SQL expectations are source-derived and await the parent's frozen probe.
	restore := func(t *testing.T, node ast.Node) string {
		t.Helper()
		var out strings.Builder
		if err := node.Restore(dformat.NewRestoreCtx(dformat.DefaultRestoreFlags, &out)); err != nil {
			t.Fatal(err)
		}
		return out.String()
	}
	for _, tc := range []struct {
		name, clause, want, indexType, comment, optionSpan string
		tp                                                 ast.ConstraintType
		keys                                               int
		option, synthetic                                  bool
	}{
		{name: "primary default", clause: "PRIMARY KEY (a)", want: "PRIMARY KEY(`a`)", tp: ast.ConstraintPrimaryKey, keys: 1},
		{name: "primary type allocates", clause: "PRIMARY KEY USING HASH (a)", want: "PRIMARY KEY(`a`) USING HASH", tp: ast.ConstraintPrimaryKey, keys: 1, option: true, synthetic: true, indexType: "HASH"},
		{name: "primary prefix wins", clause: "PRIMARY KEY `索``名` USING BTREE (a,a) USING HASH COMMENT 'one' COMMENT 'two' KEY_BLOCK_SIZE=4", want: "PRIMARY KEY `索``名`(`a`, `a`) KEY_BLOCK_SIZE=4 USING BTREE COMMENT 'two'", tp: ast.ConstraintPrimaryKey, keys: 2, option: true, indexType: "BTREE", comment: "two", optionSpan: "USING HASH"},
		{name: "fulltext default", clause: "FULLTEXT (a)", want: "FULLTEXT(`a`)", tp: ast.ConstraintFulltext, keys: 1},
		{name: "fulltext options", clause: "FULLTEXT KEY `索``名` (a) COMMENT 'é'", want: "FULLTEXT `索``名`(`a`) COMMENT 'é'", tp: ast.ConstraintFulltext, keys: 1, option: true, comment: "é", optionSpan: "COMMENT 'é'"},
		{name: "spatial default", clause: "SPATIAL (a)", want: "SPATIAL(`a`)", tp: ast.ConstraintSpatial, keys: 1},
		{name: "spatial options", clause: "SPATIAL INDEX `索``名` (a) USING RTREE", want: "SPATIAL `索``名`(`a`) USING RTREE", tp: ast.ConstraintSpatial, keys: 1, option: true, indexType: "RTREE", optionSpan: "USING RTREE"},
		{name: "index default", clause: "KEY (a)", want: "INDEX(`a`)", tp: ast.ConstraintIndex, keys: 1},
		{name: "index prefix wins", clause: "INDEX `索``名` USING HASH (a) USING BTREE", want: "INDEX `索``名`(`a`) USING HASH", tp: ast.ConstraintIndex, keys: 1, option: true, indexType: "HASH", optionSpan: "USING BTREE"},
		{name: "unique default", clause: "UNIQUE (a)", want: "UNIQUE(`a`)", tp: ast.ConstraintUniq, keys: 1},
		{name: "unique prefix wins", clause: "UNIQUE KEY `索``名` USING BTREE (a) USING HASH", want: "UNIQUE `索``名`(`a`) USING BTREE", tp: ast.ConstraintUniq, keys: 1, option: true, indexType: "BTREE", optionSpan: "USING HASH"},
		{name: "foreign default", clause: "FOREIGN KEY (a) REFERENCES p(a)", want: "CONSTRAINT FOREIGN KEY (`a`) REFERENCES `p`(`a`)", tp: ast.ConstraintForeignKey, keys: 1},
		{name: "check expression", clause: "CHECK (1)", want: "CHECK (1)", tp: ast.ConstraintCheck},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parserpkg.New()
			sql := "/*é*/ ALTER TABLE `库`.`表` ADD " + tc.clause
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			alter := stmt.(*ast.AlterTableStmt)
			if len(alter.Specs) != 1 || alter.Specs[0].Tp != ast.AlterTableAddConstraint {
				t.Fatalf("ADD constraint spec = %#v", alter.Specs)
			}
			c := alter.Specs[0].Constraint.(*ast.Constraint)
			if c.Tp != tc.tp || len(c.Keys) != tc.keys || (c.Option != nil) != tc.option || c.Name != (lex.Ident{}) {
				t.Fatalf("constraint defaults = %#v", c)
			}
			if c.ConstraintCore() != &c.BaseConstraint || (c.Keys == nil) != (tc.keys == 0) || (c.Expr != nil) != (tc.tp == ast.ConstraintCheck) || (c.Refer != nil) != (tc.tp == ast.ConstraintForeignKey) {
				t.Fatal("constraint core, nilness or child role changed")
			}
			if raw, err := c.Span().Slice(sql); err != nil || raw != tc.clause {
				t.Fatalf("constraint span = %q/%v", raw, err)
			}
			if raw, err := alter.Specs[0].Span().Slice(sql); err != nil || raw != "ADD "+tc.clause {
				t.Fatalf("ADD span = %q/%v", raw, err)
			}
			if strings.Contains(tc.clause, "`索``名`") {
				assertSourceIdent(t, sql, c.IndexName, "索`名", "`索``名`", lex.QuoteBacktick, false)
			} else if c.IndexName.Present() || tc.tp != ast.ConstraintCheck && c.IndexName.Span != loc.InvalidSpan() {
				t.Fatalf("absent index name = %#v", c.IndexName)
			}
			if c.Option != nil {
				if c.Option.Tp.String() != tc.indexType || c.Option.Comment != tc.comment {
					t.Fatalf("index options = %#v", c.Option)
				}
				if tc.synthetic {
					copy := *c.Option
					copy.Tp = 0
					if !reflect.DeepEqual(copy, ast.IndexOption{}) || c.Option.Span().Valid() {
						t.Fatal("type-only index option lost its synthetic zero storage")
					}
				} else if raw, err := c.Option.Span().Slice(sql); err != nil || raw != tc.optionSpan {
					t.Fatalf("retained first option span = %q/%v", raw, err)
				}
			}
			if tc.keys == 2 {
				if c.Keys[0] == c.Keys[1] || c.Option.KeyBlockSize != 4 {
					t.Fatal("duplicate keys or merged options lost ownership")
				}
				for i, key := range c.Keys {
					id := key.IndexKeyPartCore().Column.Parts[0]
					start := strings.Index(sql, "(a,a)") + 1 + 2*i
					if id.Name != "a" || id.Raw != "a" || id.Quote != lex.QuoteUnquoted || id.Span != (loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + 1)}) {
						t.Fatalf("duplicate key %d = %#v", i, id)
					}
				}
			}
			if c.Expr != nil {
				if raw, err := c.Expr.Span().Slice(sql); err != nil || raw != "1" {
					t.Fatalf("CHECK expression span = %q/%v", raw, err)
				}
			}
			if got := restore(t, c); got != tc.want {
				t.Fatalf("constraint Restore = %q, want %q", got, tc.want)
			}
			before, name, index, span, option := restoreStmt(t, stmt), c.Name, c.IndexName, c.Span(), c.Option
			if _, err := p.ParseOneStmt("ALTER TABLE t ADD CHECK ("); err == nil {
				t.Fatal("accepted incomplete CHECK")
			}
			if _, err := p.ParseOneStmt("ALTER TABLE later ADD UNIQUE (x)"); err != nil {
				t.Fatal(err)
			}
			if restoreStmt(t, stmt) != before || c.Name != name || c.IndexName != index || c.Span() != span || c.Option != option {
				t.Fatal("parser reuse changed retained constraint")
			}
		})
	}
	for _, tc := range []struct{ name, prefix string }{
		{name: "unnamed keyword", prefix: "CONSTRAINT "},
		{name: "quoted symbol", prefix: "CONSTRAINT `符``名` "},
		{name: "empty quoted symbol", prefix: "CONSTRAINT `` "},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := "CREATE TABLE t (a INT, " + tc.prefix + "KEY `索``名` (a))"
			c := mustParseOne(t, sql).(*ast.CreateTableStmt).Constraints[0].(*ast.Constraint)
			switch tc.name {
			case "unnamed keyword":
				if c.Name != (lex.Ident{}) {
					t.Fatalf("unassigned name storage = %#v", c.Name)
				}
			case "quoted symbol":
				assertSourceIdent(t, sql, c.Name, "符`名", "`符``名`", lex.QuoteBacktick, false)
			default:
				assertSourceIdent(t, sql, c.Name, "", "``", lex.QuoteBacktick, false)
				if !c.Name.Present() {
					t.Fatal("quoted empty symbol became absent")
				}
			}
		})
	}
	for _, tc := range []struct {
		name, actions, canonical string
		delete, update           ast.ReferOptionType
	}{
		{name: "reference defaults"},
		{name: "delete only", actions: " ON DELETE CASCADE", canonical: " ON DELETE CASCADE", delete: ast.ReferOptionCascade},
		{name: "update only", actions: " ON UPDATE RESTRICT", canonical: " ON UPDATE RESTRICT", update: ast.ReferOptionRestrict},
		{name: "delete then update", actions: " ON DELETE SET NULL ON UPDATE NO ACTION", canonical: " ON DELETE SET NULL ON UPDATE NO ACTION", delete: ast.ReferOptionSetNull, update: ast.ReferOptionNoAction},
		{name: "update then delete", actions: " ON UPDATE CASCADE ON DELETE RESTRICT", canonical: " ON DELETE RESTRICT ON UPDATE CASCADE", delete: ast.ReferOptionRestrict, update: ast.ReferOptionCascade},
	} {
		t.Run(tc.name, func(t *testing.T) {
			refSQL := "REFERENCES `库`.`父`(`键`(2),`键`)" + tc.actions
			sql := "ALTER TABLE t ADD FOREIGN KEY (a,a) " + refSQL
			c := mustParseOne(t, sql).(*ast.AlterTableStmt).Specs[0].Constraint.(*ast.Constraint)
			ref := c.Refer.(*ast.ReferenceDef)
			if ref.ReferenceDefCore() != &ref.BaseReferenceDef || ref.OnDelete == nil || ref.OnUpdate == nil || ref.OnDelete.ReferOpt != tc.delete || ref.OnUpdate.ReferOpt != tc.update || len(ref.Columns) != 2 || ref.Columns[0] == ref.Columns[1] {
				t.Fatalf("reference fields = %#v", ref)
			}
			table := ref.Table.(*ast.TableName)
			assertSourceIdent(t, sql, table.Name.Parts[0], "库", "`库`", lex.QuoteBacktick, false)
			assertSourceIdent(t, sql, table.Name.Parts[1], "父", "`父`", lex.QuoteBacktick, false)
			for i, key := range ref.Columns {
				core := key.IndexKeyPartCore()
				if len(core.Column.Parts) != 1 || core.Expr != nil || core.Desc || i == 0 && core.PrefixLength != 2 || i == 1 && core.PrefixLength != -1 {
					t.Fatalf("reference key %d = %#v", i, core)
				}
				assertSourceIdent(t, sql, core.Column.Parts[0], "键", "`键`", lex.QuoteBacktick, i == 1)
			}
			for _, child := range []struct {
				node ast.Node
				raw  string
			}{{ref, refSQL}, {ref.Table, "`库`.`父`"}, {ref.Columns[0], "`键`(2)"}, {ref.Columns[1], "`键`"}} {
				if raw, err := child.node.Span().Slice(sql); err != nil || raw != child.raw {
					t.Fatalf("reference child %T span = %q/%v", child.node, raw, err)
				}
			}
			for _, action := range []struct {
				node ast.Node
				tp   ast.ReferOptionType
				head string
			}{{ref.OnDelete, tc.delete, "ON DELETE "}, {ref.OnUpdate, tc.update, "ON UPDATE "}} {
				if action.tp == ast.ReferOptionNoOption {
					if action.node.Span().Valid() {
						t.Fatal("absent action received a source span")
					}
				} else if raw, err := action.node.Span().Slice(sql); err != nil || raw != action.head+action.tp.String() {
					t.Fatalf("referential action span = %q/%v", raw, err)
				}
			}
			if tc.actions == "" && (!reflect.DeepEqual(ref.OnDelete, &ast.OnDeleteOpt{}) || !reflect.DeepEqual(ref.OnUpdate, &ast.OnUpdateOpt{})) {
				t.Fatal("epsilon action nodes lost raw zero storage")
			}
			if got := restore(t, ref); got != "REFERENCES `库`.`父`(`键`(2), `键`)"+tc.canonical {
				t.Fatalf("reference Restore order = %q", got)
			}
			var seen []ast.Node
			if _, ok := ref.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				if node != ref {
					seen = append(seen, node)
					return node, true
				}
				return node, false
			}}); !ok || !reflect.DeepEqual(seen, []ast.Node{ref.Table, ref.Columns[0], ref.Columns[1], ref.OnDelete, ref.OnUpdate}) {
				t.Fatalf("reference concrete child order = %#v/%v", seen, ok)
			}
			oldDelete := ref.OnDelete
			replacement := &ast.OnDeleteOpt{ReferOpt: ast.ReferOptionNoAction}
			if _, ok := ref.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
				if node == oldDelete {
					return replacement, true
				}
				return node, true
			}}); !ok || ref.OnDelete != replacement {
				t.Fatal("reference action replacement was not written back")
			}
			if _, ok := ref.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
				if node == replacement {
					return &ast.OnUpdateOpt{}, true
				}
				return node, true
			}}); ok || ref.OnDelete != replacement {
				t.Fatal("reference accepted the wrong action type")
			}
			assertVisitorControls(t, ref, func(node ast.Node) bool { return node == ref.Table })
			nextTable := *table
			if _, ok := ref.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
				if node == table {
					return &nextTable, true
				}
				return node, true
			}}); !ok || ref.Table != &nextTable {
				t.Fatal("reference table replacement was not written back")
			}
			nextRef := *ref
			if _, ok := c.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
				if node == ref {
					return &nextRef, true
				}
				return node, true
			}}); !ok || c.Refer != &nextRef {
				t.Fatal("constraint reference replacement was not written back")
			}
			if _, ok := c.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
				if node == &nextRef {
					return &ast.TableOption{}, true
				}
				return node, true
			}}); ok || c.Refer != &nextRef {
				t.Fatal("constraint accepted a non-reference replacement")
			}
		})
	}
	for _, tc := range []struct{ name, clause, want string }{
		{name: "index expression key", clause: "KEY ((1))", want: "INDEX((2))"},
		{name: "unique expression key", clause: "UNIQUE ((1))", want: "UNIQUE((2))"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := "ALTER TABLE t ADD " + tc.clause
			c := mustParseOne(t, sql).(*ast.AlterTableStmt).Specs[0].Constraint.(*ast.Constraint)
			key := c.Keys[0].(*ast.IndexKeyPart)
			if key.Expr == nil || key.Column.Parts != nil || key.PrefixLength != 0 || key.Desc {
				t.Fatalf("expression key = %#v", key)
			}
			if raw, err := key.Expr.Span().Slice(sql); err != nil || raw != "1" {
				t.Fatalf("index expression span = %q/%v", raw, err)
			}
			old := key.Expr
			next := &ast.LiteralExpr{BaseLiteralExpr: pkast.BaseLiteralExpr{Kind: pkast.LiteralInteger, Value: "2"}}
			var seen []ast.Node
			if _, ok := c.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				seen = append(seen, node)
				return node, false
			}, leave: func(node ast.Node) (ast.Node, bool) {
				if node == old {
					return next, true
				}
				return node, true
			}}); !ok || key.Expr != next || !reflect.DeepEqual(seen, []ast.Node{c, key, old}) || restore(t, c) != tc.want {
				t.Fatal("index expression child order or writeback changed")
			}
			if _, ok := c.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
				if node == next {
					return &ast.TableOption{}, true
				}
				return node, true
			}}); ok || key.Expr != next {
				t.Fatal("index key accepted a non-expression")
			}
			assertVisitorControls(t, c, func(node ast.Node) bool { return node == next })
		})
	}
	for _, tc := range []struct {
		name, clause, want string
		tp                 ast.AlterTableType
		exists             bool
	}{
		{name: "drop primary", clause: "DROP PRIMARY KEY", want: "DROP PRIMARY KEY", tp: ast.AlterTableDropPrimaryKey},
		{name: "drop index", clause: "DROP KEY `索``名`", want: "DROP INDEX `索``名`", tp: ast.AlterTableDropIndex},
		{name: "drop foreign", clause: "DROP FOREIGN KEY `索``名`", want: "DROP FOREIGN KEY `索``名`", tp: ast.AlterTableDropForeignKey},
		{name: "drop foreign exists", clause: "DROP FOREIGN KEY IF EXISTS `索``名`", want: "DROP FOREIGN KEY IF EXISTS `索``名`", tp: ast.AlterTableDropForeignKey, exists: true},
		{name: "disable keys", clause: "DISABLE KEYS", want: "DISABLE KEYS", tp: ast.AlterTableDisableKeys},
		{name: "enable keys", clause: "ENABLE KEYS", want: "ENABLE KEYS", tp: ast.AlterTableEnableKeys},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := "ALTER TABLE t " + tc.clause
			spec := mustParseOne(t, sql).(*ast.AlterTableStmt).Specs[0]
			if spec.Tp != tc.tp || spec.IfExists != tc.exists || spec.Constraint != nil || spec.Options != nil || restore(t, spec) != tc.want {
				t.Fatalf("constraint ALTER operation = %#v", spec)
			}
			if raw, err := spec.Span().Slice(sql); err != nil || raw != tc.clause {
				t.Fatalf("ALTER operation span = %q/%v", raw, err)
			}
			if strings.Contains(tc.clause, "`索``名`") {
				assertSourceIdent(t, sql, spec.Name, "索`名", "`索``名`", lex.QuoteBacktick, false)
			}
		})
	}
	t.Run("constraint child writeback rejection and skip", func(t *testing.T) {
		c := mustParseOne(t, "ALTER TABLE t ADD KEY (a) COMMENT 'x'").(*ast.AlterTableStmt).Specs[0].Constraint.(*ast.Constraint)
		old := c.Option
		next := &ast.IndexOption{Comment: "new"}
		var seen []ast.Node
		if _, ok := c.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			if node != c {
				seen = append(seen, node)
				return node, true
			}
			return node, false
		}, leave: func(node ast.Node) (ast.Node, bool) {
			if node == old {
				return next, true
			}
			return node, true
		}}); !ok || c.Option != next || !reflect.DeepEqual(seen, []ast.Node{c.Keys[0], old}) {
			t.Fatal("constraint key/option order or option writeback changed")
		}
		if _, ok := c.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
			if node == next {
				return &ast.OnDeleteOpt{}, true
			}
			return node, true
		}}); ok || c.Option != next {
			t.Fatal("constraint accepted an invalid option replacement")
		}
		assertVisitorControls(t, c, func(node ast.Node) bool { return node == c.Keys[0] })
		check := mustParseOne(t, "ALTER TABLE t ADD CHECK (1)").(*ast.AlterTableStmt).Specs[0].Constraint.(*ast.Constraint)
		oldExpr := check.Expr
		nextExpr := &ast.LiteralExpr{BaseLiteralExpr: pkast.BaseLiteralExpr{Kind: pkast.LiteralInteger, Value: "2"}}
		if _, ok := check.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
			if node == oldExpr {
				return nextExpr, true
			}
			return node, true
		}}); !ok || check.Expr != nextExpr || restore(t, check) != "CHECK (2)" {
			t.Fatal("CHECK expression writeback changed")
		}
		if _, ok := check.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
			if node == nextExpr {
				return &ast.OnDeleteOpt{}, true
			}
			return node, true
		}}); ok || check.Expr != nextExpr {
			t.Fatal("CHECK accepted a non-expression")
		}
		assertVisitorControls(t, check, func(node ast.Node) bool { return node == nextExpr })
	})
	for _, tc := range []struct {
		name, want string
		node       ast.Node
	}{
		{name: "unsupported missing reference", node: &ast.ReferenceDef{}, want: "restore reference definition: missing table"},
		{name: "unsupported check", node: &ast.Constraint{Tp: ast.ConstraintCheck}, want: "restore constraint: missing CHECK expression"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			var out strings.Builder
			err := tc.node.Restore(dformat.NewRestoreCtx(dformat.DefaultRestoreFlags, &out))
			if err == nil || err.Error() != tc.want {
				t.Fatalf("unsupported Restore = %v", err)
			}
		})
	}
	for _, tc := range []struct{ name, sql, want string }{
		{name: "invalid missing check", sql: "ALTER TABLE t ADD CHECK (", want: "line 1 column 25 near \"\" "},
		{name: "invalid missing reference table", sql: "ALTER TABLE t ADD FOREIGN KEY (a) REFERENCES", want: "line 1 column 44 near \"\" "},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parserpkg.New()
			_, err := p.ParseOneStmt(tc.sql)
			if err == nil || err.Error() != tc.want {
				t.Fatalf("exact syntax diagnostic = %v, want %q", err, tc.want)
			}
			chain, ok := err.(interface{ Cause() error })
			if !ok || chain.Cause() == nil || chain.Cause().Error() != tc.want {
				t.Fatal("syntax error Cause changed")
			}
			if _, err := p.ParseOneStmt("ALTER TABLE t ADD CHECK (1)"); err != nil {
				t.Fatal(err)
			}
		})
	}
}
func TestAlterTableOptionConstructionAlignment(t *testing.T) {
	// SQL expectations are source-derived and await the parent's frozen probe.
	for _, tc := range []struct {
		name, clause, want, charsetToken string
		tp                               ast.AlterTableType
		options                          []ast.TableOption
		convert                          bool
		lock                             ast.LockType
		algorithm                        ast.AlterAlgorithm
	}{
		{name: "empty options retained", tp: ast.AlterTableOption, options: []ast.TableOption{}},
		{name: "table options", clause: "ENGINE=InnoDB COMMENT='é'", want: "ENGINE = InnoDB COMMENT = 'é'", tp: ast.AlterTableOption, options: []ast.TableOption{{Tp: ast.TableOptionEngine, StrValue: "InnoDB"}, {Tp: ast.TableOptionComment, StrValue: "é"}}},
		{name: "duplicate options retained", clause: "COMMENT='one' COMMENT='two'", want: "COMMENT = 'one' COMMENT = 'two'", tp: ast.AlterTableOption, options: []ast.TableOption{{Tp: ast.TableOptionComment, StrValue: "one"}, {Tp: ast.TableOptionComment, StrValue: "two"}}},
		{name: "convert default", clause: "CONVERT TO CHARACTER SET DEFAULT", want: "CONVERT TO CHARACTER SET DEFAULT", tp: ast.AlterTableOption, convert: true, charsetToken: "DEFAULT", options: []ast.TableOption{{Tp: ast.TableOptionCharset, StrValue: "DEFAULT"}}},
		{name: "convert default collation", clause: "CONVERT TO CHARSET DEFAULT COLLATE utf8mb4_bin", want: "CONVERT TO CHARACTER SET DEFAULT COLLATE utf8mb4_bin", tp: ast.AlterTableOption, convert: true, charsetToken: "DEFAULT", options: []ast.TableOption{{Tp: ast.TableOptionCharset, StrValue: "DEFAULT"}, {Tp: ast.TableOptionCollate, StrValue: "utf8mb4_bin"}}},
		{name: "convert named", clause: "CONVERT TO CHARSET UTF8MB4", want: "CONVERT TO CHARACTER SET utf8mb4", tp: ast.AlterTableOption, convert: true, charsetToken: "UTF8MB4", options: []ast.TableOption{{Tp: ast.TableOptionCharset, StrValue: "utf8mb4"}}},
		{name: "convert quoted charset", clause: "CONVERT TO CHARACTER SET 'UTF8MB4' COLLATE utf8mb4_bin", want: "CONVERT TO CHARACTER SET utf8mb4 COLLATE utf8mb4_bin", tp: ast.AlterTableOption, convert: true, charsetToken: "'UTF8MB4'", options: []ast.TableOption{{Tp: ast.TableOptionCharset, StrValue: "utf8mb4"}, {Tp: ast.TableOptionCollate, StrValue: "utf8mb4_bin"}}},
		{name: "lock none", clause: "LOCK=NONE", want: "LOCK = NONE", tp: ast.AlterTableLock, lock: ast.LockTypeNone},
		{name: "lock default", clause: "LOCK=DEFAULT", want: "LOCK = DEFAULT", tp: ast.AlterTableLock, lock: ast.LockTypeDefault},
		{name: "lock shared", clause: "LOCK=SHARED", want: "LOCK = SHARED", tp: ast.AlterTableLock, lock: ast.LockTypeShared},
		{name: "lock exclusive", clause: "LOCK=EXCLUSIVE", want: "LOCK = EXCLUSIVE", tp: ast.AlterTableLock, lock: ast.LockTypeExclusive},
		{name: "algorithm default", clause: "ALGORITHM=DEFAULT", want: "ALGORITHM = DEFAULT", tp: ast.AlterTableAlgorithm, algorithm: ast.AlterAlgorithmDefault},
		{name: "algorithm copy", clause: "ALGORITHM COPY", want: "ALGORITHM = COPY", tp: ast.AlterTableAlgorithm, algorithm: ast.AlterAlgorithmCopy},
		{name: "algorithm inplace", clause: "ALGORITHM=INPLACE", want: "ALGORITHM = INPLACE", tp: ast.AlterTableAlgorithm, algorithm: ast.AlterAlgorithmInplace},
		{name: "algorithm instant", clause: "ALGORITHM=INSTANT", want: "ALGORITHM = INSTANT", tp: ast.AlterTableAlgorithm, algorithm: ast.AlterAlgorithmInstant},
		{name: "force", clause: "FORCE", want: "FORCE", tp: ast.AlterTableForce},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parserpkg.New()
			body := "ALTER IGNORE TABLE `库`.`表``名`"
			if tc.clause != "" {
				body += " " + tc.clause
			}
			sql := "/*é*/ " + body
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			n := stmt.(*ast.AlterTableStmt)
			if n.Table == nil || len(n.Specs) != 1 {
				t.Fatalf("ALTER children = %#v", n)
			}
			parts := n.Table.Name.Parts
			if len(parts) != 2 {
				t.Fatalf("qualified table = %#v", parts)
			}
			assertSourceIdent(t, sql, parts[0], "库", "`库`", lex.QuoteBacktick, false)
			assertSourceIdent(t, sql, parts[1], "表`名", "`表``名`", lex.QuoteBacktick, false)
			spec := n.Specs[0]
			if spec.Tp != tc.tp || spec.CharsetConvert != tc.convert || spec.LockType != tc.lock || spec.Algorithm != tc.algorithm || spec.Constraint != nil || spec.NewTable != nil || spec.Partition != nil || spec.PartDefinitions != nil || spec.NewColumns != nil {
				t.Fatalf("ALTER spec fields = %#v", spec)
			}
			if len(spec.Options) != len(tc.options) || (spec.Options == nil) != (tc.options == nil) {
				t.Fatalf("options nilness/count = %#v", spec.Options)
			}
			for i, want := range tc.options {
				option := spec.Options[i]
				if option == nil || option.Tp != want.Tp || option.StrValue != want.StrValue || option.UintValue != want.UintValue {
					t.Fatalf("option %d = %#v, want %#v", i, option, want)
				}
				if i > 0 && option == spec.Options[i-1] {
					t.Fatal("distinct options share a pointer")
				}
				if tc.convert {
					wantRaw := tc.charsetToken
					if i == 1 {
						wantRaw = "COLLATE utf8mb4_bin"
					}
					if raw, err := option.Span().Slice(sql); err != nil || raw != wantRaw {
						t.Fatalf("conversion child span = %q/%v, want %q", raw, err, wantRaw)
					}
				}
			}
			if raw, err := n.Span().Slice(sql); err != nil || raw != body {
				t.Fatalf("ALTER source span = %q/%v", raw, err)
			}
			var out strings.Builder
			err = spec.Restore(dformat.NewRestoreCtx(dformat.DefaultRestoreFlags, &out))
			if tc.clause == "" {
				if err == nil || err.Error() != "restore alter table options: no options" || spec.Options == nil {
					t.Fatalf("empty option Restore/nilness = %v/%#v", err, spec.Options)
				}
				return
			}
			if err != nil || out.String() != tc.want {
				t.Fatalf("spec Restore = %q/%v, want %q", out.String(), err, tc.want)
			}
			if raw, err := spec.Span().Slice(sql); err != nil || raw != tc.clause {
				t.Fatalf("spec span = %q/%v", raw, err)
			}
			before, span, tableName := restoreStmt(t, n), n.Span(), n.Table.Name
			if before != "ALTER TABLE `库`.`表``名` "+tc.want {
				t.Fatalf("ignored modifier Restore = %q", before)
			}
			if _, err := p.ParseOneStmt("ALTER TABLE t CONVERT TO CHARACTER SET"); err == nil {
				t.Fatal("accepted missing charset")
			}
			if _, err := p.ParseOneStmt("ALTER TABLE later FORCE"); err != nil {
				t.Fatal(err)
			}
			if restoreStmt(t, n) != before || n.Span() != span || !reflect.DeepEqual(n.Table.Name, tableName) {
				t.Fatal("parser reuse changed retained ALTER")
			}
		})
	}
	t.Run("statement and option visitor order writeback rejection skip", func(t *testing.T) {
		n := mustParseOne(t, "ALTER TABLE t CONVERT TO CHARSET utf8mb4 COLLATE utf8mb4_bin, FORCE").(*ast.AlterTableStmt)
		if len(n.Specs) != 2 || n.Specs[0] == n.Specs[1] || n.Specs[1].Tp != ast.AlterTableForce {
			t.Fatalf("spec order/ownership = %#v", n.Specs)
		}
		var seen []ast.Node
		if _, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			if node != n {
				seen = append(seen, node)
				return node, true
			}
			return node, false
		}}); !ok || !reflect.DeepEqual(seen, []ast.Node{n.Table, n.Specs[0], n.Specs[1]}) {
			t.Fatal("ALTER concrete child order changed")
		}
		spec := n.Specs[0]
		seen = nil
		if _, ok := spec.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			seen = append(seen, node)
			return node, false
		}}); !ok || !reflect.DeepEqual(seen, []ast.Node{spec, spec.Options[0], spec.Options[1]}) {
			t.Fatal("charset and collation visitor order changed")
		}
		old := spec.Options[1]
		next := &ast.TableOption{Tp: ast.TableOptionCollate, StrValue: "utf8mb4_general_ci"}
		if _, ok := spec.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
			if node == old {
				return next, true
			}
			return node, true
		}}); !ok || spec.Options[1] != next {
			t.Fatal("collation replacement was not written back")
		}
		if _, ok := spec.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
			if node == next {
				return &ast.OnDeleteOpt{}, true
			}
			return node, true
		}}); ok || spec.Options[1] != next {
			t.Fatal("options accepted the wrong replacement type")
		}
		assertVisitorControls(t, spec, func(node ast.Node) bool { return node == spec.Options[0] })
		assertVisitorControls(t, n, func(node ast.Node) bool { return node == n.Table })
		oldSpec := n.Specs[1]
		nextSpec := &ast.AlterTableSpec{Tp: ast.AlterTableForce}
		if _, ok := n.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
			if node == oldSpec {
				return nextSpec, true
			}
			return node, true
		}}); !ok || n.Specs[1] != nextSpec {
			t.Fatal("ALTER specification replacement was not written back")
		}
	})
	for _, tc := range []struct {
		name, want string
		node       ast.Node
	}{
		{name: "unsupported conversion options", node: &ast.AlterTableSpec{Tp: ast.AlterTableOption, CharsetConvert: true}, want: "Invalid character set conversion options"},
		{name: "unsupported conversion collation", node: &ast.AlterTableSpec{Tp: ast.AlterTableOption, CharsetConvert: true, Options: []*ast.TableOption{{Tp: ast.TableOptionCharset, StrValue: "DEFAULT"}, {Tp: ast.TableOptionComment}}}, want: "Invalid character set conversion collation"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			var out strings.Builder
			err := tc.node.Restore(dformat.NewRestoreCtx(dformat.DefaultRestoreFlags, &out))
			if err == nil || err.Error() != tc.want {
				t.Fatalf("unsupported Restore = %v", err)
			}
		})
	}
	for _, tc := range []struct{ name, sql, want string }{
		{name: "invalid missing charset", sql: "ALTER TABLE t CONVERT TO CHARACTER SET", want: "line 1 column 38 near \"\" "},
		{name: "invalid missing algorithm", sql: "ALTER TABLE t ALGORITHM=", want: "line 1 column 24 near \"\" "},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parserpkg.New()
			_, err := p.ParseOneStmt(tc.sql)
			if err == nil || err.Error() != tc.want {
				t.Fatalf("exact syntax diagnostic = %v, want %q", err, tc.want)
			}
			chain, ok := err.(interface{ Cause() error })
			if !ok || chain.Cause() == nil || chain.Cause().Error() != tc.want {
				t.Fatal("syntax error Cause changed")
			}
			if _, err := p.ParseOneStmt("ALTER TABLE t FORCE"); err != nil {
				t.Fatal(err)
			}
		})
	}
}
func TestPartitionConstructionAlignment(t *testing.T) {
	// SQL expectations are source-derived and await the parent's frozen probe.
	restore := func(t *testing.T, node ast.Node) string {
		t.Helper()
		var out strings.Builder
		if err := node.Restore(dformat.NewRestoreCtx(dformat.DefaultRestoreFlags, &out)); err != nil {
			t.Fatal(err)
		}
		return out.String()
	}
	for _, tc := range []struct {
		name, clause, want string
		tp                 ast.AlterTableType
		num                uint64
		definitions, names int
		without            bool
	}{
		{name: "add absent definitions", clause: "ADD PARTITION", want: "ADD PARTITION", tp: ast.AlterTableAddPartitions},
		{name: "add definitions", clause: "ADD PARTITION (PARTITION p VALUES LESS THAN (10))", want: "ADD PARTITION (PARTITION `p` VALUES LESS THAN (10))", tp: ast.AlterTableAddPartitions, definitions: 1},
		{name: "add count maximum", clause: "ADD PARTITION PARTITIONS 18446744073709551615", want: "ADD PARTITION PARTITIONS 18446744073709551615", tp: ast.AlterTableAddPartitions, num: 18446744073709551615},
		{name: "coalesce zero", clause: "COALESCE PARTITION 0", want: "COALESCE PARTITION 0", tp: ast.AlterTableCoalescePartitions},
		{name: "coalesce maximum", clause: "COALESCE PARTITION 18446744073709551615", want: "COALESCE PARTITION 18446744073709551615", tp: ast.AlterTableCoalescePartitions, num: 18446744073709551615},
		{name: "drop partition", clause: "DROP PARTITION `分``区`", want: "DROP PARTITION `分``区`", tp: ast.AlterTableDropPartition},
		{name: "truncate partition", clause: "TRUNCATE PARTITION `分``区`", want: "TRUNCATE PARTITION `分``区`", tp: ast.AlterTableTruncatePartition},
		{name: "exchange default validation", clause: "EXCHANGE PARTITION `分``区` WITH TABLE `库`.`新``表`", want: "EXCHANGE PARTITION `分``区` WITH TABLE `库`.`新``表`", tp: ast.AlterTableExchangePartition},
		{name: "exchange without validation", clause: "EXCHANGE PARTITION `分``区` WITH TABLE `库`.`新``表` WITHOUT VALIDATION", want: "EXCHANGE PARTITION `分``区` WITH TABLE `库`.`新``表` WITHOUT VALIDATION", tp: ast.AlterTableExchangePartition, without: true},
		{name: "reorganize duplicate names", clause: "REORGANIZE PARTITION `分``区`,`分``区` INTO (PARTITION p VALUES LESS THAN (1), q VALUES LESS THAN MAXVALUE)", want: "REORGANIZE PARTITION `分``区`, `分``区` INTO (PARTITION `p` VALUES LESS THAN (1), `q` VALUES LESS THAN MAXVALUE)", tp: ast.AlterTableReorganizePartition, definitions: 2, names: 2},
		{name: "reorganize all", clause: "REORGANIZE PARTITION ALL INTO (PARTITION p VALUES LESS THAN MAXVALUE)", want: "REORGANIZE PARTITION ALL INTO (PARTITION `p` VALUES LESS THAN MAXVALUE)", tp: ast.AlterTableReorganizePartition, definitions: 1},
		{name: "remove partitioning", clause: "REMOVE PARTITIONING", want: "REMOVE PARTITIONING", tp: ast.AlterTableRemovePartitioning},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parserpkg.New()
			sql := "/*é*/ ALTER TABLE `库`.`表` " + tc.clause
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			n := stmt.(*ast.AlterTableStmt).Specs[0]
			if n.Tp != tc.tp || n.Num != tc.num || n.WithoutValidation != tc.without || len(n.PartDefinitions) != tc.definitions || (n.PartDefinitions == nil) != (tc.definitions == 0) || len(n.PartitionNames) != tc.names || (n.PartitionNames == nil) != (tc.names == 0) || n.Partition != nil || n.Options != nil {
				t.Fatalf("partition ALTER fields = %#v", n)
			}
			if raw, err := n.Span().Slice(sql); err != nil || raw != tc.clause {
				t.Fatalf("partition ALTER span = %q/%v", raw, err)
			}
			if tc.tp == ast.AlterTableDropPartition || tc.tp == ast.AlterTableTruncatePartition || tc.tp == ast.AlterTableExchangePartition {
				assertSourceIdent(t, sql, n.Name, "分`区", "`分``区`", lex.QuoteBacktick, false)
			}
			if tc.tp == ast.AlterTableExchangePartition {
				if n.NewTable == nil || len(n.NewTable.Name.Parts) != 2 {
					t.Fatalf("exchange target = %#v", n.NewTable)
				}
				assertSourceIdent(t, sql, n.NewTable.Name.Parts[0], "库", "`库`", lex.QuoteBacktick, true)
				assertSourceIdent(t, sql, n.NewTable.Name.Parts[1], "新`表", "`新``表`", lex.QuoteBacktick, false)
			} else if n.NewTable != nil {
				t.Fatal("unexpected exchange target")
			}
			if tc.names == 2 {
				for i, id := range n.PartitionNames {
					start := strings.Index(sql, "`分``区`") + i*(len("`分``区`")+1)
					want := lex.Ident{Name: "分`区", Raw: "`分``区`", Quote: lex.QuoteBacktick, Span: loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len("`分``区`"))}}
					if id != want {
						t.Fatalf("partition name %d = %#v, want %#v", i, id, want)
					}
				}
				if n.PartDefinitions[0] == n.PartDefinitions[1] || n.PartDefinitions[0].Name.Name != "p" || n.PartDefinitions[1].Name.Name != "q" {
					t.Fatal("partition definition order or ownership changed")
				}
			}
			if got := restore(t, n); got != tc.want {
				t.Fatalf("partition ALTER Restore = %q, want %q", got, tc.want)
			}
			before, span := restoreStmt(t, stmt), n.Span()
			if _, err := p.ParseOneStmt("ALTER TABLE t PARTITION BY HASH ("); err == nil {
				t.Fatal("accepted missing partition expression")
			}
			if _, err := p.ParseOneStmt("ALTER TABLE later REMOVE PARTITIONING"); err != nil {
				t.Fatal(err)
			}
			if restoreStmt(t, stmt) != before || n.Span() != span {
				t.Fatal("parser reuse changed retained partition ALTER")
			}
		})
	}
	for _, tc := range []struct {
		name, clause, want, kind, subKind    string
		num, subNum                          uint64
		hasNum, linear, subHasNum, subLinear bool
		columns, subColumns, definitions     int
	}{
		{name: "hash default one", clause: "PARTITION BY HASH (1)", want: "PARTITION BY HASH (1) PARTITIONS 1", kind: "HASH", num: 1, hasNum: true},
		{name: "hash explicit zero", clause: "PARTITION BY HASH (1) PARTITIONS 0", want: "PARTITION BY HASH (1) PARTITIONS 0", kind: "HASH", hasNum: true},
		{name: "linear hash count", clause: "PARTITION BY LINEAR HASH (1) PARTITIONS 2", want: "PARTITION BY LINEAR HASH (1) PARTITIONS 2", kind: "HASH", num: 2, hasNum: true, linear: true},
		{name: "range absent count", clause: "PARTITION BY RANGE (1)", want: "PARTITION BY RANGE (1)", kind: "RANGE"},
		{name: "range count definitions", clause: "PARTITION BY RANGE (1) PARTITIONS 2 (PARTITION p VALUES LESS THAN (2))", want: "PARTITION BY RANGE (1) PARTITIONS 2 (PARTITION `p` VALUES LESS THAN (2))", kind: "RANGE", num: 2, hasNum: true, definitions: 1},
		{name: "range duplicate columns", clause: "PARTITION BY RANGE COLUMNS (`列`,`列`)", want: "PARTITION BY RANGE COLUMNS(`列`,`列`)", kind: "RANGE", columns: 2},
		{name: "sub hash absent count", clause: "PARTITION BY RANGE (1) SUBPARTITION BY HASH (2)", want: "PARTITION BY RANGE (1) SUBPARTITION BY HASH (2)", kind: "RANGE", subKind: "HASH"},
		{name: "sub linear hash zero", clause: "PARTITION BY RANGE (1) SUBPARTITION BY LINEAR HASH (2) SUBPARTITIONS 0", want: "PARTITION BY RANGE (1) SUBPARTITION BY LINEAR HASH (2) SUBPARTITIONS 0", kind: "RANGE", subKind: "HASH", subHasNum: true, subLinear: true},
		{name: "sub key empty columns", clause: "PARTITION BY RANGE (1) SUBPARTITION BY KEY ()", want: "PARTITION BY RANGE (1) SUBPARTITION BY KEY ()", kind: "RANGE", subKind: "KEY"},
		{name: "sub linear key count", clause: "PARTITION BY RANGE COLUMNS (`列`) PARTITIONS 0 SUBPARTITION BY LINEAR KEY (`键`) SUBPARTITIONS 3", want: "PARTITION BY RANGE COLUMNS(`列`) PARTITIONS 0 SUBPARTITION BY LINEAR KEY (`键`) SUBPARTITIONS 3", kind: "RANGE", columns: 1, hasNum: true, subKind: "KEY", subColumns: 1, subNum: 3, subHasNum: true, subLinear: true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := "/*é*/ ALTER TABLE t " + tc.clause
			stmt := mustParseOne(t, sql).(*ast.AlterTableStmt)
			spec := stmt.Specs[0]
			n := spec.Partition
			if spec.Tp != ast.AlterTablePartition || n == nil || n.Tp.String() != tc.kind || n.Num != tc.num || n.HasNum != tc.hasNum || n.Linear != tc.linear || n.IsSubPartition || len(n.ColumnNames) != tc.columns || (n.ColumnNames == nil) != (tc.columns == 0) || len(n.Definitions) != tc.definitions || (n.Definitions == nil) != (tc.definitions == 0) || (n.Expr == nil) != (tc.columns != 0) {
				t.Fatalf("partition defaults = %#v", n)
			}
			for _, node := range []ast.Node{spec, n} {
				if raw, err := node.Span().Slice(sql); err != nil || raw != tc.clause {
					t.Fatalf("partition source span = %q/%v", raw, err)
				}
			}
			for i, col := range n.ColumnNames {
				if len(col.Parts) != 1 {
					t.Fatalf("partition column = %#v", col)
				}
				assertSourceIdent(t, sql, col.Parts[0], "列", "`列`", lex.QuoteBacktick, i == 1)
			}
			if n.Expr != nil {
				if raw, err := n.Expr.Span().Slice(sql); err != nil || raw != "1" {
					t.Fatalf("partition expression span = %q/%v", raw, err)
				}
			}
			if tc.subKind == "" {
				if n.Sub != nil {
					t.Fatal("absent subpartition became non-nil")
				}
			} else {
				sub := n.Sub
				if sub == nil || sub == n || sub.Tp.String() != tc.subKind || sub.Num != tc.subNum || sub.HasNum != tc.subHasNum || sub.Linear != tc.subLinear || !sub.IsSubPartition || len(sub.ColumnNames) != tc.subColumns || (sub.ColumnNames == nil) != (tc.subKind == "HASH") || (sub.Expr == nil) != (tc.subKind == "KEY") || sub.Definitions != nil || sub.Sub != nil {
					t.Fatalf("subpartition defaults = %#v", sub)
				}
				if tc.subColumns != 0 {
					assertSourceIdent(t, sql, sub.ColumnNames[0].Parts[0], "键", "`键`", lex.QuoteBacktick, false)
				}
				if raw, err := sub.Span().Slice(sql); err != nil || raw != tc.clause[strings.Index(tc.clause, "SUBPARTITION"):] {
					t.Fatalf("subpartition span = %q/%v", raw, err)
				}
			}
			if got := restore(t, n); got != tc.want {
				t.Fatalf("partition Restore = %q, want %q", got, tc.want)
			}
		})
	}
	for _, tc := range []struct {
		name, definition, want string
		boundaries, options    int
		omitKeyword, omitParen bool
	}{
		{name: "definition no boundary", definition: "PARTITION `分``区`", want: "PARTITION `分``区`"},
		{name: "definition bare maxvalue", definition: "`分``区` VALUES LESS THAN MAXVALUE", want: "`分``区` VALUES LESS THAN MAXVALUE", boundaries: 1, omitKeyword: true, omitParen: true},
		{name: "definition parenthesized maxvalue", definition: "PARTITION `分``区` VALUES LESS THAN (MAXVALUE)", want: "PARTITION `分``区` VALUES LESS THAN (MAXVALUE)", boundaries: 1},
		{name: "definition tuple and duplicate options", definition: "PARTITION `分``区` VALUES LESS THAN (1,MAXVALUE) COMMENT='one' COMMENT='two'", want: "PARTITION `分``区` VALUES LESS THAN (1, MAXVALUE) COMMENT = 'one' COMMENT = 'two'", boundaries: 2, options: 2},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := "ALTER TABLE t ADD PARTITION (" + tc.definition + ")"
			n := mustParseOne(t, sql).(*ast.AlterTableStmt).Specs[0].PartDefinitions[0]
			if len(n.LessThan) != tc.boundaries || (n.LessThan == nil) != (tc.boundaries == 0) || len(n.Options) != tc.options || (n.Options == nil) != (tc.options == 0) || n.OmitPartitionKeyword != tc.omitKeyword || n.OmitValueParentheses != tc.omitParen {
				t.Fatalf("partition definition = %#v", n)
			}
			assertSourceIdent(t, sql, n.Name, "分`区", "`分``区`", lex.QuoteBacktick, false)
			if raw, err := n.Span().Slice(sql); err != nil || raw != tc.definition {
				t.Fatalf("partition definition span = %q/%v", raw, err)
			}
			if tc.boundaries != 0 {
				if _, ok := n.LessThan[tc.boundaries-1].(*ast.MaxValueExpr); !ok {
					t.Fatalf("MAXVALUE boundary type = %T", n.LessThan[tc.boundaries-1])
				}
			}
			if tc.options != 0 {
				if n.Options[0] == n.Options[1] || n.Options[0].StrValue != "one" || n.Options[1].StrValue != "two" {
					t.Fatal("duplicate partition options lost order or ownership")
				}
			}
			if got := restore(t, n); got != tc.want {
				t.Fatalf("partition definition Restore = %q, want %q", got, tc.want)
			}
		})
	}
	t.Run("partition expression subpartition definition visitor", func(t *testing.T) {
		n := mustParseOne(t, "ALTER TABLE t PARTITION BY RANGE (1) SUBPARTITION BY HASH (2) (PARTITION p VALUES LESS THAN (3) COMMENT='x')").(*ast.AlterTableStmt).Specs[0].Partition
		def := n.Definitions[0]
		var seen []ast.Node
		if _, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			seen = append(seen, node)
			return node, false
		}}); !ok || !reflect.DeepEqual(seen, []ast.Node{n, n.Expr, n.Sub, n.Sub.Expr, def, def.LessThan[0], def.Options[0]}) {
			t.Fatalf("partition concrete visitor order = %#v/%v", seen, ok)
		}
		oldExpr := n.Expr
		nextExpr := &ast.LiteralExpr{BaseLiteralExpr: pkast.BaseLiteralExpr{Kind: pkast.LiteralInteger, Value: "9"}}
		if _, ok := n.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
			if node == oldExpr {
				return nextExpr, true
			}
			return node, true
		}}); !ok || n.Expr != nextExpr {
			t.Fatal("partition expression replacement was not written back")
		}
		if _, ok := n.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
			if node == nextExpr {
				return &ast.TableOption{}, true
			}
			return node, true
		}}); ok || n.Expr != nextExpr {
			t.Fatal("partition accepted a non-expression")
		}
		oldSub := n.Sub
		nextSub := *oldSub
		if _, ok := n.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
			if node == oldSub {
				return &nextSub, true
			}
			return node, true
		}}); !ok || n.Sub != &nextSub {
			t.Fatal("subpartition replacement was not written back")
		}
		assertVisitorControls(t, n, func(node ast.Node) bool { return node == nextExpr })
	})
	t.Run("partition definition boundary and option visitor", func(t *testing.T) {
		n := mustParseOne(t, "ALTER TABLE t ADD PARTITION (PARTITION p VALUES LESS THAN (1) COMMENT='x')").(*ast.AlterTableStmt).Specs[0].PartDefinitions[0]
		oldExpr, oldOption := n.LessThan[0], n.Options[0]
		nextExpr := &ast.MaxValueExpr{}
		nextOption := &ast.TableOption{Tp: ast.TableOptionComment, StrValue: "new"}
		if _, ok := n.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
			if node == oldExpr {
				return nextExpr, true
			}
			if node == oldOption {
				return nextOption, true
			}
			return node, true
		}}); !ok || n.LessThan[0] != nextExpr || n.Options[0] != nextOption || nextExpr.Span().Valid() || nextOption.Span().Valid() {
			t.Fatal("partition boundary/option writeback or synthetic spans changed")
		}
		if got := restore(t, n); got != "PARTITION `p` VALUES LESS THAN (MAXVALUE) COMMENT = 'new'" {
			t.Fatalf("replaced definition Restore = %q", got)
		}
		if _, ok := n.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
			if node == nextExpr {
				return nextOption, true
			}
			return node, true
		}}); ok || n.LessThan[0] != nextExpr {
			t.Fatal("partition boundary accepted a table option")
		}
		assertVisitorControls(t, n, func(node ast.Node) bool { return node == nextExpr })
	})
	for _, tc := range []struct {
		name, want string
		node       ast.Node
	}{
		{name: "unsupported bare boundary", node: &ast.PartitionDefinition{OmitValueParentheses: true}, want: "restore partition definition: bare boundary requires MAXVALUE"},
		{name: "unsupported empty boundary", node: &ast.PartitionDefinition{LessThan: []ast.ExprNode{}}, want: "restore partition definition: empty boundary"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			var out strings.Builder
			err := tc.node.Restore(dformat.NewRestoreCtx(dformat.DefaultRestoreFlags, &out))
			if err == nil || err.Error() != tc.want {
				t.Fatalf("unsupported Restore = %v", err)
			}
		})
	}
	for _, tc := range []struct{ name, sql, want string }{
		{name: "invalid missing partition expression", sql: "ALTER TABLE t PARTITION BY HASH (", want: "line 1 column 33 near \"\" "},
		{name: "invalid missing partition count", sql: "ALTER TABLE t ADD PARTITION PARTITIONS", want: "line 1 column 38 near \"\" "},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parserpkg.New()
			_, err := p.ParseOneStmt(tc.sql)
			if err == nil || err.Error() != tc.want {
				t.Fatalf("exact syntax diagnostic = %v, want %q", err, tc.want)
			}
			chain, ok := err.(interface{ Cause() error })
			if !ok || chain.Cause() == nil || chain.Cause().Error() != tc.want {
				t.Fatal("syntax error Cause changed")
			}
			if _, err := p.ParseOneStmt("ALTER TABLE t REMOVE PARTITIONING"); err != nil {
				t.Fatal(err)
			}
		})
	}
}
func TestTableRenameDropConstructionAlignment(t *testing.T) {
	// SQL expectations are source-derived and await the parent's frozen probe.
	for _, tc := range []struct {
		name, sql, want, kind string
		tables                []string
		exists, temporary     bool
	}{
		{name: "alter rename to", sql: "ALTER TABLE `库`.`表``名` RENAME TO `库`.`新``表`", want: "ALTER TABLE `库`.`表``名` RENAME AS `库`.`新``表`", kind: "alter table", tables: []string{"表`名", "新`表"}},
		{name: "alter rename bare", sql: "ALTER TABLE `库`.`表``名` RENAME `库`.`新``表`", want: "ALTER TABLE `库`.`表``名` RENAME AS `库`.`新``表`", kind: "alter table", tables: []string{"表`名", "新`表"}},
		{name: "alter rename as", sql: "ALTER TABLE `库`.`表``名` RENAME AS `库`.`新``表`", want: "ALTER TABLE `库`.`表``名` RENAME AS `库`.`新``表`", kind: "alter table", tables: []string{"表`名", "新`表"}},
		{name: "alter rename index", sql: "ALTER TABLE `库`.`表``名` RENAME INDEX `旧``索` TO `新``索`", want: "ALTER TABLE `库`.`表``名` RENAME INDEX `旧``索` TO `新``索`", kind: "alter index", tables: []string{"表`名"}},
		{name: "alter rename same key", sql: "ALTER TABLE `库`.`表``名` RENAME KEY `索` TO `索`", want: "ALTER TABLE `库`.`表``名` RENAME INDEX `索` TO `索`", kind: "alter index", tables: []string{"表`名"}},
		{name: "rename one pair", sql: "RENAME TABLE `库`.`表``名` TO `库`.`新``表`", want: "RENAME TABLE `库`.`表``名` TO `库`.`新``表`", kind: "rename", tables: []string{"表`名", "新`表"}},
		{name: "rename duplicate source pairs", sql: "RENAME TABLE `库`.`表``名` TO `库`.`新``表`, `库`.`表``名` TO `库`.`新``表`", want: "RENAME TABLE `库`.`表``名` TO `库`.`新``表`, `库`.`表``名` TO `库`.`新``表`", kind: "rename", tables: []string{"表`名", "新`表", "表`名", "新`表"}},
		{name: "drop table default", sql: "DROP TABLE `库`.`表``名`", want: "DROP TABLE `库`.`表``名`", kind: "drop", tables: []string{"表`名"}},
		{name: "drop temporary", sql: "DROP TEMPORARY TABLE `库`.`表``名`", want: "DROP TEMPORARY TABLE `库`.`表``名`", kind: "drop", tables: []string{"表`名"}, temporary: true},
		{name: "drop plural duplicates cascade", sql: "DROP TABLES IF EXISTS `库`.`表``名`, `库`.`表``名` CASCADE", want: "DROP TABLE IF EXISTS `库`.`表``名`, `库`.`表``名`", kind: "drop", tables: []string{"表`名", "表`名"}, exists: true},
		{name: "drop temporary exists restrict", sql: "DROP TEMPORARY TABLE IF EXISTS `库`.`表``名` RESTRICT", want: "DROP TEMPORARY TABLE IF EXISTS `库`.`表``名`", kind: "drop", tables: []string{"表`名"}, exists: true, temporary: true},
		{name: "drop view default", sql: "DROP VIEW `库`.`表``名`", want: "DROP VIEW `库`.`表``名`", kind: "view", tables: []string{"表`名"}},
		{name: "drop view exists cascade", sql: "DROP VIEW IF EXISTS `库`.`表``名` CASCADE", want: "DROP VIEW IF EXISTS `库`.`表``名`", kind: "view", tables: []string{"表`名"}, exists: true},
		{name: "drop view duplicates restrict", sql: "DROP VIEW `库`.`表``名`, `库`.`表``名` RESTRICT", want: "DROP VIEW `库`.`表``名`, `库`.`表``名`", kind: "view", tables: []string{"表`名", "表`名"}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parserpkg.New()
			sql := "/*é*/ " + tc.sql
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			if raw, err := stmt.Span().Slice(sql); err != nil || raw != tc.sql {
				t.Fatalf("rename/drop span = %q/%v", raw, err)
			}
			var tableNodes []*ast.TableName
			switch n := stmt.(type) {
			case *ast.AlterTableStmt:
				if len(n.Specs) != 1 {
					t.Fatalf("rename ALTER specs = %#v", n.Specs)
				}
				spec := n.Specs[0]
				if spec.Constraint != nil || spec.Options != nil || spec.PartDefinitions != nil || spec.Partition != nil {
					t.Fatalf("rename unrelated fields = %#v", spec)
				}
				if tc.kind == "alter table" {
					if spec.Tp != ast.AlterTableRenameTable || spec.NewTable == nil {
						t.Fatalf("rename target = %#v", spec)
					}
				} else {
					if spec.Tp != ast.AlterTableRenameIndex || spec.NewTable != nil {
						t.Fatalf("rename index = %#v", spec)
					}
					if tc.name == "alter rename same key" {
						assertSourceIdent(t, sql, spec.FromKey, "索", "`索`", lex.QuoteBacktick, false)
						assertSourceIdent(t, sql, spec.ToKey, "索", "`索`", lex.QuoteBacktick, true)
						if spec.FromKey.Span == spec.ToKey.Span {
							t.Fatal("duplicate rename tokens share a source range")
						}
					} else {
						assertSourceIdent(t, sql, spec.FromKey, "旧`索", "`旧``索`", lex.QuoteBacktick, false)
						assertSourceIdent(t, sql, spec.ToKey, "新`索", "`新``索`", lex.QuoteBacktick, false)
					}
				}
				if raw, err := spec.Span().Slice(sql); err != nil || raw != tc.sql[strings.Index(tc.sql, "RENAME"):] {
					t.Fatalf("rename spec span = %q/%v", raw, err)
				}
			case *ast.RenameTableStmt:
				if tc.kind != "rename" || n.Renames == nil || len(n.Renames)*2 != len(tc.tables) {
					t.Fatalf("rename list = %#v", n.Renames)
				}
				for i, pair := range n.Renames {
					if pair.Table == nil || pair.NewTable == nil || pair.Table == pair.NewTable || i > 0 && pair == n.Renames[i-1] {
						t.Fatal("rename pair pointer ownership changed")
					}
					if raw, err := pair.Span().Slice(sql); err != nil || raw != "`库`.`表``名` TO `库`.`新``表`" {
						t.Fatalf("rename pair span = %q/%v", raw, err)
					}
				}
			case *ast.DropTableStmt:
				if tc.kind != "drop" && tc.kind != "view" || n.IsView != (tc.kind == "view") || n.IfExists != tc.exists || n.Temporary != tc.temporary || n.Tables == nil || len(n.Tables) != len(tc.tables) {
					t.Fatalf("DROP flags/list = %#v", n)
				}
			default:
				t.Fatalf("unexpected outer type %T", stmt)
			}
			var names []string
			if _, ok := stmt.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				if table, ok := node.(*ast.TableName); ok {
					tableNodes = append(tableNodes, table)
					parts := table.Name.Parts
					if len(parts) != 2 || parts[0].Name != "库" || parts[0].Raw != "`库`" || parts[0].Quote != lex.QuoteBacktick {
						t.Fatalf("qualified rename/drop table = %#v", parts)
					}
					for _, id := range parts {
						if raw, err := id.Span.Slice(sql); err != nil || raw != id.Raw || id.Quote != lex.QuoteBacktick {
							t.Fatalf("table identifier source = %#v/%q/%v", id, raw, err)
						}
					}
					names = append(names, parts[1].Name)
				}
				return node, false
			}}); !ok || !reflect.DeepEqual(names, tc.tables) {
				t.Fatalf("table visitor order = %#v/%v", names, ok)
			}
			for i := 1; i < len(tableNodes); i++ {
				if tableNodes[i] == tableNodes[i-1] || tableNodes[i].Name.Span == tableNodes[i-1].Name.Span {
					t.Fatal("distinct source table occurrences share a pointer or name span")
				}
			}
			before := restoreStmt(t, stmt)
			if before != tc.want {
				t.Fatalf("rename/drop Restore = %q, want %q", before, tc.want)
			}
			if _, err := p.ParseOneStmt("RENAME TABLE t TO"); err == nil {
				t.Fatal("accepted missing rename destination")
			}
			if _, err := p.ParseOneStmt("DROP TABLE later"); err != nil {
				t.Fatal(err)
			}
			if restoreStmt(t, stmt) != before {
				t.Fatal("parser reuse changed retained rename/drop result")
			}
		})
	}
	for _, tc := range []struct{ name, sql string }{
		{name: "rename visitor", sql: "RENAME TABLE a TO b, c TO d"},
		{name: "drop visitor", sql: "DROP TABLE a,b"},
		{name: "alter rename visitor", sql: "ALTER TABLE a RENAME TO b"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			stmt := mustParseOne(t, tc.sql)
			var tables []*ast.TableName
			if _, ok := stmt.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				if table, ok := node.(*ast.TableName); ok {
					tables = append(tables, table)
				}
				return node, false
			}}); !ok || len(tables) < 2 {
				t.Fatal("visitor missed source or destination table")
			}
			old := tables[1]
			next := *old
			next.Name = ast.QualifiedName{Parts: []lex.Ident{{Name: "replacement", Span: loc.InvalidSpan()}}, Span: loc.InvalidSpan()}
			next.SetSpan(loc.InvalidSpan())
			if _, ok := stmt.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
				if node == old {
					return &next, true
				}
				return node, true
			}}); !ok {
				t.Fatal("valid table replacement was rejected")
			}
			written := false
			if _, ok := stmt.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				written = written || node == &next
				return node, false
			}}); !ok || !written || next.Span().Valid() || !strings.Contains(restoreStmt(t, stmt), "`replacement`") {
				t.Fatal("table replacement was not retained with its synthetic span")
			}
			before := restoreStmt(t, stmt)
			if _, ok := stmt.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
				if node == &next {
					return &ast.TableOption{}, true
				}
				return node, true
			}}); ok || restoreStmt(t, stmt) != before {
				t.Fatal("rename/drop accepted a non-table replacement")
			}
			assertVisitorControls(t, stmt, func(node ast.Node) bool { return node == tables[0] })
		})
	}
	for _, tc := range []struct {
		name, want string
		node       ast.Node
	}{
		{name: "unsupported empty renames", node: &ast.RenameTableStmt{}, want: "restore rename table: missing renames"},
		{name: "unsupported missing pair target", node: &ast.TableRename{}, want: "restore table rename: missing table"},
		{name: "unsupported nil drop target", node: &ast.DropTableStmt{Tables: []*ast.TableName{nil}}, want: "restore drop table: nil table at 0"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			var out strings.Builder
			err := tc.node.Restore(dformat.NewRestoreCtx(dformat.DefaultRestoreFlags, &out))
			if err == nil || err.Error() != tc.want {
				t.Fatalf("unsupported Restore = %v", err)
			}
		})
	}
	for _, tc := range []struct{ name, sql, want string }{
		{name: "invalid missing rename target", sql: "RENAME TABLE t TO", want: "line 1 column 17 near \"\" "},
		{name: "invalid missing drop table", sql: "DROP TABLE", want: "line 1 column 10 near \"\" "},
		{name: "invalid missing drop view", sql: "DROP VIEW IF EXISTS", want: "line 1 column 19 near \"\" "},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parserpkg.New()
			_, err := p.ParseOneStmt(tc.sql)
			if err == nil || err.Error() != tc.want {
				t.Fatalf("exact syntax diagnostic = %v, want %q", err, tc.want)
			}
			chain, ok := err.(interface{ Cause() error })
			if !ok || chain.Cause() == nil || chain.Cause().Error() != tc.want {
				t.Fatal("syntax error Cause changed")
			}
			if _, err := p.ParseOneStmt("RENAME TABLE a TO b"); err != nil {
				t.Fatal(err)
			}
		})
	}
}
func TestIndexConstructionAlignment(t *testing.T) {
	for _, tc := range []struct {
		name, prefix, suffix, optionRaw, optionRestore, indexType, comment string
		block                                                              uint64
	}{
		{name: "empty-options", indexType: ""},
		{name: "prefix-fallback", prefix: " USING HASH", indexType: "HASH", optionRestore: " USING HASH"},
		{name: "prefix-with-comment", prefix: " USING HASH", suffix: " COMMENT '注'", optionRaw: "COMMENT '注'", indexType: "HASH", comment: "注", optionRestore: " USING HASH COMMENT '注'"},
		{name: "suffix-using", prefix: " USING HASH", suffix: " USING BTREE", optionRaw: "USING BTREE", indexType: "BTREE", optionRestore: " USING BTREE"},
		{name: "type-btree", suffix: " TYPE BTREE", optionRaw: "TYPE BTREE", indexType: "BTREE", optionRestore: " USING BTREE"},
		{name: "type-hash", suffix: " TYPE HASH", optionRaw: "TYPE HASH", indexType: "HASH", optionRestore: " USING HASH"},
		{name: "type-rtree", suffix: " TYPE RTREE", optionRaw: "TYPE RTREE", indexType: "RTREE", optionRestore: " USING RTREE"},
		{name: "block", suffix: " KEY_BLOCK_SIZE=8", optionRaw: "KEY_BLOCK_SIZE=8", block: 8, optionRestore: " KEY_BLOCK_SIZE=8"},
		{name: "comment", suffix: " COMMENT '注'", optionRaw: "COMMENT '注'", comment: "注", optionRestore: " COMMENT '注'"},
		{name: "merge-priority-order", suffix: " COMMENT 'a' COMMENT '' TYPE HASH KEY_BLOCK_SIZE=4 COMMENT 'b'", optionRaw: "COMMENT 'a'", comment: "b", indexType: "HASH", block: 4, optionRestore: " KEY_BLOCK_SIZE=4 USING HASH COMMENT 'b'"},
		{name: "zero-first-block-keeps-span", suffix: " KEY_BLOCK_SIZE=0 COMMENT 'b'", optionRaw: "KEY_BLOCK_SIZE=0", comment: "b", optionRestore: " COMMENT 'b'"},
		{name: "last-positive-block", suffix: " KEY_BLOCK_SIZE=4 KEY_BLOCK_SIZE=0 KEY_BLOCK_SIZE=8", optionRaw: "KEY_BLOCK_SIZE=4", block: 8, optionRestore: " KEY_BLOCK_SIZE=8"},
		{name: "first-empty-comment-keeps-span", suffix: " COMMENT '' TYPE HASH", optionRaw: "COMMENT ''", indexType: "HASH", optionRestore: " USING HASH"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := "CREATE UNIQUE INDEX `索`" + tc.prefix + " ON `库`.`表` (`列`(3) DESC, `列`)" + tc.suffix
			n := mustParseOne(t, sql).(*ast.CreateIndexStmt)
			if !n.Unique || n.IndexName.Name != "索" || n.IndexName.Raw != "`索`" || n.IndexName.Quote != lex.QuoteBacktick {
				t.Fatalf("index=%#v", n)
			}
			if raw, err := n.IndexName.Span.Slice(sql); err != nil || raw != "`索`" {
				t.Fatalf("name raw=%q error=%v", raw, err)
			}
			if raw, err := n.Span().Slice(sql); err != nil || raw != sql {
				t.Fatalf("statement raw=%q error=%v", raw, err)
			}
			if len(n.Table.Name.Parts) != 2 || n.Table.Name.Parts[0].Raw != "`库`" || n.Table.Name.Parts[1].Raw != "`表`" || len(n.Keys) != 2 {
				t.Fatalf("table=%#v keys=%#v", n.Table, n.Keys)
			}
			first, ok := n.Keys[0].(*ast.IndexKeyPart)
			if !ok {
				t.Fatalf("first key=%T", n.Keys[0])
			}
			second, ok := n.Keys[1].(*ast.IndexKeyPart)
			if !ok || first == second || first.Expr != nil || second.Expr != nil || first.PrefixLength != 3 || second.PrefixLength != -1 || !first.Desc || second.Desc {
				t.Fatalf("keys=%#v / %#v", first, second)
			}
			if len(first.Column.Parts) != 1 || first.Column.Parts[0].Raw != "`列`" || second.Column.Parts[0].Raw != "`列`" || first.Column.Parts[0].Span == second.Column.Parts[0].Span {
				t.Fatalf("duplicate columns=%#v / %#v", first.Column, second.Column)
			}
			if raw, err := first.Span().Slice(sql); err != nil || raw != "`列`(3) DESC" {
				t.Fatalf("key raw=%q error=%v", raw, err)
			}
			option := n.IndexOption
			if option == nil {
				t.Fatal("missing default index option")
			}
			if option.Tp.String() != tc.indexType || option.Comment != tc.comment || option.KeyBlockSize != tc.block {
				t.Fatalf("option=%#v type=%q", option, option.Tp.String())
			}
			if tc.optionRaw != "" {
				if raw, err := option.Span().Slice(sql); err != nil || raw != tc.optionRaw {
					t.Fatalf("first option raw=%q want=%q error=%v", raw, tc.optionRaw, err)
				}
			}
			want := "CREATE UNIQUE INDEX `索` ON `库`.`表` (`列`(3) DESC, `列`)" + tc.optionRestore
			if got := restoreStmt(t, n); got != want || n.IndexOption != option {
				t.Fatalf("restore=%q want=%q option identity changed=%v", got, want, n.IndexOption != option)
			}
		})
	}
	t.Run("expression-keys", func(t *testing.T) {
		const sql = "CREATE INDEX i ON t ((1), (2))"
		n := mustParseOne(t, sql).(*ast.CreateIndexStmt)
		if n.Unique || len(n.Keys) != 2 {
			t.Fatalf("index=%#v", n)
		}
		for i, want := range []string{"1", "2"} {
			key := n.Keys[i].(*ast.IndexKeyPart)
			literal, ok := key.Expr.(*ast.LiteralExpr)
			if !ok || literal.Value != want || key.PrefixLength != 0 || key.Desc || key.Column.Parts != nil {
				t.Fatalf("key=%#v expr=%T", key, key.Expr)
			}
			if raw, err := literal.Span().Slice(sql); err != nil || raw != want {
				t.Fatalf("expression raw=%q error=%v", raw, err)
			}
			if raw, err := key.Span().Slice(sql); err != nil || raw != "("+want+")" {
				t.Fatalf("key raw=%q error=%v", raw, err)
			}
		}
		if got := restoreStmt(t, n); got != "CREATE INDEX `i` ON `t` ((1), (2))" {
			t.Fatalf("restore=%q", got)
		}
	})
	t.Run("drop-quoted", func(t *testing.T) {
		const sql = "DROP INDEX IF EXISTS `索``名` ON `库`.`表`"
		n := mustParseOne(t, sql).(*ast.DropIndexStmt)
		if !n.IfExists || n.IndexName.Name != "索`名" || n.IndexName.Raw != "`索``名`" || n.IndexName.Quote != lex.QuoteBacktick || len(n.Table.Name.Parts) != 2 {
			t.Fatalf("drop=%#v", n)
		}
		if raw, err := n.IndexName.Span.Slice(sql); err != nil || raw != "`索``名`" {
			t.Fatalf("name raw=%q error=%v", raw, err)
		}
		if got := restoreStmt(t, n); got != sql {
			t.Fatalf("restore=%q", got)
		}
	})
	t.Run("drop-default", func(t *testing.T) {
		n := mustParseOne(t, "DROP INDEX i ON t").(*ast.DropIndexStmt)
		if n.IfExists || n.IndexName.Name != "i" || restoreStmt(t, n) != "DROP INDEX `i` ON `t`" {
			t.Fatalf("drop=%#v", n)
		}
	})
	t.Run("visitor-writeback-rejection-skip", func(t *testing.T) {
		n := mustParseOne(t, "CREATE INDEX i ON t ((1)) COMMENT 'old'").(*ast.CreateIndexStmt)
		key := n.Keys[0].(*ast.IndexKeyPart)
		literal := key.Expr.(*ast.LiteralExpr)
		option := n.IndexOption
		replacement := *option
		replacement.Comment = "new"
		_, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			if node == option {
				return &replacement, true
			}
			return node, false
		}, leave: func(node ast.Node) (ast.Node, bool) {
			if node == literal {
				return replaceLiteral(literal, "9"), true
			}
			return node, true
		}})
		if !ok || n.IndexOption != &replacement || key.Expr == literal || key.Expr.(*ast.LiteralExpr).Value != "9" || literal.Value != "1" {
			t.Fatalf("writeback ok=%v option=%#v expr=%#v", ok, n.IndexOption, key.Expr)
		}
		assertVisitorControls(t, n, func(node ast.Node) bool { return node == key })
		_, ok = n.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
			if node == &replacement {
				return &ast.TableName{}, true
			}
			return node, true
		}})
		if ok || n.IndexOption != &replacement {
			t.Fatal("accepted an incompatible option replacement")
		}
	})
	t.Run("unsupported-conflicting-key-restore", func(t *testing.T) {
		n := mustParseOne(t, "CREATE INDEX i ON t (c)").(*ast.CreateIndexStmt)
		key := n.Keys[0].(*ast.IndexKeyPart)
		key.Expr = mustParseOne(t, "SELECT 1").(*ast.SelectStmt).Fields.Items[0].Expr
		var out strings.Builder
		err := key.Restore(dformat.NewRestoreCtx(dformat.DefaultRestoreFlags, &out))
		if err == nil || err.Error() != "restore index key part: expression conflicts with column or prefix length" {
			t.Fatalf("restore error=%v", err)
		}
	})
	t.Run("retained-reuse-and-native-error", func(t *testing.T) {
		p := parserpkg.New()
		kept, err := p.ParseOneStmt("CREATE INDEX `索` ON `表` ((?)) COMMENT '留'")
		if err != nil {
			t.Fatal(err)
		}
		n := kept.(*ast.CreateIndexStmt)
		option := n.IndexOption
		key := n.Keys[0]
		before := restoreStmt(t, kept)
		failed, err := p.ParseOneStmt("CREATE INDEX")
		if failed != nil || err == nil || err.Error() != "line 1 column 12 near \"\" " || reflect.TypeOf(err).String() != "*errors.withStack" {
			t.Fatalf("node=%T error=%v", failed, err)
		}
		wrapped, ok := err.(interface {
			Cause() error
			Unwrap() error
		})
		if !ok || wrapped.Cause() != wrapped.Unwrap() || reflect.TypeOf(wrapped.Cause()).String() != "*errors.errorString" || reflect.TypeOf(wrapped.Cause()).Elem().PkgPath() != "errors" {
			t.Fatalf("error carrier=%T", err)
		}
		if _, structured := err.(interface{ Span() loc.Span }); structured {
			t.Fatal("native scanner error acquired a structured span")
		}
		again, err := p.ParseOneStmt("SELECT ?")
		if err != nil || again.(*ast.SelectStmt).Fields.Items[0].Expr.(*ast.ParamMarkerExpr).Index != 0 {
			t.Fatalf("recovery=%T error=%v", again, err)
		}
		if n.IndexOption != option || n.Keys[0] != key || restoreStmt(t, kept) != before {
			t.Fatal("retained index changed after parser reuse")
		}
	})
}
func TestProgramDDLConstructionAlignment(t *testing.T) {
	for _, tc := range []struct {
		name, kind string
		exists     bool
	}{
		{name: "drop-function", kind: "FUNCTION"},
		{name: "drop-function-if-exists", kind: "FUNCTION", exists: true},
		{name: "drop-procedure", kind: "PROCEDURE"},
		{name: "drop-procedure-if-exists", kind: "PROCEDURE", exists: true},
		{name: "drop-trigger", kind: "TRIGGER"},
		{name: "drop-trigger-if-exists", kind: "TRIGGER", exists: true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			prefix := "DROP " + tc.kind + " "
			if tc.exists {
				prefix += "IF EXISTS "
			}
			sql := prefix + "`库`.`程``名`"
			stmt := mustParseOne(t, sql)
			var name *ast.TableName
			var exists bool
			switch n := stmt.(type) {
			case *ast.DropFunctionStmt:
				name, exists = n.Name, n.IfExists
				if tc.kind != "FUNCTION" {
					t.Fatalf("statement=%T", stmt)
				}
			case *ast.DropProcedureStmt:
				name, exists = n.Name, n.IfExists
				if tc.kind != "PROCEDURE" {
					t.Fatalf("statement=%T", stmt)
				}
			case *ast.DropTriggerStmt:
				name, exists = n.Name, n.IfExists
				if tc.kind != "TRIGGER" {
					t.Fatalf("statement=%T", stmt)
				}
			default:
				t.Fatalf("statement=%T", stmt)
			}
			if exists != tc.exists || name == nil || len(name.Name.Parts) != 2 || name.Name.Parts[0].Raw != "`库`" || name.Name.Parts[1].Name != "程`名" || name.Name.Parts[1].Raw != "`程``名`" || name.Name.Parts[1].Quote != lex.QuoteBacktick {
				t.Fatalf("name=%#v exists=%v", name, exists)
			}
			if raw, err := name.Name.Parts[1].Span.Slice(sql); err != nil || raw != "`程``名`" {
				t.Fatalf("name raw=%q error=%v", raw, err)
			}
			if raw, err := stmt.Span().Slice(sql); err != nil || raw != sql {
				t.Fatalf("statement raw=%q error=%v", raw, err)
			}
			if got := restoreStmt(t, stmt); got != sql {
				t.Fatalf("restore=%q want=%q", got, sql)
			}
			assertVisitorControls(t, stmt, func(node ast.Node) bool { return node == name })
		})
	}
	for _, tc := range []struct {
		name, sql, keyword, soname, restore string
		replace, exists, aggregate          bool
	}{
		{name: "udf-string", sql: "CREATE FUNCTION `库`.`函` RETURNS STRING SONAME 'lib.so'", keyword: "CHAR", soname: "lib.so", restore: "CREATE FUNCTION `库`.`函` RETURNS CHAR SONAME 'lib.so'"},
		{name: "udf-discarded-view-options", sql: "CREATE OR REPLACE ALGORITHM=MERGE DEFINER='u'@'h' SQL SECURITY INVOKER FUNCTION IF NOT EXISTS `库`.`函` RETURNS INT SONAME '库.so'", keyword: "INT", soname: "库.so", replace: true, exists: true, restore: "CREATE FUNCTION IF NOT EXISTS `库`.`函` RETURNS INT SONAME '库.so'"},
		{name: "aggregate-string", sql: "CREATE AGGREGATE FUNCTION `库`.`函` RETURNS STRING SONAME 'a.so'", keyword: "CHAR", soname: "a.so", aggregate: true, restore: "CREATE AGGREGATE FUNCTION `库`.`函` RETURNS CHAR SONAME 'a.so'"},
		{name: "aggregate-if-not-exists", sql: "CREATE AGGREGATE FUNCTION IF NOT EXISTS `库`.`函` RETURNS DOUBLE SONAME 'a.so'", keyword: "DOUBLE", soname: "a.so", aggregate: true, exists: true, restore: "CREATE AGGREGATE FUNCTION IF NOT EXISTS `库`.`函` RETURNS DOUBLE SONAME 'a.so'"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			n := mustParseOne(t, tc.sql).(*ast.CreateFunctionStmt)
			if n.OrReplace != tc.replace || n.IfNotExists != tc.exists || n.Aggregate != tc.aggregate || n.Soname != tc.soname || n.Definer != nil || n.Params != nil || n.ReturnsRowType != nil || n.Characteristics != nil || n.Body != nil {
				t.Fatalf("function=%#v", n)
			}
			if n.Name == nil || len(n.Name.Name.Parts) != 2 || n.Name.Name.Parts[0].Raw != "`库`" || n.Name.Name.Parts[1].Raw != "`函`" || n.ReturnType == nil || n.ReturnType.Keyword() != tc.keyword || n.ReturnType.Modifiers != nil || n.ReturnType.Unsigned || n.ReturnType.Zerofill {
				t.Fatalf("name=%#v return=%#v", n.Name, n.ReturnType)
			}
			if raw, err := n.Span().Slice(tc.sql); err != nil || raw != tc.sql {
				t.Fatalf("statement raw=%q error=%v", raw, err)
			}
			if got := restoreStmt(t, n); got != tc.restore {
				t.Fatalf("restore=%q want=%q", got, tc.restore)
			}
		})
	}
	for _, tc := range []struct {
		name, direction, typ, keyword, restore string
		dir                                    ast.FuncParamDir
	}{
		{name: "param-implicit-in", typ: "INT", keyword: "INT", dir: ast.FuncParamDirIn, restore: "`参``数` INT"},
		{name: "param-explicit-in", direction: "IN ", typ: "CHAR(2)", keyword: "CHAR", dir: ast.FuncParamDirIn, restore: "`参``数` CHAR(2)"},
		{name: "param-out", direction: "OUT ", typ: "VARCHAR(3)", keyword: "VARCHAR", dir: ast.FuncParamDirOut, restore: "OUT `参``数` VARCHAR(3)"},
		{name: "param-inout", direction: "INOUT ", typ: "DECIMAL(4,0)", keyword: "DECIMAL", dir: ast.FuncParamDirInOut, restore: "INOUT `参``数` DECIMAL(4,0)"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := "CREATE PROCEDURE p(" + tc.direction + "`参``数` " + tc.typ + ") BEGIN END"
			n := mustParseOne(t, sql).(*ast.CreateProcedureStmt)
			if len(n.Params) != 1 {
				t.Fatalf("params=%#v", n.Params)
			}
			param := n.Params[0]
			if param == nil || param.Dir != tc.dir || param.Name.Name != "参`数" || param.Name.Raw != "`参``数`" || param.Name.Quote != lex.QuoteBacktick || param.Type == nil || param.Type.Keyword() != tc.keyword {
				t.Fatalf("parameter=%#v", param)
			}
			if raw, err := param.Name.Span.Slice(sql); err != nil || raw != "`参``数`" {
				t.Fatalf("name raw=%q error=%v", raw, err)
			}
			if raw, err := param.Type.Span().Slice(sql); err != nil || raw != tc.typ {
				t.Fatalf("type raw=%q error=%v", raw, err)
			}
			var out strings.Builder
			if err := param.Restore(dformat.NewRestoreCtx(dformat.DefaultRestoreFlags, &out)); err != nil || out.String() != tc.restore {
				t.Fatalf("restore=%q want=%q error=%v", out.String(), tc.restore, err)
			}
		})
	}
	t.Run("visitor-concrete-type-writeback", func(t *testing.T) {
		n := mustParseOne(t, "CREATE FUNCTION f RETURNS STRING SONAME 'a.so'").(*ast.CreateFunctionStmt)
		oldType := n.ReturnType
		replacement := ast.NewTypeName("INT")
		_, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			if node == oldType {
				return replacement, false
			}
			return node, false
		}})
		if !ok || n.ReturnType != replacement || oldType.Keyword() != "CHAR" {
			t.Fatalf("writeback=%v return=%#v", ok, n.ReturnType)
		}
		assertVisitorControls(t, n, func(node ast.Node) bool { return node == replacement })
		_, ok = n.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
			if node == replacement {
				return n.Name, true
			}
			return node, true
		}})
		if ok || n.ReturnType != replacement {
			t.Fatal("accepted incompatible return type")
		}
		p := mustParseOne(t, "CREATE PROCEDURE p(a INT, a INT) BEGIN END").(*ast.CreateProcedureStmt)
		first, second := p.Params[0], p.Params[1]
		if first == second || first.Type == second.Type || first.Name.Span == second.Name.Span {
			t.Fatal("duplicate parameters were aliased")
		}
		typeReplacement := ast.NewTypeName("BIGINT")
		_, ok = p.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			if node == first.Type {
				return typeReplacement, true
			}
			return node, false
		}})
		if !ok || first.Type != typeReplacement || second.Type.Keyword() != "INT" {
			t.Fatal("parameter type writeback changed another parameter")
		}
	})
	t.Run("empty-soname-unsupported-restore", func(t *testing.T) {
		n := mustParseOne(t, "CREATE FUNCTION f RETURNS STRING SONAME ''").(*ast.CreateFunctionStmt)
		if n.Soname != "" || n.Definer != nil {
			t.Fatalf("function=%#v", n)
		}
		var out strings.Builder
		err := n.Restore(dformat.NewRestoreCtx(dformat.DefaultRestoreFlags, &out))
		if err == nil || err.Error() != "restore create function statement: missing definer" {
			t.Fatalf("restore error=%v", err)
		}
	})
	t.Run("retained-reuse-and-native-error", func(t *testing.T) {
		p := parserpkg.New()
		kept, err := p.ParseOneStmt("CREATE FUNCTION `函` RETURNS INT SONAME '留.so'")
		if err != nil {
			t.Fatal(err)
		}
		n := kept.(*ast.CreateFunctionStmt)
		name, typ := n.Name, n.ReturnType
		before := restoreStmt(t, kept)
		failed, err := p.ParseOneStmt("DROP FUNCTION")
		if failed != nil || err == nil || err.Error() != "line 1 column 13 near \"\" " || reflect.TypeOf(err).String() != "*errors.withStack" {
			t.Fatalf("node=%T error=%v", failed, err)
		}
		wrapped, ok := err.(interface {
			Cause() error
			Unwrap() error
		})
		if !ok || wrapped.Cause() != wrapped.Unwrap() || reflect.TypeOf(wrapped.Cause()).String() != "*errors.errorString" || reflect.TypeOf(wrapped.Cause()).Elem().PkgPath() != "errors" {
			t.Fatalf("error carrier=%T", err)
		}
		again, err := p.ParseOneStmt("SELECT ?")
		if err != nil || again.(*ast.SelectStmt).Fields.Items[0].Expr.(*ast.ParamMarkerExpr).Index != 0 {
			t.Fatalf("recovery=%T error=%v", again, err)
		}
		if n.Name != name || n.ReturnType != typ || restoreStmt(t, kept) != before {
			t.Fatal("retained UDF changed after parser reuse")
		}
	})
}
func TestTypeCastConstructionAlignment(t *testing.T) {
	for _, tc := range []struct {
		name, syntax, keyword, restore string
		values, raw                    []string
		unsigned, zerofill             bool
	}{
		{name: "integer-bare", syntax: "INT", keyword: "INT", restore: "INT"},
		{name: "integer-width", syntax: "INT(7)", keyword: "INT", values: []string{"7"}, raw: []string{"7"}, restore: "INT(7)"},
		{name: "integer-union", syntax: "INT(7) UNSIGNED SIGNED ZEROFILL SIGNED", keyword: "INT", values: []string{"7"}, raw: []string{"7"}, unsigned: true, zerofill: true, restore: "INT(7) UNSIGNED ZEROFILL"},
		{name: "boolean-bare", syntax: "BOOL", keyword: "BOOL", restore: "TINYINT(1)"},
		{name: "boolean-union", syntax: "BOOL SIGNED ZEROFILL SIGNED", keyword: "BOOL", unsigned: true, zerofill: true, restore: "TINYINT(1) UNSIGNED ZEROFILL"},
		{name: "decimal-bare", syntax: "DECIMAL", keyword: "DECIMAL", restore: "DECIMAL"},
		{name: "decimal-single-width-lossy", syntax: "DECIMAL(9)", keyword: "DECIMAL", values: []string{"9"}, raw: []string{"9"}, restore: "DECIMAL"},
		{name: "decimal-zero-scale", syntax: "DECIMAL(9,0) ZEROFILL SIGNED", keyword: "DECIMAL", values: []string{"9", "0"}, raw: []string{"9", "0"}, unsigned: true, zerofill: true, restore: "DECIMAL(9,0) UNSIGNED ZEROFILL"},
		{name: "float-bare", syntax: "FLOAT", keyword: "FLOAT", restore: "FLOAT"},
		{name: "float-width-lossy", syntax: "FLOAT(25)", keyword: "FLOAT", values: []string{"25"}, raw: []string{"25"}, restore: "DOUBLE"},
		{name: "float-zero-scale", syntax: "FLOAT(8,0) UNSIGNED ZEROFILL SIGNED", keyword: "FLOAT", values: []string{"8", "0"}, raw: []string{"8", "0"}, unsigned: true, zerofill: true, restore: "FLOAT(8,0) UNSIGNED ZEROFILL"},
		{name: "double-precision", syntax: "DOUBLE(9,2) SIGNED UNSIGNED", keyword: "DOUBLE", values: []string{"9", "2"}, raw: []string{"9", "2"}, unsigned: true, restore: "DOUBLE(9,2) UNSIGNED"},
		{name: "bit-synthesized-one", syntax: "BIT", keyword: "BIT", values: []string{"1"}, raw: []string{""}, restore: "BIT(1)"},
		{name: "bit-zero-mutated-core", syntax: "BIT(0)", keyword: "BIT", values: []string{"1"}, raw: []string{"0"}, restore: "BIT(1)"},
		{name: "bit-maximum", syntax: "BIT(64)", keyword: "BIT", values: []string{"64"}, raw: []string{"64"}, restore: "BIT(64)"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := "CREATE TABLE `表` (`列` " + tc.syntax + ")"
			n := mustParseOne(t, sql).(*ast.CreateTableStmt)
			if len(n.Columns) != 1 {
				t.Fatalf("columns=%#v", n.Columns)
			}
			column, ok := n.Columns[0].(*ast.ColumnDef)
			if !ok {
				t.Fatalf("column=%T", n.Columns[0])
			}
			tp, ok := column.Type.(*ast.TypeName)
			if !ok {
				t.Fatalf("type=%T", column.Type)
			}
			if tp.Keyword() != tc.keyword || tp.Unsigned != tc.unsigned || tp.Zerofill != tc.zerofill || tp.Binary || tp.Charset != (lex.Ident{}) || tp.Collation != (lex.Ident{}) || len(tp.Modifiers) != len(tc.values) || (tp.Modifiers == nil) != (tc.values == nil) {
				t.Fatalf("type=%#v", tp)
			}
			if raw, err := tp.Span().Slice(sql); err != nil || raw != tc.syntax || tp.Text() != tc.syntax {
				t.Fatalf("type raw=%q text=%q error=%v", raw, tp.Text(), err)
			}
			for i, want := range tc.values {
				literal, ok := tp.Modifiers[i].(*ast.LiteralExpr)
				if !ok || literal.Kind != pkast.LiteralInteger || literal.Value != want || literal.Raw != tc.raw[i] {
					t.Fatalf("modifier[%d]=%#v", i, tp.Modifiers[i])
				}
				if tc.raw[i] != "" {
					if raw, err := literal.Span().Slice(sql); err != nil || raw != tc.raw[i] {
						t.Fatalf("modifier raw=%q error=%v", raw, err)
					}
				}
			}
			var out strings.Builder
			if err := tp.Restore(dformat.NewRestoreCtx(dformat.DefaultRestoreFlags, &out)); err != nil || out.String() != tc.restore {
				t.Fatalf("restore=%q want=%q error=%v", out.String(), tc.restore, err)
			}
		})
	}
	for _, tc := range []struct {
		name, syntax, keyword, charset, charsetRaw, restore string
		cast, binary                                        bool
		width                                               string
	}{
		{name: "char-default-zero-modifiers", syntax: "CHAR", keyword: "CHAR", restore: "CHAR"},
		{name: "char-width-binary", syntax: "CHAR(4) BINARY", keyword: "CHAR", width: "4", binary: true, restore: "CHAR(4) BINARY"},
		{name: "char-charset-first", syntax: "CHAR CHARACTER SET `UTF8MB4` BINARY", keyword: "CHAR", charset: "UTF8MB4", charsetRaw: "`UTF8MB4`", binary: true, restore: "CHAR BINARY CHARACTER SET utf8mb4"},
		{name: "varchar-width", syntax: "VARCHAR(5) CHARACTER SET latin1", keyword: "VARCHAR", width: "5", charset: "latin1", charsetRaw: "latin1", restore: "VARCHAR(5) CHARACTER SET latin1"},
		{name: "text-binary-first", syntax: "TEXT BINARY CHARACTER SET latin1", keyword: "TEXT", charset: "latin1", charsetRaw: "latin1", binary: true, restore: "TEXT BINARY CHARACTER SET latin1"},
		{name: "text-binary-charset-lossy", syntax: "TEXT CHARACTER SET binary", keyword: "TEXT", charset: "binary", charsetRaw: "binary", restore: "BLOB"},
		{name: "cast-char-default", syntax: "CHAR", keyword: "CHAR", cast: true, restore: "CHAR"},
		{name: "cast-char-binary-first", syntax: "CHAR(4) BINARY CHARACTER SET latin1", keyword: "CHAR", width: "4", cast: true, binary: true, charset: "latin1", charsetRaw: "latin1", restore: "CHAR(4) BINARY CHARACTER SET latin1"},
		{name: "cast-varchar-charset-first", syntax: "VARCHAR(5) CHARACTER SET latin1 BINARY", keyword: "VARCHAR", width: "5", cast: true, binary: true, charset: "latin1", charsetRaw: "latin1", restore: "VARCHAR(5) BINARY CHARACTER SET latin1"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := "CREATE TABLE t (c " + tc.syntax + ")"
			if tc.cast {
				sql = "SELECT CAST(1 AS " + tc.syntax + ")"
			}
			stmt := mustParseOne(t, sql)
			var tp *ast.TypeName
			if tc.cast {
				cast := stmt.(*ast.SelectStmt).Fields.Items[0].Expr.(*ast.FuncCastExpr)
				if cast.FunctionType != ast.CastFunction || cast.TimeZone != nil {
					t.Fatalf("cast=%#v", cast)
				}
				tp = cast.Type
			} else {
				column, ok := stmt.(*ast.CreateTableStmt).Columns[0].(*ast.ColumnDef)
				if !ok {
					t.Fatalf("column=%T", stmt.(*ast.CreateTableStmt).Columns[0])
				}
				tp = column.Type.(*ast.TypeName)
			}
			if tp.Keyword() != tc.keyword || tp.Binary != tc.binary || tp.Unsigned || tp.Zerofill || tp.Charset.Name != tc.charset || tp.Charset.Raw != tc.charsetRaw || tp.Collation != (lex.Ident{}) {
				t.Fatalf("type=%#v", tp)
			}
			if tc.charset == "" {
				if tp.Charset != (lex.Ident{}) {
					t.Fatalf("absent charset=%#v", tp.Charset)
				}
			} else {
				if raw, err := tp.Charset.Span.Slice(sql); err != nil || raw != tc.charsetRaw {
					t.Fatalf("charset raw=%q error=%v", raw, err)
				}
				wantQuote := lex.QuoteUnquoted
				if tc.charsetRaw == "`UTF8MB4`" {
					wantQuote = lex.QuoteBacktick
				}
				if tp.Charset.Quote != wantQuote {
					t.Fatalf("charset=%#v", tp.Charset)
				}
			}
			if tc.width == "" {
				if tp.Modifiers != nil {
					t.Fatalf("modifiers=%#v", tp.Modifiers)
				}
			} else {
				if len(tp.Modifiers) != 1 {
					t.Fatalf("modifiers=%#v", tp.Modifiers)
				}
				literal, ok := tp.Modifiers[0].(*ast.LiteralExpr)
				if !ok || literal.Kind != pkast.LiteralInteger || literal.Value != tc.width || literal.Raw != tc.width {
					t.Fatalf("modifier=%#v", tp.Modifiers[0])
				}
			}
			if raw, err := tp.Span().Slice(sql); err != nil || raw != tc.syntax || tp.Text() != tc.syntax {
				t.Fatalf("type raw=%q text=%q error=%v", raw, tp.Text(), err)
			}
			var out strings.Builder
			ctx := dformat.NewRestoreCtx(dformat.DefaultRestoreFlags, &out)
			var err error
			if tc.cast {
				err = tp.RestoreAsCastType(ctx)
			} else {
				err = tp.Restore(ctx)
			}
			if err != nil || out.String() != tc.restore {
				t.Fatalf("restore=%q want=%q error=%v", out.String(), tc.restore, err)
			}
		})
	}
	for _, tc := range []struct {
		name, keyword string
		mode          mysql.SQLMode
	}{
		{name: "real-default-double", keyword: "DOUBLE"},
		{name: "real-mode-float", keyword: "FLOAT", mode: mysql.ModeRealAsFloat},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parserpkg.New()
			p.SetSQLMode(tc.mode)
			stmt, err := p.ParseOneStmt("CREATE TABLE t (c REAL)")
			if err != nil {
				t.Fatal(err)
			}
			column, ok := stmt.(*ast.CreateTableStmt).Columns[0].(*ast.ColumnDef)
			if !ok {
				t.Fatalf("column=%T", stmt.(*ast.CreateTableStmt).Columns[0])
			}
			tp := column.Type.(*ast.TypeName)
			if tp.Keyword() != tc.keyword || tp.Text() != "REAL" || tp.Modifiers != nil {
				t.Fatalf("real=%#v", tp)
			}
			castStmt, err := p.ParseOneStmt("SELECT CAST(1 AS REAL)")
			if err != nil {
				t.Fatal(err)
			}
			castType := castStmt.(*ast.SelectStmt).Fields.Items[0].Expr.(*ast.FuncCastExpr).Type
			if castType.Keyword() != tc.keyword || castType.Text() != "REAL" || castType.Modifiers != nil {
				t.Fatalf("cast real=%#v", castType)
			}
		})
	}
	t.Run("bit-over-limit-native-diagnostic", func(t *testing.T) {
		stmt, err := parserpkg.New().ParseOneStmt("CREATE TABLE t (c BIT(65))")
		const want = "[parser:1439]Display width out of range for column '%!s(int=000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000065)' (max = %!d(MISSING))"
		if stmt != nil || err == nil || err.Error() != want || reflect.TypeOf(err).String() != "*errors.withStack" {
			t.Fatalf("node=%T error=%v", stmt, err)
		}
		wrapped, ok := err.(interface {
			Cause() error
			Unwrap() error
		})
		if !ok || wrapped.Cause() != wrapped.Unwrap() {
			t.Fatalf("error carrier=%T", err)
		}
		if _, ok := wrapped.Cause().(*mysql.Error); !ok {
			t.Fatalf("cause=%T", wrapped.Cause())
		}
	})
	t.Run("cast-time-zone-interval-source", func(t *testing.T) {
		const sql = "SELECT CAST('2020-01-01' AT TIME ZONE INTERVAL '+00:00' AS DATETIME(0))"
		n := mustParseOne(t, sql).(*ast.SelectStmt)
		cast := n.Fields.Items[0].Expr.(*ast.FuncCastExpr)
		zone := cast.TimeZone
		if zone == nil || !zone.Interval || zone.Local {
			t.Fatalf("zone=%#v", zone)
		}
		literal, ok := zone.Expr.(*ast.LiteralExpr)
		if !ok || literal.Kind != pkast.LiteralString || literal.Value != "+00:00" || literal.Raw != "'+00:00'" || literal.Quote != lex.QuoteSingle {
			t.Fatalf("zone expression=%#v", zone.Expr)
		}
		if raw, err := literal.Span().Slice(sql); err != nil || raw != "'+00:00'" {
			t.Fatalf("zone raw=%q error=%v", raw, err)
		}
		if got := restoreStmt(t, n); got != sql {
			t.Fatalf("restore=%q", got)
		}
	})
	t.Run("visitor-modifier-writeback-rejection-skip", func(t *testing.T) {
		n := mustParseOne(t, "CREATE TABLE t (a INT(4), b INT(4))").(*ast.CreateTableStmt)
		first := n.Columns[0].(*ast.ColumnDef).Type.(*ast.TypeName)
		second := n.Columns[1].(*ast.ColumnDef).Type.(*ast.TypeName)
		old := first.Modifiers[0].(*ast.LiteralExpr)
		if first == second || first.Modifiers[0] == second.Modifiers[0] || first.Modifiers[0].Span() == second.Modifiers[0].Span() {
			t.Fatal("duplicate types or modifiers were aliased")
		}
		replacement := replaceLiteral(old, "7")
		_, ok := n.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
			if node == old {
				return replacement, true
			}
			return node, true
		}})
		if !ok || first.Modifiers[0] != replacement || second.Modifiers[0].(*ast.LiteralExpr).Value != "4" || old.Value != "4" {
			t.Fatal("modifier writeback changed another occurrence")
		}
		assertVisitorControls(t, first, func(node ast.Node) bool { return node == replacement })
		_, ok = first.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
			if node == replacement {
				return &ast.TableName{}, true
			}
			return node, true
		}})
		if ok || first.Modifiers[0] != replacement {
			t.Fatal("accepted a non-expression modifier")
		}
		_, ok = first.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) { return replacement, true }})
		if ok {
			t.Fatal("accepted an incompatible TypeName on Enter")
		}
	})
	t.Run("cast-time-zone-visitor-writeback", func(t *testing.T) {
		n := mustParseOne(t, "SELECT CAST('2020-01-01' AT TIME ZONE INTERVAL '+00:00' AS DATETIME)").(*ast.SelectStmt)
		cast := n.Fields.Items[0].Expr.(*ast.FuncCastExpr)
		zone := cast.TimeZone
		old := zone.Expr.(*ast.LiteralExpr)
		replacement := replaceLiteral(old, "+01:00")
		_, ok := cast.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
			if node == old {
				return replacement, true
			}
			return node, true
		}})
		if !ok || cast.TimeZone != zone || zone.Expr != replacement || old.Value != "+00:00" {
			t.Fatal("time-zone expression writeback lost identity")
		}
		assertVisitorControls(t, cast, func(node ast.Node) bool { return node == replacement })
	})
	t.Run("alter-column-type-native-carrier", func(t *testing.T) {
		n := mustParseOne(t, "ALTER TABLE t ADD COLUMN c INT ZEROFILL SIGNED").(*ast.AlterTableStmt)
		if len(n.Specs) != 1 || len(n.Specs[0].NewColumns) != 1 {
			t.Fatalf("specs=%#v", n.Specs)
		}
		column := n.Specs[0].NewColumns[0]
		tp, ok := column.Type.(*ast.TypeName)
		if !ok || tp.Keyword() != "INT" || !tp.Unsigned || !tp.Zerofill || tp.Modifiers != nil || column.Name.Parts[0].Name != "c" {
			t.Fatalf("column=%#v type=%#v", column, column.Type)
		}
	})
	t.Run("unsupported-charset-restore", func(t *testing.T) {
		n := mustParseOne(t, "CREATE TABLE t (c CHAR)").(*ast.CreateTableStmt)
		tp := n.Columns[0].(*ast.ColumnDef).Type.(*ast.TypeName)
		tp.Charset.Name = "bad-name"
		var out strings.Builder
		err := tp.Restore(dformat.NewRestoreCtx(dformat.DefaultRestoreFlags, &out))
		if err == nil || err.Error() != "invalid type charset \"bad-name\"" {
			t.Fatalf("restore error=%v", err)
		}
	})
	t.Run("retained-reuse-and-native-error", func(t *testing.T) {
		p := parserpkg.New()
		kept, err := p.ParseOneStmt("CREATE TABLE `表` (`列` DECIMAL(9,0) ZEROFILL)")
		if err != nil {
			t.Fatal(err)
		}
		column := kept.(*ast.CreateTableStmt).Columns[0].(*ast.ColumnDef)
		tp := column.Type.(*ast.TypeName)
		first, second, span := tp.Modifiers[0], tp.Modifiers[1], tp.Span()
		before := restoreStmt(t, kept)
		failed, err := p.ParseOneStmt("CREATE TABLE t (c")
		if failed != nil || err == nil || err.Error() != "line 1 column 17 near \"\" " || reflect.TypeOf(err).String() != "*errors.withStack" {
			t.Fatalf("node=%T error=%v", failed, err)
		}
		wrapped, ok := err.(interface {
			Cause() error
			Unwrap() error
		})
		if !ok || wrapped.Cause() != wrapped.Unwrap() || reflect.TypeOf(wrapped.Cause()).String() != "*errors.errorString" || reflect.TypeOf(wrapped.Cause()).Elem().PkgPath() != "errors" {
			t.Fatalf("error carrier=%T", err)
		}
		again, err := p.ParseOneStmt("SELECT ?")
		if err != nil || again.(*ast.SelectStmt).Fields.Items[0].Expr.(*ast.ParamMarkerExpr).Index != 0 {
			t.Fatalf("recovery=%T error=%v", again, err)
		}
		if column.Type != tp || tp.Modifiers[0] != first || tp.Modifiers[1] != second || tp.Span() != span || restoreStmt(t, kept) != before {
			t.Fatal("retained type changed after parser reuse")
		}
	})
}
func TestDatabaseConstructionAlignment(t *testing.T) {
	for _, tc := range []struct {
		name, sql, kind, restore string
		exists, current          bool
		options                  []ast.DatabaseOption
	}{
		{name: "create-empty", sql: "CREATE DATABASE `库``名`", kind: "create", restore: "CREATE DATABASE `库``名`"},
		{name: "create-default-charset", sql: "CREATE DATABASE IF NOT EXISTS `库``名` DEFAULT CHARACTER SET='UTF8MB4'", kind: "create", exists: true, options: []ast.DatabaseOption{{Tp: ast.DatabaseOptionCharset, Value: "utf8mb4"}}, restore: "CREATE DATABASE IF NOT EXISTS `库``名` CHARACTER SET = utf8mb4"},
		{name: "create-schema-collation", sql: "CREATE SCHEMA `库``名` DEFAULT COLLATE=utf8mb4_bin", kind: "create", options: []ast.DatabaseOption{{Tp: ast.DatabaseOptionCollate, Value: "utf8mb4_bin"}}, restore: "CREATE DATABASE `库``名` COLLATE = utf8mb4_bin"},
		{name: "alter-named", sql: "ALTER DATABASE `库``名` CHARSET=utf8mb4 COLLATE=utf8mb4_bin", kind: "alter", options: []ast.DatabaseOption{{Tp: ast.DatabaseOptionCharset, Value: "utf8mb4"}, {Tp: ast.DatabaseOptionCollate, Value: "utf8mb4_bin"}}, restore: "ALTER DATABASE `库``名` CHARACTER SET = utf8mb4 COLLATE = utf8mb4_bin"},
		{name: "alter-current", sql: "ALTER SCHEMA DEFAULT CHARACTER SET utf8mb4", kind: "alter", current: true, options: []ast.DatabaseOption{{Tp: ast.DatabaseOptionCharset, Value: "utf8mb4"}}, restore: "ALTER DATABASE CHARACTER SET = utf8mb4"},
		{name: "drop", sql: "DROP DATABASE `库``名`", kind: "drop", restore: "DROP DATABASE `库``名`"},
		{name: "drop-if-exists", sql: "DROP SCHEMA IF EXISTS `库``名`", kind: "drop", exists: true, restore: "DROP DATABASE IF EXISTS `库``名`"},
		{name: "use-quoted", sql: "USE `库``名`", kind: "use", restore: "USE `库``名`"},
		{name: "use-empty-quoted", sql: "USE ``", kind: "use", restore: "USE ``"},
		{name: "charset-binary", sql: "CREATE DATABASE `库``名` CHARSET=binary", kind: "create", options: []ast.DatabaseOption{{Tp: ast.DatabaseOptionCharset, Value: "binary"}}, restore: "CREATE DATABASE `库``名` CHARACTER SET = binary"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			stmt := mustParseOne(t, tc.sql)
			var name lex.Ident
			var options []*ast.DatabaseOption
			switch n := stmt.(type) {
			case *ast.CreateDatabaseStmt:
				if tc.kind != "create" || n.IfNotExists != tc.exists || n.Options == nil {
					t.Fatalf("create=%#v", n)
				}
				name, options = n.Name, n.Options
			case *ast.AlterDatabaseStmt:
				if tc.kind != "alter" || n.AlterDefaultDatabase != tc.current || n.Options == nil {
					t.Fatalf("alter=%#v", n)
				}
				name, options = n.Name, n.Options
			case *ast.DropDatabaseStmt:
				if tc.kind != "drop" || n.IfExists != tc.exists {
					t.Fatalf("drop=%#v", n)
				}
				name = n.Name
			case *ast.UseStmt:
				if tc.kind != "use" {
					t.Fatalf("use=%#v", n)
				}
				name = n.Database
			default:
				t.Fatalf("statement=%T", stmt)
			}
			if tc.current {
				if name != (lex.Ident{Span: loc.InvalidSpan()}) || name.Present() {
					t.Fatalf("current database=%#v", name)
				}
			} else {
				wantName, wantRaw := "库`名", "`库``名`"
				if tc.name == "use-empty-quoted" {
					wantName, wantRaw = "", "``"
				}
				if name.Name != wantName || name.Raw != wantRaw || name.Quote != lex.QuoteBacktick || !name.Present() {
					t.Fatalf("name=%#v", name)
				}
				if raw, err := name.Span.Slice(tc.sql); err != nil || raw != wantRaw {
					t.Fatalf("name raw=%q error=%v", raw, err)
				}
			}
			if len(options) != len(tc.options) {
				t.Fatalf("options=%#v", options)
			}
			for i, want := range tc.options {
				if options[i] == nil || *options[i] != want {
					t.Fatalf("option[%d]=%#v want=%#v", i, options[i], want)
				}
			}
			if raw, err := stmt.Span().Slice(tc.sql); err != nil || raw != tc.sql {
				t.Fatalf("statement raw=%q error=%v", raw, err)
			}
			if got := restoreStmt(t, stmt); got != tc.restore {
				t.Fatalf("restore=%q want=%q", got, tc.restore)
			}
		})
	}
	t.Run("duplicate-option-occurrences", func(t *testing.T) {
		const sql = "CREATE DATABASE d CHARSET=utf8mb4 COLLATE=utf8mb4_bin CHARSET=utf8mb4"
		n := mustParseOne(t, sql).(*ast.CreateDatabaseStmt)
		if len(n.Options) != 3 || n.Options[0] == n.Options[2] || n.Options[0].Tp != ast.DatabaseOptionCharset || n.Options[1].Tp != ast.DatabaseOptionCollate || n.Options[2].Tp != ast.DatabaseOptionCharset || n.Options[0].Value != "utf8mb4" || n.Options[1].Value != "utf8mb4_bin" || n.Options[2].Value != "utf8mb4" {
			t.Fatalf("options=%#v", n.Options)
		}
		if got := restoreStmt(t, n); got != "CREATE DATABASE `d` CHARACTER SET = utf8mb4 COLLATE = utf8mb4_bin CHARACTER SET = utf8mb4" {
			t.Fatalf("restore=%q", got)
		}
	})
	t.Run("visitor-root-writeback-rejection-skip", func(t *testing.T) {
		n := mustParseOne(t, "CREATE DATABASE d CHARSET=utf8mb4").(*ast.CreateDatabaseStmt)
		option := n.Options[0]
		replacement := *n
		replacement.Name.Name = "other"
		entered := 0
		result, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			entered++
			if node == n {
				return &replacement, false
			}
			return node, false
		}})
		if !ok || result != &replacement || entered != 1 || replacement.Options[0] != option || n.Name.Name != "d" {
			t.Fatalf("result=%T ok=%v entered=%d", result, ok, entered)
		}
		assertVisitorControls(t, n, func(node ast.Node) bool { return node == n })
		_, ok = n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) { return &ast.UseStmt{}, true }})
		if ok {
			t.Fatal("accepted incompatible database statement")
		}
	})
	t.Run("unsupported-nil-option-restore", func(t *testing.T) {
		n := mustParseOne(t, "CREATE DATABASE d").(*ast.CreateDatabaseStmt)
		n.Options = append(n.Options, nil)
		var out strings.Builder
		err := n.Restore(dformat.NewRestoreCtx(dformat.DefaultRestoreFlags, &out))
		if err == nil || err.Error() != "restore create database: nil option at 0" {
			t.Fatalf("restore error=%v", err)
		}
	})
	t.Run("retained-reuse-and-native-error", func(t *testing.T) {
		p := parserpkg.New()
		kept, err := p.ParseOneStmt("CREATE DATABASE `库` CHARSET=utf8mb4")
		if err != nil {
			t.Fatal(err)
		}
		n := kept.(*ast.CreateDatabaseStmt)
		name, option := n.Name, n.Options[0]
		before := restoreStmt(t, kept)
		failed, err := p.ParseOneStmt("CREATE DATABASE")
		if failed != nil || err == nil || err.Error() != "line 1 column 15 near \"\" " || reflect.TypeOf(err).String() != "*errors.withStack" {
			t.Fatalf("node=%T error=%v", failed, err)
		}
		wrapped, ok := err.(interface {
			Cause() error
			Unwrap() error
		})
		if !ok || wrapped.Cause() != wrapped.Unwrap() || reflect.TypeOf(wrapped.Cause()).String() != "*errors.errorString" || reflect.TypeOf(wrapped.Cause()).Elem().PkgPath() != "errors" {
			t.Fatalf("error carrier=%T", err)
		}
		if _, structured := err.(interface{ SQLState() string }); structured {
			t.Fatal("native scanner error acquired SQLSTATE")
		}
		again, err := p.ParseOneStmt("SELECT ?")
		if err != nil || again.(*ast.SelectStmt).Fields.Items[0].Expr.(*ast.ParamMarkerExpr).Index != 0 {
			t.Fatalf("recovery=%T error=%v", again, err)
		}
		if n.Name != name || n.Options[0] != option || restoreStmt(t, kept) != before {
			t.Fatal("retained database changed after parser reuse")
		}
	})
}
func TestSequenceConstructionAlignment(t *testing.T) {
	for _, tc := range []struct {
		name, clause, restore string
		tp                    ast.SequenceOptionType
	}{
		{name: "no-minvalue-spaced", clause: "NO MINVALUE", restore: "NO MINVALUE", tp: ast.SequenceOptionNoMinValue},
		{name: "no-minvalue-compact", clause: "NOMINVALUE", restore: "NO MINVALUE", tp: ast.SequenceOptionNoMinValue},
		{name: "no-maxvalue-spaced", clause: "NO MAXVALUE", restore: "NO MAXVALUE", tp: ast.SequenceOptionNoMaxValue},
		{name: "no-maxvalue-compact", clause: "NOMAXVALUE", restore: "NO MAXVALUE", tp: ast.SequenceOptionNoMaxValue},
		{name: "nocache", clause: "NOCACHE", restore: "NOCACHE", tp: ast.SequenceOptionNoCache},
		{name: "cycle", clause: "CYCLE", restore: "CYCLE", tp: ast.SequenceOptionCycle},
		{name: "no-cycle-spaced", clause: "NO CYCLE", restore: "NO CYCLE", tp: ast.SequenceOptionNoCycle},
		{name: "no-cycle-compact", clause: "NOCYCLE", restore: "NO CYCLE", tp: ast.SequenceOptionNoCycle},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := "CREATE SEQUENCE `库`.`序` " + tc.clause
			n := mustParseOne(t, sql).(*ast.CreateSequenceStmt)
			if n.OrReplace || n.Temporary || n.IfNotExists || len(n.Options) != 1 {
				t.Fatalf("sequence=%#v", n)
			}
			option := n.Options[0]
			if option.Tp != tc.tp || option.Val != 0 || option.Value != nil || option.Type != nil {
				t.Fatalf("option=%#v", option)
			}
			if raw, err := option.Span().Slice(sql); err != nil || raw != tc.clause {
				t.Fatalf("option raw=%q error=%v", raw, err)
			}
			if raw, err := n.Span().Slice(sql); err != nil || raw != sql {
				t.Fatalf("statement raw=%q error=%v", raw, err)
			}
			if got := restoreStmt(t, n); got != "CREATE SEQUENCE `库`.`序` "+tc.restore {
				t.Fatalf("restore=%q", got)
			}
		})
	}
	for _, tc := range []struct {
		name, clause, keyword, restore string
		unsigned, zerofill             bool
	}{
		{name: "as-plain", clause: "AS BIGINT", keyword: "BIGINT", restore: "AS BIGINT"},
		{name: "as-unsigned-signed-union", clause: "AS INT UNSIGNED SIGNED", keyword: "INT", unsigned: true, restore: "AS INT UNSIGNED"},
		{name: "as-zerofill-signed-union", clause: "AS SMALLINT ZEROFILL SIGNED ZEROFILL", keyword: "SMALLINT", unsigned: true, zerofill: true, restore: "AS SMALLINT UNSIGNED ZEROFILL"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := "CREATE SEQUENCE s " + tc.clause
			n := mustParseOne(t, sql).(*ast.CreateSequenceStmt)
			if len(n.Options) != 1 {
				t.Fatalf("options=%#v", n.Options)
			}
			option := n.Options[0]
			tp := option.Type
			if option.Tp != ast.SequenceOptionAs || option.Val != 0 || option.Value != nil || tp == nil || tp.Keyword() != tc.keyword || tp.Unsigned != tc.unsigned || tp.Zerofill != tc.zerofill || tp.Modifiers != nil || tp.Text() != "" {
				t.Fatalf("option=%#v type=%#v", option, tp)
			}
			if tp.Span() != option.Span() {
				t.Fatalf("type span=%v option span=%v", tp.Span(), option.Span())
			}
			if raw, err := tp.Span().Slice(sql); err != nil || raw != tc.clause {
				t.Fatalf("type raw=%q error=%v", raw, err)
			}
			if got := restoreStmt(t, n); got != "CREATE SEQUENCE `s` "+tc.restore {
				t.Fatalf("restore=%q", got)
			}
		})
	}
	for _, tc := range []struct {
		name, signed, value string
		kind                pkast.LiteralKind
		val                 int64
	}{
		{name: "bound-plus-integer", signed: "+12", value: "12", kind: pkast.LiteralInteger, val: 12},
		{name: "bound-minus-integer", signed: "-12", value: "12", kind: pkast.LiteralInteger, val: -12},
		{name: "bound-plus-decimal", signed: "+1.50", value: "1.50", kind: pkast.LiteralDecimal},
		{name: "bound-minus-decimal", signed: "-1.50", value: "1.50", kind: pkast.LiteralDecimal},
		{name: "bound-min-int64", signed: "-9223372036854775808", value: "9223372036854775808", kind: pkast.LiteralInteger, val: -9223372036854775808},
		{name: "bound-max-uint64", signed: "+18446744073709551615", value: "18446744073709551615", kind: pkast.LiteralInteger},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := "CREATE SEQUENCE s MINVALUE " + tc.signed
			n := mustParseOne(t, sql).(*ast.CreateSequenceStmt)
			option := n.Options[0]
			unary, ok := option.Value.(*ast.UnaryOperationExpr)
			if !ok || option.Tp != ast.SequenceOptionMinValue || option.Val != tc.val || option.Type != nil {
				t.Fatalf("option=%#v value=%T", option, option.Value)
			}
			literal, ok := unary.Expr.(*ast.LiteralExpr)
			if !ok || literal.Kind != tc.kind || literal.Value != tc.value || literal.Raw != tc.value {
				t.Fatalf("literal=%#v", unary.Expr)
			}
			if raw, err := unary.Span().Slice(sql); err != nil || raw != tc.signed {
				t.Fatalf("signed raw=%q error=%v", raw, err)
			}
			if raw, err := literal.Span().Slice(sql); err != nil || raw != tc.value {
				t.Fatalf("literal raw=%q error=%v", raw, err)
			}
			if raw, err := option.Span().Slice(sql); err != nil || raw != "MINVALUE "+tc.signed {
				t.Fatalf("option raw=%q error=%v", raw, err)
			}
			if got := restoreStmt(t, n); got != "CREATE SEQUENCE `s` MINVALUE "+tc.signed {
				t.Fatalf("restore=%q", got)
			}
		})
	}
	t.Run("create-flags-quoted-name", func(t *testing.T) {
		const sql = "CREATE OR REPLACE TEMPORARY SEQUENCE IF NOT EXISTS `库`.`序``名`"
		n := mustParseOne(t, sql).(*ast.CreateSequenceStmt)
		if !n.OrReplace || !n.Temporary || !n.IfNotExists || n.Options == nil || len(n.Options) != 0 || len(n.Name.Name.Parts) != 2 {
			t.Fatalf("sequence=%#v", n)
		}
		name := n.Name.Name.Parts[1]
		if name.Name != "序`名" || name.Raw != "`序``名`" || name.Quote != lex.QuoteBacktick {
			t.Fatalf("name=%#v", name)
		}
		if raw, err := name.Span.Slice(sql); err != nil || raw != "`序``名`" {
			t.Fatalf("name raw=%q error=%v", raw, err)
		}
		if got := restoreStmt(t, n); got != sql {
			t.Fatalf("restore=%q", got)
		}
	})
	t.Run("duplicate-options-ordered-unaliased", func(t *testing.T) {
		n := mustParseOne(t, "CREATE SEQUENCE s CYCLE NO CYCLE CYCLE").(*ast.CreateSequenceStmt)
		if len(n.Options) != 3 || n.Options[0] == n.Options[2] || n.Options[0].Span() == n.Options[2].Span() || n.Options[0].Tp != ast.SequenceOptionCycle || n.Options[1].Tp != ast.SequenceOptionNoCycle || n.Options[2].Tp != ast.SequenceOptionCycle {
			t.Fatalf("options=%#v", n.Options)
		}
		if got := restoreStmt(t, n); got != "CREATE SEQUENCE `s` CYCLE NO CYCLE CYCLE" {
			t.Fatalf("restore=%q", got)
		}
	})
	t.Run("drop-duplicates", func(t *testing.T) {
		const sql = "DROP SEQUENCE IF EXISTS `库`.`序`, `库`.`序`"
		n := mustParseOne(t, sql).(*ast.DropSequenceStmt)
		if !n.IfExists || len(n.Names) != 2 || n.Names[0] == n.Names[1] || n.Names[0].Name.Parts[1].Span == n.Names[1].Name.Parts[1].Span {
			t.Fatalf("drop=%#v", n)
		}
		if got := restoreStmt(t, n); got != sql {
			t.Fatalf("restore=%q", got)
		}
	})
	t.Run("drop-default", func(t *testing.T) {
		n := mustParseOne(t, "DROP SEQUENCE s").(*ast.DropSequenceStmt)
		if n.IfExists || len(n.Names) != 1 || restoreStmt(t, n) != "DROP SEQUENCE `s`" {
			t.Fatalf("drop=%#v", n)
		}
	})
	t.Run("visitor-writeback-typed-rejection-skip", func(t *testing.T) {
		n := mustParseOne(t, "CREATE SEQUENCE s AS INT MINVALUE -2").(*ast.CreateSequenceStmt)
		oldType := n.Options[0].Type
		typeReplacement := ast.NewTypeName("BIGINT")
		unary := n.Options[1].Value.(*ast.UnaryOperationExpr)
		literal := unary.Expr.(*ast.LiteralExpr)
		replacement := replaceLiteral(literal, "7")
		_, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			if node == oldType {
				return typeReplacement, true
			}
			return node, false
		}, leave: func(node ast.Node) (ast.Node, bool) {
			if node == unary {
				return replacement, true
			}
			return node, true
		}})
		if !ok || n.Options[0].Type != typeReplacement || n.Options[1].Value != replacement || unary.Expr != literal || literal.Value != "2" {
			t.Fatalf("writeback ok=%v options=%#v", ok, n.Options)
		}
		assertVisitorControls(t, n, func(node ast.Node) bool { return node == typeReplacement })
		option := n.Options[0]
		_, ok = n.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
			if node == option {
				return replacement, true
			}
			return node, true
		}})
		if ok || n.Options[0] != option {
			t.Fatal("accepted incompatible sequence option")
		}
	})
	t.Run("unsupported-as-without-type-restore", func(t *testing.T) {
		option := mustParseOne(t, "CREATE SEQUENCE s AS INT").(*ast.CreateSequenceStmt).Options[0]
		option.Type = nil
		var out strings.Builder
		err := option.Restore(dformat.NewRestoreCtx(dformat.DefaultRestoreFlags, &out))
		if err == nil || err.Error() != "restore SequenceOption: missing AS type" {
			t.Fatalf("restore error=%v", err)
		}
	})
	t.Run("retained-reuse-and-native-error", func(t *testing.T) {
		p := parserpkg.New()
		kept, err := p.ParseOneStmt("CREATE SEQUENCE `序` AS INT ZEROFILL MINVALUE -2")
		if err != nil {
			t.Fatal(err)
		}
		n := kept.(*ast.CreateSequenceStmt)
		name, option, typ, value := n.Name, n.Options[0], n.Options[0].Type, n.Options[1].Value
		before := restoreStmt(t, kept)
		failed, err := p.ParseOneStmt("CREATE SEQUENCE")
		if failed != nil || err == nil || err.Error() != "line 1 column 15 near \"\" " || reflect.TypeOf(err).String() != "*errors.withStack" {
			t.Fatalf("node=%T error=%v", failed, err)
		}
		wrapped, ok := err.(interface {
			Cause() error
			Unwrap() error
		})
		if !ok || wrapped.Cause() != wrapped.Unwrap() || reflect.TypeOf(wrapped.Cause()).String() != "*errors.errorString" || reflect.TypeOf(wrapped.Cause()).Elem().PkgPath() != "errors" {
			t.Fatalf("error carrier=%T", err)
		}
		again, err := p.ParseOneStmt("SELECT ?")
		if err != nil || again.(*ast.SelectStmt).Fields.Items[0].Expr.(*ast.ParamMarkerExpr).Index != 0 {
			t.Fatalf("recovery=%T error=%v", again, err)
		}
		if n.Name != name || n.Options[0] != option || n.Options[0].Type != typ || n.Options[1].Value != value || restoreStmt(t, kept) != before {
			t.Fatal("retained sequence changed after parser reuse")
		}
	})
}
func TestProceduralControlConstructionAlignment(t *testing.T) {
	for _, tc := range []struct {
		name, body, kind, want string
		direct, emptyElse      bool
	}{
		{name: "return", body: "RETURN 1", kind: "return", direct: true, want: "RETURN 1"},
		{name: "if empty", body: "IF 1 THEN END IF", kind: "if", want: "IF 1 THEN  END IF"},
		{name: "if explicit empty else", body: "IF 1 THEN ELSE END IF", kind: "if", emptyElse: true},
		{name: "if duplicate elseif", body: "IF 1 THEN RETURN 2; ELSEIF 1 THEN RETURN 2; ELSEIF 1 THEN RETURN 2; ELSE RETURN 3; END IF", kind: "if"},
		{name: "searched case", body: "CASE WHEN 1 THEN END CASE", kind: "case", want: "CASE WHEN 1 THEN  END CASE"},
		{name: "valued case empty else", body: "CASE 2 WHEN 1 THEN RETURN 3; WHEN 1 THEN ELSE END CASE", kind: "case", emptyElse: true},
		{name: "range for", body: "FOR `变``量` IN 1 .. 2 DO RETURN 3; END FOR", kind: "range", want: "FOR `变``量` IN 1..2 DO RETURN 3; END FOR"},
		{name: "query for empty", body: "FOR `变``量` IN (SELECT 1) DO END FOR", kind: "query", want: "FOR `变``量` IN (SELECT 1) DO  END FOR"},
		{name: "leave", body: "LEAVE `标``签`", kind: "leave", want: "LEAVE `标``签`"},
		{name: "iterate", body: "ITERATE `标``签`", kind: "iterate", want: "ITERATE `标``签`"},
		{name: "not atomic empty", body: "BEGIN NOT ATOMIC END", kind: "block", direct: true, want: "BEGIN NOT ATOMIC END"},
		{name: "not atomic populated", body: "BEGIN NOT ATOMIC RETURN 1; RETURN 1; END", kind: "block", direct: true, want: "BEGIN NOT ATOMIC\n  RETURN 1;\n  RETURN 1;\nEND"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parserpkg.New()
			sql := tc.body
			if !tc.direct {
				sql = "CREATE PROCEDURE p() BEGIN " + tc.body + "; END"
			}
			sql = "/*é*/ " + sql
			root, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			n := root
			if !tc.direct {
				n = root.(*ast.CreateProcedureStmt).Body.(*ast.BeginEndStmt).List[0]
			}
			if raw, err := n.Span().Slice(sql); err != nil || raw != tc.body {
				t.Fatalf("statement span = %q/%v", raw, err)
			}
			switch tc.kind {
			case "return":
				if n.(*ast.ReturnStmt).Expr.(*ast.LiteralExpr).Value != "1" {
					t.Fatal("RETURN expression changed")
				}
			case "if":
				x := n.(*ast.IfStmt)
				count := 1
				if strings.Contains(tc.body, "ELSEIF") {
					count = 3
				}
				if len(x.Conditions) != count || cap(x.Conditions) != count || x.Conditions[0].ElseIf || x.Conditions[0].List == nil || (x.ElseList != nil) != (tc.emptyElse || count == 3) {
					t.Fatalf("IF fields = %#v", x)
				}
				for i, clause := range x.Conditions {
					if clause.Condition.(*ast.LiteralExpr).Value != "1" || clause.ElseIf != (i != 0) || clause.List == nil {
						t.Fatalf("IF branch %d = %#v", i, clause)
					}
					prefix := "IF"
					if i != 0 {
						prefix = "ELSEIF"
					}
					if raw, err := clause.Span().Slice(sql); err != nil || !strings.HasPrefix(raw, prefix) {
						t.Fatalf("IF clause span = %q/%v", raw, err)
					}
					if i > 0 && (clause == x.Conditions[0] || clause.Condition == x.Conditions[0].Condition || clause.List[0] == x.Conditions[0].List[0]) {
						t.Fatal("duplicate IF branches share nodes")
					}
				}
			case "case":
				x := n.(*ast.CaseStmt)
				if (x.Value != nil) != strings.HasPrefix(tc.body, "CASE 2") || len(x.Whens) == 0 || (x.ElseList != nil) != tc.emptyElse {
					t.Fatalf("CASE fields = %#v", x)
				}
				for i, clause := range x.Whens {
					if clause.Expr.(*ast.LiteralExpr).Value != "1" || clause.List == nil {
						t.Fatalf("WHEN fields = %#v", clause)
					}
					if raw, err := clause.Span().Slice(sql); err != nil || !strings.HasPrefix(raw, "WHEN 1 THEN") || strings.Contains(raw, "END CASE") {
						t.Fatalf("WHEN span = %q/%v", raw, err)
					}
					if i > 0 && (clause == x.Whens[0] || clause.Expr == x.Whens[0].Expr) {
						t.Fatal("duplicate WHENs share nodes")
					}
				}
			case "range", "query":
				x := n.(*ast.ForStmt)
				assertSourceIdent(t, sql, x.Variable, "变`量", "`变``量`", lex.QuoteBacktick, false)
				if x.Label.Present() || x.List == nil || (x.Query != nil) != (tc.kind == "query") {
					t.Fatalf("FOR fields = %#v", x)
				}
				if tc.kind == "range" {
					if x.LowerBound.(*ast.LiteralExpr).Value != "1" || x.UpperBound.(*ast.LiteralExpr).Value != "2" || len(x.List) != 1 {
						t.Fatal("FOR range changed")
					}
				} else if x.LowerBound != nil || x.UpperBound != nil || len(x.List) != 0 {
					t.Fatal("FOR query defaults changed")
				}
			case "leave":
				assertSourceIdent(t, sql, n.(*ast.LeaveStmt).Label, "标`签", "`标``签`", lex.QuoteBacktick, false)
			case "iterate":
				assertSourceIdent(t, sql, n.(*ast.IterateStmt).Label, "标`签", "`标``签`", lex.QuoteBacktick, false)
			case "block":
				x := n.(*ast.BeginEndStmt)
				if !x.NotAtomic || x.Label.Present() || x.List == nil || len(x.List) != strings.Count(tc.body, "RETURN") {
					t.Fatalf("NOT ATOMIC fields = %#v", x)
				}
				if len(x.List) > 1 && x.List[0] == x.List[1] {
					t.Fatal("block statements share nodes")
				}
			}
			before, text, span := restoreStmt(t, n), strings.Clone(root.Text()), n.Span()
			if tc.want != "" && before != tc.want {
				t.Fatalf("Restore = %q, want %q", before, tc.want)
			}
			if text != sql {
				t.Fatalf("sourceText = %q, want %q", text, sql)
			}
			if _, err := p.ParseOneStmt("RETURN"); err == nil {
				t.Fatal("accepted missing RETURN expression")
			}
			if _, err := p.ParseOneStmt("RETURN 9"); err != nil {
				t.Fatal(err)
			}
			if n.Span() != span || root.Text() != text || restoreStmt(t, n) != before {
				t.Fatal("parser reuse changed retained control statement")
			}
		})
	}
	t.Run("visitor order writeback rejection and skip", func(t *testing.T) {
		root := mustParseOne(t, "CREATE PROCEDURE p() BEGIN IF 1 THEN RETURN 2; ELSEIF 3 THEN RETURN 4; ELSE RETURN 5; END IF; END")
		n := root.(*ast.CreateProcedureStmt).Body.(*ast.BeginEndStmt).List[0].(*ast.IfStmt)
		first, second := n.Conditions[0], n.Conditions[1]
		left, right, tail := first.List[0].(*ast.ReturnStmt), second.List[0].(*ast.ReturnStmt), n.ElseList[0].(*ast.ReturnStmt)
		want := []ast.Node{n, first, first.Condition, left, left.Expr, second, second.Condition, right, right.Expr, tail, tail.Expr}
		var seen []ast.Node
		if _, ok := n.Accept(syntaxVisitor{enter: func(x ast.Node) (ast.Node, bool) {
			seen = append(seen, x)
			return x, false
		}}); !ok || !reflect.DeepEqual(seen, want) {
			t.Fatalf("Visitor order = %#v/%v", seen, ok)
		}
		assertVisitorControls(t, n, func(x ast.Node) bool { return x == first.Condition })
		replacement := mustParseOne(t, "SELECT changed").(*ast.SelectStmt).Fields.Items[0].Expr
		old := left.Expr
		if _, ok := n.Accept(syntaxVisitor{leave: func(x ast.Node) (ast.Node, bool) {
			if x == old {
				return replacement, true
			}
			return x, true
		}}); !ok || left.Expr != replacement {
			t.Fatal("ExprNode Leave replacement was not written back")
		}
		if _, ok := n.Accept(syntaxVisitor{leave: func(x ast.Node) (ast.Node, bool) {
			if x == first {
				return &ast.ReturnStmt{}, true
			}
			return x, true
		}}); ok || n.Conditions[0] != first {
			t.Fatal("typed clause replacement was accepted")
		}
	})
	t.Run("native missing return diagnostic", func(t *testing.T) {
		_, err := parserpkg.New().ParseOneStmt("RETURN")
		if err == nil || err.Error() != "line 1 column 6 near \"\" " || reflect.TypeOf(err).String() != "*errors.withStack" {
			t.Fatalf("diagnostic = %T/%v", err, err)
		}
		carrier, ok := err.(interface {
			Cause() error
			Unwrap() error
		})
		if !ok || carrier.Cause() != carrier.Unwrap() || reflect.TypeOf(carrier.Cause()).String() != "*errors.errorString" || carrier.Cause().Error() != err.Error() {
			t.Fatalf("diagnostic carrier = %T/%v", err, err)
		}
	})
}
func TestProceduralVariableConstructionAlignment(t *testing.T) {
	for _, tc := range []struct {
		name, declaration, kind, want string
		defaulted                     bool
	}{
		{name: "scalar no default", declaration: "DECLARE `变``量`, `变``量` INT", kind: "scalar", want: "DECLARE `变``量`, `变``量` INT"},
		{name: "scalar default", declaration: "DECLARE `变``量` INT DEFAULT 1", kind: "scalar", defaulted: true},
		{name: "row no default", declaration: "DECLARE `变``量` ROW(`列` INT, `列` INT)", kind: "row"},
		{name: "row default", declaration: "DECLARE `变``量` ROW(`列` INT, `列` INT) DEFAULT 1", kind: "row", defaulted: true},
		{name: "type reference", declaration: "DECLARE `变``量` TYPE OF `库`.`表`.`列`", kind: "ref"},
		{name: "type reference default", declaration: "DECLARE `变``量` TYPE OF `库`.`表`.`列` DEFAULT 1", kind: "ref", defaulted: true},
		{name: "row reference", declaration: "DECLARE `变``量` ROW TYPE OF `库`.`表`", kind: "rowref"},
		{name: "row reference default", declaration: "DECLARE `变``量` ROW TYPE OF `库`.`表` DEFAULT 1", kind: "rowref", defaulted: true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parserpkg.New()
			sql := "/*é*/ CREATE PROCEDURE p() BEGIN " + tc.declaration + "; END"
			root, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			n := root.(*ast.CreateProcedureStmt).Body.(*ast.BeginEndStmt).List[0].(*ast.DeclareStmt)
			if len(n.Names) != strings.Count(tc.declaration, "`变``量`") || n.RowTypeRef != (tc.kind == "rowref") || (n.Default != nil) != tc.defaulted || (n.Type != nil) != (tc.kind == "scalar") || (n.RowType != nil) != (tc.kind == "row") || (n.TypeRef != nil) != (tc.kind == "ref" || tc.kind == "rowref") {
				t.Fatalf("declaration fields = %#v", n)
			}
			for i, name := range n.Names {
				assertSourceIdent(t, sql, name, "变`量", "`变``量`", lex.QuoteBacktick, i != 0)
			}
			if len(n.Names) == 2 && n.Names[0].Span == n.Names[1].Span {
				t.Fatal("duplicate names lost occurrence spans")
			}
			if tc.defaulted && n.Default.(*ast.LiteralExpr).Value != "1" {
				t.Fatal("default expression changed")
			}
			if tc.kind == "row" {
				if len(n.RowType) != 2 || n.RowType[0] == n.RowType[1] || n.RowType[0].Type == n.RowType[1].Type || &n.RowType[0].Name.Parts[0] == &n.RowType[1].Name.Parts[0] {
					t.Fatal("row fields share nodes or name storage")
				}
				for i, field := range n.RowType {
					if field.Options != nil || field.Type.(*ast.TypeName).Keyword() != "INT" {
						t.Fatalf("row field defaults = %#v", field)
					}
					assertSourceIdent(t, sql, field.Name.Parts[0], "列", "`列`", lex.QuoteBacktick, i != 0)
					if raw, err := field.Span().Slice(sql); err != nil || raw != "`列` INT" {
						t.Fatalf("row field span = %q/%v", raw, err)
					}
				}
			}
			if n.TypeRef != nil {
				parts := n.TypeRef.Parts
				want := []string{"库", "表"}
				if tc.kind == "ref" {
					want = append(want, "列")
				}
				if len(parts) != len(want) {
					t.Fatalf("type reference = %#v", n.TypeRef)
				}
				for i, name := range want {
					assertSourceIdent(t, sql, parts[i], name, "`"+name+"`", lex.QuoteBacktick, false)
				}
			}
			if raw, err := n.Span().Slice(sql); err != nil || raw != tc.declaration {
				t.Fatalf("declaration span = %q/%v", raw, err)
			}
			before, text, span := restoreStmt(t, n), strings.Clone(root.Text()), n.Span()
			if tc.want != "" && before != tc.want {
				t.Fatalf("Restore = %q, want %q", before, tc.want)
			}
			if text != sql {
				t.Fatalf("sourceText = %q", text)
			}
			if _, err := p.ParseOneStmt("CREATE PROCEDURE p() BEGIN DECLARE"); err == nil {
				t.Fatal("accepted incomplete declaration")
			}
			if _, err := p.ParseOneStmt("CREATE PROCEDURE p_after() BEGIN DECLARE later INT; END"); err != nil {
				t.Fatal(err)
			}
			if n.Span() != span || root.Text() != text || restoreStmt(t, n) != before {
				t.Fatal("parser reuse changed retained declaration")
			}
		})
	}
	for _, tc := range []struct {
		name, target string
		row          bool
	}{
		{name: "local target", target: "`变``量`"},
		{name: "row field target", target: "`行` . `列`", row: true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := "CREATE PROCEDURE p() BEGIN SELECT 1 INTO " + tc.target + "; END"
			root := mustParseOne(t, sql).(*ast.CreateProcedureStmt)
			n := root.Body.(*ast.BeginEndStmt).List[0].(*ast.SelectStmt).Into.Targets[0]
			if n.Prefix != ast.VariablePrefixNone || n.Scope != ast.VariableScopeImplicit || n.ScopeExplicit || n.Kind != ast.VariableTargetLocal && !tc.row || tc.row && n.Kind != ast.VariableTargetRowField {
				t.Fatalf("local target = %#v", n)
			}
			if tc.row {
				if len(n.Name.Parts) != 2 {
					t.Fatalf("row target = %#v", n.Name)
				}
				left := n.Name.Parts[0]
				start := strings.Index(sql, "`行`")
				if left.Name != "行" || left.Raw != "`行`" || left.Quote != lex.QuoteBacktick || left.Span != (loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len("`行`"))}) {
					t.Fatalf("row-left identifier span = %#v", left)
				}
				assertSourceIdent(t, sql, n.Name.Parts[1], "列", "`列`", lex.QuoteBacktick, false)
			} else {
				assertSourceIdent(t, sql, n.Name.Parts[0], "变`量", "`变``量`", lex.QuoteBacktick, false)
			}
			if raw, err := n.Span().Slice(sql); err != nil || raw != tc.target || n.Name.Span != n.Span() {
				t.Fatalf("target span = %q/%v", raw, err)
			}
		})
	}
	t.Run("visitor declaration children writeback and rejection", func(t *testing.T) {
		root := mustParseOne(t, "CREATE PROCEDURE p() BEGIN DECLARE a ROW(b INT, c INT) DEFAULT 1; END")
		n := root.(*ast.CreateProcedureStmt).Body.(*ast.BeginEndStmt).List[0].(*ast.DeclareStmt)
		first, second, oldDefault := n.RowType[0], n.RowType[1], n.Default
		want := []ast.Node{n, first, first.Type, second, second.Type, oldDefault}
		var seen []ast.Node
		if _, ok := n.Accept(syntaxVisitor{enter: func(x ast.Node) (ast.Node, bool) {
			seen = append(seen, x)
			return x, false
		}}); !ok || !reflect.DeepEqual(seen, want) {
			t.Fatalf("declaration Visitor = %#v/%v", seen, ok)
		}
		assertVisitorControls(t, n, func(x ast.Node) bool { return x == first })
		replacement := mustParseOne(t, "SELECT changed").(*ast.SelectStmt).Fields.Items[0].Expr
		if _, ok := n.Accept(syntaxVisitor{leave: func(x ast.Node) (ast.Node, bool) {
			if x == oldDefault {
				return replacement, true
			}
			return x, true
		}}); !ok || n.Default != replacement {
			t.Fatal("declaration default Leave replacement not written back")
		}
		if _, ok := n.Accept(syntaxVisitor{leave: func(x ast.Node) (ast.Node, bool) {
			if x == first {
				return &ast.ReturnStmt{}, true
			}
			return x, true
		}}); ok || n.RowType[0] != first {
			t.Fatal("typed row field rejection changed ownership")
		}
	})
	t.Run("native declaration EOF diagnostic", func(t *testing.T) {
		_, err := parserpkg.New().ParseOneStmt("CREATE PROCEDURE p() BEGIN DECLARE")
		if err == nil || err.Error() != "line 1 column 34 near \"\" " || reflect.TypeOf(err).String() != "*errors.withStack" {
			t.Fatalf("diagnostic = %T/%v", err, err)
		}
		carrier, ok := err.(interface {
			Cause() error
			Unwrap() error
		})
		if !ok || carrier.Cause() != carrier.Unwrap() || reflect.TypeOf(carrier.Cause()).String() != "*errors.errorString" || carrier.Cause().Error() != err.Error() {
			t.Fatalf("diagnostic carrier = %T/%v", err, err)
		}
	})
}
func TestProceduralCursorConstructionAlignment(t *testing.T) {
	for _, tc := range []struct {
		name, body, kind, want string
		from, next, analyse    bool
	}{
		{name: "open quoted cursor", body: "OPEN `游``标`", kind: "open", want: "OPEN `游``标`"},
		{name: "close quoted cursor", body: "CLOSE `游``标`", kind: "close", want: "CLOSE `游``标`"},
		{name: "fetch singleton", body: "FETCH `游``标` INTO `列`", kind: "fetch", want: "FETCH `游``标` INTO `列`"},
		{name: "fetch from duplicates", body: "FETCH FROM `游``标` INTO `列`, `列`", kind: "fetch", from: true, want: "FETCH FROM `游``标` INTO `列`, `列`"},
		{name: "fetch next from", body: "FETCH NEXT FROM `游``标` INTO `列`, other", kind: "fetch", from: true, next: true, want: "FETCH NEXT FROM `游``标` INTO `列`, `other`"},
		{name: "declare select", body: "DECLARE `游``标` CURSOR FOR SELECT 1", kind: "declare", want: "DECLARE `游``标` CURSOR FOR SELECT 1"},
		{name: "declare procedure analyse", body: "DECLARE `游``标` CURSOR FOR SELECT 1 PROCEDURE ANALYSE()", kind: "declare", analyse: true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parserpkg.New()
			sql := "/*é*/ CREATE PROCEDURE p() BEGIN " + tc.body + "; END"
			root, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			n := root.(*ast.CreateProcedureStmt).Body.(*ast.BeginEndStmt).List[0]
			var name lex.Ident
			switch tc.kind {
			case "open":
				name = n.(*ast.OpenStmt).Name
			case "close":
				name = n.(*ast.CloseStmt).Name
			case "declare":
				x := n.(*ast.DeclareCursorStmt)
				name = x.Name
				if x.Select == nil || (x.Select.(*ast.SelectStmt).ProcedureAnalyse != nil) != tc.analyse {
					t.Fatalf("cursor query = %#v", x.Select)
				}
				if raw, err := x.Select.Span().Slice(sql); err != nil || !strings.HasPrefix(raw, "SELECT 1") {
					t.Fatalf("cursor query source = %q/%v", raw, err)
				}
			case "fetch":
				x := n.(*ast.FetchStmt)
				name = x.Name
				count := 1 + strings.Count(tc.body, ",")
				if x.HasFrom != tc.from || x.HasNext != tc.next || x.Targets == nil || len(x.Targets) != count || count == 1 && cap(x.Targets) != 1 {
					t.Fatalf("FETCH fields = %#v", x)
				}
				for i, target := range x.Targets {
					if target.Kind != ast.VariableTargetLocal || target.Prefix != ast.VariablePrefixNone || target.Scope != ast.VariableScopeImplicit || target.ScopeExplicit || len(target.Name.Parts) != 1 || target.Name.Span != target.Span() {
						t.Fatalf("FETCH target = %#v", target)
					}
					if i == 0 || !tc.next {
						assertSourceIdent(t, sql, target.Name.Parts[0], "列", "`列`", lex.QuoteBacktick, i != 0)
					} else {
						assertSourceIdent(t, sql, target.Name.Parts[0], "other", "other", lex.QuoteUnquoted, false)
					}
					if i > 0 && (target == x.Targets[0] || &target.Name.Parts[0] == &x.Targets[0].Name.Parts[0] || target.Span() == x.Targets[0].Span()) {
						t.Fatal("duplicate FETCH targets share ownership or occurrence")
					}
				}
			}
			assertSourceIdent(t, sql, name, "游`标", "`游``标`", lex.QuoteBacktick, false)
			if raw, err := n.Span().Slice(sql); err != nil || raw != tc.body {
				t.Fatalf("cursor statement span = %q/%v", raw, err)
			}
			before, text, span := restoreStmt(t, n), strings.Clone(root.Text()), n.Span()
			if tc.want != "" && before != tc.want {
				t.Fatalf("Restore = %q, want %q", before, tc.want)
			}
			if text != sql {
				t.Fatalf("sourceText = %q", text)
			}
			if _, err := p.ParseOneStmt("CREATE PROCEDURE p() BEGIN FETCH"); err == nil {
				t.Fatal("accepted incomplete FETCH")
			}
			if _, err := p.ParseOneStmt("CREATE PROCEDURE p_after() BEGIN OPEN later; END"); err != nil {
				t.Fatal(err)
			}
			if n.Span() != span || root.Text() != text || restoreStmt(t, n) != before {
				t.Fatal("parser reuse changed retained cursor statement")
			}
		})
	}
	t.Run("fetch visitor order target writeback and rejection", func(t *testing.T) {
		root := mustParseOne(t, "CREATE PROCEDURE p() BEGIN FETCH c INTO a, a; END")
		n := root.(*ast.CreateProcedureStmt).Body.(*ast.BeginEndStmt).List[0].(*ast.FetchStmt)
		first, second := n.Targets[0], n.Targets[1]
		var seen []ast.Node
		if _, ok := n.Accept(syntaxVisitor{enter: func(x ast.Node) (ast.Node, bool) {
			seen = append(seen, x)
			return x, false
		}}); !ok || !reflect.DeepEqual(seen, []ast.Node{n, first, second}) {
			t.Fatalf("FETCH Visitor = %#v/%v", seen, ok)
		}
		assertVisitorControls(t, n, func(x ast.Node) bool { return x == first })
		replacement := *first
		if _, ok := n.Accept(syntaxVisitor{leave: func(x ast.Node) (ast.Node, bool) {
			if x == first {
				return &replacement, true
			}
			return x, true
		}}); !ok || n.Targets[0] != &replacement || n.Targets[1] != second {
			t.Fatal("FETCH target Leave replacement not written back")
		}
		if _, ok := n.Accept(syntaxVisitor{leave: func(x ast.Node) (ast.Node, bool) {
			if x == second {
				return &ast.ReturnStmt{}, true
			}
			return x, true
		}}); ok || n.Targets[1] != second {
			t.Fatal("FETCH accepted incompatible target")
		}
	})
	t.Run("cursor query broad Leave replacement", func(t *testing.T) {
		root := mustParseOne(t, "CREATE PROCEDURE p() BEGIN DECLARE c CURSOR FOR SELECT 1; END")
		n := root.(*ast.CreateProcedureStmt).Body.(*ast.BeginEndStmt).List[0].(*ast.DeclareCursorStmt)
		old := n.Select
		replacement := mustParseOne(t, "SELECT 1 UNION SELECT 2").(ast.QueryNode)
		assertVisitorControls(t, n, func(x ast.Node) bool { return x == old })
		if _, ok := n.Accept(syntaxVisitor{leave: func(x ast.Node) (ast.Node, bool) {
			if x == old {
				return replacement, true
			}
			return x, true
		}}); !ok || n.Select != replacement {
			t.Fatal("QueryNode Leave replacement not written back")
		}
	})
	t.Run("native cursor EOF diagnostic", func(t *testing.T) {
		_, err := parserpkg.New().ParseOneStmt("CREATE PROCEDURE p() BEGIN FETCH")
		if err == nil || err.Error() != "line 1 column 32 near \"\" " || reflect.TypeOf(err).String() != "*errors.withStack" {
			t.Fatalf("diagnostic = %T/%v", err, err)
		}
		carrier, ok := err.(interface {
			Cause() error
			Unwrap() error
		})
		if !ok || carrier.Cause() != carrier.Unwrap() || reflect.TypeOf(carrier.Cause()).String() != "*errors.errorString" || carrier.Cause().Error() != err.Error() {
			t.Fatalf("diagnostic carrier = %T/%v", err, err)
		}
	})
}
func TestProceduralConditionConstructionAlignment(t *testing.T) {
	for _, tc := range []struct {
		name, body, kind, state, want string
		named                         bool
		action                        ast.HandlerType
		infos                         int
	}{
		{name: "declare sqlstate value", body: "DECLARE `条``件` CONDITION FOR SQLSTATE VALUE '45000'", kind: "declare", state: "45000", want: "DECLARE `条``件` CONDITION FOR SQLSTATE VALUE '45000'"},
		{name: "declare sqlstate shorthand", body: "DECLARE `条``件` CONDITION FOR SQLSTATE '45000'", kind: "declare", state: "45000", want: "DECLARE `条``件` CONDITION FOR SQLSTATE VALUE '45000'"},
		{name: "declare named condition", body: "DECLARE `条``件` CONDITION FOR `原``因`", kind: "declare", named: true},
		{name: "continue duplicate conditions", body: "DECLARE CONTINUE HANDLER FOR SQLSTATE '45000', SQLSTATE VALUE '45000', `原``因` RETURN 1", kind: "handler", state: "45000", action: ast.HandlerContinue},
		{name: "exit handler", body: "DECLARE EXIT HANDLER FOR `原``因` RETURN 1", kind: "handler", named: true, action: ast.HandlerExit},
		{name: "undo handler", body: "DECLARE UNDO HANDLER FOR SQLSTATE '45000' RETURN 1", kind: "handler", state: "45000", action: ast.HandlerUndo},
		{name: "signal sqlstate", body: "SIGNAL SQLSTATE '45000'", kind: "signal", state: "45000", want: "SIGNAL SQLSTATE VALUE '45000'"},
		{name: "signal named duplicate infos", body: "SIGNAL `原``因` SET `信``息` = 1, `信``息` = 2", kind: "signal", named: true, infos: 2, want: "SIGNAL `原``因` SET `信``息` = 1, `信``息` = 2"},
		{name: "resignal omitted", body: "RESIGNAL", kind: "resignal", want: "RESIGNAL"},
		{name: "resignal sqlstate info", body: "RESIGNAL SQLSTATE VALUE '45000' SET `信``息` = 1", kind: "resignal", state: "45000", infos: 1},
		{name: "resignal only infos", body: "RESIGNAL SET `信``息` = 1", kind: "resignal", infos: 1, want: "RESIGNAL SET `信``息` = 1"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parserpkg.New()
			sql := "/*é*/ CREATE PROCEDURE p() BEGIN " + tc.body + "; END"
			root, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			n := root.(*ast.CreateProcedureStmt).Body.(*ast.BeginEndStmt).List[0]
			var condition *ast.HandlerCondition
			var infos []*ast.SignalInfoItem
			switch tc.kind {
			case "declare":
				x := n.(*ast.DeclareConditionStmt)
				assertSourceIdent(t, sql, x.Name, "条`件", "`条``件`", lex.QuoteBacktick, false)
				condition = x.Condition
			case "handler":
				x := n.(*ast.DeclareHandlerStmt)
				if x.Action != tc.action || len(x.Conditions) == 0 || x.Stmt.(*ast.ReturnStmt).Expr.(*ast.LiteralExpr).Value != "1" {
					t.Fatalf("handler fields = %#v", x)
				}
				condition = x.Conditions[0]
				if len(x.Conditions) > 1 {
					if len(x.Conditions) != 3 || x.Conditions[0] == x.Conditions[1] || x.Conditions[1].SQLState != "45000" || x.Conditions[2].Type != ast.HandlerConditionName {
						t.Fatalf("handler condition ownership/order = %#v", x.Conditions)
					}
					assertSourceIdent(t, sql, x.Conditions[2].Value, "原`因", "`原``因`", lex.QuoteBacktick, false)
				}
			case "signal":
				x := n.(*ast.SignalStmt)
				condition, infos = x.Condition, x.InfoItems
			case "resignal":
				x := n.(*ast.ResignalStmt)
				condition, infos = x.Condition, x.InfoItems
			}
			if tc.state != "" {
				if condition == nil || condition.Type != ast.HandlerConditionSQLState || condition.SQLState != tc.state || condition.Value != (lex.Ident{}) {
					t.Fatalf("SQLSTATE native fields = %#v", condition)
				}
			} else if tc.named {
				if condition == nil || condition.Type != ast.HandlerConditionName || condition.SQLState != "" {
					t.Fatalf("named condition = %#v", condition)
				}
				assertSourceIdent(t, sql, condition.Value, "原`因", "`原``因`", lex.QuoteBacktick, false)
			} else if condition != nil {
				t.Fatalf("omitted condition = %#v", condition)
			}
			if len(infos) != tc.infos || (infos == nil) != (tc.infos == 0) {
				t.Fatalf("info list nilness/count = %#v", infos)
			}
			for i, item := range infos {
				assertSourceIdent(t, sql, item.Name, "信`息", "`信``息`", lex.QuoteBacktick, i != 0)
				if item.Value.(*ast.LiteralExpr).Value != []string{"1", "2"}[i] {
					t.Fatalf("info value = %#v", item.Value)
				}
				if i > 0 && (item == infos[0] || item.Value == infos[0].Value || item.Name.Span == infos[0].Name.Span) {
					t.Fatal("duplicate info items share ownership/occurrence")
				}
			}
			if raw, err := n.Span().Slice(sql); err != nil || raw != tc.body {
				t.Fatalf("condition statement span = %q/%v", raw, err)
			}
			before, text, span := restoreStmt(t, n), strings.Clone(root.Text()), n.Span()
			if tc.want != "" && before != tc.want {
				t.Fatalf("Restore = %q, want %q", before, tc.want)
			}
			if text != sql {
				t.Fatalf("sourceText = %q", text)
			}
			if _, err := p.ParseOneStmt("GET DIAGNOSTICS"); err == nil {
				t.Fatal("accepted incomplete diagnostics")
			}
			if _, err := p.ParseOneStmt("GET DIAGNOSTICS later = NUMBER"); err != nil {
				t.Fatal(err)
			}
			if n.Span() != span || root.Text() != text || restoreStmt(t, n) != before {
				t.Fatal("parser reuse changed retained condition statement")
			}
		})
	}
	for _, tc := range []struct {
		name, sql, number, want string
		stacked, user           bool
	}{
		{name: "diagnostics implicit area duplicate targets", sql: "GET DIAGNOSTICS `变``量` = NUMBER, `变``量` = ROW_COUNT", want: "GET CURRENT DIAGNOSTICS `变``量` = NUMBER, `变``量` = ROW_COUNT"},
		{name: "diagnostics current condition literal", sql: "GET CURRENT DIAGNOSTICS CONDITION 1 `变``量` = MESSAGE_TEXT", number: "literal"},
		{name: "diagnostics stacked condition column", sql: "GET STACKED DIAGNOSTICS CONDITION c `变``量` = RETURNED_SQLSTATE", number: "column", stacked: true},
		{name: "diagnostics condition variable", sql: "GET DIAGNOSTICS CONDITION @c `变``量` = MYSQL_ERRNO", number: "variable"},
		{name: "diagnostics user target", sql: "GET DIAGNOSTICS @v = ROW_COUNT", user: true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parserpkg.New()
			sql := "/*é*/ " + tc.sql
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			n := stmt.(*ast.GetDiagnosticsStmt)
			if n.Stacked != tc.stacked || (n.Condition != nil) != (tc.number != "") || len(n.Items) != 1+strings.Count(tc.sql, ",") {
				t.Fatalf("diagnostics fields = %#v", n)
			}
			switch tc.number {
			case "literal":
				if n.Condition.(*ast.LiteralExpr).Value != "1" {
					t.Fatal("condition literal changed")
				}
			case "column":
				if n.Condition.(*ast.ColumnRef).Name.Parts[0].Name != "c" {
					t.Fatal("condition column changed")
				}
			case "variable":
				if n.Condition.(*ast.VariableExpr).Target.Name.Parts[0].Name != "c" {
					t.Fatal("condition variable changed")
				}
			}
			for i, item := range n.Items {
				if item.Target == nil || item.Name.String() == "" || item.Target.ScopeExplicit || item.Target.Scope != ast.VariableScopeImplicit {
					t.Fatalf("diagnostics item = %#v", item)
				}
				if tc.user {
					if item.Target.Kind != ast.VariableTargetUser || item.Target.Prefix != ast.VariablePrefixAt {
						t.Fatal("user target changed")
					}
				} else {
					if item.Target.Kind != ast.VariableTargetLocal || item.Target.Prefix != ast.VariablePrefixNone {
						t.Fatal("local target changed")
					}
					assertSourceIdent(t, sql, item.Target.Name.Parts[0], "变`量", "`变``量`", lex.QuoteBacktick, i != 0)
				}
				if raw, err := item.Span().Slice(sql); err != nil || !strings.Contains(raw, " = "+item.Name.String()) {
					t.Fatalf("diagnostics item span = %q/%v", raw, err)
				}
				if i > 0 && (item == n.Items[0] || item.Target == n.Items[0].Target || &item.Target.Name.Parts[0] == &n.Items[0].Target.Name.Parts[0]) {
					t.Fatal("diagnostics items share ownership")
				}
			}
			if raw, err := n.Span().Slice(sql); err != nil || raw != tc.sql {
				t.Fatalf("diagnostics span = %q/%v", raw, err)
			}
			before, text := restoreStmt(t, n), strings.Clone(n.Text())
			if tc.want != "" && before != tc.want {
				t.Fatalf("Restore = %q, want %q", before, tc.want)
			}
			if _, err := p.ParseOneStmt("GET DIAGNOSTICS"); err == nil {
				t.Fatal("accepted incomplete diagnostics")
			}
			if _, err := p.ParseOneStmt("GET DIAGNOSTICS later = NUMBER"); err != nil {
				t.Fatal(err)
			}
			if n.Text() != text || text != sql || restoreStmt(t, n) != before {
				t.Fatal("diagnostics source changed after reuse")
			}
		})
	}
	t.Run("signal visitor values only and broad writeback", func(t *testing.T) {
		root := mustParseOne(t, "CREATE PROCEDURE p() BEGIN SIGNAL SQLSTATE '45000' SET a=1, a=2; END")
		n := root.(*ast.CreateProcedureStmt).Body.(*ast.BeginEndStmt).List[0].(*ast.SignalStmt)
		first, second := n.InfoItems[0].Value, n.InfoItems[1].Value
		var seen []ast.Node
		if _, ok := n.Accept(syntaxVisitor{enter: func(x ast.Node) (ast.Node, bool) {
			seen = append(seen, x)
			return x, false
		}}); !ok || !reflect.DeepEqual(seen, []ast.Node{n, first, second}) {
			t.Fatalf("signal Visitor = %#v/%v", seen, ok)
		}
		assertVisitorControls(t, n, func(x ast.Node) bool { return x == first })
		replacement := mustParseOne(t, "SELECT changed").(*ast.SelectStmt).Fields.Items[0].Expr
		if _, ok := n.Accept(syntaxVisitor{leave: func(x ast.Node) (ast.Node, bool) {
			if x == first {
				return replacement, true
			}
			return x, true
		}}); !ok || n.InfoItems[0].Value != replacement || n.InfoItems[1].Value != second {
			t.Fatal("signal ExprNode writeback changed ownership")
		}
	})
	t.Run("diagnostics visitor order target writeback typed rejection", func(t *testing.T) {
		n := mustParseOne(t, "GET STACKED DIAGNOSTICS CONDITION 1 a=MESSAGE_TEXT, a=MYSQL_ERRNO").(*ast.GetDiagnosticsStmt)
		first, second := n.Items[0], n.Items[1]
		want := []ast.Node{n, n.Condition, first, first.Target, second, second.Target}
		var seen []ast.Node
		if _, ok := n.Accept(syntaxVisitor{enter: func(x ast.Node) (ast.Node, bool) {
			seen = append(seen, x)
			return x, false
		}}); !ok || !reflect.DeepEqual(seen, want) {
			t.Fatalf("diagnostics Visitor = %#v/%v", seen, ok)
		}
		assertVisitorControls(t, n, func(x ast.Node) bool { return x == first.Target })
		old := first.Target
		replacement := *old
		if _, ok := n.Accept(syntaxVisitor{leave: func(x ast.Node) (ast.Node, bool) {
			if x == old {
				return &replacement, true
			}
			return x, true
		}}); !ok || first.Target != &replacement {
			t.Fatal("diagnostics target writeback lost")
		}
		if _, ok := n.Accept(syntaxVisitor{leave: func(x ast.Node) (ast.Node, bool) {
			if x == second {
				return &ast.ReturnStmt{}, true
			}
			return x, true
		}}); ok || n.Items[1] != second {
			t.Fatal("diagnostics accepted incompatible item")
		}
	})
	t.Run("handler statement broad writeback", func(t *testing.T) {
		root := mustParseOne(t, "CREATE PROCEDURE p() BEGIN DECLARE CONTINUE HANDLER FOR SQLSTATE '45000' RETURN 1; END")
		n := root.(*ast.CreateProcedureStmt).Body.(*ast.BeginEndStmt).List[0].(*ast.DeclareHandlerStmt)
		old := n.Stmt
		replacement := &ast.CommitStmt{}
		assertVisitorControls(t, n, func(x ast.Node) bool { return x == old })
		if _, ok := n.Accept(syntaxVisitor{leave: func(x ast.Node) (ast.Node, bool) {
			if x == old {
				return replacement, true
			}
			return x, true
		}}); !ok || n.Stmt != replacement {
			t.Fatal("handler StmtNode Leave writeback lost")
		}
	})
	t.Run("native diagnostics EOF carrier", func(t *testing.T) {
		_, err := parserpkg.New().ParseOneStmt("GET DIAGNOSTICS")
		if err == nil || err.Error() != "line 1 column 15 near \"\" " || reflect.TypeOf(err).String() != "*errors.withStack" {
			t.Fatalf("diagnostic = %T/%v", err, err)
		}
		carrier, ok := err.(interface {
			Cause() error
			Unwrap() error
		})
		if !ok || carrier.Cause() != carrier.Unwrap() || reflect.TypeOf(carrier.Cause()).String() != "*errors.errorString" || carrier.Cause().Error() != err.Error() {
			t.Fatalf("diagnostic carrier = %T/%v", err, err)
		}
	})
}
func TestEventConstructionAlignment(t *testing.T) {
	for _, tc := range []struct {
		name, clause, comment, schedule string
		status                          ast.EventStatus
		drop, exists, create            bool
		onCompletion, preserve          bool
		commentSpecified, rename, body  bool
	}{
		{name: "drop", drop: true},
		{name: "drop if exists", drop: true, exists: true},
		{name: "alter every", clause: "ON SCHEDULE EVERY 1 DAY", schedule: "ON SCHEDULE EVERY 1 DAY"},
		{name: "alter preserve", clause: "ON COMPLETION PRESERVE", onCompletion: true, preserve: true},
		{name: "alter not preserve", clause: "ON COMPLETION NOT PRESERVE", onCompletion: true},
		{name: "alter enable", clause: "ENABLE", status: ast.EventStatusEnable},
		{name: "alter disable", clause: "DISABLE", status: ast.EventStatusDisable},
		{name: "alter disable on slave", clause: "DISABLE ON SLAVE", status: ast.EventStatusDisableOnSlave},
		{name: "alter empty comment", clause: "COMMENT ''", commentSpecified: true},
		{name: "alter rename", clause: "RENAME TO `新`.`名`", rename: true},
		{name: "alter all independent clauses", clause: "ON SCHEDULE EVERY 1 DAY STARTS 2 ENDS 3 ON COMPLETION PRESERVE ENABLE COMMENT 'é' RENAME TO `新`.`名` DO RETURN 4", schedule: "ON SCHEDULE EVERY 1 DAY STARTS 2 ENDS 3", onCompletion: true, preserve: true, status: ast.EventStatusEnable, commentSpecified: true, comment: "é", rename: true, body: true},
		{name: "alter overwrite all fields", clause: "ON SCHEDULE EVERY 8 HOUR ON SCHEDULE EVERY 1 DAY ON COMPLETION PRESERVE ON COMPLETION NOT PRESERVE ENABLE DISABLE COMMENT 'old' COMMENT '' RENAME TO old RENAME TO `新`.`名`", schedule: "ON SCHEDULE EVERY 1 DAY", onCompletion: true, status: ast.EventStatusDisable, commentSpecified: true, rename: true},
		{name: "alter retains earlier fields", clause: "COMMENT 'é' ON COMPLETION PRESERVE ENABLE", onCompletion: true, preserve: true, status: ast.EventStatusEnable, commentSpecified: true, comment: "é"},
		{name: "create every neither endpoint", create: true, clause: "ON SCHEDULE EVERY 1 DAY", schedule: "ON SCHEDULE EVERY 1 DAY", body: true},
		{name: "create every starts", create: true, clause: "ON SCHEDULE EVERY 1 DAY STARTS 2", schedule: "ON SCHEDULE EVERY 1 DAY STARTS 2", body: true},
		{name: "create every ends", create: true, clause: "ON SCHEDULE EVERY 1 DAY ENDS 3", schedule: "ON SCHEDULE EVERY 1 DAY ENDS 3", body: true},
		{name: "create every both", create: true, clause: "ON SCHEDULE EVERY 1 DAY STARTS 2 ENDS 3", schedule: "ON SCHEDULE EVERY 1 DAY STARTS 2 ENDS 3", body: true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parserpkg.New()
			body := "ALTER EVENT `库`.`事``件` " + tc.clause
			if tc.drop {
				body = "DROP EVENT "
				if tc.exists {
					body += "IF EXISTS "
				}
				body += "`库`.`事``件`"
			} else if tc.create {
				body = "CREATE EVENT `库`.`事``件` " + tc.clause + " DO RETURN 4"
			}
			sql := "/*é*/ " + body
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			var name, rename *ast.TableName
			var schedule *ast.EventSchedule
			var child ast.StmtNode
			var status ast.EventStatus
			var onCompletion, preserve, commentSpecified bool
			var comment string
			switch n := stmt.(type) {
			case *ast.DropEventStmt:
				name = n.Name
				if !tc.drop || n.IfExists != tc.exists {
					t.Fatalf("DROP EVENT = %#v", n)
				}
			case *ast.AlterEventStmt:
				name, rename, schedule, child = n.Name, n.RenameName, n.Schedule, n.Body
				status, onCompletion, preserve, commentSpecified, comment = n.Status, n.OnCompletion, n.Preserve, n.CommentSpecified, n.Comment
				if n.Definer == nil || !n.Definer.CurrentUser {
					t.Fatalf("ALTER definer = %#v", n.Definer)
				}
			case *ast.CreateEventStmt:
				name, schedule, child = n.Name, n.Schedule, n.Body
				status, onCompletion, preserve, commentSpecified, comment = n.Status, n.OnCompletion, n.Preserve, n.CommentSpecified, n.Comment
				if !tc.create || n.IfNotExists || n.Definer == nil || !n.Definer.CurrentUser {
					t.Fatalf("CREATE defaults = %#v", n)
				}
			default:
				t.Fatalf("event type = %T", stmt)
			}
			if name == nil || len(name.Name.Parts) != 2 {
				t.Fatalf("event name = %#v", name)
			}
			assertSourceIdent(t, sql, name.Name.Parts[0], "库", "`库`", lex.QuoteBacktick, false)
			assertSourceIdent(t, sql, name.Name.Parts[1], "事`件", "`事``件`", lex.QuoteBacktick, false)
			if status != tc.status || onCompletion != tc.onCompletion || preserve != tc.preserve || commentSpecified != tc.commentSpecified || comment != tc.comment || (rename != nil) != tc.rename || (child != nil) != tc.body || (schedule != nil) != (tc.schedule != "") {
				t.Fatalf("event fields = %v/%v/%v/%v/%q/%#v/%#v/%#v", status, onCompletion, preserve, commentSpecified, comment, rename, child, schedule)
			}
			if rename != nil {
				if rename == name || len(rename.Name.Parts) != 2 || &rename.Name.Parts[0] == &name.Name.Parts[0] {
					t.Fatal("event rename shares name ownership")
				}
				assertSourceIdent(t, sql, rename.Name.Parts[0], "新", "`新`", lex.QuoteBacktick, false)
				assertSourceIdent(t, sql, rename.Name.Parts[1], "名", "`名`", lex.QuoteBacktick, false)
			}
			if child != nil && child.(*ast.ReturnStmt).Expr.(*ast.LiteralExpr).Value != "4" {
				t.Fatal("event body changed")
			}
			if schedule != nil {
				if schedule.At != nil || schedule.Every.(*ast.LiteralExpr).Value != "1" || schedule.Interval != "DAY" || (schedule.Starts != nil) != strings.Contains(tc.schedule, "STARTS") || (schedule.Ends != nil) != strings.Contains(tc.schedule, "ENDS") {
					t.Fatalf("schedule = %#v", schedule)
				}
				if schedule.Starts != nil && (schedule.Starts.(*ast.LiteralExpr).Value != "2" || schedule.Starts == schedule.Every) {
					t.Fatal("STARTS ownership/value changed")
				}
				if schedule.Ends != nil && (schedule.Ends.(*ast.LiteralExpr).Value != "3" || schedule.Ends == schedule.Every || schedule.Ends == schedule.Starts) {
					t.Fatal("ENDS ownership/value changed")
				}
				var out strings.Builder
				if err := schedule.Restore(dformat.NewRestoreCtx(dformat.DefaultRestoreFlags, &out)); err != nil || out.String() != tc.schedule {
					t.Fatalf("schedule Restore = %q/%v", out.String(), err)
				}
			}
			if raw, err := stmt.Span().Slice(sql); err != nil || raw != body {
				t.Fatalf("event root span = %q/%v", raw, err)
			}
			before, text, span := restoreStmt(t, stmt), strings.Clone(stmt.Text()), stmt.Span()
			if tc.drop && before != body {
				t.Fatalf("DROP Restore = %q, want %q", before, body)
			}
			if tc.commentSpecified && !strings.Contains(before, "COMMENT '") {
				t.Fatalf("explicit comment lost: %q", before)
			}
			if _, err := p.ParseOneStmt("ALTER EVENT"); err == nil {
				t.Fatal("accepted missing event name")
			}
			if _, err := p.ParseOneStmt("ALTER EVENT later ENABLE"); err != nil {
				t.Fatal(err)
			}
			if stmt.Span() != span || stmt.Text() != text || text != sql || restoreStmt(t, stmt) != before {
				t.Fatal("parser reuse changed retained event")
			}
		})
	}
	t.Run("visitor schedule order body writeback and typed rejection", func(t *testing.T) {
		n := mustParseOne(t, "ALTER EVENT e ON SCHEDULE EVERY 1 DAY STARTS 2 ENDS 3 RENAME TO r DO RETURN 4").(*ast.AlterEventStmt)
		body := n.Body.(*ast.ReturnStmt)
		want := []ast.Node{n, n.Name, n.Schedule.Every, n.Schedule.Starts, n.Schedule.Ends, n.RenameName, body, body.Expr}
		var seen []ast.Node
		if _, ok := n.Accept(syntaxVisitor{enter: func(x ast.Node) (ast.Node, bool) {
			seen = append(seen, x)
			return x, false
		}}); !ok || !reflect.DeepEqual(seen, want) {
			t.Fatalf("event Visitor = %#v/%v", seen, ok)
		}
		assertVisitorControls(t, n, func(x ast.Node) bool { return x == n.Schedule.Starts })
		oldEvery := n.Schedule.Every
		replacement := mustParseOne(t, "SELECT changed").(*ast.SelectStmt).Fields.Items[0].Expr
		newBody := &ast.CommitStmt{}
		if _, ok := n.Accept(syntaxVisitor{leave: func(x ast.Node) (ast.Node, bool) {
			if x == oldEvery {
				return replacement, true
			}
			if x == body {
				return newBody, true
			}
			return x, true
		}}); !ok || n.Schedule.Every != replacement || n.Body != newBody {
			t.Fatal("event broad-field Leave writeback lost")
		}
		name := n.Name
		if _, ok := n.Accept(syntaxVisitor{leave: func(x ast.Node) (ast.Node, bool) {
			if x == name {
				return &ast.ReturnStmt{}, true
			}
			return x, true
		}}); ok || n.Name != name {
			t.Fatal("event accepted incompatible table name")
		}
	})
	for _, tc := range []struct{ name, sql, message string }{
		{name: "missing name native error", sql: "ALTER EVENT", message: "line 1 column 11 near \"\" "},
		{name: "missing clause native semantic error", sql: "ALTER EVENT e", message: "line 1 column 13 near \"\"ALTER EVENT requires at least one clause "},
	} {
		t.Run(tc.name, func(t *testing.T) {
			_, err := parserpkg.New().ParseOneStmt(tc.sql)
			if err == nil || err.Error() != tc.message || reflect.TypeOf(err).String() != "*errors.withStack" {
				t.Fatalf("diagnostic = %T/%v", err, err)
			}
			carrier, ok := err.(interface {
				Cause() error
				Unwrap() error
			})
			if !ok || carrier.Cause() != carrier.Unwrap() || reflect.TypeOf(carrier.Cause()).String() != "*errors.errorString" || carrier.Cause().Error() != err.Error() {
				t.Fatalf("diagnostic carrier = %T/%v", err, err)
			}
		})
	}
}
func TestTransactionConstructionAlignment(t *testing.T) {
	for _, tc := range []struct {
		name, sql, want string
		rollback        bool
		chain, release  int
	}{
		{name: "commit defaults", sql: "COMMIT", want: "COMMIT"},
		{name: "commit work", sql: "COMMIT WORK", want: "COMMIT"},
		{name: "commit chain", sql: "COMMIT AND CHAIN", want: "COMMIT AND CHAIN", chain: 1},
		{name: "commit no chain", sql: "COMMIT AND NO CHAIN", want: "COMMIT AND NO CHAIN", chain: -1},
		{name: "commit release", sql: "COMMIT RELEASE", want: "COMMIT RELEASE", release: 1},
		{name: "commit no release", sql: "COMMIT NO RELEASE", want: "COMMIT NO RELEASE", release: -1},
		{name: "commit explicit pair", sql: "COMMIT WORK AND CHAIN NO RELEASE", want: "COMMIT AND CHAIN NO RELEASE", chain: 1, release: -1},
		{name: "rollback defaults", sql: "ROLLBACK", want: "ROLLBACK", rollback: true},
		{name: "rollback work pair", sql: "ROLLBACK WORK AND NO CHAIN RELEASE", want: "ROLLBACK AND NO CHAIN RELEASE", rollback: true, chain: -1, release: 1},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parserpkg.New()
			sql := "/*é*/ " + tc.sql
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			var options ast.TransactionOptions
			if tc.rollback {
				n := stmt.(*ast.RollbackStmt)
				options = n.TransactionOptions
				if n.SavepointName != (lex.Ident{}) {
					t.Fatalf("rollback savepoint default = %#v", n.SavepointName)
				}
			} else {
				options = stmt.(*ast.CommitStmt).TransactionOptions
			}
			if (options.Chain != nil) != (tc.chain != 0) || (options.Release != nil) != (tc.release != 0) {
				t.Fatalf("option nilness = %#v", options)
			}
			if options.Chain != nil && *options.Chain != (tc.chain > 0) || options.Release != nil && *options.Release != (tc.release > 0) {
				t.Fatalf("option values = %#v", options)
			}
			if options.Chain != nil && options.Chain == options.Release {
				t.Fatal("independent options share pointer")
			}
			if raw, err := stmt.Span().Slice(sql); err != nil || raw != tc.sql {
				t.Fatalf("transaction span = %q/%v", raw, err)
			}
			if got := restoreStmt(t, stmt); got != tc.want {
				t.Fatalf("Restore = %q, want %q", got, tc.want)
			}
			text, span := strings.Clone(stmt.Text()), stmt.Span()
			if _, err := p.ParseOneStmt("XA START"); err == nil {
				t.Fatal("accepted missing XA XID")
			}
			if _, err := p.ParseOneStmt("COMMIT AND NO CHAIN NO RELEASE"); err != nil {
				t.Fatal(err)
			}
			if stmt.Text() != text || text != sql || stmt.Span() != span || restoreStmt(t, stmt) != tc.want {
				t.Fatal("parser reuse changed retained transaction options")
			}
		})
	}
	for _, tc := range []struct {
		name, sql, want, kind string
		empty                 bool
	}{
		{name: "rollback to", sql: "ROLLBACK TO `点``名`", want: "ROLLBACK TO SAVEPOINT `点``名`", kind: "rollback"},
		{name: "rollback work savepoint", sql: "ROLLBACK WORK TO SAVEPOINT `点``名`", want: "ROLLBACK TO SAVEPOINT `点``名`", kind: "rollback"},
		{name: "rollback empty name remains present", sql: "ROLLBACK TO ``", want: "ROLLBACK TO SAVEPOINT ``", kind: "rollback", empty: true},
		{name: "savepoint", sql: "SAVEPOINT `点``名`", want: "SAVEPOINT `点``名`", kind: "savepoint"},
		{name: "release savepoint", sql: "RELEASE SAVEPOINT `点``名`", want: "RELEASE SAVEPOINT `点``名`", kind: "release"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parserpkg.New()
			sql := "/*é*/ " + tc.sql
			n, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			var name lex.Ident
			switch tc.kind {
			case "rollback":
				x := n.(*ast.RollbackStmt)
				name = x.SavepointName
				if x.Chain != nil || x.Release != nil {
					t.Fatal("savepoint rollback gained completion options")
				}
			case "savepoint":
				name = n.(*ast.SavepointStmt).Name
			case "release":
				name = n.(*ast.ReleaseSavepointStmt).Name
			}
			decoded, raw := "点`名", "`点``名`"
			if tc.empty {
				decoded, raw = "", "``"
			}
			assertSourceIdent(t, sql, name, decoded, raw, lex.QuoteBacktick, false)
			if !name.Present() {
				t.Fatal("quoted savepoint absent")
			}
			if raw, err := n.Span().Slice(sql); err != nil || raw != tc.sql {
				t.Fatalf("savepoint span = %q/%v", raw, err)
			}
			text, span := strings.Clone(n.Text()), n.Span()
			if restoreStmt(t, n) != tc.want {
				t.Fatalf("Restore = %q, want %q", restoreStmt(t, n), tc.want)
			}
			if _, err := p.ParseOneStmt("XA START"); err == nil {
				t.Fatal("accepted missing XID")
			}
			if _, err := p.ParseOneStmt("SAVEPOINT later"); err != nil {
				t.Fatal(err)
			}
			if n.Text() != text || text != sql || n.Span() != span || restoreStmt(t, n) != tc.want {
				t.Fatal("parser reuse changed retained savepoint")
			}
		})
	}
	for _, tc := range []struct{ name, sql, command, xid, extra, want string }{
		{name: "xa start", sql: "XA START 'é''x'", command: "START", xid: "é'x", want: "XA START 'é''x'"},
		{name: "xa start join", sql: "XA START 'x' JOIN", command: "START", xid: "x", extra: "JOIN", want: "XA START 'x' JOIN"},
		{name: "xa begin resume", sql: "XA BEGIN 'x' RESUME", command: "BEGIN", xid: "x", extra: "RESUME", want: "XA BEGIN 'x' RESUME"},
		{name: "xa end", sql: "XA END 'x'", command: "END", xid: "x", want: "XA END 'x'"},
		{name: "xa end suspend", sql: "XA END 'x' SUSPEND", command: "END", xid: "x", extra: "SUSPEND", want: "XA END 'x' SUSPEND"},
		{name: "xa end migrate", sql: "XA END 'x' SUSPEND FOR MIGRATE", command: "END", xid: "x", extra: "SUSPEND FOR MIGRATE", want: "XA END 'x' SUSPEND FOR MIGRATE"},
		{name: "xa prepare", sql: "XA PREPARE 'x'", command: "PREPARE", xid: "x", want: "XA PREPARE 'x'"},
		{name: "xa commit", sql: "XA COMMIT 'x'", command: "COMMIT", xid: "x", want: "XA COMMIT 'x'"},
		{name: "xa commit one phase", sql: "XA COMMIT 'x' ONE PHASE", command: "COMMIT", xid: "x", extra: "ONE PHASE", want: "XA COMMIT 'x' ONE PHASE"},
		{name: "xa rollback", sql: "XA ROLLBACK 'x'", command: "ROLLBACK", xid: "x", want: "XA ROLLBACK 'x'"},
		{name: "xa recover", sql: "XA RECOVER", command: "RECOVER", want: "XA RECOVER"},
		{name: "xa empty xid restore omission", sql: "XA START ''", command: "START", want: "XA START"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parserpkg.New()
			sql := "/*é*/ " + tc.sql
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			n := stmt.(*ast.XAStmt)
			if n.Command != tc.command || n.XID != tc.xid || n.Extra != tc.extra {
				t.Fatalf("XA native fields = %#v", n)
			}
			if raw, err := n.Span().Slice(sql); err != nil || raw != tc.sql {
				t.Fatalf("XA span = %q/%v", raw, err)
			}
			if restoreStmt(t, n) != tc.want {
				t.Fatalf("XA Restore = %q, want %q", restoreStmt(t, n), tc.want)
			}
			entered, left := 0, 0
			if _, ok := n.Accept(syntaxVisitor{enter: func(x ast.Node) (ast.Node, bool) {
				entered++
				if x != n {
					t.Fatalf("XA visited child %T", x)
				}
				return x, true
			}, leave: func(x ast.Node) (ast.Node, bool) { left++; return x, true }}); !ok || entered != 1 || left != 1 {
				t.Fatal("XA leaf skip/Leave contract changed")
			}
			if _, ok := n.Accept(syntaxVisitor{enter: func(x ast.Node) (ast.Node, bool) { return &ast.CommitStmt{}, false }}); ok {
				t.Fatal("XA accepted cross-type Enter replacement")
			}
			text, span := strings.Clone(n.Text()), n.Span()
			if _, err := p.ParseOneStmt("XA START"); err == nil {
				t.Fatal("accepted missing XID")
			}
			if _, err := p.ParseOneStmt("XA START 'later'"); err != nil {
				t.Fatal(err)
			}
			if n.Text() != text || text != sql || n.Span() != span || n.Command != tc.command || n.XID != tc.xid || n.Extra != tc.extra || restoreStmt(t, n) != tc.want {
				t.Fatal("parser reuse changed retained XA")
			}
		})
	}
	for _, tc := range []struct{ name, sql, message string }{
		{name: "native missing xid", sql: "XA START", message: "line 1 column 8 near \"\" "},
		{name: "native conflicting transaction options", sql: "COMMIT AND CHAIN RELEASE", message: "line 1 column 24 near \"RELEASE\"CHAIN and RELEASE cannot both be enabled "},
	} {
		t.Run(tc.name, func(t *testing.T) {
			_, err := parserpkg.New().ParseOneStmt(tc.sql)
			if err == nil || err.Error() != tc.message || reflect.TypeOf(err).String() != "*errors.withStack" {
				t.Fatalf("diagnostic = %T/%v", err, err)
			}
			carrier, ok := err.(interface {
				Cause() error
				Unwrap() error
			})
			if !ok || carrier.Cause() != carrier.Unwrap() || reflect.TypeOf(carrier.Cause()).String() != "*errors.errorString" || carrier.Cause().Error() != err.Error() {
				t.Fatalf("diagnostic carrier = %T/%v", err, err)
			}
		})
	}
}
func TestExplainConstructionAlignment(t *testing.T) {
	for _, tc := range []struct {
		name, sql, format, restored, described, schema            string
		analyze, only, extended, partitions, into, formatExplicit bool
		connection                                                uint64
	}{
		{name: "describe table", sql: "EXPLAIN `库`.`表`", restored: "DESC `库`.`表`", described: "`库`.`表`"},
		{name: "describe column", sql: "DESCRIBE `库`.`表` `列``名`", restored: "DESC `库`.`表` `列``名`", described: "`库`.`表` `列``名`"},
		{name: "default row", sql: "EXPLAIN SELECT 1", restored: "EXPLAIN SELECT 1"},
		{name: "extended", sql: "EXPLAIN EXTENDED SELECT 1", extended: true, restored: "EXPLAIN EXTENDED SELECT 1"},
		{name: "partitions", sql: "EXPLAIN PARTITIONS SELECT 1", partitions: true, restored: "EXPLAIN PARTITIONS SELECT 1"},
		{name: "connection row", sql: "EXPLAIN FOR CONNECTION 18446744073709551615", connection: ^uint64(0), restored: "EXPLAIN FOR CONNECTION 18446744073709551615"},
		{name: "connection json", sql: "EXPLAIN FORMAT=JSON FOR CONNECTION 7", format: "json", formatExplicit: true, connection: 7, restored: "EXPLAIN FORMAT = 'json' FOR CONNECTION 7"},
		{name: "format json", sql: "EXPLAIN FORMAT=JSON SELECT 1", format: "json", formatExplicit: true, restored: "EXPLAIN FORMAT = 'json' SELECT 1"},
		{name: "format traditional", sql: "EXPLAIN FORMAT=TRADITIONAL SELECT 1", format: "traditional", formatExplicit: true, restored: "EXPLAIN FORMAT = 'traditional' SELECT 1"},
		{name: "format tree", sql: "EXPLAIN FORMAT=TREE SELECT 1", format: "tree", formatExplicit: true, restored: "EXPLAIN FORMAT = 'tree' SELECT 1"},
		{name: "format empty", sql: "EXPLAIN FORMAT='' SELECT 1", formatExplicit: true, restored: "EXPLAIN FORMAT = '' SELECT 1"},
		{name: "explain analyze", sql: "EXPLAIN ANALYZE SELECT 1", analyze: true, restored: "EXPLAIN ANALYZE SELECT 1"},
		{name: "explain analyze json", sql: "EXPLAIN ANALYZE FORMAT=JSON SELECT 1", format: "json", formatExplicit: true, analyze: true, restored: "EXPLAIN ANALYZE FORMAT = 'json' SELECT 1"},
		{name: "standalone analyze", sql: "ANALYZE SELECT 1", analyze: true, only: true, restored: "ANALYZE SELECT 1"},
		{name: "standalone analyze json", sql: "ANALYZE FORMAT=JSON SELECT 1", format: "json", formatExplicit: true, analyze: true, only: true, restored: "ANALYZE FORMAT = 'json' SELECT 1"},
		{name: "into", sql: "EXPLAIN FORMAT=JSON INTO @out SELECT 1", format: "json", formatExplicit: true, into: true, restored: "EXPLAIN FORMAT = 'json' INTO @`out` SELECT 1"},
		{name: "schema", sql: "EXPLAIN FOR DATABASE `数``据` SELECT 1", schema: "数`据", restored: "EXPLAIN FOR SCHEMA `数``据` SELECT 1"},
		{name: "into schema", sql: "EXPLAIN FORMAT=JSON INTO @out FOR DATABASE `数``据` SELECT 1", format: "json", formatExplicit: true, into: true, schema: "数`据", restored: "EXPLAIN FORMAT = 'json' INTO @`out` FOR SCHEMA `数``据` SELECT 1"},
		{name: "analyze schema", sql: "EXPLAIN ANALYZE FOR DATABASE `数``据` SELECT 1", analyze: true, schema: "数`据", restored: "EXPLAIN ANALYZE FOR SCHEMA `数``据` SELECT 1"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parserpkg.New()
			sql := "/*é*/\n" + tc.sql
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			span, text := stmt.Span(), strings.Clone(stmt.Text())
			if raw, err := span.Slice(sql); err != nil || raw != tc.sql || text != sql {
				t.Fatalf("root source = %q/%q (%v)", raw, text, err)
			}
			if tc.connection != 0 {
				n, ok := stmt.(*ast.ExplainForStmt)
				if !ok || n.Format != tc.format || n.FormatExplicit != tc.formatExplicit || n.ConnectionID != tc.connection {
					t.Fatalf("connection explain = %#v", stmt)
				}
			} else {
				n, ok := stmt.(*ast.ExplainStmt)
				if !ok || n.Stmt == nil || n.Format != tc.format || n.FormatExplicit != tc.formatExplicit || n.Analyze != tc.analyze || n.AnalyzeOnly != tc.only || n.Extended != tc.extended || n.Partitions != tc.partitions || (n.Into != nil) != tc.into {
					t.Fatalf("explain fields = %#v", stmt)
				}
				if tc.schema == "" {
					if n.Schema != (lex.Ident{Span: loc.InvalidSpan()}) {
						t.Fatalf("absent schema = %#v", n.Schema)
					}
				} else {
					assertSourceIdent(t, sql, n.Schema, tc.schema, "`数``据`", lex.QuoteBacktick, false)
				}
				if tc.described != "" {
					show, ok := n.Stmt.(*ast.ShowStmt)
					if !ok || show.Tp != ast.ShowColumns || show.Table == nil || (show.Column != nil) != (tc.name == "describe column") {
						t.Fatalf("described child = %#v", n.Stmt)
					}
					if raw, err := show.Span().Slice(sql); err != nil || raw != tc.described || show.Text() != "" {
						t.Fatalf("show span/text = %q/%q (%v)", raw, show.Text(), err)
					}
					assertSourceIdent(t, sql, show.Table.Name.Parts[0], "库", "`库`", lex.QuoteBacktick, false)
					assertSourceIdent(t, sql, show.Table.Name.Parts[1], "表", "`表`", lex.QuoteBacktick, false)
					if show.Column != nil {
						assertSourceIdent(t, sql, show.Column.Parts[0], "列`名", "`列``名`", lex.QuoteBacktick, false)
					}
				} else {
					if _, ok := n.Stmt.(*ast.SelectStmt); !ok {
						t.Fatalf("explained concrete child = %T", n.Stmt)
					}
					if raw, err := n.Stmt.Span().Slice(sql); err != nil || raw != "SELECT 1" || n.Stmt.Text() != "" {
						t.Fatalf("explained source = %q/%q (%v)", raw, n.Stmt.Text(), err)
					}
				}
				if n.Into != nil {
					into := n.Into
					if into.Tp != ast.SelectIntoVarList || into.BeforeFrom || len(into.Targets) != 1 || into.FileName != "" || into.Charset != "" || into.Fields != nil || into.Lines != nil {
						t.Fatalf("into fields = %#v", into)
					}
					if raw, err := into.Span().Slice(sql); err != nil || raw != "INTO @out" {
						t.Fatalf("into span = %q (%v)", raw, err)
					}
					target := into.Targets[0]
					if target.Kind != ast.VariableTargetUser || target.Prefix != ast.VariablePrefixAt || target.Scope != ast.VariableScopeImplicit || target.ScopeExplicit || len(target.Name.Parts) != 1 || target.Name.Parts[0].Name != "out" {
						t.Fatalf("into target = %#v", target)
					}
					assertSourceIdent(t, sql, target.Name.Parts[0], "out", "out", lex.QuoteUnquoted, false)
					if raw, err := target.Span().Slice(sql); err != nil || raw != "@out" {
						t.Fatalf("target span = %q (%v)", raw, err)
					}
				}
			}
			if got := restoreStmt(t, stmt); got != tc.restored {
				t.Fatalf("Restore = %q, want %q", got, tc.restored)
			}
			if _, err := p.ParseOneStmt("EXPLAIN FORMAT=\n  "); err == nil {
				t.Fatal("accepted incomplete format")
			}
			if _, err := p.ParseOneStmt("EXPLAIN SELECT 2"); err != nil {
				t.Fatal(err)
			}
			if stmt.Span() != span || stmt.Text() != text || restoreStmt(t, stmt) != tc.restored {
				t.Fatal("parser reuse changed retained explanation")
			}
		})
	}
	t.Run("visitor order writeback and rejection", func(t *testing.T) {
		n := mustParseOne(t, "EXPLAIN FORMAT=JSON INTO @out SELECT 1").(*ast.ExplainStmt)
		originalInto, originalStmt := n.Into, n.Stmt
		var entered []ast.Node
		if _, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			entered = append(entered, node)
			return node, node != n
		}}); !ok || !reflect.DeepEqual(entered, []ast.Node{n, originalInto, originalStmt}) {
			t.Fatalf("concrete direct-child order = %#v", entered)
		}
		assertVisitorControls(t, n, func(node ast.Node) bool { return node == originalInto })
		intoCopy := *originalInto
		replacement := mustParseOne(t, "BACKUP UNLOCK")
		if _, ok := n.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
			if node == originalInto {
				return &intoCopy, true
			}
			if node == originalStmt {
				return replacement, true
			}
			return node, true
		}}); !ok || n.Into != &intoCopy || n.Stmt != replacement {
			t.Fatal("typed INTO or broad StmtNode Leave writeback lost")
		}
		if _, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			if node == replacement {
				return mustParseOne(t, "SELECT 3"), false
			}
			return node, false
		}}); ok || n.Stmt != replacement {
			t.Fatal("cross-type child Enter replacement was accepted")
		}
		if _, ok := n.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
			if node == &intoCopy {
				return replacement, true
			}
			return node, true
		}}); ok || n.Into != &intoCopy {
			t.Fatal("INTO accepted a statement replacement")
		}
	})
	t.Run("EOF diagnostic carrier", func(t *testing.T) {
		_, err := parserpkg.New().ParseOneStmt("EXPLAIN FORMAT=\n  ")
		const want = "line 2 column 3 near \"\" "
		if err == nil || err.Error() != want {
			t.Fatalf("EOF diagnostic = %v", err)
		}
		carrier, ok := err.(interface {
			Cause() error
			Unwrap() error
		})
		if !ok || carrier.Cause() == nil || carrier.Cause() != carrier.Unwrap() || carrier.Cause().Error() != want || reflect.TypeOf(err).String() != "*errors.withStack" {
			t.Fatalf("EOF carrier = %T/%v", err, err)
		}
	})
}
func TestAnalyzeTableConstructionAlignment(t *testing.T) {
	for _, tc := range []struct {
		name, sql, restored                       string
		tables                                    int
		partitions, indexes, columns              []string
		buckets                                   uint64
		index, noWrite, persistent, persistentAll bool
	}{
		{name: "plain", sql: "ANALYZE TABLE `库`.`表`", tables: 1, restored: "ANALYZE TABLE `库`.`表`"},
		{name: "tables plural duplicates", sql: "ANALYZE LOCAL TABLES t,t", tables: 2, noWrite: true, restored: "ANALYZE NO_WRITE_TO_BINLOG TABLE `t`,`t`"},
		{name: "persistent all", sql: "ANALYZE TABLE t PERSISTENT FOR ALL", tables: 1, persistent: true, persistentAll: true, restored: "ANALYZE TABLE `t` PERSISTENT FOR ALL"},
		{name: "persistent nil lists", sql: "ANALYZE TABLE t PERSISTENT FOR COLUMNS ALL INDEXES ALL", tables: 1, persistent: true, restored: "ANALYZE TABLE `t` PERSISTENT FOR COLUMNS ALL INDEXES ALL"},
		{name: "persistent empty lists", sql: "ANALYZE TABLE t PERSISTENT FOR COLUMNS () INDEXES ()", tables: 1, persistent: true, columns: []string{}, indexes: []string{}, restored: "ANALYZE TABLE `t` PERSISTENT FOR COLUMNS () INDEXES ()"},
		{name: "persistent names", sql: "ANALYZE NO_WRITE_TO_BINLOG TABLE t PERSISTENT FOR COLUMNS (`列``名`,a) INDEXES (`索`,i)", tables: 1, persistent: true, noWrite: true, columns: []string{"列`名", "a"}, indexes: []string{"索", "i"}, restored: "ANALYZE NO_WRITE_TO_BINLOG TABLE `t` PERSISTENT FOR COLUMNS (`列``名`,`a`) INDEXES (`索`,`i`)"},
		{name: "index omitted names", sql: "ANALYZE TABLE t INDEX", tables: 1, index: true, restored: "ANALYZE TABLE `t` INDEX"},
		{name: "index names", sql: "ANALYZE LOCAL TABLE t INDEX `索`,i", tables: 1, index: true, noWrite: true, indexes: []string{"索", "i"}, restored: "ANALYZE NO_WRITE_TO_BINLOG TABLE `t` INDEX `索`,`i`"},
		{name: "partition omitted buckets", sql: "ANALYZE TABLE t PARTITION `分`", tables: 1, partitions: []string{"分"}, restored: "ANALYZE TABLE `t` PARTITION `分`"},
		{name: "partition buckets", sql: "ANALYZE NO_WRITE_TO_BINLOG TABLE t PARTITION `分`,p WITH 8 BUCKETS", tables: 1, noWrite: true, partitions: []string{"分", "p"}, buckets: 8, restored: "ANALYZE NO_WRITE_TO_BINLOG TABLE `t` PARTITION `分`,`p` WITH 8 BUCKETS"},
		{name: "partition index", sql: "ANALYZE TABLE t PARTITION p INDEX `索` WITH 9 BUCKETS", tables: 1, partitions: []string{"p"}, indexes: []string{"索"}, index: true, buckets: 9, restored: "ANALYZE TABLE `t` PARTITION `p` INDEX `索` WITH 9 BUCKETS"},
		{name: "alter partition", sql: "ALTER IGNORE TABLE t ANALYZE PARTITION `分` WITH 4 BUCKETS", tables: 1, partitions: []string{"分"}, buckets: 4, restored: "ANALYZE TABLE `t` PARTITION `分` WITH 4 BUCKETS"},
		{name: "alter partition index", sql: "ALTER TABLE t ANALYZE PARTITION p INDEX i WITH 5 BUCKETS", tables: 1, partitions: []string{"p"}, indexes: []string{"i"}, index: true, buckets: 5, restored: "ANALYZE TABLE `t` PARTITION `p` INDEX `i` WITH 5 BUCKETS"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parserpkg.New()
			sql := "/*é*/\n" + tc.sql
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			n, ok := stmt.(*ast.AnalyzeTableStmt)
			if !ok || len(n.TableNames) != tc.tables || n.TableNames == nil || n.MaxNumBuckets != tc.buckets || n.IndexFlag != tc.index || n.NoWriteToBinLog != tc.noWrite || n.Persistent != tc.persistent || n.PersistentAll != tc.persistentAll || n.Text() != sql {
				t.Fatalf("analyze fields = %#v", stmt)
			}
			span := n.Span()
			if raw, err := span.Slice(sql); err != nil || raw != tc.sql {
				t.Fatalf("root span = %q (%v)", raw, err)
			}
			for _, pair := range []struct {
				name string
				got  []lex.Ident
				want []string
			}{
				{name: "partitions", got: n.PartitionNames, want: tc.partitions},
				{name: "indexes", got: n.IndexNames, want: tc.indexes},
				{name: "columns", got: n.Columns, want: tc.columns},
			} {
				if len(pair.got) != len(pair.want) || (pair.got == nil) != (pair.want == nil) {
					t.Fatalf("%s nilness/length = %#v", pair.name, pair.got)
				}
				for i, name := range pair.want {
					ident := pair.got[i]
					if ident.Name != name || !ident.Span.Valid() {
						t.Fatalf("%s[%d] = %#v", pair.name, i, ident)
					}
					if raw, err := ident.Span.Slice(sql); err != nil || raw != ident.Raw {
						t.Fatalf("identifier source = %q (%v)", raw, err)
					}
				}
			}
			if tc.name == "plain" {
				assertSourceIdent(t, sql, n.TableNames[0].Name.Parts[0], "库", "`库`", lex.QuoteBacktick, false)
				assertSourceIdent(t, sql, n.TableNames[0].Name.Parts[1], "表", "`表`", lex.QuoteBacktick, false)
			}
			if tc.name == "persistent names" {
				assertSourceIdent(t, sql, n.Columns[0], "列`名", "`列``名`", lex.QuoteBacktick, false)
				assertSourceIdent(t, sql, n.IndexNames[0], "索", "`索`", lex.QuoteBacktick, false)
			}
			if tc.tables == 2 && n.TableNames[0] == n.TableNames[1] {
				t.Fatal("duplicate tables shared a mutable node")
			}
			var entered []ast.Node
			if _, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) { entered = append(entered, node); return node, false }}); !ok || len(entered) != 1+tc.tables || entered[0] != n {
				t.Fatalf("concrete traversal = %#v", entered)
			}
			for i, table := range n.TableNames {
				if entered[i+1] != table {
					t.Fatal("table order changed")
				}
			}
			assertVisitorControls(t, n, func(node ast.Node) bool { return node == n.TableNames[0] })
			if got := restoreStmt(t, n); got != tc.restored {
				t.Fatalf("Restore = %q, want %q", got, tc.restored)
			}
			first := n.TableNames[0]
			if _, err := p.ParseOneStmt("ANALYZE TABLE\n  "); err == nil {
				t.Fatal("accepted missing table")
			}
			if _, err := p.ParseOneStmt("ANALYZE TABLE later"); err != nil {
				t.Fatal(err)
			}
			if n.TableNames[0] != first || n.Span() != span || n.Text() != sql || restoreStmt(t, n) != tc.restored {
				t.Fatal("parser reuse changed retained analyze")
			}
		})
	}
	t.Run("visitor writeback rejection and aliasing", func(t *testing.T) {
		n := mustParseOne(t, "ANALYZE TABLE t,t").(*ast.AnalyzeTableStmt)
		first, second := n.TableNames[0], n.TableNames[1]
		replacement := mustParseOne(t, "TRUNCATE u").(*ast.TruncateTableStmt).Table
		if _, ok := n.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
			if node == first {
				return replacement, true
			}
			return node, true
		}}); !ok || n.TableNames[0] != replacement || n.TableNames[1] != second {
			t.Fatal("table writeback/ownership lost")
		}
		if _, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			if node == second {
				return &ast.BackupStmt{}, false
			}
			return node, false
		}}); ok || n.TableNames[1] != second {
			t.Fatal("cross-type Enter accepted")
		}
		if _, ok := n.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
			if node == second {
				return &ast.BackupStmt{}, true
			}
			return node, true
		}}); ok || n.TableNames[1] != second {
			t.Fatal("cross-type Leave accepted")
		}
	})
	t.Run("EOF diagnostic carrier", func(t *testing.T) {
		_, err := parserpkg.New().ParseOneStmt("ANALYZE TABLE\n  ")
		const want = "line 2 column 3 near \"\" "
		if err == nil || err.Error() != want {
			t.Fatalf("EOF diagnostic = %v", err)
		}
		carrier, ok := err.(interface {
			Cause() error
			Unwrap() error
		})
		if !ok || carrier.Cause() == nil || carrier.Cause() != carrier.Unwrap() || carrier.Cause().Error() != want || reflect.TypeOf(err).String() != "*errors.withStack" {
			t.Fatalf("carrier = %T/%v", err, err)
		}
	})
}
func TestBackupLockConstructionAlignment(t *testing.T) {
	for _, tc := range []struct {
		name, sql, restored string
		unlock              bool
	}{
		{name: "lock", sql: "BACKUP LOCK t", restored: "BACKUP LOCK `t`"},
		{name: "quoted multibyte lock", sql: "BACKUP LOCK `库`.`表``名`", restored: "BACKUP LOCK `库`.`表``名`"},
		{name: "unlock", sql: "BACKUP UNLOCK", restored: "BACKUP UNLOCK", unlock: true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parserpkg.New()
			sql := "/*é*/\n" + tc.sql
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			n, ok := stmt.(*ast.BackupStmt)
			if !ok || n.Unlock != tc.unlock || (n.Table == nil) != tc.unlock || n.Text() != sql {
				t.Fatalf("backup fields = %#v", stmt)
			}
			span := n.Span()
			if raw, err := span.Slice(sql); err != nil || raw != tc.sql {
				t.Fatalf("backup span = %q (%v)", raw, err)
			}
			if tc.name == "quoted multibyte lock" {
				assertSourceIdent(t, sql, n.Table.Name.Parts[0], "库", "`库`", lex.QuoteBacktick, false)
				assertSourceIdent(t, sql, n.Table.Name.Parts[1], "表`名", "`表``名`", lex.QuoteBacktick, false)
			}
			beforeTable := n.Table
			wantEntered := 1
			if n.Table != nil {
				wantEntered++
			}
			var entered []ast.Node
			if _, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				entered = append(entered, node)
				return node, false
			}}); !ok || len(entered) != wantEntered || entered[0] != n {
				t.Fatalf("backup concrete traversal = %#v", entered)
			}
			if n.Table != nil {
				if len(entered) != 2 || entered[1] != n.Table {
					t.Fatalf("table child = %#v", entered)
				}
				assertVisitorControls(t, n, func(node ast.Node) bool { return node == n.Table })
			}
			if restoreStmt(t, n) != tc.restored {
				t.Fatalf("Restore = %q", restoreStmt(t, n))
			}
			if _, err := p.ParseOneStmt("BACKUP LOCK\n  "); err == nil {
				t.Fatal("accepted missing table")
			}
			if _, err := p.ParseOneStmt("BACKUP UNLOCK"); err != nil {
				t.Fatal(err)
			}
			if n.Table != beforeTable || n.Span() != span || n.Text() != sql || restoreStmt(t, n) != tc.restored {
				t.Fatal("parser reuse changed retained backup")
			}
		})
	}
	t.Run("visitor table writeback and rejection", func(t *testing.T) {
		n := mustParseOne(t, "BACKUP LOCK t").(*ast.BackupStmt)
		old := n.Table
		replacement := mustParseOne(t, "TRUNCATE u").(*ast.TruncateTableStmt).Table
		if _, ok := n.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
			if node == old {
				return replacement, true
			}
			return node, true
		}}); !ok || n.Table != replacement {
			t.Fatal("table Leave writeback lost")
		}
		for _, phase := range []string{"enter", "leave"} {
			v := syntaxVisitor{}
			reject := func(node ast.Node) (ast.Node, bool) {
				if node == replacement {
					return &ast.BackupStmt{}, phase == "leave"
				}
				return node, phase == "leave"
			}
			if phase == "enter" {
				v.enter = reject
			} else {
				v.leave = reject
			}
			if _, ok := n.Accept(v); ok || n.Table != replacement {
				t.Fatalf("cross-type %s replacement accepted", phase)
			}
		}
	})
	t.Run("EOF diagnostic carrier", func(t *testing.T) {
		_, err := parserpkg.New().ParseOneStmt("BACKUP LOCK\n  ")
		const want = "line 2 column 3 near \"\" "
		if err == nil || err.Error() != want {
			t.Fatalf("EOF diagnostic = %v", err)
		}
		carrier, ok := err.(interface {
			Cause() error
			Unwrap() error
		})
		if !ok || carrier.Cause() == nil || carrier.Cause() != carrier.Unwrap() || carrier.Cause().Error() != want || reflect.TypeOf(err).String() != "*errors.withStack" {
			t.Fatalf("EOF carrier = %T/%v", err, err)
		}
	})
}
func TestTableMaintenanceConstructionAlignment(t *testing.T) {
	for _, tc := range []struct {
		name, sql, restored string
		kind                ast.TableMaintenanceType
		options             []string
		tables              int
		truncate            bool
	}{
		{name: "check defaults", sql: "CHECK TABLE t", kind: ast.TableMaintenanceCheck, options: []string{}, tables: 1, restored: "CHECK TABLE `t`"},
		{name: "check options duplicate tables", sql: "CHECK TABLE `库`.`表``名`,`库`.`表``名` quick FOR UPGRADE", kind: ast.TableMaintenanceCheck, options: []string{"QUICK", "FOR UPGRADE"}, tables: 2, restored: "CHECK TABLE `库`.`表``名`, `库`.`表``名` QUICK FOR UPGRADE"},
		{name: "repair defaults", sql: "REPAIR TABLE t", kind: ast.TableMaintenanceRepair, options: []string{}, tables: 1, restored: "REPAIR TABLE `t`"},
		{name: "repair local loss", sql: "REPAIR LOCAL TABLE t quick quick", kind: ast.TableMaintenanceRepair, options: []string{"QUICK", "QUICK"}, tables: 1, restored: "REPAIR TABLE `t` QUICK QUICK"},
		{name: "optimize defaults nil options", sql: "OPTIMIZE TABLE t", kind: ast.TableMaintenanceOptimize, tables: 1, restored: "OPTIMIZE TABLE `t`"},
		{name: "optimize local loss", sql: "OPTIMIZE LOCAL TABLE t,u", kind: ast.TableMaintenanceOptimize, tables: 2, restored: "OPTIMIZE TABLE `t`, `u`"},
		{name: "checksum defaults", sql: "CHECKSUM TABLE t", kind: ast.TableMaintenanceChecksum, options: []string{}, tables: 1, restored: "CHECKSUM TABLE `t`"},
		{name: "checksum options", sql: "CHECKSUM TABLE t extended", kind: ast.TableMaintenanceChecksum, options: []string{"EXTENDED"}, tables: 1, restored: "CHECKSUM TABLE `t` EXTENDED"},
		{name: "truncate optional table", sql: "TRUNCATE t", truncate: true, tables: 1, restored: "TRUNCATE TABLE `t`"},
		{name: "truncate quoted", sql: "TRUNCATE TABLE `库`.`表``名`", truncate: true, tables: 1, restored: "TRUNCATE TABLE `库`.`表``名`"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parserpkg.New()
			sql := "/*é*/\n" + tc.sql
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			var tables []*ast.TableName
			if tc.truncate {
				n, ok := stmt.(*ast.TruncateTableStmt)
				if !ok || n.Table == nil {
					t.Fatalf("truncate = %#v", stmt)
				}
				tables = []*ast.TableName{n.Table}
			} else {
				n, ok := stmt.(*ast.TableMaintenanceStmt)
				if !ok || n.Tp != tc.kind || !reflect.DeepEqual(n.Options, tc.options) {
					t.Fatalf("maintenance = %#v", stmt)
				}
				tables = n.Tables
			}
			if len(tables) != tc.tables || tables == nil || stmt.Text() != sql {
				t.Fatalf("tables/Text = %#v/%q", tables, stmt.Text())
			}
			span := stmt.Span()
			if raw, err := span.Slice(sql); err != nil || raw != tc.sql {
				t.Fatalf("statement span = %q (%v)", raw, err)
			}
			if strings.Contains(tc.sql, "`库`") {
				assertSourceIdent(t, sql, tables[0].Name.Parts[0], "库", "`库`", lex.QuoteBacktick, false)
				assertSourceIdent(t, sql, tables[0].Name.Parts[1], "表`名", "`表``名`", lex.QuoteBacktick, false)
			}
			if tc.name == "check options duplicate tables" && tables[0] == tables[1] {
				t.Fatal("duplicate table nodes were merged")
			}
			var entered []ast.Node
			if _, ok := stmt.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) { entered = append(entered, node); return node, false }}); !ok || len(entered) != len(tables)+1 || entered[0] != stmt {
				t.Fatalf("concrete traversal = %#v", entered)
			}
			for i, table := range tables {
				if entered[i+1] != table {
					t.Fatal("table order changed")
				}
			}
			assertVisitorControls(t, stmt, func(node ast.Node) bool { return node == tables[0] })
			if got := restoreStmt(t, stmt); got != tc.restored {
				t.Fatalf("Restore = %q, want %q", got, tc.restored)
			}
			if _, err := p.ParseOneStmt("CHECK TABLE\n  "); err == nil {
				t.Fatal("accepted missing table")
			}
			if _, err := p.ParseOneStmt("TRUNCATE later"); err != nil {
				t.Fatal(err)
			}
			if stmt.Span() != span || stmt.Text() != sql || restoreStmt(t, stmt) != tc.restored {
				t.Fatal("parser reuse changed retained maintenance")
			}
		})
	}
	t.Run("repair no write rejected", func(t *testing.T) {
		p := parserpkg.New()
		retained, err := p.ParseOneStmt("REPAIR LOCAL TABLE t extended")
		if err != nil {
			t.Fatal(err)
		}
		stmt, err := p.ParseOneStmt("/*é*/\nREPAIR NO_WRITE_TO_BINLOG TABLE t extended")
		const want = "line 2 column 26 near \"NO_WRITE_TO_BINLOG TABLE t extended\" "
		if stmt != nil || err == nil || err.Error() != want {
			t.Fatalf("rejected repair = %T/%v", stmt, err)
		}
		carrier, ok := err.(interface {
			Cause() error
			Unwrap() error
		})
		if !ok || carrier.Cause() != carrier.Unwrap() || carrier.Cause().Error() != want || reflect.TypeOf(err).String() != "*errors.withStack" {
			t.Fatalf("repair carrier = %T/%v", err, err)
		}
		if _, err := p.ParseOneStmt("REPAIR TABLE later"); err != nil {
			t.Fatal(err)
		}
		if got := restoreStmt(t, retained); got != "REPAIR TABLE `t` EXTENDED" {
			t.Fatalf("retained repair = %q", got)
		}
	})
	t.Run("visitor writeback and typed child rejection", func(t *testing.T) {
		for _, sql := range []string{"CHECK TABLE t,u", "TRUNCATE t"} {
			n := mustParseOne(t, sql)
			var old *ast.TableName
			var current func() *ast.TableName
			switch n := n.(type) {
			case *ast.TableMaintenanceStmt:
				current = func() *ast.TableName { return n.Tables[0] }
			case *ast.TruncateTableStmt:
				current = func() *ast.TableName { return n.Table }
			}
			old = current()
			replacement := mustParseOne(t, "TRUNCATE replacement").(*ast.TruncateTableStmt).Table
			if _, ok := n.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
				if node == old {
					return replacement, true
				}
				return node, true
			}}); !ok || current() != replacement {
				t.Fatal("table writeback lost")
			}
			if _, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				if node == replacement {
					return &ast.BackupStmt{}, false
				}
				return node, false
			}}); ok || current() != replacement {
				t.Fatal("cross-type Enter accepted")
			}
			if _, ok := n.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
				if node == replacement {
					return &ast.BackupStmt{}, true
				}
				return node, true
			}}); ok || current() != replacement {
				t.Fatal("cross-type Leave accepted")
			}
		}
	})
	t.Run("EOF diagnostic carrier", func(t *testing.T) {
		_, err := parserpkg.New().ParseOneStmt("CHECK TABLE\n  ")
		const want = "line 2 column 3 near \"\" "
		if err == nil || err.Error() != want {
			t.Fatalf("EOF diagnostic = %v", err)
		}
		carrier, ok := err.(interface {
			Cause() error
			Unwrap() error
		})
		if !ok || carrier.Cause() == nil || carrier.Cause() != carrier.Unwrap() || carrier.Cause().Error() != want || reflect.TypeOf(err).String() != "*errors.withStack" {
			t.Fatalf("carrier = %T/%v", err, err)
		}
	})
}
func TestObjectPrivilegeConstructionAlignment(t *testing.T) {
	for _, tc := range []struct {
		name, sql, object, restored string
		parts                       []string
		privs                       []mysql.PrivilegeType
		revoke, table, grant, cols  bool
		restoreError                string
	}{
		{name: "single wildcard", sql: "GRANT SELECT ON * TO u", object: "*", parts: []string{"*"}, privs: []mysql.PrivilegeType{mysql.SelectPriv}, restored: "GRANT SELECT ON * TO `u`@`%`"},
		{name: "double wildcard", sql: "GRANT SELECT ON *.* TO u WITH GRANT OPTION", object: "*.*", parts: []string{"*", "*"}, privs: []mysql.PrivilegeType{mysql.SelectPriv}, grant: true, restored: "GRANT SELECT ON *.* TO `u`@`%` WITH GRANT OPTION"},
		{name: "database wildcard", sql: "GRANT SELECT ON `数``据`.* TO u", object: "`数``据`.*", parts: []string{"`数``据`", "*"}, privs: []mysql.PrivilegeType{mysql.SelectPriv}, restored: "GRANT SELECT ON `数``据`.* TO `u`@`%`"},
		{name: "qualified object", sql: "GRANT SELECT ON TABLE `库`.`表``名` TO u", object: "`库`.`表``名`", parts: []string{"`库`", "`表``名`"}, privs: []mysql.PrivilegeType{mysql.SelectPriv}, table: true, restored: "GRANT SELECT ON TABLE `库`.`表``名` TO `u`@`%`"},
		{name: "quoted star literal", sql: "GRANT SELECT ON `*` TO u", object: "`*`", parts: []string{"`*`"}, privs: []mysql.PrivilegeType{mysql.SelectPriv}, restored: "GRANT SELECT ON `*` TO `u`@`%`"},
		{name: "columns and duplicate privileges", sql: "GRANT SELECT (`列``名`,db.a),SELECT ON t TO u,u", object: "t", parts: []string{"t"}, privs: []mysql.PrivilegeType{mysql.SelectPriv, mysql.SelectPriv}, cols: true, restored: "GRANT SELECT (`列``名`,`db`.`a`), SELECT ON `t` TO `u`@`%`, `u`@`%`"},
		{name: "revoke columns", sql: "REVOKE SELECT (`列``名`,db.a),SELECT ON TABLE t FROM u,u", object: "t", parts: []string{"t"}, privs: []mysql.PrivilegeType{mysql.SelectPriv, mysql.SelectPriv}, cols: true, table: true, revoke: true, restored: "REVOKE SELECT (`列``名`,`db`.`a`), SELECT ON TABLE `t` FROM `u`@`%`, `u`@`%`"},
		{name: "legacy unsupported placeholder", sql: "GRANT USAGE ON * TO u", object: "*", parts: []string{"*"}, privs: []mysql.PrivilegeType{0}, restored: "GRANT  /* UNSUPPORTED TYPE */ ON * TO `u`@`%`"},
		{name: "legacy undefined privilege Restore", sql: "GRANT DROP ROLE ON * TO u", object: "*", parts: []string{"*"}, privs: []mysql.PrivilegeType{mysql.DropRolePriv}, restoreError: "Undefined privilege type"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parserpkg.New()
			sql := "/*é*/\n" + tc.sql
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			var object *ast.GrantObject
			var privs []*ast.PrivElem
			var users []*ast.UserSpec
			var objectType ast.ObjectTypeType
			if tc.revoke {
				n, ok := stmt.(*ast.RevokeStmt)
				if !ok {
					t.Fatalf("revoke = %T", stmt)
				}
				object, privs, users, objectType = n.Object, n.Privs, n.Users, n.ObjectType
			} else {
				n, ok := stmt.(*ast.GrantStmt)
				if !ok || n.WithGrant != tc.grant {
					t.Fatalf("grant = %#v", stmt)
				}
				object, privs, users, objectType = n.Object, n.Privs, n.Users, n.ObjectType
			}
			wantType := ast.ObjectTypeNone
			if tc.table {
				wantType = ast.ObjectTypeTable
			}
			if objectType != wantType || object == nil || object.Parts == nil || len(object.Parts) != len(tc.parts) || privs == nil || len(privs) != len(tc.privs) || users == nil || stmt.Text() != sql {
				t.Fatalf("grant/revoke fields = %#v", stmt)
			}
			span := stmt.Span()
			if raw, err := span.Slice(sql); err != nil || raw != tc.sql {
				t.Fatalf("root span = %q (%v)", raw, err)
			}
			if raw, err := object.Span().Slice(sql); err != nil || raw != tc.object || object.Text() != "" {
				t.Fatalf("object source = %q/%q (%v)", raw, object.Text(), err)
			}
			cursor := int(object.Span().Start)
			for i, raw := range tc.parts {
				part := object.Parts[i]
				wantSpan := loc.Span{Start: loc.ByteOffset(cursor), End: loc.ByteOffset(cursor + len(raw))}
				if raw == "*" {
					if !part.Wildcard || part.Name != (lex.Ident{Span: loc.InvalidSpan()}) || part.WildcardSpan != wantSpan {
						t.Fatalf("wildcard %d = %#v", i, part)
					}
				} else {
					name, quote := raw, lex.QuoteUnquoted
					if strings.HasPrefix(raw, "`") {
						name, quote = strings.ReplaceAll(strings.TrimSuffix(strings.TrimPrefix(raw, "`"), "`"), "``", "`"), lex.QuoteBacktick
					}
					want := lex.Ident{Name: name, Raw: raw, Quote: quote, Span: wantSpan}
					if part.Wildcard || part.WildcardSpan != loc.InvalidSpan() || part.Name != want {
						t.Fatalf("named part %d = %#v, want %#v", i, part, want)
					}
				}
				cursor += len(raw) + 1
			}
			for i, priv := range privs {
				if priv == nil || priv.Priv != tc.privs[i] || (priv.Cols != nil) != (tc.cols && i == 0) || priv.Text() != "" {
					t.Fatalf("privilege %d = %#v", i, priv)
				}
				if raw, err := priv.Span().Slice(sql); err != nil || raw == "" {
					t.Fatalf("privilege span = %q (%v)", raw, err)
				}
			}
			if tc.cols {
				if len(privs[0].Cols) != 2 || len(privs[0].Cols[1].Parts) != 2 {
					t.Fatalf("qualified columns = %#v", privs[0].Cols)
				}
				assertSourceIdent(t, sql, privs[0].Cols[0].Parts[0], "列`名", "`列``名`", lex.QuoteBacktick, false)
				if privs[0] == privs[1] || len(users) != 2 || users[0] == users[1] || users[0].User == users[1].User {
					t.Fatal("duplicate privilege/user ownership was merged")
				}
			}
			for _, user := range users {
				if user == nil || user.User == nil || user.User.Username != "u" || user.User.Hostname != "%" || user.User.CurrentUser || user.User.AuthUsername != "" || user.User.AuthHostname != "" || user.AuthOpt != nil || user.IsRole {
					t.Fatalf("user defaults = %#v", user)
				}
			}
			var entered []ast.Node
			if _, ok := stmt.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) { entered = append(entered, node); return node, false }}); !ok || len(entered) != len(privs)+2 || entered[0] != stmt || entered[len(entered)-1] != object {
				t.Fatalf("concrete Visitor order = %#v", entered)
			}
			for i, priv := range privs {
				if entered[i+1] != priv {
					t.Fatal("privilege order changed")
				}
			}
			assertVisitorControls(t, stmt, func(node ast.Node) bool { return node == object })
			var out strings.Builder
			restoreErr := stmt.Restore(dformat.NewRestoreCtx(dformat.DefaultRestoreFlags, &out))
			if tc.restoreError != "" {
				if restoreErr == nil || !strings.Contains(restoreErr.Error(), tc.restoreError) {
					t.Fatalf("Restore error = %v", restoreErr)
				}
			} else if restoreErr != nil || out.String() != tc.restored {
				t.Fatalf("Restore = %q (%v), want %q", out.String(), restoreErr, tc.restored)
			}
			before := strings.Clone(out.String())
			if _, err := p.ParseOneStmt("GRANT SELECT ON\n  "); err == nil {
				t.Fatal("accepted missing object")
			}
			if _, err := p.ParseOneStmt("REVOKE SELECT ON later FROM u"); err != nil {
				t.Fatal(err)
			}
			out.Reset()
			afterErr := stmt.Restore(dformat.NewRestoreCtx(dformat.DefaultRestoreFlags, &out))
			if stmt.Span() != span || stmt.Text() != sql || out.String() != before || (afterErr == nil) != (restoreErr == nil) {
				t.Fatal("parser reuse changed retained privileges")
			}
		})
	}
	t.Run("typed Visitor replacement and rejection", func(t *testing.T) {
		for _, sql := range []string{"GRANT SELECT ON t TO u", "REVOKE SELECT ON t FROM u"} {
			n := mustParseOne(t, sql)
			var object func() *ast.GrantObject
			var privilege func() *ast.PrivElem
			switch n := n.(type) {
			case *ast.GrantStmt:
				object = func() *ast.GrantObject { return n.Object }
				privilege = func() *ast.PrivElem { return n.Privs[0] }
			case *ast.RevokeStmt:
				object = func() *ast.GrantObject { return n.Object }
				privilege = func() *ast.PrivElem { return n.Privs[0] }
			}
			oldObject, oldPriv := object(), privilege()
			source := mustParseOne(t, "GRANT UPDATE ON replacement TO u").(*ast.GrantStmt)
			if _, ok := n.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
				if node == oldObject {
					return source.Object, true
				}
				if node == oldPriv {
					return source.Privs[0], true
				}
				return node, true
			}}); !ok || object() != source.Object || privilege() != source.Privs[0] {
				t.Fatal("typed writeback lost")
			}
			if _, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				if node == object() {
					return &ast.BackupStmt{}, false
				}
				return node, false
			}}); ok || object() != source.Object {
				t.Fatal("cross-type Enter accepted")
			}
			if _, ok := n.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
				if node == privilege() {
					return source.Object, true
				}
				return node, true
			}}); ok || privilege() != source.Privs[0] {
				t.Fatal("wrong privilege Leave accepted")
			}
		}
	})
	t.Run("EOF diagnostic carrier", func(t *testing.T) {
		_, err := parserpkg.New().ParseOneStmt("GRANT SELECT ON\n  ")
		const want = "line 2 column 3 near \"\" "
		if err == nil || err.Error() != want {
			t.Fatalf("EOF diagnostic = %v", err)
		}
		carrier, ok := err.(interface {
			Cause() error
			Unwrap() error
		})
		if !ok || carrier.Cause() == nil || carrier.Cause() != carrier.Unwrap() || carrier.Cause().Error() != want || reflect.TypeOf(err).String() != "*errors.withStack" {
			t.Fatalf("carrier = %T/%v", err, err)
		}
	})
}
func TestRoleConstructionAlignment(t *testing.T) {
	for _, tc := range []struct {
		name, sql, restored, kind string
		roles, users              []string
		option                    ast.SetRoleStmtType
		exists                    bool
	}{
		{name: "create role", sql: "CREATE ROLE 'r'", kind: "create", users: []string{"r@%"}, restored: "CREATE ROLE `r`@`%`"},
		{name: "create quoted duplicate identities", sql: "CREATE ROLE IF NOT EXISTS '角''色'@'主机','角''色'@'主机'", kind: "create", users: []string{"角'色@主机", "角'色@主机"}, exists: true, restored: "CREATE ROLE IF NOT EXISTS `角'色`@`主机`, `角'色`@`主机`"},
		{name: "drop role", sql: "DROP ROLE 'r'", kind: "drop", users: []string{"r@%"}, restored: "DROP ROLE `r`@`%`"},
		{name: "drop duplicate identity copies", sql: "DROP ROLE IF EXISTS 'r','r'", kind: "drop", exists: true, users: []string{"r@%", "r@%"}, restored: "DROP ROLE IF EXISTS `r`@`%`, `r`@`%`"},
		{name: "grant roles duplicates and current user", sql: "GRANT 'r','r' TO 'u',CURRENT_USER", kind: "grant", roles: []string{"r@%", "r@%"}, users: []string{"u@%", "CURRENT_USER"}, restored: "GRANT `r`@`%`, `r`@`%` TO `u`@`%`, CURRENT_USER"},
		{name: "revoke roles", sql: "REVOKE 'r'@'h' FROM 'u'@'host'", kind: "revoke", roles: []string{"r@h"}, users: []string{"u@host"}, restored: "REVOKE `r`@`h` FROM `u`@`host`"},
		{name: "default role none", sql: "SET DEFAULT ROLE NONE TO 'u'", kind: "default", option: ast.SetRoleNone, users: []string{"u@%"}, restored: "SET DEFAULT ROLE NONE TO `u`@`%`"},
		{name: "default role all", sql: "SET DEFAULT ROLE ALL TO 'u'", kind: "default", option: ast.SetRoleAll, users: []string{"u@%"}, restored: "SET DEFAULT ROLE ALL TO `u`@`%`"},
		{name: "default role list duplicates", sql: "SET DEFAULT ROLE 'r','r' TO 'u','u'", kind: "default", option: ast.SetRoleRegular, roles: []string{"r@%", "r@%"}, users: []string{"u@%", "u@%"}, restored: "SET DEFAULT ROLE `r`@`%`, `r`@`%` TO `u`@`%`, `u`@`%`"},
		{name: "set role all except", sql: "SET ROLE ALL EXCEPT 'r','r'", kind: "set", option: ast.SetRoleAllExcept, roles: []string{"r@%", "r@%"}, restored: "SET ROLE ALL EXCEPT `r`@`%`, `r`@`%`"},
		{name: "set role default nil list", sql: "SET ROLE DEFAULT", kind: "set", option: ast.SetRoleDefault, restored: "SET ROLE DEFAULT"},
		{name: "set role none nil list", sql: "SET ROLE NONE", kind: "set", option: ast.SetRoleNone, restored: "SET ROLE NONE"},
		{name: "set role all nil list", sql: "SET ROLE ALL", kind: "set", option: ast.SetRoleAll, restored: "SET ROLE ALL"},
		{name: "set regular list", sql: "SET ROLE 'r'", kind: "set", option: ast.SetRoleRegular, roles: []string{"r@%"}, restored: "SET ROLE `r`@`%`"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parserpkg.New()
			sql := "/*é*/\n" + tc.sql
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			var roles, users []string
			var pointers []any
			var gotKind string
			switch n := stmt.(type) {
			case *ast.CreateUserStmt:
				gotKind = "create"
				if !n.IsCreateRole || n.IfNotExists != tc.exists || n.Specs == nil || n.TslOptions != nil || n.ResourceOptions != nil || n.PasswordOrLockOptions != nil {
					t.Fatalf("create role fields = %#v", n)
				}
				for _, spec := range n.Specs {
					if spec == nil || !spec.IsRole || spec.AuthOpt != nil || spec.User == nil || spec.User.CurrentUser || spec.User.AuthUsername != "" || spec.User.AuthHostname != "" {
						t.Fatalf("role UserSpec = %#v", spec)
					}
					users = append(users, spec.User.Username+"@"+spec.User.Hostname)
					pointers = append(pointers, spec, spec.User)
				}
			case *ast.DropUserStmt:
				gotKind = "drop"
				if !n.IsDropRole || n.IfExists != tc.exists || n.UserList == nil || cap(n.UserList) != 10 {
					t.Fatalf("drop role fields/capacity = %#v/%d", n, cap(n.UserList))
				}
				for _, user := range n.UserList {
					if user == nil || user.CurrentUser || user.AuthUsername != "" || user.AuthHostname != "" {
						t.Fatalf("copied role user = %#v", user)
					}
					users = append(users, user.Username+"@"+user.Hostname)
					pointers = append(pointers, user)
				}
			case *ast.GrantRoleStmt:
				gotKind = "grant"
				if n.Roles == nil || n.Users == nil {
					t.Fatal("grant lists became nil")
				}
				for _, role := range n.Roles {
					roles = append(roles, role.Username+"@"+role.Hostname)
					pointers = append(pointers, role)
				}
				for _, user := range n.Users {
					if user.AuthUsername != "" || user.AuthHostname != "" {
						t.Fatalf("user auth metadata = %#v", user)
					}
					name := user.Username + "@" + user.Hostname
					if user.CurrentUser {
						if user.Username != "" || user.Hostname != "" {
							t.Fatal("CURRENT_USER acquired names")
						}
						name = "CURRENT_USER"
					}
					users = append(users, name)
					pointers = append(pointers, user)
				}
			case *ast.RevokeRoleStmt:
				gotKind = "revoke"
				if n.Roles == nil || n.Users == nil {
					t.Fatal("revoke lists became nil")
				}
				for _, role := range n.Roles {
					roles = append(roles, role.Username+"@"+role.Hostname)
					pointers = append(pointers, role)
				}
				for _, user := range n.Users {
					if user.CurrentUser || user.AuthUsername != "" || user.AuthHostname != "" {
						t.Fatalf("revoke user defaults = %#v", user)
					}
					users = append(users, user.Username+"@"+user.Hostname)
					pointers = append(pointers, user)
				}
			case *ast.SetDefaultRoleStmt:
				gotKind = "default"
				if n.SetRoleOpt != tc.option || (n.RoleList == nil) != (tc.roles == nil) || n.UserList == nil {
					t.Fatalf("default role fields = %#v", n)
				}
				for _, role := range n.RoleList {
					roles = append(roles, role.Username+"@"+role.Hostname)
					pointers = append(pointers, role)
				}
				for _, user := range n.UserList {
					if user.CurrentUser || user.AuthUsername != "" || user.AuthHostname != "" {
						t.Fatalf("default user defaults = %#v", user)
					}
					users = append(users, user.Username+"@"+user.Hostname)
					pointers = append(pointers, user)
				}
			case *ast.SetRoleStmt:
				gotKind = "set"
				if n.SetRoleOpt != tc.option || (n.RoleList == nil) != (tc.roles == nil) {
					t.Fatalf("set role fields = %#v", n)
				}
				for _, role := range n.RoleList {
					roles = append(roles, role.Username+"@"+role.Hostname)
					pointers = append(pointers, role)
				}
			}
			if gotKind != tc.kind || !reflect.DeepEqual(roles, tc.roles) || !reflect.DeepEqual(users, tc.users) {
				t.Fatalf("role identity lists = %s/%#v/%#v", gotKind, roles, users)
			}
			seen := map[any]bool{}
			for _, pointer := range pointers {
				if seen[pointer] {
					t.Fatal("duplicate identities shared pointers")
				}
				seen[pointer] = true
			}
			span := stmt.Span()
			if raw, err := span.Slice(sql); err != nil || raw != tc.sql || stmt.Text() != sql {
				t.Fatalf("root source = %q/%q (%v)", raw, stmt.Text(), err)
			}
			entered, left := 0, 0
			if _, ok := stmt.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				entered++
				if node != stmt {
					t.Fatalf("identity unexpectedly became AST child: %T", node)
				}
				return node, false
			}, leave: func(node ast.Node) (ast.Node, bool) { left++; return node, true }}); !ok || entered != 1 || left != 1 {
				t.Fatalf("leaf Visitor = %d/%d", entered, left)
			}
			if _, ok := stmt.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok {
				t.Fatal("leaf skip failed")
			}
			if _, ok := stmt.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) { return node, false }}); ok {
				t.Fatal("leaf Leave rejection lost")
			}
			if _, ok := stmt.Accept(syntaxVisitor{enter: func(ast.Node) (ast.Node, bool) { return &ast.BackupStmt{}, false }}); ok {
				t.Fatal("cross-type root Enter accepted")
			}
			if got := restoreStmt(t, stmt); got != tc.restored {
				t.Fatalf("Restore = %q, want %q", got, tc.restored)
			}
			if _, err := p.ParseOneStmt("CREATE ROLE\n  "); err == nil {
				t.Fatal("accepted missing role")
			}
			if _, err := p.ParseOneStmt("SET ROLE DEFAULT"); err != nil {
				t.Fatal(err)
			}
			if stmt.Span() != span || stmt.Text() != sql || restoreStmt(t, stmt) != tc.restored {
				t.Fatal("parser reuse changed retained role")
			}
		})
	}
	t.Run("drop list grows without merging", func(t *testing.T) {
		sql := "DROP ROLE " + strings.TrimSuffix(strings.Repeat("'r',", 11), ",")
		n := mustParseOne(t, sql).(*ast.DropUserStmt)
		if len(n.UserList) != 11 || cap(n.UserList) < 11 || n.UserList == nil {
			t.Fatalf("grown users = %d/%d", len(n.UserList), cap(n.UserList))
		}
		for i, user := range n.UserList {
			if user.Username != "r" || user.Hostname != "%" {
				t.Fatalf("user %d = %#v", i, user)
			}
			for j := 0; j < i; j++ {
				if user == n.UserList[j] {
					t.Fatal("copied duplicates were merged")
				}
			}
		}
		n.UserList[0].Username = "changed"
		if n.UserList[1].Username != "r" {
			t.Fatal("identity mutation leaked to duplicate")
		}
	})
	t.Run("leaf same-type writeback", func(t *testing.T) {
		n := mustParseOne(t, "SET DEFAULT ROLE 'r','r' TO 'u'").(*ast.SetDefaultRoleStmt)
		copyNode := *n
		got, ok := n.Accept(syntaxVisitor{enter: func(ast.Node) (ast.Node, bool) { return &copyNode, false }})
		if !ok || got != &copyNode || &copyNode.RoleList[0] != &n.RoleList[0] || copyNode.RoleList[0] != n.RoleList[0] || copyNode.UserList[0] != n.UserList[0] {
			t.Fatal("same-type replacement changed slices or pointers")
		}
		role := n.RoleList[0]
		role.Username = "changed"
		if copyNode.RoleList[0].Username != "changed" || n.RoleList[1].Username != "r" {
			t.Fatal("role sharing/duplicate ownership changed")
		}
	})
	t.Run("EOF diagnostic carrier", func(t *testing.T) {
		_, err := parserpkg.New().ParseOneStmt("CREATE ROLE\n  ")
		const want = "line 2 column 3 near \"\" "
		if err == nil || err.Error() != want {
			t.Fatalf("EOF diagnostic = %v", err)
		}
		carrier, ok := err.(interface {
			Cause() error
			Unwrap() error
		})
		if !ok || carrier.Cause() == nil || carrier.Cause() != carrier.Unwrap() || carrier.Cause().Error() != want || reflect.TypeOf(err).String() != "*errors.withStack" {
			t.Fatalf("carrier = %T/%v", err, err)
		}
	})
	t.Run("reserved role semantic carrier", func(t *testing.T) {
		p := parserpkg.New()
		_, err := p.ParseOneStmt("CREATE ROLE proxy")
		if err == nil || !strings.Contains(err.Error(), "Reserved word 'proxy' must be quoted to be used as a role name") {
			t.Fatalf("reserved role diagnostic = %v", err)
		}
		carrier, ok := err.(interface {
			Cause() error
			Unwrap() error
		})
		if !ok || carrier.Cause() == nil || carrier.Cause() != carrier.Unwrap() || carrier.Cause().Error() != err.Error() || reflect.TypeOf(err).String() != "*errors.withStack" {
			t.Fatalf("semantic carrier = %T/%v", err, err)
		}
		if _, err := p.ParseOneStmt("CREATE ROLE 'proxy'"); err != nil {
			t.Fatal(err)
		}
	})
}
func TestUserAuthenticationConstructionAlignment(t *testing.T) {
	// All credentials in these fixtures are deliberately fake.
	checkSpec := func(t *testing.T, spec *ast.UserSpec, user, host string, option *ast.AuthOption) {
		t.Helper()
		if spec == nil || spec.User == nil || spec.User.Username != user || spec.User.Hostname != host || spec.User.CurrentUser || spec.User.AuthUsername != "" || spec.User.AuthHostname != "" || spec.IsRole || !reflect.DeepEqual(spec.AuthOpt, option) {
			t.Fatalf("unexpected user specification: %#v", spec)
		}
	}
	for _, tc := range []struct {
		name, sql, want string
		check           func(*testing.T, ast.StmtNode)
	}{
		{name: "create absent options", sql: "CREATE USER 'fake'", want: "CREATE USER `fake`@`%`", check: func(t *testing.T, node ast.StmtNode) {
			n := node.(*ast.CreateUserStmt)
			if n.IsCreateRole || n.IfNotExists || len(n.Specs) != 1 || n.TslOptions == nil || len(n.TslOptions) != 0 || n.ResourceOptions == nil || len(n.ResourceOptions) != 0 || n.PasswordOrLockOptions == nil || len(n.PasswordOrLockOptions) != 0 {
				t.Fatalf("create defaults: %#v", n)
			}
			checkSpec(t, n.Specs[0], "fake", "%", nil)
		}},
		{name: "create clear credential unicode", sql: "CREATE USER IF NOT EXISTS '假''名'@'localhost' IDENTIFIED BY 'fake''secret'", want: "CREATE USER IF NOT EXISTS `假'名`@`localhost` IDENTIFIED BY 'fake''secret'", check: func(t *testing.T, node ast.StmtNode) {
			n := node.(*ast.CreateUserStmt)
			if !n.IfNotExists || n.IsCreateRole || len(n.Specs) != 1 {
				t.Fatalf("create: %#v", n)
			}
			checkSpec(t, n.Specs[0], "假'名", "localhost", &ast.AuthOption{AuthString: "fake'secret", ByAuthString: true})
		}},
		{name: "plugin by empty", sql: "CREATE USER 'fake' IDENTIFIED WITH fake_plugin BY ''", want: "CREATE USER `fake`@`%` IDENTIFIED WITH `fake_plugin` BY ''", check: func(t *testing.T, node ast.StmtNode) {
			checkSpec(t, node.(*ast.CreateUserStmt).Specs[0], "fake", "%", &ast.AuthOption{AuthPlugin: "fake_plugin", ByAuthString: true})
		}},
		{name: "plugin as empty present", sql: "CREATE USER 'fake' IDENTIFIED WITH fake_plugin AS ''", want: "CREATE USER `fake`@`%` IDENTIFIED WITH `fake_plugin` AS ''", check: func(t *testing.T, node ast.StmtNode) {
			checkSpec(t, node.(*ast.CreateUserStmt).Specs[0], "fake", "%", &ast.AuthOption{AuthPlugin: "fake_plugin", HashStringPresent: true})
		}},
		{name: "plugin as fake hash", sql: "CREATE USER 'fake' IDENTIFIED WITH fake_plugin AS 'fake-hash'", want: "CREATE USER `fake`@`%` IDENTIFIED WITH `fake_plugin` AS 'fake-hash'", check: func(t *testing.T, node ast.StmtNode) {
			checkSpec(t, node.(*ast.CreateUserStmt).Specs[0], "fake", "%", &ast.AuthOption{AuthPlugin: "fake_plugin", HashString: "fake-hash", HashStringPresent: true})
		}},
		{name: "adjacent plugin only", sql: "CREATE USER 'fake' IDENTIFIED WITH fake_plugin", want: "CREATE USER `fake`@`%` IDENTIFIED WITH `fake_plugin`", check: func(t *testing.T, node ast.StmtNode) {
			checkSpec(t, node.(*ast.CreateUserStmt).Specs[0], "fake", "%", &ast.AuthOption{AuthPlugin: "fake_plugin"})
		}},
		{name: "adjacent legacy hash", sql: "CREATE USER 'fake' IDENTIFIED BY PASSWORD 'fake-hash'", want: "CREATE USER `fake`@`%` IDENTIFIED BY PASSWORD 'fake-hash'", check: func(t *testing.T, node ast.StmtNode) {
			checkSpec(t, node.(*ast.CreateUserStmt).Specs[0], "fake", "%", &ast.AuthOption{HashString: "fake-hash"})
		}},
		{name: "require ordered duplicate", sql: "CREATE USER 'fake' REQUIRE ISSUER 'fake-ca' AND SUBJECT 'fake-subject' AND CIPHER 'fake-cipher' AND ISSUER ''", want: "CREATE USER `fake`@`%` REQUIRE ISSUER 'fake-ca' AND SUBJECT 'fake-subject' AND CIPHER 'fake-cipher' AND ISSUER ''", check: func(t *testing.T, node ast.StmtNode) {
			n := node.(*ast.CreateUserStmt)
			want := []*ast.TslOption{{Type: ast.Issuer, Value: "fake-ca"}, {Type: ast.Subject, Value: "fake-subject"}, {Type: ast.Cipher, Value: "fake-cipher"}, {Type: ast.Issuer}}
			if !reflect.DeepEqual(n.TslOptions, want) || n.TslOptions[0] == n.TslOptions[3] {
				t.Fatalf("TLS options: %#v", n.TslOptions)
			}
		}},
		{name: "resource int64 and duplicate", sql: "CREATE USER 'fake' WITH MAX_QUERIES_PER_HOUR 0 MAX_UPDATES_PER_HOUR 2 MAX_CONNECTIONS_PER_HOUR 3 MAX_USER_CONNECTIONS 9223372036854775807 MAX_QUERIES_PER_HOUR 4", want: "CREATE USER `fake`@`%` WITH MAX_QUERIES_PER_HOUR 0 MAX_UPDATES_PER_HOUR 2 MAX_CONNECTIONS_PER_HOUR 3 MAX_USER_CONNECTIONS 9223372036854775807 MAX_QUERIES_PER_HOUR 4", check: func(t *testing.T, node ast.StmtNode) {
			n := node.(*ast.CreateUserStmt)
			want := []*ast.ResourceOption{{Type: ast.MaxQueriesPerHour}, {Type: ast.MaxUpdatesPerHour, Count: 2}, {Type: ast.MaxConnectionsPerHour, Count: 3}, {Type: ast.MaxUserConnections, Count: 9223372036854775807}, {Type: ast.MaxQueriesPerHour, Count: 4}}
			if !reflect.DeepEqual(n.ResourceOptions, want) || n.ResourceOptions[0] == n.ResourceOptions[4] {
				t.Fatalf("resource options: %#v", n.ResourceOptions)
			}
		}},
		{name: "expiration restore quirk", sql: "CREATE USER 'fake' PASSWORD EXPIRE INTERVAL 0 DAY ACCOUNT LOCK ACCOUNT UNLOCK", want: "CREATE USER `fake`@`%` PASSWORD EXPIRE NEVER 0 DAY ACCOUNT LOCK ACCOUNT UNLOCK", check: func(t *testing.T, node ast.StmtNode) {
			n := node.(*ast.CreateUserStmt)
			if !reflect.DeepEqual(n.PasswordOrLockOptions, []*ast.PasswordOrLockOption{{Type: ast.PasswordExpireInterval}, {Type: ast.Lock}, {Type: ast.Unlock}}) {
				t.Fatalf("password options: %#v", n.PasswordOrLockOptions)
			}
		}},
		{name: "alter list", sql: "ALTER USER IF EXISTS 'fake' IDENTIFIED BY '', 'fake' IDENTIFIED WITH fake_plugin BY 'fake-secret'", want: "ALTER USER IF EXISTS `fake`@`%` IDENTIFIED BY '', `fake`@`%` IDENTIFIED WITH `fake_plugin` BY 'fake-secret'", check: func(t *testing.T, node ast.StmtNode) {
			n := node.(*ast.AlterUserStmt)
			if !n.IfExists || n.CurrentAuth != nil || len(n.Specs) != 2 || n.Specs[0] == n.Specs[1] || n.Specs[0].User == n.Specs[1].User || n.Specs[0].AuthOpt == n.Specs[1].AuthOpt {
				t.Fatalf("alter ownership: %#v", n)
			}
			checkSpec(t, n.Specs[0], "fake", "%", &ast.AuthOption{ByAuthString: true})
			checkSpec(t, n.Specs[1], "fake", "%", &ast.AuthOption{AuthPlugin: "fake_plugin", AuthString: "fake-secret", ByAuthString: true})
		}},
		{name: "alter current", sql: "ALTER USER USER() IDENTIFIED BY 'fake-secret'", want: "ALTER USER USER() IDENTIFIED BY 'fake-secret'", check: func(t *testing.T, node ast.StmtNode) {
			n := node.(*ast.AlterUserStmt)
			if n.IfExists || n.Specs != nil || !reflect.DeepEqual(n.CurrentAuth, &ast.AuthOption{AuthString: "fake-secret", ByAuthString: true}) {
				t.Fatalf("current auth: %#v", n)
			}
		}},
		{name: "alter current if exists empty", sql: "ALTER USER IF EXISTS USER() IDENTIFIED BY ''", want: "ALTER USER IF EXISTS USER() IDENTIFIED BY ''", check: func(t *testing.T, node ast.StmtNode) {
			n := node.(*ast.AlterUserStmt)
			if !n.IfExists || n.Specs != nil || !reflect.DeepEqual(n.CurrentAuth, &ast.AuthOption{ByAuthString: true}) {
				t.Fatalf("current auth: %#v", n)
			}
		}},
		{name: "drop duplicate identities", sql: "DROP USER IF EXISTS 'fake', 'fake'", want: "DROP USER IF EXISTS `fake`@`%`, `fake`@`%`", check: func(t *testing.T, node ast.StmtNode) {
			n := node.(*ast.DropUserStmt)
			if !n.IfExists || n.IsDropRole || len(n.UserList) != 2 || n.UserList[0] == n.UserList[1] || !reflect.DeepEqual(n.UserList[0], n.UserList[1]) {
				t.Fatalf("drop: %#v", n)
			}
		}},
		{name: "drop current", sql: "DROP USER CURRENT_USER()", want: "DROP USER CURRENT_USER", check: func(t *testing.T, node ast.StmtNode) {
			n := node.(*ast.DropUserStmt)
			if n.IfExists || n.IsDropRole || len(n.UserList) != 1 || !n.UserList[0].CurrentUser || n.UserList[0].Username != "" || n.UserList[0].Hostname != "" {
				t.Fatalf("drop: %#v", n)
			}
		}},
		{name: "password implicit", sql: "SET PASSWORD = 'fake-secret'", want: "SET PASSWORD='fake-secret'", check: func(t *testing.T, node ast.StmtNode) {
			n := node.(*ast.SetPwdStmt)
			if n.User != nil || n.Password != "fake-secret" {
				t.Fatalf("password: %#v", n)
			}
		}},
		{name: "password explicit function", sql: "SET PASSWORD FOR 'fake'@'localhost' = PASSWORD('fake-secret')", want: "SET PASSWORD FOR `fake`@`localhost`='fake-secret'", check: func(t *testing.T, node ast.StmtNode) {
			n := node.(*ast.SetPwdStmt)
			if n.User == nil || n.User.Username != "fake" || n.User.Hostname != "localhost" || n.User.CurrentUser || n.Password != "fake-secret" {
				t.Fatalf("password: %#v", n)
			}
		}},
		{name: "rename unicode duplicate", sql: "RENAME USER '假'@'localhost' TO '新', '假'@'localhost' TO '新'", want: "RENAME USER '假'@'localhost' TO '新'@'%', '假'@'localhost' TO '新'@'%'", check: func(t *testing.T, node ast.StmtNode) {
			n := node.(*ast.RenameUserStmt)
			if len(n.Pairs) != 2 || n.Pairs[0] == n.Pairs[1] || n.Pairs[0].From == n.Pairs[1].From || n.Pairs[0].To == n.Pairs[1].To {
				t.Fatalf("rename ownership: %#v", n)
			}
			for _, pair := range n.Pairs {
				if pair.From.Username != "假" || pair.From.Hostname != "localhost" || pair.To.Username != "新" || pair.To.Hostname != "%" {
					t.Fatalf("rename pair: %#v", pair)
				}
				if raw, err := pair.Span().Slice("RENAME USER '假'@'localhost' TO '新', '假'@'localhost' TO '新'"); err != nil || raw != "'假'@'localhost' TO '新'" {
					t.Fatalf("pair span: %q %v", raw, err)
				}
			}
		}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			node := mustParseOne(t, tc.sql)
			tc.check(t, node)
			if got := restoreStmt(t, node); got != tc.want {
				t.Fatalf("Restore=%q want=%q", got, tc.want)
			}
			if raw, err := node.Span().Slice(tc.sql); err != nil || raw != tc.sql || node.Text() != tc.sql {
				t.Fatalf("source=%q text=%q err=%v", raw, node.Text(), err)
			}
			want := []ast.Node{node}
			if n, ok := node.(*ast.RenameUserStmt); ok {
				for _, pair := range n.Pairs {
					want = append(want, pair)
				}
			}
			var enter, leave []ast.Node
			out, ok := node.Accept(syntaxVisitor{enter: func(n ast.Node) (ast.Node, bool) { enter = append(enter, n); return n, false }, leave: func(n ast.Node) (ast.Node, bool) { leave = append(leave, n); return n, true }})
			if !ok || out != node || len(enter) != len(want) || len(leave) != len(want) {
				t.Fatalf("visitor lengths: %d %d", len(enter), len(leave))
			}
			for i, n := range want {
				if enter[i] != n {
					t.Fatalf("Enter pointer at %d", i)
				}
			}
			if leave[len(leave)-1] != node {
				t.Fatal("root Leave pointer")
			}
			for i := 1; i < len(want); i++ {
				if leave[i-1] != want[i] {
					t.Fatalf("Leave pointer at %d", i)
				}
			}
			count := 0
			if _, ok := node.Accept(syntaxVisitor{enter: func(n ast.Node) (ast.Node, bool) { count++; return n, true }}); !ok || count != 1 {
				t.Fatal("skip children changed")
			}
			if _, ok := node.Accept(syntaxVisitor{leave: func(n ast.Node) (ast.Node, bool) { return n, false }}); ok {
				t.Fatal("Leave rejection lost")
			}
			wrong := &ast.DefaultExpr{}
			if out, ok := node.Accept(syntaxVisitor{enter: func(ast.Node) (ast.Node, bool) { return wrong, false }}); ok || out != wrong {
				t.Fatal("cross concrete Enter accepted")
			}
		})
	}
	t.Run("rename child writeback and rejection", func(t *testing.T) {
		n := mustParseOne(t, "RENAME USER 'fake' TO 'other'").(*ast.RenameUserStmt)
		original := n.Pairs[0]
		replacement := *original
		out, ok := n.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
			if node == original {
				return &replacement, true
			}
			return node, true
		}})
		if !ok || out != n || n.Pairs[0] != &replacement || n.Pairs[0].From != original.From || n.Pairs[0].To != original.To {
			t.Fatal("pair pointer writeback lost")
		}
		assertVisitorControls(t, n, func(node ast.Node) bool { return node == &replacement })
		wrong := &ast.DefaultExpr{}
		if _, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			if node == &replacement {
				return wrong, false
			}
			return node, false
		}}); ok {
			t.Fatal("pair Enter rejection lost")
		}
	})
	for _, tc := range []struct {
		name, want string
		restore    func(*dformat.RestoreCtx) error
	}{
		{name: "unsupported TLS Restore", want: "Unsupported TslOption.Type -1", restore: (&ast.TslOption{Type: -1}).Restore},
		{name: "unsupported resource Restore", want: "Unsupported ResourceOption.Type -1", restore: (&ast.ResourceOption{Type: -1}).Restore},
		{name: "unsupported password option Restore", want: "Unsupported PasswordOrLockOption.Type -1", restore: (&ast.PasswordOrLockOption{Type: -1}).Restore},
	} {
		t.Run(tc.name, func(t *testing.T) {
			var out strings.Builder
			err := tc.restore(dformat.NewRestoreCtx(dformat.DefaultRestoreFlags, &out))
			if err == nil || err.Error() != tc.want || out.Len() != 0 {
				t.Fatalf("unsupported Restore=%q err=%v", out.String(), err)
			}
		})
	}
	t.Run("retained parser and public EOF chain", func(t *testing.T) {
		p := parserpkg.New()
		node, err := p.ParseOneStmt("CREATE USER 'fake' IDENTIFIED WITH fake_plugin AS ''")
		if err != nil {
			t.Fatal(err)
		}
		n := node.(*ast.CreateUserStmt)
		spec, user, option, slot := n.Specs[0], n.Specs[0].User, n.Specs[0].AuthOpt, &n.Specs[0]
		before := restoreStmt(t, node)
		_, err = p.ParseOneStmt("CREATE USER 'fake' IDENTIFIED BY \n  ")
		if err == nil || err.Error() != "line 2 column 3 near \"\" " || reflect.TypeOf(err).String() != "*errors.withStack" {
			t.Fatalf("EOF diagnostic: %T %v", err, err)
		}
		root := err
		for {
			wrapped, ok := root.(interface {
				Cause() error
				Unwrap() error
			})
			if !ok {
				break
			}
			if wrapped.Cause() != wrapped.Unwrap() || wrapped.Unwrap() == nil || wrapped.Unwrap().Error() != err.Error() {
				t.Fatal("Cause/Unwrap mismatch")
			}
			root = wrapped.Unwrap()
		}
		if reflect.TypeOf(root).String() != "*errors.errorString" {
			t.Fatalf("EOF root=%T", root)
		}
		again, err := p.ParseOneStmt("SELECT ?")
		if err != nil {
			t.Fatal(err)
		}
		if again.(*ast.SelectStmt).Fields.Items[0].Expr.(*ast.ParamMarkerExpr).Index != 0 || n.Specs[0] != spec || spec.User != user || spec.AuthOpt != option || &n.Specs[0] != slot || restoreStmt(t, node) != before {
			t.Fatal("parser reuse changed retained ownership, credentials or parameter state")
		}
	})
}
func TestVariableAssignmentConstructionAlignment(t *testing.T) {
	for _, tc := range []struct {
		name, sql, want, targetRaw, part, partRaw string
		kind                                      ast.VariableTargetKind
		prefix                                    ast.VariablePrefix
		scope                                     ast.VariableScope
		explicit                                  bool
		quote                                     lex.QuoteStyle
	}{
		{name: "global keyword", sql: "SET GLOBAL `变量` = DEFAULT", want: "SET @@GLOBAL.`变量`=DEFAULT", targetRaw: "GLOBAL `变量`", part: "变量", partRaw: "`变量`", kind: ast.VariableTargetSystem, scope: ast.VariableScopeGlobal, explicit: true, quote: lex.QuoteBacktick},
		{name: "session keyword", sql: "SET SESSION fake_var := ON", want: "SET @@SESSION.`fake_var`='ON'", targetRaw: "SESSION fake_var", part: "fake_var", partRaw: "fake_var", kind: ast.VariableTargetSystem, scope: ast.VariableScopeSession, explicit: true},
		{name: "local keyword maps session", sql: "SET LOCAL fake_var = 1", want: "SET @@SESSION.`fake_var`=1", targetRaw: "LOCAL fake_var", part: "fake_var", partRaw: "fake_var", kind: ast.VariableTargetSystem, scope: ast.VariableScopeSession, explicit: true},
		{name: "double at default session", sql: "SET @@FAKE_VAR = 1", want: "SET @@SESSION.`fake_var`=1", targetRaw: "@@FAKE_VAR", part: "fake_var", partRaw: "FAKE_VAR", kind: ast.VariableTargetSystem, prefix: ast.VariablePrefixDoubleAt, scope: ast.VariableScopeSession, explicit: true},
		{name: "double at explicit global", sql: "SET @@GLOBAL.FAKE_VAR := 1", want: "SET @@GLOBAL.`fake_var`=1", targetRaw: "@@GLOBAL.FAKE_VAR", part: "fake_var", partRaw: "FAKE_VAR", kind: ast.VariableTargetSystem, prefix: ast.VariablePrefixDoubleAt, scope: ast.VariableScopeGlobal, explicit: true},
		{name: "double at explicit session", sql: "SET @@SESSION.fake_var = DEFAULT", want: "SET @@SESSION.`fake_var`=DEFAULT", targetRaw: "@@SESSION.fake_var", part: "fake_var", partRaw: "fake_var", kind: ast.VariableTargetSystem, prefix: ast.VariablePrefixDoubleAt, scope: ast.VariableScopeSession, explicit: true},
		{name: "double at explicit local", sql: "SET @@LOCAL.fake_var = 1", want: "SET @@SESSION.`fake_var`=1", targetRaw: "@@LOCAL.fake_var", part: "fake_var", partRaw: "fake_var", kind: ast.VariableTargetSystem, prefix: ast.VariablePrefixDoubleAt, scope: ast.VariableScopeLocal, explicit: true},
		{name: "double at explicit persist", sql: "SET @@PERSIST.fake_var = 1", want: "SET @@PERSIST.`fake_var`=1", targetRaw: "@@PERSIST.fake_var", part: "fake_var", partRaw: "fake_var", kind: ast.VariableTargetSystem, prefix: ast.VariablePrefixDoubleAt, scope: ast.VariableScopePersist, explicit: true},
		{name: "double at explicit persist only", sql: "SET @@PERSIST_ONLY.fake_var = 1", want: "SET @@PERSIST_ONLY.`fake_var`=1", targetRaw: "@@PERSIST_ONLY.fake_var", part: "fake_var", partRaw: "fake_var", kind: ast.VariableTargetSystem, prefix: ast.VariablePrefixDoubleAt, scope: ast.VariableScopePersistOnly, explicit: true},
		{name: "user equal unicode", sql: "SET @`用``户` = 1", want: "SET @`用``户`=1", targetRaw: "@`用``户`", part: "用`户", partRaw: "`用``户`", kind: ast.VariableTargetUser, prefix: ast.VariablePrefixAt, quote: lex.QuoteBacktick},
		{name: "user assignment", sql: "SET @fake := 1", want: "SET @`fake`=1", targetRaw: "@fake", part: "fake", partRaw: "fake", kind: ast.VariableTargetUser, prefix: ast.VariablePrefixAt},
	} {
		t.Run(tc.name, func(t *testing.T) {
			n := mustParseOne(t, tc.sql).(*ast.SetStmt)
			if len(n.Variables) != 1 {
				t.Fatalf("variables: %#v", n.Variables)
			}
			a := n.Variables[0]
			v := a.Target
			if a.Kind != ast.VariableAssignmentVariable || a.ExtendValue != nil || a.Value == nil || v == nil || v.Kind != tc.kind || v.Prefix != tc.prefix || v.Scope != tc.scope || v.ScopeExplicit != tc.explicit || len(v.Name.Parts) != 1 {
				t.Fatalf("assignment: %#v target: %#v", a, v)
			}
			assertSourceIdent(t, tc.sql, v.Name.Parts[0], tc.part, tc.partRaw, tc.quote, false)
			if v.Name.Span != v.Name.Parts[0].Span {
				t.Fatal("name aggregate span changed")
			}
			if raw, err := v.Span().Slice(tc.sql); err != nil || raw != tc.targetRaw {
				t.Fatalf("target source=%q err=%v", raw, err)
			}
			if raw, err := a.Span().Slice(tc.sql); err != nil || raw != strings.TrimPrefix(tc.sql, "SET ") {
				t.Fatalf("assignment source=%q err=%v", raw, err)
			}
			if n.Text() != tc.sql || a.Text() != "" || v.Text() != "" || restoreStmt(t, n) != tc.want {
				t.Fatalf("text/Restore=%q", restoreStmt(t, n))
			}
		})
	}
	t.Run("row field whitespace source quirk", func(t *testing.T) {
		const sql = "SET `行` . `列` := 1"
		n := mustParseOne(t, sql).(*ast.SetStmt)
		a := n.Variables[0]
		v := a.Target
		if v.Kind != ast.VariableTargetRowField || v.Prefix != ast.VariablePrefixNone || v.Scope != ast.VariableScopeImplicit || v.ScopeExplicit || len(v.Name.Parts) != 2 || a.Kind != ast.VariableAssignmentVariable || a.ExtendValue != nil {
			t.Fatalf("row field: %#v", v)
		}
		assertSourceIdent(t, sql, v.Name.Parts[0], "行", "`行` .", lex.QuoteBacktick, false)
		assertSourceIdent(t, sql, v.Name.Parts[1], "列", "`列`", lex.QuoteBacktick, false)
		if raw, err := v.Span().Slice(sql); err != nil || raw != "`行` . `列`" || v.Name.Span != v.Span() {
			t.Fatalf("target span=%q err=%v", raw, err)
		}
		if restoreStmt(t, n) != "SET `行`.`列`=1" {
			t.Fatalf("Restore=%q", restoreStmt(t, n))
		}
	})
	for _, tc := range []struct {
		name, sql, want, value, raw, extend, extendRaw string
		kind                                           ast.VariableAssignmentKind
		defaultValue                                   bool
		quote                                          lex.QuoteStyle
	}{
		{name: "names unquoted", sql: "SET NAMES utf8", want: "SET NAMES 'utf8'", value: "utf8", raw: "utf8", kind: ast.VariableAssignmentNames},
		{name: "names quoted", sql: "SET NAMES 'UTF8'", want: "SET NAMES 'utf8'", value: "utf8", raw: "'UTF8'", kind: ast.VariableAssignmentNames, quote: lex.QuoteSingle},
		{name: "names default", sql: "SET NAMES DEFAULT", want: "SET NAMES DEFAULT", raw: "DEFAULT", kind: ast.VariableAssignmentNames, defaultValue: true},
		{name: "collate default absent extend", sql: "SET NAMES utf8 COLLATE DEFAULT", want: "SET NAMES 'utf8'", value: "utf8", raw: "utf8", kind: ast.VariableAssignmentNames},
		{name: "collate explicit", sql: "SET NAMES utf8 COLLATE 'utf8_bin'", want: "SET NAMES 'utf8' COLLATE 'utf8_bin'", value: "utf8", raw: "utf8", extend: "utf8_bin", extendRaw: "'utf8_bin'", kind: ast.VariableAssignmentNames},
		{name: "charset canonical", sql: "SET CHARSET 'UTF8'", want: "SET CHARACTER SET 'utf8'", value: "utf8", raw: "'UTF8'", kind: ast.VariableAssignmentCharset, quote: lex.QuoteSingle},
		{name: "character set binary", sql: "SET CHARACTER SET BINARY", want: "SET CHARACTER SET 'binary'", value: "binary", raw: "BINARY", kind: ast.VariableAssignmentCharset},
		{name: "charset retained legacy pair", sql: "SET CHARSET cp1250_latin2", want: "SET CHARACTER SET 'cp1250_latin2'", value: "cp1250_latin2", raw: "cp1250_latin2", kind: ast.VariableAssignmentCharset},
		{name: "charset default", sql: "SET CHARSET DEFAULT", want: "SET CHARACTER SET DEFAULT", raw: "DEFAULT", kind: ast.VariableAssignmentCharset, defaultValue: true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			n := mustParseOne(t, tc.sql).(*ast.SetStmt)
			if len(n.Variables) != 1 {
				t.Fatalf("variables: %#v", n.Variables)
			}
			a := n.Variables[0]
			if a.Kind != tc.kind || a.Target != nil || a.Value == nil {
				t.Fatalf("charset assignment: %#v", a)
			}
			if tc.defaultValue {
				if _, ok := a.Value.(*ast.DefaultExpr); !ok {
					t.Fatalf("default=%T", a.Value)
				}
			} else {
				v := a.Value.(*ast.LiteralExpr)
				if v.Kind != pkast.LiteralString || v.Value != tc.value || v.Raw != tc.raw || v.Quote != tc.quote {
					t.Fatalf("literal=%#v", v)
				}
			}
			if raw, err := a.Value.Span().Slice(tc.sql); err != nil || raw != tc.raw {
				t.Fatalf("value span=%q %v", raw, err)
			}
			if tc.extend == "" {
				if a.ExtendValue != nil {
					t.Fatal("invented collation")
				}
			} else {
				v := a.ExtendValue.(*ast.LiteralExpr)
				if v.Kind != pkast.LiteralString || v.Value != tc.extend || v.Raw != tc.extendRaw || v.Quote != lex.QuoteSingle {
					t.Fatalf("collation=%#v", v)
				}
				if raw, err := v.Span().Slice(tc.sql); err != nil || raw != tc.extendRaw {
					t.Fatalf("collation source=%q %v", raw, err)
				}
			}
			if a.Value.Text() != "" || a.Text() != "" || n.Text() != tc.sql || restoreStmt(t, n) != tc.want {
				t.Fatalf("text/Restore=%q", restoreStmt(t, n))
			}
		})
	}
	for _, tc := range []struct {
		name, prefix string
		scope        ast.VariableScope
	}{
		{name: "persist ownership and nil target", prefix: "PERSIST", scope: ast.VariableScopePersist},
		{name: "persist only ownership and nil target", prefix: "PERSIST_ONLY", scope: ast.VariableScopePersistOnly},
	} {
		t.Run(tc.name, func(t *testing.T) {
			n := mustParseOne(t, "SET "+tc.prefix+" @fake = 1, @fake = 2, NAMES DEFAULT").(*ast.SetStmt)
			if len(n.Variables) != 3 || n.Variables[0] == n.Variables[1] || n.Variables[0].Target == n.Variables[1].Target {
				t.Fatal("distinct assignments aliased")
			}
			for _, a := range n.Variables[:2] {
				if a.Target.Kind != ast.VariableTargetSystem || a.Target.Scope != tc.scope || !a.Target.ScopeExplicit || a.Target.Prefix != ast.VariablePrefixAt || a.Kind != ast.VariableAssignmentVariable || a.ExtendValue != nil {
					t.Fatalf("persist target=%#v", a.Target)
				}
			}
			if n.Variables[2].Target != nil || n.Variables[2].Kind != ast.VariableAssignmentNames {
				t.Fatal("nil target synthesized")
			}
			if restoreStmt(t, n) != "SET @`fake`=1, @`fake`=2, NAMES DEFAULT" {
				t.Fatalf("Restore=%q", restoreStmt(t, n))
			}
			alias := n.Variables
			original := alias[0]
			replacement := *original
			if _, ok := n.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
				if node == original {
					return &replacement, true
				}
				return node, true
			}}); !ok || alias[0] != &replacement || replacement.Target != original.Target || replacement.Value != original.Value {
				t.Fatal("assignment or slice writeback changed")
			}
		})
	}
	t.Run("persist row field retains parts and prefix", func(t *testing.T) {
		const sql = "SET PERSIST_ONLY `行`.`列` = ?"
		n := mustParseOne(t, sql).(*ast.SetStmt)
		a := n.Variables[0]
		v := a.Target
		if a.Kind != ast.VariableAssignmentVariable || a.ExtendValue != nil || v.Kind != ast.VariableTargetSystem || v.Prefix != ast.VariablePrefixNone || v.Scope != ast.VariableScopePersistOnly || !v.ScopeExplicit || len(v.Name.Parts) != 2 {
			t.Fatalf("persist row target=%#v", v)
		}
		assertSourceIdent(t, sql, v.Name.Parts[0], "行", "`行`", lex.QuoteBacktick, false)
		assertSourceIdent(t, sql, v.Name.Parts[1], "列", "`列`", lex.QuoteBacktick, false)
		if raw, err := v.Span().Slice(sql); err != nil || raw != "`行`.`列`" || restoreStmt(t, n) != "SET @@PERSIST_ONLY.`行`.`列`=?" {
			t.Fatalf("persist source=%q Restore=%q err=%v", raw, restoreStmt(t, n), err)
		}
	})
	t.Run("empty set lists stay nonnil", func(t *testing.T) {
		for _, sql := range []string{"SET", "SET PERSIST", "SET PERSIST_ONLY"} {
			n := mustParseOne(t, sql).(*ast.SetStmt)
			if n.Variables == nil || len(n.Variables) != 0 || restoreStmt(t, n) != "SET " {
				t.Fatalf("empty SET: %#v", n)
			}
		}
	})
	t.Run("statement assignment source and unchanged keyword behavior", func(t *testing.T) {
		const sql = "SET STATEMENT `变``量` = DEFAULT, GLOBAL = 1 FOR SELECT ?"
		n := mustParseOne(t, sql).(*ast.SetStatementStmt)
		if len(n.Variables) != 2 {
			t.Fatalf("statement assignments=%#v", n.Variables)
		}
		for i, part := range []string{"变`量", "GLOBAL"} {
			a := n.Variables[i]
			if a.Kind != ast.VariableAssignmentVariable || a.ExtendValue != nil || a.Target.Kind != ast.VariableTargetSystem || a.Target.Prefix != ast.VariablePrefixNone || a.Target.Scope != ast.VariableScopeImplicit || a.Target.ScopeExplicit || len(a.Target.Name.Parts) != 1 || a.Target.Name.Parts[0].Name != part {
				t.Fatalf("statement assignment=%#v", a)
			}
		}
		assertSourceIdent(t, sql, n.Variables[0].Target.Name.Parts[0], "变`量", "`变``量`", lex.QuoteBacktick, false)
		if n.Variables[0].Target.Span() != n.Variables[0].Target.Name.Parts[0].Span {
			t.Fatal("statement target span")
		}
		if restoreStmt(t, n) != "SET STATEMENT `变``量`=DEFAULT, `GLOBAL`=1 FOR SELECT ?" {
			t.Fatalf("Restore=%q", restoreStmt(t, n))
		}
		if _, err := parserpkg.New().ParseOneStmt("SET GLOBAL = DEFAULT"); err == nil {
			t.Fatal("unchanged bare SET guard disappeared")
		}
	})
	t.Run("statement visitor order and broad statement Leave writeback", func(t *testing.T) {
		n := mustParseOne(t, "SET STATEMENT fake_var = 1 FOR SELECT ?").(*ast.SetStatementStmt)
		a, oldStmt := n.Variables[0], n.Stmt
		var entered []ast.Node
		if _, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) { entered = append(entered, node); return node, node == oldStmt }}); !ok || len(entered) != 5 || entered[0] != n || entered[1] != a || entered[2] != a.Target || entered[3] != a.Value || entered[4] != oldStmt {
			t.Fatal("statement visitor order changed")
		}
		assertVisitorControls(t, n, func(node ast.Node) bool { return node == a })
		replacement := &ast.SetStmt{Variables: []*ast.VariableAssignment{}}
		if _, ok := n.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
			if node == oldStmt {
				return replacement, true
			}
			return node, true
		}}); !ok || n.Stmt != replacement {
			t.Fatal("StmtNode Leave writeback rejected")
		}
		wrong := &ast.SelectStmt{}
		if _, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			if node == replacement {
				return wrong, false
			}
			return node, false
		}}); ok {
			t.Fatal("statement Enter concrete guard lost")
		}
	})
	t.Run("visitor pointers order broad expression writeback and rejection", func(t *testing.T) {
		n := mustParseOne(t, "SET @fake = 'fake-value', NAMES utf8 COLLATE utf8_bin").(*ast.SetStmt)
		a, b := n.Variables[0], n.Variables[1]
		wantEnter := []ast.Node{n, a, a.Target, a.Value, b, b.Value, b.ExtendValue}
		wantLeave := []ast.Node{a.Target, a.Value, a, b.Value, b.ExtendValue, b, n}
		var enter, leave []ast.Node
		out, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) { enter = append(enter, node); return node, false }, leave: func(node ast.Node) (ast.Node, bool) { leave = append(leave, node); return node, true }})
		if !ok || out != n || len(enter) != len(wantEnter) || len(leave) != len(wantLeave) {
			t.Fatal("visitor result or lengths")
		}
		for i := range wantEnter {
			if enter[i] != wantEnter[i] || leave[i] != wantLeave[i] {
				t.Fatalf("visitor pointer order %d", i)
			}
		}
		assertVisitorControls(t, n, func(node ast.Node) bool { return node == a.Value })
		oldTarget, oldValue, oldExtend := a.Target, a.Value, b.ExtendValue
		newTarget := *oldTarget
		newValue := &ast.DefaultExpr{}
		newExtend := replaceLiteral(oldExtend.(*ast.LiteralExpr), "fake-collation")
		if _, ok := n.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
			switch node {
			case oldTarget:
				return &newTarget, true
			case oldValue:
				return newValue, true
			case oldExtend:
				return newExtend, true
			}
			return node, true
		}}); !ok || a.Target != &newTarget || a.Value != newValue || b.ExtendValue != newExtend {
			t.Fatal("child writeback lost")
		}
		for _, child := range []ast.Node{n, a, a.Target, b.Value} {
			wrong := &ast.DefaultExpr{}
			if _, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				if node == child {
					return wrong, false
				}
				return node, false
			}}); ok {
				t.Fatalf("cross concrete Enter accepted for %T", child)
			}
		}
	})
	t.Run("retained parser EOF and native charset errors", func(t *testing.T) {
		p := parserpkg.New()
		node, err := p.ParseOneStmt("SET @fake = ?, NAMES utf8")
		if err != nil {
			t.Fatal(err)
		}
		n := node.(*ast.SetStmt)
		a, target, value, slot := n.Variables[0], n.Variables[0].Target, n.Variables[0].Value, &n.Variables[0]
		before := restoreStmt(t, n)
		_, err = p.ParseOneStmt("SET @fake = \n  ")
		if err == nil || err.Error() != "line 2 column 3 near \"\" " || reflect.TypeOf(err).String() != "*errors.withStack" {
			t.Fatalf("EOF=%T %v", err, err)
		}
		root := err
		for {
			wrapped, ok := root.(interface {
				Cause() error
				Unwrap() error
			})
			if !ok {
				break
			}
			if wrapped.Cause() != wrapped.Unwrap() || wrapped.Unwrap() == nil || wrapped.Unwrap().Error() != err.Error() {
				t.Fatal("EOF chain")
			}
			root = wrapped.Unwrap()
		}
		if reflect.TypeOf(root).String() != "*errors.errorString" {
			t.Fatalf("EOF root=%T", root)
		}
		_, err = p.ParseOneStmt("SET NAMES fake_missing_charset")
		if err == nil {
			t.Fatal("unknown charset accepted")
		}
		root = err
		for {
			wrapped, ok := root.(interface {
				Cause() error
				Unwrap() error
			})
			if !ok {
				break
			}
			if wrapped.Cause() != wrapped.Unwrap() || wrapped.Unwrap() == nil {
				t.Fatal("native error chain")
			}
			root = wrapped.Unwrap()
		}
		native, ok := root.(*mysql.Error)
		if !ok || native.Code() != mysql.ErrCode(mysql.ErrUnknownCharacterSet) || native.Class() != mysql.ClassParser || native.ToSQLError().Code != mysql.ErrUnknownCharacterSet || err.Error() != parserpkg.ErrUnknownCharacterSet.GenWithStackByArgs("fake_missing_charset").Error() {
			t.Fatalf("native charset diagnostic=%T %v", root, err)
		}
		again, err := p.ParseOneStmt("SET @fake = ?")
		if err != nil {
			t.Fatal(err)
		}
		if again.(*ast.SetStmt).Variables[0].Value.(*ast.ParamMarkerExpr).Index != 0 || n.Variables[0] != a || &n.Variables[0] != slot || a.Target != target || a.Value != value || restoreStmt(t, n) != before {
			t.Fatal("retained ownership or parser reset changed")
		}
	})
}
func TestTransactionSettingConstructionAlignment(t *testing.T) {
	for _, tc := range []struct {
		name, sql, want       string
		scope                 ast.VariableScope
		explicit              bool
		names, values, source []string
	}{
		{name: "one shot repeatable read", sql: "SET TRANSACTION ISOLATION LEVEL REPEATABLE READ", want: "SET @@SESSION.`tx_isolation_one_shot`='REPEATABLE-READ'", names: []string{"tx_isolation_one_shot"}, values: []string{ast.RepeatableRead}, source: []string{"REPEATABLE READ"}},
		{name: "one shot read committed", sql: "SET TRANSACTION ISOLATION LEVEL READ COMMITTED", want: "SET @@SESSION.`tx_isolation_one_shot`='READ-COMMITTED'", names: []string{"tx_isolation_one_shot"}, values: []string{ast.ReadCommitted}, source: []string{"READ COMMITTED"}},
		{name: "one shot read uncommitted", sql: "SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED", want: "SET @@SESSION.`tx_isolation_one_shot`='READ-UNCOMMITTED'", names: []string{"tx_isolation_one_shot"}, values: []string{ast.ReadUncommitted}, source: []string{"READ UNCOMMITTED"}},
		{name: "one shot serializable", sql: "SET TRANSACTION ISOLATION LEVEL SERIALIZABLE", want: "SET @@SESSION.`tx_isolation_one_shot`='SERIALIZABLE'", names: []string{"tx_isolation_one_shot"}, values: []string{ast.Serializable}, source: []string{"SERIALIZABLE"}},
		{name: "read write", sql: "SET TRANSACTION READ WRITE", want: "SET @@SESSION.`tx_read_only`='0'", names: []string{"tx_read_only"}, values: []string{"0"}, source: []string{"READ WRITE"}},
		{name: "read only", sql: "SET TRANSACTION READ ONLY", want: "SET @@SESSION.`tx_read_only`='1'", names: []string{"tx_read_only"}, values: []string{"1"}, source: []string{"READ ONLY"}},
		{name: "global ordered characteristics", sql: "SET GLOBAL TRANSACTION ISOLATION LEVEL READ COMMITTED, READ ONLY", want: "SET @@GLOBAL.`tx_isolation`='READ-COMMITTED', @@GLOBAL.`tx_read_only`='1'", scope: ast.VariableScopeGlobal, explicit: true, names: []string{"tx_isolation", "tx_read_only"}, values: []string{ast.ReadCommitted, "1"}, source: []string{"READ COMMITTED", "READ ONLY"}},
		{name: "session reverse order", sql: "SET SESSION TRANSACTION READ WRITE, ISOLATION LEVEL SERIALIZABLE", want: "SET @@SESSION.`tx_read_only`='0', @@SESSION.`tx_isolation`='SERIALIZABLE'", scope: ast.VariableScopeSession, explicit: true, names: []string{"tx_read_only", "tx_isolation"}, values: []string{"0", ast.Serializable}, source: []string{"READ WRITE", "SERIALIZABLE"}},
		{name: "duplicate isolations all one shot", sql: "SET TRANSACTION ISOLATION LEVEL READ COMMITTED, ISOLATION LEVEL SERIALIZABLE, READ ONLY, READ WRITE", want: "SET @@SESSION.`tx_isolation_one_shot`='READ-COMMITTED', @@SESSION.`tx_isolation_one_shot`='SERIALIZABLE', @@SESSION.`tx_read_only`='1', @@SESSION.`tx_read_only`='0'", names: []string{"tx_isolation_one_shot", "tx_isolation_one_shot", "tx_read_only", "tx_read_only"}, values: []string{ast.ReadCommitted, ast.Serializable, "1", "0"}, source: []string{"READ COMMITTED", "SERIALIZABLE", "READ ONLY", "READ WRITE"}},
		{name: "global duplicate retained", sql: "SET GLOBAL TRANSACTION ISOLATION LEVEL READ COMMITTED, ISOLATION LEVEL READ UNCOMMITTED", want: "SET @@GLOBAL.`tx_isolation`='READ-COMMITTED', @@GLOBAL.`tx_isolation`='READ-UNCOMMITTED'", scope: ast.VariableScopeGlobal, explicit: true, names: []string{"tx_isolation", "tx_isolation"}, values: []string{ast.ReadCommitted, ast.ReadUncommitted}, source: []string{"READ COMMITTED", "READ UNCOMMITTED"}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parserpkg.New()
			node, err := p.ParseOneStmt(tc.sql)
			if err != nil {
				t.Fatal(err)
			}
			n := node.(*ast.SetStmt)
			if n.Variables == nil || len(n.Variables) != len(tc.names) {
				t.Fatalf("assignments=%#v", n.Variables)
			}
			for i, a := range n.Variables {
				v := a.Target
				if a.Kind != ast.VariableAssignmentVariable || a.ExtendValue != nil || a.Span() != loc.InvalidSpan() || a.Text() != "" || v == nil || v.Kind != ast.VariableTargetSystem || v.Prefix != ast.VariablePrefixNone || v.Scope != tc.scope || v.ScopeExplicit != tc.explicit || v.Span() != loc.InvalidSpan() || v.Text() != "" || v.Name.Span != loc.InvalidSpan() || len(v.Name.Parts) != 1 {
					t.Fatalf("assignment=%#v target=%#v", a, v)
				}
				if v.Name.Parts[0] != (lex.Ident{Name: tc.names[i], Span: loc.InvalidSpan()}) {
					t.Fatalf("synthetic name=%#v", v.Name.Parts[0])
				}
				expr := a.Value.(*ast.LiteralExpr)
				if expr.Kind != pkast.LiteralString || expr.Value != tc.values[i] || expr.Raw != tc.source[i] || expr.Quote != lex.QuoteUnquoted || expr.Text() != "" {
					t.Fatalf("transaction literal=%#v", expr)
				}
				start := strings.Index(tc.sql, tc.source[i])
				wantSpan := loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(tc.source[i]))}
				if expr.Span() != wantSpan {
					t.Fatalf("literal span=%v want=%v", expr.Span(), wantSpan)
				}
				for _, previous := range n.Variables[:i] {
					if previous == a || previous.Target == v || previous.Value == a.Value || &previous.Target.Name.Parts[0] == &v.Name.Parts[0] {
						t.Fatal("duplicate characteristics share mutable storage")
					}
				}
			}
			if raw, err := n.Span().Slice(tc.sql); err != nil || raw != tc.sql || n.Text() != tc.sql || restoreStmt(t, n) != tc.want {
				t.Fatalf("source=%q Restore=%q err=%v", raw, restoreStmt(t, n), err)
			}
			first, target, value, slot := n.Variables[0], n.Variables[0].Target, n.Variables[0].Value, &n.Variables[0]
			if _, err := p.ParseOneStmt("SET TRANSACTION ISOLATION LEVEL \n  "); err == nil {
				t.Fatal("incomplete transaction accepted")
			}
			again, err := p.ParseOneStmt("SELECT ?")
			if err != nil {
				t.Fatal(err)
			}
			if again.(*ast.SelectStmt).Fields.Items[0].Expr.(*ast.ParamMarkerExpr).Index != 0 || n.Variables[0] != first || first.Target != target || first.Value != value || &n.Variables[0] != slot || restoreStmt(t, n) != tc.want {
				t.Fatal("retained source, ownership or parser reset changed")
			}
		})
	}
	t.Run("pointer visitor order and writeback", func(t *testing.T) {
		n := mustParseOne(t, "SET TRANSACTION ISOLATION LEVEL SERIALIZABLE, READ ONLY").(*ast.SetStmt)
		a, b := n.Variables[0], n.Variables[1]
		wantEnter := []ast.Node{n, a, a.Target, a.Value, b, b.Target, b.Value}
		wantLeave := []ast.Node{a.Target, a.Value, a, b.Target, b.Value, b, n}
		var enter, leave []ast.Node
		out, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) { enter = append(enter, node); return node, false }, leave: func(node ast.Node) (ast.Node, bool) { leave = append(leave, node); return node, true }})
		if !ok || out != n || len(enter) != len(wantEnter) || len(leave) != len(wantLeave) {
			t.Fatal("visitor lengths or result")
		}
		for i := range wantEnter {
			if enter[i] != wantEnter[i] || leave[i] != wantLeave[i] {
				t.Fatalf("visitor pointer order %d", i)
			}
		}
		assertVisitorControls(t, n, func(node ast.Node) bool { return node == a.Target })
		for _, child := range []ast.Node{n, a, a.Target, a.Value} {
			wrong := &ast.DefaultExpr{}
			if _, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				if node == child {
					return wrong, false
				}
				return node, false
			}}); ok {
				t.Fatalf("cross concrete Enter accepted for %T", child)
			}
		}
		oldTarget, oldValue := a.Target, a.Value
		newTarget := *oldTarget
		newValue := replaceLiteral(oldValue.(*ast.LiteralExpr), "fake-isolation")
		alias := n.Variables
		if _, ok := n.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
			if node == oldTarget {
				return &newTarget, true
			}
			if node == oldValue {
				return newValue, true
			}
			return node, true
		}}); !ok || alias[0] != a || a.Target != &newTarget || a.Value != newValue {
			t.Fatal("child pointer writeback lost")
		}
		replacement := *a
		if _, ok := n.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
			if node == a {
				return &replacement, true
			}
			return node, true
		}}); !ok || alias[0] != &replacement || replacement.Target != &newTarget || replacement.Value != newValue {
			t.Fatal("slice assignment writeback lost")
		}
	})
	t.Run("duplicate pointer slice visitor ownership", func(t *testing.T) {
		n := mustParseOne(t, "SET TRANSACTION READ ONLY, READ WRITE").(*ast.SetStmt)
		shared := n.Variables[0]
		n.Variables[1] = shared
		alias := n.Variables
		replacement := *shared
		visits := 0
		if _, ok := n.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
			if node == shared {
				visits++
				return &replacement, true
			}
			return node, true
		}}); !ok || visits != 2 || alias[0] != &replacement || alias[1] != &replacement || replacement.Target != shared.Target || replacement.Value != shared.Value {
			t.Fatal("duplicate pointer or shared slice ownership changed")
		}
	})
	t.Run("public EOF chains with trailing whitespace", func(t *testing.T) {
		for _, sql := range []string{"SET TRANSACTION ISOLATION LEVEL \n  ", "SET GLOBAL TRANSACTION READ \n  ", "SET SESSION TRANSACTION READ ONLY, \n  "} {
			_, err := parserpkg.New().ParseOneStmt(sql)
			if err == nil || err.Error() != "line 2 column 3 near \"\" " || reflect.TypeOf(err).String() != "*errors.withStack" {
				t.Fatalf("EOF=%T %v", err, err)
			}
			root := err
			for {
				wrapped, ok := root.(interface {
					Cause() error
					Unwrap() error
				})
				if !ok {
					break
				}
				if wrapped.Cause() != wrapped.Unwrap() || wrapped.Unwrap() == nil || wrapped.Unwrap().Error() != err.Error() {
					t.Fatal("Cause/Unwrap mismatch")
				}
				root = wrapped.Unwrap()
			}
			if reflect.TypeOf(root).String() != "*errors.errorString" {
				t.Fatalf("EOF root=%T", root)
			}
		}
	})
}
func TestShowObjectConstructionAlignment(t *testing.T) {
	// Source-derived expectations remain unprobed until the parent characterizes the frozen baseline.
	for _, tc := range []struct {
		name, body, restored, database, tableSpan, filter string
		tp                                                ast.ShowStmtType
		parts                                             []string
		optionalDB, full, global, ifNotExists, user       bool
	}{
		{name: "create view", body: "SHOW CREATE VIEW `库`.`表`", restored: "SHOW CREATE VIEW `库`.`表`", tp: ast.ShowCreateView, parts: []string{"`库`", "`表`"}, tableSpan: "`库`.`表`"},
		{name: "create database", body: "SHOW CREATE DATABASE `库``名`", restored: "SHOW CREATE DATABASE `库``名`", tp: ast.ShowCreateDatabase, database: "`库``名`"},
		{name: "create database if absent", body: "SHOW CREATE DATABASE IF NOT EXISTS `库`", restored: "SHOW CREATE DATABASE IF NOT EXISTS `库`", tp: ast.ShowCreateDatabase, database: "`库`", ifNotExists: true},
		{name: "create table", body: "SHOW CREATE TABLE `表`", restored: "SHOW CREATE TABLE `表`", tp: ast.ShowCreateTable, parts: []string{"`表`"}, tableSpan: "`表`"},
		{name: "create procedure", body: "SHOW CREATE PROCEDURE `库`.`表`", restored: "SHOW CREATE PROCEDURE `库`.`表`", tp: ast.ShowCreateProcedure, parts: []string{"`库`", "`表`"}, tableSpan: "`库`.`表`"},
		{name: "create function", body: "SHOW CREATE FUNCTION `库`.`表`", restored: "SHOW CREATE FUNCTION `库`.`表`", tp: ast.ShowCreateFunction, parts: []string{"`库`", "`表`"}, tableSpan: "`库`.`表`"},
		{name: "create trigger", body: "SHOW CREATE TRIGGER `库`.`表`", restored: "SHOW CREATE TRIGGER `库`.`表`", tp: ast.ShowCreateTrigger, parts: []string{"`库`", "`表`"}, tableSpan: "`库`.`表`"},
		{name: "create event", body: "SHOW CREATE EVENT `库`.`表`", restored: "SHOW CREATE EVENT `库`.`表`", tp: ast.ShowCreateEvent, parts: []string{"`库`", "`表`"}, tableSpan: "`库`.`表`"},
		{name: "create user", body: "SHOW CREATE USER '用'@'主'", restored: "SHOW CREATE USER `用`@`主`", tp: ast.ShowCreateUser, user: true},
		{name: "tables omitted database", body: "SHOW TABLES", restored: "SHOW TABLES", tp: ast.ShowTables, optionalDB: true},
		{name: "full tables database like", body: "SHOW FULL TABLES FROM `库` LIKE 'é%'", restored: "SHOW FULL TABLES IN `库` LIKE 'é%'", tp: ast.ShowTables, optionalDB: true, database: "`库`", full: true, filter: "like"},
		{name: "open tables omitted database", body: "SHOW OPEN TABLES", restored: "SHOW OPEN TABLES", tp: ast.ShowOpenTables, optionalDB: true},
		{name: "open tables database", body: "SHOW OPEN TABLES IN `库`", restored: "SHOW OPEN TABLES IN `库`", tp: ast.ShowOpenTables, optionalDB: true, database: "`库`"},
		{name: "table status", body: "SHOW TABLE STATUS FROM `库`", restored: "SHOW TABLE STATUS IN `库`", tp: ast.ShowTableStatus, optionalDB: true, database: "`库`"},
		{name: "index qualified table", body: "SHOW INDEX FROM `库`.`表`", restored: "SHOW INDEX IN `库`.`表`", tp: ast.ShowIndex, parts: []string{"`库`", "`表`"}, tableSpan: "`库`.`表`"},
		{name: "indexes reversed source", body: "SHOW INDEXES FROM `表` IN `库`", restored: "SHOW INDEX IN `库`.`表`", tp: ast.ShowIndex, parts: []string{"`库`", "`表`"}, tableSpan: "`表` IN `库`"},
		{name: "keys reversed source", body: "SHOW KEYS IN `表` FROM `库`", restored: "SHOW INDEX IN `库`.`表`", tp: ast.ShowIndex, parts: []string{"`库`", "`表`"}, tableSpan: "`表` FROM `库`"},
		{name: "columns omitted database", body: "SHOW COLUMNS FROM `表`", restored: "SHOW COLUMNS IN `表`", tp: ast.ShowColumns, optionalDB: true, parts: []string{"`表`"}, tableSpan: "`表`"},
		{name: "full columns database", body: "SHOW FULL COLUMNS IN `表` FROM `库`", restored: "SHOW FULL COLUMNS IN `表` IN `库`", tp: ast.ShowColumns, optionalDB: true, full: true, database: "`库`", parts: []string{"`表`"}, tableSpan: "`表`"},
		{name: "fields synonym", body: "SHOW FIELDS FROM `表` IN `库`", restored: "SHOW COLUMNS IN `表` IN `库`", tp: ast.ShowColumns, optionalDB: true, database: "`库`", parts: []string{"`表`"}, tableSpan: "`表`"},
		{name: "variables default", body: "SHOW VARIABLES", restored: "SHOW SESSION VARIABLES", tp: ast.ShowVariables},
		{name: "variables global", body: "SHOW GLOBAL VARIABLES", restored: "SHOW GLOBAL VARIABLES", tp: ast.ShowVariables, global: true},
		{name: "variables local", body: "SHOW LOCAL VARIABLES", restored: "SHOW SESSION VARIABLES", tp: ast.ShowVariables},
		{name: "status session", body: "SHOW SESSION STATUS", restored: "SHOW SESSION STATUS", tp: ast.ShowStatus},
		{name: "status global where", body: "SHOW GLOBAL STATUS WHERE 1", restored: "SHOW GLOBAL STATUS WHERE 1", tp: ast.ShowStatus, global: true, filter: "where"},
		{name: "triggers omitted database", body: "SHOW TRIGGERS", restored: "SHOW TRIGGERS", tp: ast.ShowTriggers, optionalDB: true},
		{name: "triggers database", body: "SHOW TRIGGERS FROM `库`", restored: "SHOW TRIGGERS IN `库`", tp: ast.ShowTriggers, optionalDB: true, database: "`库`"},
		{name: "events omitted database", body: "SHOW EVENTS", restored: "SHOW EVENTS", tp: ast.ShowEvents, optionalDB: true},
		{name: "events database", body: "SHOW EVENTS IN `库`", restored: "SHOW EVENTS IN `库`", tp: ast.ShowEvents, optionalDB: true, database: "`库`"},
		{name: "where like keeps lhs", body: "SHOW TABLES WHERE 'é' LIKE 'é%'", restored: "SHOW TABLES WHERE 'é' LIKE 'é%'", tp: ast.ShowTables, optionalDB: true, filter: "where like"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			const prefix = "/*é*/ "
			sql := prefix + tc.body
			p := parserpkg.New()
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			n, ok := stmt.(*ast.ShowStmt)
			if !ok {
				t.Fatalf("root = %T", stmt)
			}
			if n.Tp != tc.tp || n.Flag != 0 || n.Full != tc.full || n.GlobalScope != tc.global || n.IfNotExists != tc.ifNotExists || n.Column != nil || n.Roles != nil || n.Limit != nil || n.ShowProfileTypes != nil || n.ShowProfileArgs != nil || n.ShowProfileLimit != nil {
				t.Fatalf("SHOW defaults = %#v", n)
			}
			if n.Span() != (loc.Span{Start: loc.ByteOffset(len(prefix)), End: loc.ByteOffset(len(sql))}) || n.Text() != sql {
				t.Fatalf("root source = %v/%q", n.Span(), n.Text())
			}
			switch {
			case tc.database != "":
				assertSourceIdent(t, sql, n.Database, strings.ReplaceAll(strings.Trim(tc.database, "`"), "``", "`"), tc.database, lex.QuoteBacktick, false)
			case tc.optionalDB:
				if n.Database != (lex.Ident{Span: loc.InvalidSpan()}) {
					t.Fatalf("omitted database = %#v", n.Database)
				}
			default:
				if n.Database != (lex.Ident{}) {
					t.Fatalf("native untouched database = %#v", n.Database)
				}
			}
			if (n.Table != nil) != (tc.parts != nil) || (n.User != nil) != tc.user {
				t.Fatalf("SHOW children = %#v", n)
			}
			if n.Table != nil {
				if len(n.Table.Name.Parts) != len(tc.parts) || n.Table.PartitionNames != nil || n.Table.Text() != "" {
					t.Fatalf("table = %#v", n.Table)
				}
				for i, raw := range tc.parts {
					assertSourceIdent(t, sql, n.Table.Name.Parts[i], strings.Trim(raw, "`"), raw, lex.QuoteBacktick, false)
				}
				start := strings.Index(sql, tc.tableSpan)
				want := loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(tc.tableSpan))}
				if n.Table.Span() != want || n.Table.Name.Span != want || n.Table.TableRefCore() != &n.Table.BaseTableRef {
					t.Fatalf("table/name source = %v/%v, want %v", n.Table.Span(), n.Table.Name.Span, want)
				}
			}
			if tc.user && (n.User.Username != "用" || n.User.Hostname != "主" || n.User.CurrentUser || n.User.AuthUsername != "" || n.User.AuthHostname != "") {
				t.Fatalf("user = %#v", n.User)
			}
			switch tc.filter {
			case "like":
				if n.Where != nil || n.Pattern == nil || n.Pattern.Expr != nil || n.Pattern.Escape != '\\' || n.Pattern.Not || n.Pattern.EscapeExpr != nil {
					t.Fatalf("LIKE = %#v", n.Pattern)
				}
				literal, ok := n.Pattern.Pattern.(*ast.LiteralExpr)
				if !ok || literal.Kind != pkast.LiteralString || literal.Value != "é%" {
					t.Fatalf("pattern = %#v", n.Pattern.Pattern)
				}
				if raw, err := n.Pattern.Span().Slice(sql); err != nil || raw != "LIKE 'é%'" {
					t.Fatalf("LIKE source = %q/%v", raw, err)
				}
			case "where like":
				pattern, ok := n.Where.(*ast.PatternLikeExpr)
				if !ok || pattern.Expr == nil || pattern.Pattern == nil || n.Pattern != nil {
					t.Fatalf("WHERE LIKE = %#v", n)
				}
			case "where":
				literal, ok := n.Where.(*ast.LiteralExpr)
				if !ok || literal.Value != "1" || n.Pattern != nil {
					t.Fatalf("WHERE = %#v", n)
				}
			default:
				if n.Pattern != nil || n.Where != nil {
					t.Fatalf("unexpected filter = %#v", n)
				}
			}
			if got := restoreStmt(t, n); got != tc.restored {
				t.Fatalf("Restore = %q, want %q", got, tc.restored)
			}
			table, pattern, where, user := n.Table, n.Pattern, n.Where, n.User
			if _, err := p.ParseOneStmt("SHOW CREATE TABLE"); err == nil {
				t.Fatal("accepted missing table")
			}
			later, err := p.ParseOneStmt("SHOW FULL TABLES IN later")
			if err != nil {
				t.Fatal(err)
			}
			if later == n || n.Table != table || n.Pattern != pattern || n.Where != where || n.User != user || n.Text() != sql || restoreStmt(t, n) != tc.restored {
				t.Fatal("retained SHOW changed after parser reuse")
			}
		})
	}
	for _, name := range []string{"visitor order", "visitor writeback", "visitor skip", "visitor rejection", "visitor wrong root", "visitor wrong table", "visitor wrong pattern", "visitor wrong where"} {
		t.Run(name, func(t *testing.T) {
			table := &ast.TableName{}
			pattern := &ast.PatternLikeExpr{}
			where := &ast.LiteralExpr{}
			limit, profile := &ast.Limit{}, &ast.Limit{}
			n := &ast.ShowStmt{Table: table, Pattern: pattern, Where: where, Limit: limit, ShowProfileLimit: profile}
			children := []ast.Node{table, pattern, where, limit, profile}
			switch name {
			case "visitor order":
				var seen []ast.Node
				out, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) { seen = append(seen, node); return node, node != n }})
				if !ok || out != n || !reflect.DeepEqual(seen, append([]ast.Node{n}, children...)) {
					t.Fatalf("Visitor order = %v/%v", seen, ok)
				}
			case "visitor writeback":
				replacements := []ast.Node{&ast.TableName{}, &ast.PatternLikeExpr{}, &ast.DefaultExpr{}, &ast.Limit{}, &ast.Limit{}}
				if _, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) { return node, node != n }, leave: func(node ast.Node) (ast.Node, bool) {
					for i, child := range children {
						if node == child {
							return replacements[i], true
						}
					}
					return node, true
				}}); !ok || n.Table != replacements[0] || n.Pattern != replacements[1] || n.Where != replacements[2] || n.Limit != replacements[3] || n.ShowProfileLimit != replacements[4] {
					t.Fatal("Visitor child writeback lost")
				}
			case "visitor skip":
				entered, left := 0, 0
				out, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) { entered++; return node, true }, leave: func(node ast.Node) (ast.Node, bool) { left++; return node, true }})
				if !ok || out != n || entered != 1 || left != 1 {
					t.Fatalf("skip = %v/%d/%d", ok, entered, left)
				}
			case "visitor rejection":
				if _, ok := n.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) { return node, node != table }}); ok {
					t.Fatal("accepted rejected child")
				}
			default:
				var target ast.Node
				switch name {
				case "visitor wrong root":
					target = n
				case "visitor wrong table":
					target = table
				case "visitor wrong pattern":
					target = pattern
				case "visitor wrong where":
					target = where
				}
				if _, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) {
					if node == target {
						return &ast.ShutdownStmt{}, false
					}
					return node, false
				}}); ok {
					t.Fatal("accepted wrong concrete Enter replacement")
				}
			}
		})
	}
	t.Run("unsupported Restore", func(t *testing.T) {
		var out strings.Builder
		err := (&ast.ShowStmt{}).Restore(dformat.NewRestoreCtx(dformat.DefaultRestoreFlags, &out))
		if err == nil || err.Error() != "Unknown ShowStmt type" || out.String() != "SHOW " {
			t.Fatalf("unsupported Restore = %q/%v", out.String(), err)
		}
	})
	for _, tc := range []struct{ name, sql, diagnostic string }{
		{name: "missing create target", sql: "SHOW CREATE TABLE", diagnostic: "line 1 column 17 near \"\" "},
		{name: "missing index target", sql: "SHOW INDEX FROM", diagnostic: "line 1 column 15 near \"\" "},
		{name: "missing where expression", sql: "SHOW TABLES WHERE", diagnostic: "line 1 column 17 near \"\" "},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parserpkg.New()
			_, err := p.ParseOneStmt(tc.sql)
			if err == nil || err.Error() != tc.diagnostic || reflect.TypeOf(err).String() != "*errors.withStack" {
				t.Fatalf("diagnostic = %T/%v", err, err)
			}
			chain, ok := err.(interface {
				Cause() error
				Unwrap() error
			})
			if !ok || chain.Cause() != chain.Unwrap() || reflect.TypeOf(chain.Cause()).String() != "*errors.errorString" || chain.Cause().Error() != tc.diagnostic {
				t.Fatalf("error carrier = %#v", err)
			}
			if _, err := p.ParseOneStmt("SHOW TABLES"); err != nil {
				t.Fatal(err)
			}
		})
	}
}
func TestShowSessionConstructionAlignment(t *testing.T) {
	// These native AST, Restore and diagnostic expectations have not been probed.
	for _, tc := range []struct {
		name, body, restored, user               string
		tp                                       ast.ShowStmtType
		roles                                    []string
		types                                    []int
		full, currentUser, hasArgs, profileLimit bool
		args                                     int64
		count, offset                            string
	}{
		{name: "grants implicit user", body: "SHOW GRANTS", restored: "SHOW GRANTS", tp: ast.ShowGrants},
		{name: "grants named user no roles", body: "SHOW GRANTS FOR '用'@'主'", restored: "SHOW GRANTS FOR `用`@`主`", tp: ast.ShowGrants, user: "用"},
		{name: "grants current user", body: "SHOW GRANTS FOR CURRENT_USER()", restored: "SHOW GRANTS FOR CURRENT_USER", tp: ast.ShowGrants, currentUser: true},
		{name: "grants duplicate roles", body: "SHOW GRANTS FOR '用'@'主' USING '角'@'主','r'@'主','角'@'主'", restored: "SHOW GRANTS FOR `用`@`主` USING `角`@`主`, `r`@`主`, `角`@`主`", tp: ast.ShowGrants, user: "用", roles: []string{"角", "r", "角"}},
		{name: "master status", body: "SHOW MASTER STATUS", restored: "SHOW MASTER STATUS", tp: ast.ShowMasterStatus},
		{name: "replica status", body: "SHOW REPLICA STATUS", restored: "SHOW REPLICA STATUS", tp: ast.ShowReplicaStatus},
		{name: "replicas", body: "SHOW REPLICAS", restored: "SHOW REPLICAS", tp: ast.ShowReplicas},
		{name: "binary log status", body: "SHOW BINARY LOG STATUS", restored: "SHOW BINARY LOG STATUS", tp: ast.ShowBinaryLogStatus},
		{name: "binary logs", body: "SHOW BINARY LOGS", restored: "SHOW BINARY LOGS", tp: ast.ShowBinaryLogs},
		{name: "processlist", body: "SHOW PROCESSLIST", restored: "SHOW PROCESSLIST", tp: ast.ShowProcessList},
		{name: "full processlist", body: "SHOW FULL PROCESSLIST", restored: "SHOW FULL PROCESSLIST", tp: ast.ShowProcessList, full: true},
		{name: "profiles", body: "SHOW PROFILES", restored: "SHOW PROFILES", tp: ast.ShowProfiles},
		{name: "profile omitted options", body: "SHOW PROFILE", restored: "SHOW PROFILE", tp: ast.ShowProfile},
		{name: "profile type order and duplicates", body: "SHOW PROFILE CPU,MEMORY,BLOCK IO,CONTEXT SWITCHES,PAGE FAULTS,IPC,SWAPS,SOURCE,ALL,CPU", restored: "SHOW PROFILE CPU, MEMORY, BLOCK IO, CONTEXT SWITCHES, PAGE FAULTS, IPC, SWAPS, SOURCE, ALL, CPU", tp: ast.ShowProfile, types: []int{ast.ProfileTypeCPU, ast.ProfileTypeMemory, ast.ProfileTypeBlockIo, ast.ProfileTypeContextSwitch, ast.ProfileTypePageFaults, ast.ProfileTypeIpc, ast.ProfileTypeSwaps, ast.ProfileTypeSource, ast.ProfileTypeAll, ast.ProfileTypeCPU}},
		{name: "profile explicit query zero", body: "SHOW PROFILE FOR QUERY 0", restored: "SHOW PROFILE FOR QUERY 0", tp: ast.ShowProfile, hasArgs: true},
		{name: "profile limit", body: "SHOW PROFILE LIMIT 0", restored: "SHOW PROFILE LIMIT 0", tp: ast.ShowProfile, profileLimit: true, count: "0"},
		{name: "profile all options", body: "SHOW PROFILE CPU,CPU FOR QUERY 7 LIMIT 3 OFFSET 2", restored: "SHOW PROFILE CPU, CPU FOR QUERY 7 LIMIT 2,3", tp: ast.ShowProfile, types: []int{ast.ProfileTypeCPU, ast.ProfileTypeCPU}, hasArgs: true, args: 7, profileLimit: true, count: "3", offset: "2"},
		{name: "privileges", body: "SHOW PRIVILEGES", restored: "SHOW PRIVILEGES", tp: ast.ShowPrivileges},
		{name: "warnings omitted limit", body: "SHOW WARNINGS", restored: "SHOW WARNINGS", tp: ast.ShowWarnings},
		{name: "warnings comma limit", body: "SHOW WARNINGS LIMIT 2,3", restored: "SHOW WARNINGS LIMIT 2,3", tp: ast.ShowWarnings, count: "3", offset: "2"},
		{name: "errors omitted limit", body: "SHOW ERRORS", restored: "SHOW ERRORS", tp: ast.ShowErrors},
		{name: "errors count limit", body: "SHOW ERRORS LIMIT 0", restored: "SHOW ERRORS LIMIT 0", tp: ast.ShowErrors, count: "0"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			const prefix = "/*é*/ "
			sql := prefix + tc.body
			p := parserpkg.New()
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			n, ok := stmt.(*ast.ShowStmt)
			if !ok {
				t.Fatalf("root = %T", stmt)
			}
			if n.Tp != tc.tp || n.Full != tc.full || n.Flag != 0 || n.Database != (lex.Ident{}) || n.Table != nil || n.Column != nil || n.IfNotExists || n.GlobalScope || n.Pattern != nil || n.Where != nil {
				t.Fatalf("native fields = %#v", n)
			}
			if n.Text() != sql || n.Span() != (loc.Span{Start: loc.ByteOffset(len(prefix)), End: loc.ByteOffset(len(sql))}) {
				t.Fatalf("root source = %v/%q", n.Span(), n.Text())
			}
			if (n.User != nil) != (tc.user != "" || tc.currentUser) || (n.Roles == nil) != (tc.roles == nil) || len(n.Roles) != len(tc.roles) {
				t.Fatalf("identity nilness = %#v", n)
			}
			if n.User != nil {
				if n.User.CurrentUser != tc.currentUser || n.User.Username != tc.user || n.User.AuthUsername != "" || n.User.AuthHostname != "" {
					t.Fatalf("user = %#v", n.User)
				}
				if !tc.currentUser && n.User.Hostname != "主" {
					t.Fatalf("host = %q", n.User.Hostname)
				}
			}
			for i, role := range n.Roles {
				if role == nil || role.Username != tc.roles[i] || role.Hostname != "主" {
					t.Fatalf("role %d = %#v", i, role)
				}
			}
			if len(n.Roles) == 3 && n.Roles[0] == n.Roles[2] {
				t.Fatal("duplicate role syntax nodes share identity")
			}
			if !reflect.DeepEqual(n.ShowProfileTypes, tc.types) || (n.ShowProfileArgs != nil) != tc.hasArgs {
				t.Fatalf("profile options = %#v/%#v", n.ShowProfileTypes, n.ShowProfileArgs)
			}
			if tc.hasArgs && *n.ShowProfileArgs != tc.args {
				t.Fatalf("query = %d", *n.ShowProfileArgs)
			}
			var limit *ast.Limit
			if tc.profileLimit {
				limit = n.ShowProfileLimit
				if n.Limit != nil {
					t.Fatal("profile used warning limit field")
				}
			} else {
				limit = n.Limit
				if n.ShowProfileLimit != nil {
					t.Fatal("warning used profile limit field")
				}
			}
			if (limit != nil) != (tc.count != "") {
				t.Fatalf("limit nilness = %#v", limit)
			}
			if limit != nil {
				count, ok := limit.Count.(*ast.LiteralExpr)
				if !ok || count.Kind != pkast.LiteralInteger || count.Value != tc.count || (limit.Offset != nil) != (tc.offset != "") {
					t.Fatalf("limit = %#v", limit)
				}
				if tc.offset != "" {
					offset, ok := limit.Offset.(*ast.LiteralExpr)
					if !ok || offset.Value != tc.offset {
						t.Fatalf("offset = %#v", limit.Offset)
					}
				}
				start := strings.Index(sql, "LIMIT")
				if limit.Span() != (loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(len(sql))}) {
					t.Fatalf("limit span = %v", limit.Span())
				}
			}
			wantVisited := []ast.Node{n}
			if limit != nil {
				wantVisited = append(wantVisited, limit, limit.Count)
				if limit.Offset != nil {
					wantVisited = append(wantVisited, limit.Offset)
				}
			}
			var visited []ast.Node
			if _, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) { visited = append(visited, node); return node, false }}); !ok || !reflect.DeepEqual(visited, wantVisited) {
				t.Fatalf("Visitor order/auth omission = %v/%v", visited, ok)
			}
			if got := restoreStmt(t, n); got != tc.restored {
				t.Fatalf("Restore = %q, want %q", got, tc.restored)
			}
			user, roles, types, args := n.User, append(n.Roles[:0:0], n.Roles...), append(n.ShowProfileTypes[:0:0], n.ShowProfileTypes...), n.ShowProfileArgs
			if _, err := p.ParseOneStmt("SHOW PROFILE FOR QUERY"); err == nil {
				t.Fatal("accepted incomplete profile")
			}
			other, err := p.ParseOneStmt("SHOW PROFILE MEMORY FOR QUERY 8 LIMIT 4")
			if err != nil {
				t.Fatal(err)
			}
			later := other.(*ast.ShowStmt)
			if later == n || n.User != user || !reflect.DeepEqual(n.Roles, roles) || !reflect.DeepEqual(n.ShowProfileTypes, types) || n.ShowProfileArgs != args || n.Text() != sql || restoreStmt(t, n) != tc.restored {
				t.Fatal("retained session SHOW changed after reuse")
			}
			if args != nil && later.ShowProfileArgs == args {
				t.Fatal("query argument pointers are shared across parses")
			}
			if len(types) != 0 {
				later.ShowProfileTypes[0] = ast.ProfileTypeAll
				if !reflect.DeepEqual(n.ShowProfileTypes, types) {
					t.Fatal("profile slice storage shared across parses")
				}
			}
		})
	}
	for _, tc := range []struct {
		name, sql string
		profile   bool
		mode      string
	}{
		{name: "warnings limit writeback", sql: "SHOW WARNINGS LIMIT 2", mode: "writeback"},
		{name: "profile limit writeback", sql: "SHOW PROFILE LIMIT 2", profile: true, mode: "writeback"},
		{name: "warnings skip", sql: "SHOW WARNINGS LIMIT 2", mode: "skip"},
		{name: "profile skip", sql: "SHOW PROFILE LIMIT 2", profile: true, mode: "skip"},
		{name: "warnings rejection", sql: "SHOW WARNINGS LIMIT 2", mode: "reject"},
		{name: "profile rejection", sql: "SHOW PROFILE LIMIT 2", profile: true, mode: "reject"},
		{name: "warnings wrong limit", sql: "SHOW WARNINGS LIMIT 2", mode: "wrong"},
		{name: "profile wrong limit", sql: "SHOW PROFILE LIMIT 2", profile: true, mode: "wrong"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			n := mustParseOne(t, tc.sql).(*ast.ShowStmt)
			old := n.Limit
			if tc.profile {
				old = n.ShowProfileLimit
			}
			switch tc.mode {
			case "writeback":
				replacement := &ast.Limit{BaseLimit: old.BaseLimit}
				if _, ok := n.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
					if node == old {
						return replacement, true
					}
					return node, true
				}}); !ok {
					t.Fatal("writeback rejected")
				}
				if tc.profile {
					if n.ShowProfileLimit != replacement {
						t.Fatal("profile pointer not written back")
					}
				} else if n.Limit != replacement {
					t.Fatal("warning pointer not written back")
				}
			case "skip":
				seen := 0
				if _, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) { seen++; return node, true }}); !ok || seen != 1 {
					t.Fatalf("skip = %v/%d", ok, seen)
				}
			case "reject":
				if _, ok := n.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) { return node, node != old }}); ok {
					t.Fatal("accepted rejected limit")
				}
			case "wrong":
				if _, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) {
					if node == old {
						return &ast.ShutdownStmt{}, false
					}
					return node, false
				}}); ok {
					t.Fatal("accepted wrong concrete limit")
				}
			}
		})
	}
	t.Run("empty roles remain present", func(t *testing.T) {
		n := mustParseOne(t, "SHOW GRANTS FOR '用'@'主' USING '角'@'主'").(*ast.ShowStmt)
		n.Roles = n.Roles[:0]
		if n.Roles == nil || restoreStmt(t, n) != "SHOW GRANTS FOR `用`@`主` USING " {
			t.Fatal("empty and nil role slices were conflated")
		}
	})
	for _, tc := range []struct{ name, sql, diagnostic string }{
		{name: "missing grant user", sql: "SHOW GRANTS FOR", diagnostic: "line 1 column 15 near \"\" "},
		{name: "missing role list", sql: "SHOW GRANTS FOR u USING", diagnostic: "line 1 column 23 near \"\" "},
		{name: "missing profile query", sql: "SHOW PROFILE FOR QUERY", diagnostic: "line 1 column 22 near \"\" "},
		{name: "missing warning limit", sql: "SHOW WARNINGS LIMIT", diagnostic: "line 1 column 19 near \"\" "},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parserpkg.New()
			_, err := p.ParseOneStmt(tc.sql)
			if err == nil || err.Error() != tc.diagnostic || reflect.TypeOf(err).String() != "*errors.withStack" {
				t.Fatalf("diagnostic = %T/%v", err, err)
			}
			chain, ok := err.(interface {
				Cause() error
				Unwrap() error
			})
			if !ok || chain.Cause() != chain.Unwrap() || reflect.TypeOf(chain.Cause()).String() != "*errors.errorString" || chain.Cause().Error() != tc.diagnostic {
				t.Fatalf("error carrier = %#v", err)
			}
			if _, err := p.ParseOneStmt("SHOW WARNINGS LIMIT 0"); err != nil {
				t.Fatal(err)
			}
		})
	}
}
func TestPreparedStatementConstructionAlignment(t *testing.T) {
	// Parent probing must confirm these source-derived expectations before application.
	for _, tc := range []struct {
		name, body, restored, kind, nameRaw, decodedName, text, source string
		using                                                          []string
		mode                                                           mysql.SQLMode
	}{
		{name: "prepare empty text present", body: "PREPARE `名``字` FROM ''", restored: "PREPARE `名``字` FROM ''", kind: "prepare", nameRaw: "`名``字`", decodedName: "名`字", source: "text"},
		{name: "prepare unicode text", body: "PREPARE `名` FROM 'SELECT é'", restored: "PREPARE `名` FROM 'SELECT é'", kind: "prepare", nameRaw: "`名`", decodedName: "名", source: "text", text: "SELECT é"},
		{name: "prepare variable", body: "PREPARE `名` FROM @`源`", restored: "PREPARE `名` FROM @`源`", kind: "prepare", nameRaw: "`名`", decodedName: "名", source: "variable"},
		{name: "prepare ansi name", body: "PREPARE \"名\" FROM ''", restored: "PREPARE `名` FROM ''", kind: "prepare", nameRaw: "\"名\"", decodedName: "名", source: "text", mode: mysql.ModeANSIQuotes},
		{name: "execute nil using", body: "EXECUTE `名`", restored: "EXECUTE `名`", kind: "execute", nameRaw: "`名`", decodedName: "名"},
		{name: "immediate keyword as execute name", body: "EXECUTE IMMEDIATE", restored: "EXECUTE `IMMEDIATE`", kind: "execute", nameRaw: "IMMEDIATE", decodedName: "IMMEDIATE"},
		{name: "execute duplicates default parameter", body: "EXECUTE `名` USING @`源`,@`源`,DEFAULT,?", restored: "EXECUTE `名` USING @`源`,@`源`,DEFAULT,?", kind: "execute", nameRaw: "`名`", decodedName: "名", using: []string{"variable", "variable", "default", "param"}},
		{name: "immediate text nil using", body: "EXECUTE IMMEDIATE 'SELECT é'", restored: "EXECUTE IMMEDIATE 'SELECT é'", kind: "immediate", source: "text", text: "SELECT é"},
		{name: "immediate empty string", body: "EXECUTE IMMEDIATE ''", restored: "EXECUTE IMMEDIATE ''", kind: "immediate", source: "text"},
		{name: "immediate variable", body: "EXECUTE IMMEDIATE @`源` USING DEFAULT", restored: "EXECUTE IMMEDIATE @`源` USING DEFAULT", kind: "immediate", source: "variable", using: []string{"default"}},
		{name: "immediate parameter ordering", body: "EXECUTE IMMEDIATE ? USING ?,?", restored: "EXECUTE IMMEDIATE ? USING ?,?", kind: "immediate", source: "param", using: []string{"param", "param"}},
		{name: "deallocate", body: "DEALLOCATE PREPARE `名`", restored: "DEALLOCATE PREPARE `名`", kind: "deallocate", nameRaw: "`名`", decodedName: "名"},
		{name: "drop synonym", body: "DROP PREPARE `名`", restored: "DEALLOCATE PREPARE `名`", kind: "deallocate", nameRaw: "`名`", decodedName: "名"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			const prefix = "/*é*/ "
			sql := prefix + tc.body
			p := parserpkg.New()
			p.SetSQLMode(tc.mode)
			n, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			if n.Text() != sql || n.Span() != (loc.Span{Start: loc.ByteOffset(len(prefix)), End: loc.ByteOffset(len(sql))}) {
				t.Fatalf("root source = %q/%v", n.Text(), n.Span())
			}
			var ident lex.Ident
			var sqlExpr ast.ExprNode
			var using []ast.ExprNode
			var sqlVar *ast.VariableExpr
			wantVisited := []ast.Node{n}
			appendExpr := func(expr ast.ExprNode) {
				wantVisited = append(wantVisited, expr)
				if variable, ok := expr.(*ast.VariableExpr); ok {
					wantVisited = append(wantVisited, variable.Target)
				}
			}
			switch tc.kind {
			case "prepare":
				stmt, ok := n.(*ast.PrepareStmt)
				if !ok {
					t.Fatalf("PREPARE = %T", n)
				}
				ident, sqlVar = stmt.Name, stmt.SQLVar
				if stmt.SQLTextPresent != (tc.source == "text") || stmt.SQLText != tc.text || (stmt.SQLVar != nil) != (tc.source == "variable") {
					t.Fatalf("PREPARE carrier = %#v", stmt)
				}
				if sqlVar != nil {
					sqlExpr = sqlVar
					appendExpr(sqlVar)
				}
			case "execute", "immediate":
				stmt, ok := n.(*ast.ExecuteStmt)
				if !ok {
					t.Fatalf("EXECUTE = %T", n)
				}
				ident, sqlExpr, using = stmt.Name, stmt.SQLExpr, stmt.UsingVars
				if (using == nil) != (tc.using == nil) || len(using) != len(tc.using) || (sqlExpr != nil) != (tc.kind == "immediate") {
					t.Fatalf("EXECUTE nilness = %#v", stmt)
				}
				if sqlExpr != nil {
					appendExpr(sqlExpr)
				}
				for _, expr := range using {
					appendExpr(expr)
				}
			case "deallocate":
				stmt, ok := n.(*ast.DeallocateStmt)
				if !ok {
					t.Fatalf("DEALLOCATE = %T", n)
				}
				ident = stmt.Name
			}
			if tc.nameRaw == "" {
				if ident != (lex.Ident{Span: loc.InvalidSpan()}) {
					t.Fatalf("IMMEDIATE name = %#v", ident)
				}
			} else {
				quote := lex.QuoteUnquoted
				switch tc.nameRaw[0] {
				case '`':
					quote = lex.QuoteBacktick
				case '"':
					quote = lex.QuoteDouble
				}
				assertSourceIdent(t, sql, ident, tc.decodedName, tc.nameRaw, quote, false)
			}
			paramIndex := 0
			checkExpr := func(expr ast.ExprNode, kind string) {
				switch kind {
				case "text":
					literal, ok := expr.(*ast.LiteralExpr)
					if !ok || literal.Kind != pkast.LiteralString || literal.Value != tc.text {
						t.Fatalf("SQL literal = %#v", expr)
					}
				case "variable":
					variable, ok := expr.(*ast.VariableExpr)
					if !ok || variable.Target == nil || variable.Value != nil || variable.Target.Kind != ast.VariableTargetUser || len(variable.Target.Name.Parts) != 1 {
						t.Fatalf("SQL variable = %#v", expr)
					}
					part := variable.Target.Name.Parts[0]
					if part.Name != "源" || part.Raw != "`源`" || part.Quote != lex.QuoteBacktick {
						t.Fatalf("variable token = %#v", part)
					}
					if raw, err := part.Span.Slice(sql); err != nil || raw != part.Raw {
						t.Fatalf("variable source = %q/%v", raw, err)
					}
				case "default":
					if _, ok := expr.(*ast.DefaultExpr); !ok {
						t.Fatalf("USING DEFAULT = %T", expr)
					}
				case "param":
					param, ok := expr.(*ast.ParamMarkerExpr)
					if !ok || param.Index != paramIndex {
						t.Fatalf("parameter = %#v, want %d", expr, paramIndex)
					}
					paramIndex++
				}
			}
			if sqlExpr != nil {
				checkExpr(sqlExpr, tc.source)
			}
			for i, expr := range using {
				checkExpr(expr, tc.using[i])
			}
			if len(using) == 4 && using[0] == using[1] {
				t.Fatal("duplicate USING occurrences share AST pointer")
			}
			var visited []ast.Node
			if out, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) { visited = append(visited, node); return node, false }}); !ok || out != n || !reflect.DeepEqual(visited, wantVisited) {
				t.Fatalf("Visitor order = %v/%v", visited, ok)
			}
			if got := restoreStmt(t, n); got != tc.restored {
				t.Fatalf("Restore = %q, want %q", got, tc.restored)
			}
			usingBefore := append(using[:0:0], using...)
			if _, err := p.ParseOneStmt("EXECUTE p USING"); err == nil {
				t.Fatal("accepted incomplete USING")
			}
			later, err := p.ParseOneStmt("EXECUTE IMMEDIATE ? USING ?")
			if err != nil {
				t.Fatal(err)
			}
			other := later.(*ast.ExecuteStmt)
			if other.SQLExpr.(*ast.ParamMarkerExpr).Index != 0 || other.UsingVars[0].(*ast.ParamMarkerExpr).Index != 1 {
				t.Fatal("parameter state retained after failure")
			}
			if n.Text() != sql || restoreStmt(t, n) != tc.restored {
				t.Fatal("retained prepared statement changed after reuse")
			}
			switch stmt := n.(type) {
			case *ast.PrepareStmt:
				if stmt.Name != ident || stmt.SQLVar != sqlVar {
					t.Fatal("retained PREPARE identity changed")
				}
			case *ast.ExecuteStmt:
				if stmt.Name != ident || stmt.SQLExpr != sqlExpr || !reflect.DeepEqual(stmt.UsingVars, usingBefore) {
					t.Fatal("retained EXECUTE identity changed")
				}
			case *ast.DeallocateStmt:
				if stmt.Name != ident {
					t.Fatal("retained DEALLOCATE name changed")
				}
			}
		})
	}
	for _, tc := range []struct{ name, sql, mode string }{
		{name: "prepare variable writeback", sql: "PREPARE p FROM @x", mode: "prepare writeback"},
		{name: "prepare wrong variable", sql: "PREPARE p FROM @x", mode: "wrong child"},
		{name: "prepare skip", sql: "PREPARE p FROM @x", mode: "skip"},
		{name: "prepare rejection", sql: "PREPARE p FROM @x", mode: "reject"},
		{name: "execute broad Leave writeback", sql: "EXECUTE IMMEDIATE 'q' USING 1,2", mode: "execute writeback"},
		{name: "execute wrong concrete Enter", sql: "EXECUTE IMMEDIATE 'q' USING 1", mode: "wrong child"},
		{name: "execute skip", sql: "EXECUTE p USING 1", mode: "skip"},
		{name: "execute rejection", sql: "EXECUTE p USING 1", mode: "reject"},
		{name: "deallocate leaf", sql: "DEALLOCATE PREPARE p", mode: "leaf"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			n := mustParseOne(t, tc.sql)
			var child ast.Node
			switch stmt := n.(type) {
			case *ast.PrepareStmt:
				child = stmt.SQLVar
			case *ast.ExecuteStmt:
				child = stmt.SQLExpr
				if child == nil {
					child = stmt.UsingVars[0]
				}
			}
			switch tc.mode {
			case "prepare writeback":
				stmt := n.(*ast.PrepareStmt)
				replacement := &ast.VariableExpr{Target: stmt.SQLVar.Target}
				if _, ok := n.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
					if node == child {
						return replacement, true
					}
					return node, true
				}}); !ok || stmt.SQLVar != replacement {
					t.Fatal("PREPARE concrete variable writeback lost")
				}
			case "execute writeback":
				stmt := n.(*ast.ExecuteStmt)
				original := []ast.Node{stmt.SQLExpr, stmt.UsingVars[0], stmt.UsingVars[1]}
				replacements := []ast.ExprNode{&ast.DefaultExpr{}, &ast.DefaultExpr{}, &ast.DefaultExpr{}}
				if _, ok := n.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
					for i, old := range original {
						if node == old {
							return replacements[i], true
						}
					}
					return node, true
				}}); !ok || stmt.SQLExpr != replacements[0] || stmt.UsingVars[0] != replacements[1] || stmt.UsingVars[1] != replacements[2] {
					t.Fatal("EXECUTE expression writeback/order lost")
				}
			case "wrong child":
				if _, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) {
					if node == child {
						return &ast.ShutdownStmt{}, false
					}
					return node, false
				}}); ok {
					t.Fatal("accepted wrong concrete Enter child")
				}
			case "skip":
				seen := 0
				if _, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) { seen++; return node, true }}); !ok || seen != 1 {
					t.Fatalf("skip = %v/%d", ok, seen)
				}
			case "reject":
				if _, ok := n.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) { return node, node != child }}); ok {
					t.Fatal("accepted rejected child")
				}
			case "leaf":
				entered, left := 0, 0
				if out, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) { entered++; return node, false }, leave: func(node ast.Node) (ast.Node, bool) { left++; return node, true }}); !ok || out != n || entered != 1 || left != 1 {
					t.Fatal("DEALLOCATE leaf protocol changed")
				}
			}
			if _, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) { return &ast.ShutdownStmt{}, false }}); ok {
				t.Fatal("accepted wrong concrete root")
			}
		})
	}
	t.Run("absent prepare carrier Restore", func(t *testing.T) {
		n := &ast.PrepareStmt{Name: lex.Ident{Name: "p", Span: loc.InvalidSpan()}}
		var out strings.Builder
		err := n.Restore(dformat.NewRestoreCtx(dformat.DefaultRestoreFlags, &out))
		if err == nil || err.Error() != "An error occurred while restore PrepareStmt" || out.String() != "PREPARE `p` FROM " || n.SQLTextPresent || n.SQLText != "" || n.SQLVar != nil {
			t.Fatalf("absent carrier = %q/%v/%#v", out.String(), err, n)
		}
	})
	for _, tc := range []struct{ name, sql, diagnostic string }{
		{name: "missing prepare source", sql: "PREPARE p FROM", diagnostic: "line 1 column 14 near \"\" "},
		{name: "missing using expression", sql: "EXECUTE p USING", diagnostic: "line 1 column 15 near \"\" "},
		{name: "missing deallocate name", sql: "DEALLOCATE PREPARE", diagnostic: "line 1 column 18 near \"\" "},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parserpkg.New()
			_, err := p.ParseOneStmt(tc.sql)
			if err == nil || err.Error() != tc.diagnostic || reflect.TypeOf(err).String() != "*errors.withStack" {
				t.Fatalf("diagnostic = %T/%v", err, err)
			}
			chain, ok := err.(interface {
				Cause() error
				Unwrap() error
			})
			if !ok || chain.Cause() != chain.Unwrap() || reflect.TypeOf(chain.Cause()).String() != "*errors.errorString" || chain.Cause().Error() != tc.diagnostic {
				t.Fatalf("error carrier = %#v", err)
			}
			if _, err := p.ParseOneStmt("PREPARE p FROM ''"); err != nil {
				t.Fatal(err)
			}
		})
	}
}
func TestConnectionLifecycleConstructionAlignment(t *testing.T) {
	// Parent probing must confirm all SQL, Restore and diagnostic expectations.
	for _, tc := range []struct {
		name, body, restored, exprType, exprRaw string
		id                                      uint64
		query, shutdown, wait                   bool
	}{
		{name: "kill zero", body: "KILL 0", restored: "KILL 0"},
		{name: "kill connection", body: "KILL CONNECTION 7", restored: "KILL 7", id: 7},
		{name: "kill query", body: "KILL QUERY 7", restored: "KILL QUERY 7", id: 7, query: true},
		{name: "kill true", body: "KILL TRUE", restored: "KILL 1", id: 1},
		{name: "kill false", body: "KILL FALSE", restored: "KILL 0"},
		{name: "kill query true", body: "KILL QUERY TRUE", restored: "KILL QUERY 1", id: 1, query: true},
		{name: "kill max uint64", body: "KILL 18446744073709551615", restored: "KILL 18446744073709551615", id: ^uint64(0)},
		{name: "kill overflowing token retained decimal", body: "KILL 18446744073709551616", restored: "KILL 18446744073709551616", exprType: "*ast.LiteralExpr", exprRaw: "18446744073709551616"},
		{name: "kill negative expression", body: "KILL -1", restored: "KILL -1", exprType: "*ast.UnaryOperationExpr", exprRaw: "-1"},
		{name: "kill positive expression", body: "KILL +1", restored: "KILL +1", exprType: "*ast.UnaryOperationExpr", exprRaw: "+1"},
		{name: "kill decimal expression", body: "KILL 1.5", restored: "KILL 1.5", exprType: "*ast.LiteralExpr", exprRaw: "1.5"},
		{name: "kill unicode variable", body: "KILL QUERY @`连`", restored: "KILL QUERY @`连`", query: true, exprType: "*ast.VariableExpr", exprRaw: "@`连`"},
		{name: "kill parameter", body: "KILL ?", restored: "KILL ?", exprType: "*ast.ParamMarkerExpr", exprRaw: "?"},
		{name: "kill null", body: "KILL NULL", restored: "KILL NULL", exprType: "*ast.LiteralExpr", exprRaw: "NULL"},
		{name: "kill string", body: "KILL 'é'", restored: "KILL 'é'", exprType: "*ast.LiteralExpr", exprRaw: "'é'"},
		{name: "shutdown default guard", body: "SHUTDOWN", restored: "SHUTDOWN", shutdown: true},
		{name: "shutdown slaves", body: "SHUTDOWN WAIT FOR ALL SLAVES", restored: "SHUTDOWN WAIT FOR ALL SLAVES", shutdown: true, wait: true},
		{name: "shutdown replicas same native field", body: "SHUTDOWN WAIT FOR ALL REPLICAS", restored: "SHUTDOWN WAIT FOR ALL SLAVES", shutdown: true, wait: true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			const prefix = "/*é*/ "
			sql := prefix + tc.body
			p := parserpkg.New()
			n, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			if n.Text() != sql || n.Span() != (loc.Span{Start: loc.ByteOffset(len(prefix)), End: loc.ByteOffset(len(sql))}) {
				t.Fatalf("root source = %v/%q", n.Span(), n.Text())
			}
			var expr ast.ExprNode
			if tc.shutdown {
				stmt, ok := n.(*ast.ShutdownStmt)
				if !ok || stmt.WaitForAllSlaves != tc.wait {
					t.Fatalf("SHUTDOWN native field = %#v", n)
				}
			} else {
				stmt, ok := n.(*ast.KillStmt)
				if !ok || stmt.Query != tc.query || stmt.ConnectionID != tc.id || (stmt.Expr != nil) != (tc.exprType != "") {
					t.Fatalf("KILL native fields = %#v", n)
				}
				expr = stmt.Expr
				if expr != nil {
					if reflect.TypeOf(expr).String() != tc.exprType {
						t.Fatalf("KILL expression = %T", expr)
					}
					start := strings.LastIndex(sql, tc.exprRaw)
					if expr.Span() != (loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(tc.exprRaw))}) {
						t.Fatalf("expression source = %v", expr.Span())
					}
					if variable, ok := expr.(*ast.VariableExpr); ok {
						if variable.Target == nil || variable.Value != nil || variable.Target.Kind != ast.VariableTargetUser || len(variable.Target.Name.Parts) != 1 {
							t.Fatalf("variable = %#v", variable)
						}
						assertSourceIdent(t, sql, variable.Target.Name.Parts[0], "连", "`连`", lex.QuoteBacktick, false)
					}
					if param, ok := expr.(*ast.ParamMarkerExpr); ok && param.Index != 0 {
						t.Fatalf("KILL parameter = %d", param.Index)
					}
					if literal, ok := expr.(*ast.LiteralExpr); ok && tc.exprRaw == "18446744073709551616" && literal.Kind != pkast.LiteralDecimal {
						t.Fatalf("overflow carrier = %#v", literal)
					}
				}
			}
			want := []ast.Node{n}
			if expr != nil {
				want = append(want, expr)
			}
			var seen []ast.Node
			if out, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) { seen = append(seen, node); return node, node != n }}); !ok || out != n || !reflect.DeepEqual(seen, want) {
				t.Fatalf("native Visitor = %v/%v", seen, ok)
			}
			if got := restoreStmt(t, n); got != tc.restored {
				t.Fatalf("Restore = %q, want %q", got, tc.restored)
			}
			if _, err := p.ParseOneStmt("KILL QUERY"); err == nil {
				t.Fatal("accepted missing KILL expression")
			}
			later, err := p.ParseOneStmt("KILL ?")
			if err != nil {
				t.Fatal(err)
			}
			if later.(*ast.KillStmt).Expr.(*ast.ParamMarkerExpr).Index != 0 {
				t.Fatal("parameter state retained after failure")
			}
			if later == n || n.Text() != sql || restoreStmt(t, n) != tc.restored {
				t.Fatal("retained lifecycle statement changed after reuse")
			}
			if stmt, ok := n.(*ast.KillStmt); ok && stmt.Expr != expr {
				t.Fatal("retained expression pointer changed")
			}
		})
	}
	for _, name := range []string{"kill visitor full order", "kill visitor broad Leave writeback", "kill visitor skip", "kill visitor child rejection", "kill visitor wrong child Enter", "kill visitor wrong root", "shutdown visitor leaf", "shutdown visitor rejection", "shutdown visitor wrong root"} {
		t.Run(name, func(t *testing.T) {
			n := mustParseOne(t, "KILL QUERY @`连`").(*ast.KillStmt)
			variable := n.Expr.(*ast.VariableExpr)
			switch name {
			case "kill visitor full order":
				var seen []ast.Node
				if _, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) { seen = append(seen, node); return node, false }}); !ok || !reflect.DeepEqual(seen, []ast.Node{n, variable, variable.Target}) {
					t.Fatalf("Visitor = %v/%v", seen, ok)
				}
			case "kill visitor broad Leave writeback":
				replacement := &ast.DefaultExpr{}
				if _, ok := n.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
					if node == variable {
						return replacement, true
					}
					return node, true
				}}); !ok || n.Expr != replacement || !n.Query || n.ConnectionID != 0 {
					t.Fatal("broad ExprNode Leave writeback lost")
				}
			case "kill visitor skip":
				entered, left := 0, 0
				if out, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) { entered++; return node, true }, leave: func(node ast.Node) (ast.Node, bool) { left++; return node, true }}); !ok || out != n || entered != 1 || left != 1 || n.Expr != variable {
					t.Fatal("skip protocol changed")
				}
			case "kill visitor child rejection":
				if _, ok := n.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) { return node, node != variable }}); ok {
					t.Fatal("accepted rejected expression")
				}
			case "kill visitor wrong child Enter":
				if _, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) {
					if node == variable {
						return &ast.ShutdownStmt{}, false
					}
					return node, false
				}}); ok {
					t.Fatal("accepted wrong concrete expression Enter")
				}
			case "kill visitor wrong root":
				if _, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) { return &ast.ShowStmt{}, false }}); ok {
					t.Fatal("accepted wrong concrete KILL root")
				}
			case "shutdown visitor leaf":
				stmt := mustParseOne(t, "SHUTDOWN WAIT FOR ALL REPLICAS").(*ast.ShutdownStmt)
				replacement := &ast.ShutdownStmt{WaitForAllSlaves: true}
				entered, left := 0, 0
				if out, ok := stmt.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) { entered++; return replacement, true }, leave: func(node ast.Node) (ast.Node, bool) { left++; return node, true }}); !ok || out != replacement || entered != 1 || left != 1 {
					t.Fatal("SHUTDOWN concrete leaf replacement lost")
				}
			case "shutdown visitor rejection":
				stmt := mustParseOne(t, "SHUTDOWN")
				if _, ok := stmt.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) { return node, false }}); ok {
					t.Fatal("accepted rejected SHUTDOWN Leave")
				}
			case "shutdown visitor wrong root":
				stmt := mustParseOne(t, "SHUTDOWN")
				if _, ok := stmt.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) { return &ast.KillStmt{}, false }}); ok {
					t.Fatal("accepted wrong concrete SHUTDOWN Enter")
				}
			}
		})
	}
	for _, tc := range []struct{ name, sql, diagnostic string }{
		{name: "missing kill expression", sql: "KILL", diagnostic: "line 1 column 4 near \"\" "},
		{name: "missing kill query expression", sql: "KILL QUERY", diagnostic: "line 1 column 10 near \"\" "},
		{name: "multiline missing kill expression", sql: "KILL\nQUERY", diagnostic: "line 2 column 6 near \"\" "},
		{name: "missing shutdown replica kind", sql: "SHUTDOWN WAIT FOR ALL", diagnostic: "line 1 column 21 near \"\" "},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parserpkg.New()
			_, err := p.ParseOneStmt(tc.sql)
			if err == nil || err.Error() != tc.diagnostic || reflect.TypeOf(err).String() != "*errors.withStack" {
				t.Fatalf("diagnostic = %T/%v", err, err)
			}
			chain, ok := err.(interface {
				Cause() error
				Unwrap() error
			})
			if !ok || chain.Cause() != chain.Unwrap() || reflect.TypeOf(chain.Cause()).String() != "*errors.errorString" || chain.Cause().Error() != tc.diagnostic {
				t.Fatalf("error carrier = %#v", err)
			}
			if _, err := p.ParseOneStmt("KILL FALSE"); err != nil {
				t.Fatal(err)
			}
		})
	}
}
func TestReplicaControlConstructionAlignment(t *testing.T) {
	// Connection credentials in these fixtures are fake.
	type optionCase struct {
		name, value, raw string
		kind             pkast.LiteralKind
	}
	for _, tc := range []struct {
		name, sql, want                                        string
		start, replica, all, gaps, hasName, hasChannel, before bool
		connectionName, channel                                string
		threads                                                []string
		until, connections                                     []optionCase
	}{
		{name: "start slave", sql: "START SLAVE", want: "START SLAVE", start: true},
		{name: "start replica", sql: "START REPLICA", want: "START REPLICA", start: true, replica: true},
		{name: "stop slave", sql: "STOP SLAVE", want: "STOP SLAVE"},
		{name: "stop replica duplicate threads", sql: "STOP REPLICA SQL_THREAD, IO_THREAD, SQL_THREAD", want: "STOP REPLICA SQL_THREAD, IO_THREAD, SQL_THREAD", replica: true, threads: []string{"SQL_THREAD", "IO_THREAD", "SQL_THREAD"}},
		{name: "start all slaves", sql: "START ALL SLAVES", want: "START ALL SLAVES", start: true, all: true},
		{name: "start all replicas", sql: "START ALL REPLICAS IO_THREAD", want: "START ALL REPLICAS IO_THREAD", start: true, replica: true, all: true, threads: []string{"IO_THREAD"}},
		{name: "stop all slaves", sql: "STOP ALL SLAVES SQL_THREAD", want: "STOP ALL SLAVES SQL_THREAD", all: true, threads: []string{"SQL_THREAD"}},
		{name: "stop all replicas", sql: "STOP ALL REPLICAS", want: "STOP ALL REPLICAS", replica: true, all: true},
		{name: "before GTIDs omitted connection options", sql: "START REPLICA UNTIL SQL_BEFORE_GTIDS='假''值'", want: "START REPLICA UNTIL SQL_BEFORE_GTIDS='假''值'", start: true, replica: true, until: []optionCase{{name: "SQL_BEFORE_GTIDS", value: "假'值", raw: "'假''值'", kind: pkast.LiteralString}}},
		{name: "after GTIDs full connection options and empty channel", sql: "START REPLICA UNTIL SQL_AFTER_GTIDS='' USER='fake' PASSWORD='fake-secret' DEFAULT_AUTH='fake-plugin' PLUGIN_DIR='fake-dir' FOR CHANNEL ''", want: "START REPLICA UNTIL SQL_AFTER_GTIDS='' USER='fake' PASSWORD='fake-secret' DEFAULT_AUTH='fake-plugin' PLUGIN_DIR='fake-dir' FOR CHANNEL ''", start: true, replica: true, hasChannel: true, until: []optionCase{{name: "SQL_AFTER_GTIDS", raw: "''", kind: pkast.LiteralString}}, connections: []optionCase{{name: "USER", value: "fake", raw: "'fake'", kind: pkast.LiteralString}, {name: "PASSWORD", value: "fake-secret", raw: "'fake-secret'", kind: pkast.LiteralString}, {name: "DEFAULT_AUTH", value: "fake-plugin", raw: "'fake-plugin'", kind: pkast.LiteralString}, {name: "PLUGIN_DIR", value: "fake-dir", raw: "'fake-dir'", kind: pkast.LiteralString}}},
		{name: "empty connection name master GTID", sql: "START SLAVE '' SQL_THREAD UNTIL MASTER_GTID_POS='0-1-4'", want: "START SLAVE '' SQL_THREAD UNTIL MASTER_GTID_POS='0-1-4'", start: true, hasName: true, threads: []string{"SQL_THREAD"}, until: []optionCase{{name: "MASTER_GTID_POS", value: "0-1-4", raw: "'0-1-4'", kind: pkast.LiteralString}}},
		{name: "channel before until", sql: "START REPLICA FOR CHANNEL '通道' UNTIL MASTER_GTID_POS='0-1-5'", want: "START REPLICA FOR CHANNEL '通道' UNTIL MASTER_GTID_POS='0-1-5'", start: true, replica: true, hasChannel: true, channel: "通道", before: true, until: []optionCase{{name: "MASTER_GTID_POS", value: "0-1-5", raw: "'0-1-5'", kind: pkast.LiteralString}}},
		{name: "channel only does not set before flag", sql: "START REPLICA FOR CHANNEL ''", want: "START REPLICA FOR CHANNEL ''", start: true, replica: true, hasChannel: true},
		{name: "unicode quoted connection name", sql: "STOP SLAVE '假''名'", want: "STOP SLAVE '假''名'", hasName: true, connectionName: "假'名"},
		{name: "user head without optional tails", sql: "START SLAVE USER='fake-user'", want: "START SLAVE USER='fake-user'", start: true, connections: []optionCase{{name: "USER", value: "fake-user", raw: "'fake-user'", kind: pkast.LiteralString}}},
		{name: "password head with optional tails", sql: "START REPLICA PASSWORD='fake-secret' DEFAULT_AUTH='fake-auth' PLUGIN_DIR='fake-path'", want: "START REPLICA PASSWORD='fake-secret' DEFAULT_AUTH='fake-auth' PLUGIN_DIR='fake-path'", start: true, replica: true, connections: []optionCase{{name: "PASSWORD", value: "fake-secret", raw: "'fake-secret'", kind: pkast.LiteralString}, {name: "DEFAULT_AUTH", value: "fake-auth", raw: "'fake-auth'", kind: pkast.LiteralString}, {name: "PLUGIN_DIR", value: "fake-path", raw: "'fake-path'", kind: pkast.LiteralString}}},
		{name: "default auth head with plugin tail", sql: "START REPLICA DEFAULT_AUTH='fake-auth' PLUGIN_DIR='fake-path'", want: "START REPLICA DEFAULT_AUTH='fake-auth' PLUGIN_DIR='fake-path'", start: true, replica: true, connections: []optionCase{{name: "DEFAULT_AUTH", value: "fake-auth", raw: "'fake-auth'", kind: pkast.LiteralString}, {name: "PLUGIN_DIR", value: "fake-path", raw: "'fake-path'", kind: pkast.LiteralString}}},
		{name: "plugin head empty value", sql: "START SLAVE PLUGIN_DIR=''", want: "START SLAVE PLUGIN_DIR=''", start: true, connections: []optionCase{{name: "PLUGIN_DIR", raw: "''", kind: pkast.LiteralString}}},
		{name: "gaps until keeps nil options", sql: "START REPLICA UNTIL SQL_AFTER_MTS_GAPS USER='fake-user'", want: "START REPLICA UNTIL SQL_AFTER_MTS_GAPS USER='fake-user'", start: true, replica: true, gaps: true, connections: []optionCase{{name: "USER", value: "fake-user", raw: "'fake-user'", kind: pkast.LiteralString}}},
		{name: "file until duplicate order", sql: "START SLAVE UNTIL MASTER_LOG_FILE='fake.1', MASTER_LOG_FILE='fake.2', MASTER_LOG_POS=4", want: "START SLAVE UNTIL MASTER_LOG_FILE='fake.1', MASTER_LOG_FILE='fake.2', MASTER_LOG_POS=4", start: true, until: []optionCase{{name: "MASTER_LOG_FILE", value: "fake.1", raw: "'fake.1'", kind: pkast.LiteralString}, {name: "MASTER_LOG_FILE", value: "fake.2", raw: "'fake.2'", kind: pkast.LiteralString}, {name: "MASTER_LOG_POS", value: "4", raw: "4", kind: pkast.LiteralInteger}}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			n := mustParseOne(t, tc.sql).(*ast.ReplicaControlStmt)
			threads := tc.threads
			if threads == nil {
				threads = []string{}
			}
			if n.Start != tc.start || n.Replica != tc.replica || n.All != tc.all || n.UntilAfterGaps != tc.gaps || n.HasConnectionName != tc.hasName || n.ConnectionName != tc.connectionName || n.HasChannel != tc.hasChannel || n.Channel != tc.channel || n.ChannelBeforeUntil != tc.before || n.Threads == nil || !reflect.DeepEqual(n.Threads, threads) {
				t.Fatal("control fields or thread ownership changed")
			}
			if (n.UntilOptions == nil) != (tc.until == nil) || (n.ConnectionOptions == nil) != (tc.connections == nil) || len(n.UntilOptions) != len(tc.until) || len(n.ConnectionOptions) != len(tc.connections) {
				t.Fatal("nilness or option counts changed")
			}
			wantEnter, wantLeave := []ast.Node{n}, []ast.Node{}
			for group, options := range [][]*ast.ReplicationOption{n.UntilOptions, n.ConnectionOptions} {
				want := tc.until
				if group == 1 {
					want = tc.connections
				}
				for i, opt := range options {
					expected := want[i]
					start := strings.Index(tc.sql, expected.name+"="+expected.raw)
					nameSpan := loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(expected.name))}
					if opt.Name != (lex.Ident{Name: expected.name, Raw: expected.name, Span: nameSpan}) || opt.Text() != "" {
						t.Fatalf("option name=%#v", opt.Name)
					}
					if raw, err := opt.Span().Slice(tc.sql); err != nil || raw != expected.name+"="+expected.raw {
						t.Fatalf("option span=%q err=%v", raw, err)
					}
					value := opt.Expr.(*ast.LiteralExpr)
					quote, text := lex.QuoteUnquoted, expected.raw
					if expected.kind == pkast.LiteralString {
						quote, text = lex.QuoteSingle, ""
					}
					if value.Kind != expected.kind || value.Value != expected.value || value.Raw != expected.raw || value.Quote != quote || value.Text() != text {
						t.Fatal("option literal changed")
					}
					if raw, err := value.Span().Slice(tc.sql); err != nil || raw != expected.raw {
						t.Fatalf("literal span=%q err=%v", raw, err)
					}
					if i != 0 && (options[i-1] == opt || options[i-1].Expr == opt.Expr) {
						t.Fatal("duplicate options share pointers")
					}
					wantEnter = append(wantEnter, opt, value)
					wantLeave = append(wantLeave, value, opt)
				}
			}
			wantLeave = append(wantLeave, n)
			var entered, left []ast.Node
			out, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) { entered = append(entered, node); return node, false }, leave: func(node ast.Node) (ast.Node, bool) { left = append(left, node); return node, true }})
			if !ok || out != n || len(entered) != len(wantEnter) || len(left) != len(wantLeave) {
				t.Fatal("visitor result or lengths changed")
			}
			for i := range wantEnter {
				if entered[i] != wantEnter[i] || left[i] != wantLeave[i] {
					t.Fatalf("visitor pointer order %d", i)
				}
			}
			if raw, err := n.Span().Slice(tc.sql); err != nil || raw != tc.sql || n.Text() != tc.sql || restoreStmt(t, n) != tc.want {
				t.Fatal("root source or Restore changed")
			}
		})
	}
	t.Run("visitor writeback duplicate pointer slice skip and rejection", func(t *testing.T) {
		n := mustParseOne(t, "START REPLICA UNTIL SQL_BEFORE_GTIDS='fake' USER='fake-user'").(*ast.ReplicaControlStmt)
		until, connection := n.UntilOptions[0], n.ConnectionOptions[0]
		assertVisitorControls(t, n, func(node ast.Node) bool { return node == until.Expr })
		untilCopy, connectionCopy := *until, *connection
		untilSlots, connectionSlots := n.UntilOptions, n.ConnectionOptions
		if _, ok := n.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
			switch node {
			case until:
				return &untilCopy, true
			case connection:
				return &connectionCopy, true
			}
			return node, true
		}}); !ok || untilSlots[0] != &untilCopy || connectionSlots[0] != &connectionCopy || untilCopy.Expr != until.Expr || connectionCopy.Expr != connection.Expr {
			t.Fatal("option pointer or original slice writeback lost")
		}
		for _, child := range []ast.Node{n, &untilCopy, untilCopy.Expr} {
			wrong := &ast.DefaultExpr{}
			if _, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				if node == child {
					return wrong, false
				}
				return node, false
			}}); ok {
				t.Fatal("cross concrete Enter accepted")
			}
		}
		oldValue := untilCopy.Expr
		defaultValue := &ast.DefaultExpr{}
		if _, ok := n.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
			if node == oldValue {
				return defaultValue, true
			}
			return node, true
		}}); !ok || untilCopy.Expr != defaultValue {
			t.Fatal("broad ExprNode Leave writeback rejected")
		}
		n.ConnectionOptions = append(n.ConnectionOptions, n.ConnectionOptions[0])
		alias := n.ConnectionOptions
		replacement := connectionCopy
		visits := 0
		if _, ok := n.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
			if node == &connectionCopy {
				visits++
				return &replacement, true
			}
			return node, true
		}}); !ok || visits != 2 || alias[0] != &replacement || alias[1] != &replacement {
			t.Fatal("duplicate pointer or slice ownership changed")
		}
	})
	for _, tc := range []struct{ name, sql, want string }{
		{name: "EOF trailing whitespace", sql: "START REPLICA UNTIL SQL_BEFORE_GTIDS = \n  ", want: "line 2 column 3 near \"\" "},
		{name: "SQL thread connection guard", sql: "START REPLICA SQL_THREAD USER='fake'", want: "line 1 column 36 near \"\"START SQL_THREAD alone does not allow connection options "},
	} {
		t.Run(tc.name, func(t *testing.T) {
			_, err := parserpkg.New().ParseOneStmt(tc.sql)
			if err == nil || err.Error() != tc.want || reflect.TypeOf(err).String() != "*errors.withStack" {
				t.Fatalf("diagnostic=%T %v", err, err)
			}
			root := err
			for {
				wrapped, ok := root.(interface {
					Cause() error
					Unwrap() error
				})
				if !ok {
					break
				}
				if wrapped.Cause() != wrapped.Unwrap() || wrapped.Unwrap() == nil || wrapped.Unwrap().Error() != tc.want {
					t.Fatal("Cause/Unwrap chain changed")
				}
				root = wrapped.Unwrap()
			}
			if _, ok := root.(*mysql.Error); ok {
				t.Fatal("scanner error changed to native MySQL carrier")
			}
			if reflect.TypeOf(root).String() != "*errors.errorString" {
				t.Fatalf("root=%T", root)
			}
		})
	}
	t.Run("retained parser success failure success", func(t *testing.T) {
		p := parserpkg.New()
		node, err := p.ParseOneStmt("START REPLICA UNTIL SQL_AFTER_GTIDS='fake' USER='fake-user'")
		if err != nil {
			t.Fatal(err)
		}
		n := node.(*ast.ReplicaControlStmt)
		until, value, untilSlot, connectionSlot := n.UntilOptions[0], n.UntilOptions[0].Expr, &n.UntilOptions[0], &n.ConnectionOptions[0]
		before, source, text := restoreStmt(t, n), n.Span(), n.Text()
		if _, err := p.ParseOneStmt("START REPLICA UNTIL SQL_AFTER_GTIDS="); err == nil {
			t.Fatal("missing string accepted")
		}
		again, err := p.ParseOneStmt("SELECT ?, 1.5")
		if err != nil {
			t.Fatal(err)
		}
		fields := again.(*ast.SelectStmt).Fields.Items
		if fields[0].Expr.(*ast.ParamMarkerExpr).Index != 0 || fields[1].Expr.(*ast.LiteralExpr).Value != "1.5" || n.UntilOptions[0] != until || until.Expr != value || &n.UntilOptions[0] != untilSlot || &n.ConnectionOptions[0] != connectionSlot || n.Span() != source || n.Text() != text || restoreStmt(t, n) != before {
			t.Fatal("parser modes or retained source/ownership changed")
		}
	})
}
func TestReplicationOptionConstructionAlignment(t *testing.T) {
	// Account and credential strings in these fixtures are fake.
	for _, tc := range []struct {
		name, key, raw, value, restored, shape, text string
		kind                                         pkast.LiteralKind
		quote                                        lex.QuoteStyle
		source                                       bool
		items, values                                []string
	}{
		{name: "string option unicode quote", key: "SOURCE_HOST", raw: "'假''主机'", value: "假'主机", restored: "'假''主机'", shape: "literal", kind: pkast.LiteralString, quote: lex.QuoteSingle, source: true},
		{name: "TLS string", key: "SOURCE_TLS_CIPHERSUITES", raw: "'fake-suite'", value: "fake-suite", restored: "'fake-suite'", shape: "literal", kind: pkast.LiteralString, quote: lex.QuoteSingle},
		{name: "TLS null", key: "SOURCE_TLS_CIPHERSUITES", raw: "NULL", value: "null", restored: "NULL", shape: "literal", kind: pkast.LiteralNull},
		{name: "numeric prefix truncation", key: "SOURCE_PORT", raw: "12e2", value: "12", restored: "12", shape: "literal", kind: pkast.LiteralInteger, text: "12e2"},
		{name: "numeric uint64 bound", key: "SOURCE_RETRY_COUNT", raw: "18446744073709551615", value: "18446744073709551615", restored: "18446744073709551615", shape: "literal", kind: pkast.LiteralInteger, text: "18446744073709551615"},
		{name: "numeric overflow saturates", key: "SOURCE_PORT", raw: "18446744073709551616", value: "18446744073709551615", restored: "18446744073709551615", shape: "literal", kind: pkast.LiteralInteger, text: "18446744073709551616"},
		{name: "source heartbeat decimal", key: "SOURCE_HEARTBEAT_PERIOD", raw: "0.5", value: "0.5", restored: "0.5", shape: "literal", kind: pkast.LiteralDecimal},
		{name: "boolean option retains numeric two", key: "SOURCE_SSL", raw: "2", value: "2", restored: "2", shape: "literal", kind: pkast.LiteralInteger, text: "2"},
		{name: "row format binary", key: "REQUIRE_ROW_FORMAT", raw: "1", value: "1", restored: "1", shape: "literal", kind: pkast.LiteralInteger, text: "1"},
		{name: "strict binary", key: "GTID_ONLY", raw: "1", value: "1", restored: "1", shape: "literal", kind: pkast.LiteralInteger},
		{name: "ID list empty remains nonnil", key: "IGNORE_SERVER_IDS", raw: "()", restored: "()", shape: "list", items: []string{}, values: []string{}},
		{name: "ID list duplicates and uint64", key: "IGNORE_SERVER_IDS", raw: "(1,18446744073709551615,1)", restored: "(1, 18446744073709551615, 1)", shape: "list", items: []string{"1", "18446744073709551615", "1"}, values: []string{"1", "18446744073709551615", "1"}},
		{name: "primary key check keyword", key: "REQUIRE_TABLE_PRIMARY_KEY_CHECK", raw: "ON", value: "ON", restored: "ON", shape: "keyword"},
		{name: "anonymous GTID keyword", key: "ASSIGN_GTIDS_TO_ANONYMOUS_TRANSACTIONS", raw: "LOCAL", value: "LOCAL", restored: "LOCAL", shape: "keyword"},
		{name: "privilege null", key: "PRIVILEGE_CHECKS_USER", raw: "NULL", value: "null", restored: "NULL", shape: "literal", kind: pkast.LiteralNull},
		{name: "privilege identity not AST child", key: "PRIVILEGE_CHECKS_USER", raw: "'假'@'localhost'", restored: "'假'@'localhost'", shape: "user"},
		{name: "string default", key: "MASTER_SSL_CA", raw: "DEFAULT", restored: "DEFAULT", shape: "default"},
		{name: "string default family concrete value", key: "MASTER_SSL_CA", raw: "'fake-ca'", value: "fake-ca", restored: "'fake-ca'", shape: "literal", kind: pkast.LiteralString, quote: lex.QuoteSingle},
		{name: "numeric default", key: "MASTER_CONNECT_RETRY", raw: "DEFAULT", restored: "DEFAULT", shape: "default"},
		{name: "numeric default family concrete value", key: "MASTER_CONNECT_RETRY", raw: "2.5", value: "2", restored: "2", shape: "literal", kind: pkast.LiteralInteger, text: "2.5"},
		{name: "master heartbeat default", key: "MASTER_HEARTBEAT_PERIOD", raw: "DEFAULT", restored: "DEFAULT", shape: "default"},
		{name: "master heartbeat concrete decimal", key: "MASTER_HEARTBEAT_PERIOD", raw: "0.5", value: "0.5", restored: "0.5", shape: "literal", kind: pkast.LiteralDecimal},
		{name: "Maria boolean default", key: "MASTER_SSL", raw: "DEFAULT", restored: "DEFAULT", shape: "default"},
		{name: "Maria boolean true", key: "MASTER_SSL", raw: "TRUE", value: "true", restored: "TRUE", shape: "literal", kind: pkast.LiteralBoolean},
		{name: "Maria demote boolean", key: "MASTER_DEMOTE_TO_REPLICA", raw: "FALSE", value: "false", restored: "FALSE", shape: "literal", kind: pkast.LiteralBoolean},
		{name: "Maria demote integer", key: "MASTER_DEMOTE_TO_SLAVE", raw: "2", value: "2", restored: "2", shape: "literal", kind: pkast.LiteralInteger, text: "2"},
		{name: "use GTID keyword", key: "MASTER_USE_GTID", raw: "SLAVE_POS", value: "SLAVE_POS", restored: "SLAVE_POS", shape: "keyword"},
		{name: "use GTID default", key: "MASTER_USE_GTID", raw: "DEFAULT", restored: "DEFAULT", shape: "default"},
		{name: "file string", key: "MASTER_LOG_FILE", raw: "'假''文件'", value: "假'文件", restored: "'假''文件'", shape: "literal", kind: pkast.LiteralString, quote: lex.QuoteSingle},
		{name: "master file position truncation", key: "MASTER_LOG_POS", raw: "4.5", value: "4", restored: "4", shape: "literal", kind: pkast.LiteralInteger, text: "4.5"},
		{name: "source file position exponent prefix", key: "SOURCE_LOG_POS", raw: "12e2", value: "12", restored: "12", shape: "literal", kind: pkast.LiteralInteger, text: "12e2"},
		{name: "relay file position hexadecimal", key: "RELAY_LOG_POS", raw: "0x4", value: "4", restored: "4", shape: "literal", kind: pkast.LiteralInteger, text: "0x4"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			prefix := "CHANGE MASTER TO "
			if tc.source {
				prefix = "CHANGE REPLICATION SOURCE TO "
			}
			sql := prefix + tc.key + "=" + tc.raw
			n := mustParseOne(t, sql).(*ast.ChangeMasterStmt)
			if n.Replica != tc.source || n.Options == nil || len(n.Options) != 1 || n.ConnectionName != "" || n.HasConnectionName || n.Channel != "" || n.HasChannel {
				t.Fatal("CHANGE fields changed")
			}
			opt := n.Options[0]
			assertSourceIdent(t, sql, opt.Name, tc.key, tc.key, lex.QuoteUnquoted, false)
			if raw, err := opt.Span().Slice(sql); err != nil || raw != tc.key+"="+tc.raw || opt.Text() != "" {
				t.Fatalf("option span=%q err=%v", raw, err)
			}
			valueStart := len(prefix) + len(tc.key) + 1
			valueSpan := loc.Span{Start: loc.ByteOffset(valueStart), End: loc.ByteOffset(len(sql))}
			wantEnter, wantLeave := []ast.Node{n, opt, opt.Expr}, []ast.Node{}
			switch value := opt.Expr.(type) {
			case *ast.LiteralExpr:
				if tc.shape != "literal" || value.Kind != tc.kind || value.Value != tc.value || value.Raw != tc.raw || value.Quote != tc.quote || value.Introducer != (lex.Ident{}) || value.Span() != valueSpan || value.Text() != tc.text {
					t.Fatal("literal fields changed")
				}
			case *ast.DefaultExpr:
				if tc.shape != "default" || value.Span() != loc.InvalidSpan() || value.Text() != "" {
					t.Fatal("default fields changed")
				}
			case *ast.ReplicationOptionValue:
				if value.Text() != "" {
					t.Fatal("option value Text changed")
				}
				switch tc.shape {
				case "keyword":
					if value.Keyword != tc.value || value.Values != nil || value.User != nil || value.Span() != valueSpan {
						t.Fatal("keyword fields changed")
					}
				case "user":
					if value.Keyword != "" || value.Values != nil || value.User == nil || value.User.Username != "假" || value.User.Hostname != "localhost" || value.User.CurrentUser || value.User.AuthUsername != "" || value.User.AuthHostname != "" || value.Span() != valueSpan {
						t.Fatal("identity fields changed")
					}
				case "list":
					if value.Keyword != "" || value.User != nil || value.Values == nil || len(value.Values) != len(tc.values) || value.Span() != loc.InvalidSpan() {
						t.Fatal("list defaults/nilness changed")
					}
					cursor := valueStart + 1
					for i, child := range value.Values {
						literal := child.(*ast.LiteralExpr)
						start := cursor + strings.Index(sql[cursor:], tc.items[i])
						span := loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(tc.items[i]))}
						if literal.Kind != pkast.LiteralInteger || literal.Value != tc.values[i] || literal.Raw != tc.items[i] || literal.Text() != tc.items[i] || literal.Quote != lex.QuoteUnquoted || literal.Span() != span {
							t.Fatal("list item fields/order changed")
						}
						for _, earlier := range value.Values[:i] {
							if earlier == child {
								t.Fatal("duplicate list items share mutable pointers")
							}
						}
						cursor = start + len(tc.items[i])
						wantEnter = append(wantEnter, child)
						wantLeave = append(wantLeave, child)
					}
				default:
					t.Fatalf("unexpected option value shape %q", tc.shape)
				}
			default:
				t.Fatalf("unexpected value type %T", value)
			}
			wantLeave = append(wantLeave, opt.Expr, opt, n)
			var entered, left []ast.Node
			out, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) { entered = append(entered, node); return node, false }, leave: func(node ast.Node) (ast.Node, bool) { left = append(left, node); return node, true }})
			if !ok || out != n || len(entered) != len(wantEnter) || len(left) != len(wantLeave) {
				t.Fatal("visitor result or lengths changed")
			}
			for i := range wantEnter {
				if entered[i] != wantEnter[i] || left[i] != wantLeave[i] {
					t.Fatalf("visitor pointer order %d", i)
				}
			}
			if raw, err := n.Span().Slice(sql); err != nil || raw != sql || n.Text() != sql || restoreStmt(t, n) != prefix+tc.key+"="+tc.restored {
				t.Fatal("root source or actual Restore changed")
			}
		})
	}
	t.Run("option list alias writeback skip and concrete Enter guards", func(t *testing.T) {
		n := mustParseOne(t, "CHANGE MASTER TO IGNORE_SERVER_IDS=(1,1), MASTER_HOST='fake'").(*ast.ChangeMasterStmt)
		a, b := n.Options[0], n.Options[1]
		list := a.Expr.(*ast.ReplicationOptionValue)
		if a == b || list.Values[0] == list.Values[1] {
			t.Fatal("distinct parsed pointers aliased")
		}
		assertVisitorControls(t, n, func(node ast.Node) bool { return node == list.Values[0] })
		oldChild := list.Values[0]
		newChild := &ast.DefaultExpr{}
		oldExpr := b.Expr
		newExpr := replaceLiteral(oldExpr.(*ast.LiteralExpr), "fake-replaced")
		listAlias, optionAlias := list.Values, n.Options
		if _, ok := n.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
			switch node {
			case oldChild:
				return newChild, true
			case oldExpr:
				return newExpr, true
			}
			return node, true
		}}); !ok || listAlias[0] != newChild || b.Expr != newExpr {
			t.Fatal("broad child Leave writeback lost")
		}
		replacement := *a
		if _, ok := n.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
			if node == a {
				return &replacement, true
			}
			return node, true
		}}); !ok || optionAlias[0] != &replacement || replacement.Expr != list {
			t.Fatal("option pointer/slice writeback changed")
		}
		for _, child := range []ast.Node{n, &replacement, list, newExpr} {
			wrong := &ast.DefaultExpr{}
			if _, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				if node == child {
					return wrong, false
				}
				return node, false
			}}); ok {
				t.Fatal("cross concrete Enter accepted")
			}
		}
	})
	for _, tc := range []struct{ name, sql string }{
		{name: "unchanged row format guard", sql: "CHANGE MASTER TO REQUIRE_ROW_FORMAT=2"},
		{name: "unchanged strict binary guard", sql: "CHANGE MASTER TO GTID_ONLY=2"},
		{name: "unchanged maximum delay", sql: "CHANGE MASTER TO SOURCE_DELAY=2147483648"},
		{name: "unchanged dialect intersection", sql: "CHANGE REPLICATION SOURCE TO MASTER_SSL=DEFAULT"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			if _, err := parserpkg.New().ParseOneStmt(tc.sql); err == nil {
				t.Fatal("existing replication guard disappeared")
			}
		})
	}
	t.Run("exact EOF chain and retained parser state", func(t *testing.T) {
		p := parserpkg.New()
		node, err := p.ParseOneStmt("CHANGE MASTER TO IGNORE_SERVER_IDS=(1,1), SOURCE_HOST='fake'")
		if err != nil {
			t.Fatal(err)
		}
		n := node.(*ast.ChangeMasterStmt)
		opt, slot := n.Options[0], &n.Options[0]
		list := opt.Expr.(*ast.ReplicationOptionValue)
		child, childSlot := list.Values[0], &list.Values[0]
		before, source, text := restoreStmt(t, n), n.Span(), n.Text()
		_, err = p.ParseOneStmt("CHANGE MASTER TO SOURCE_HOST=\n  ")
		if err == nil || err.Error() != "line 2 column 3 near \"\" " || reflect.TypeOf(err).String() != "*errors.withStack" {
			t.Fatalf("EOF=%T %v", err, err)
		}
		root := err
		for {
			wrapped, ok := root.(interface {
				Cause() error
				Unwrap() error
			})
			if !ok {
				break
			}
			if wrapped.Cause() != wrapped.Unwrap() || wrapped.Unwrap() == nil || wrapped.Unwrap().Error() != err.Error() {
				t.Fatal("EOF error chain changed")
			}
			root = wrapped.Unwrap()
		}
		if _, ok := root.(*mysql.Error); ok {
			t.Fatal("scanner diagnostic became native MySQL error")
		}
		if reflect.TypeOf(root).String() != "*errors.errorString" {
			t.Fatalf("EOF root=%T", root)
		}
		again, err := p.ParseOneStmt("SELECT ?, 12e2")
		if err != nil {
			t.Fatal(err)
		}
		fields := again.(*ast.SelectStmt).Fields.Items
		if fields[0].Expr.(*ast.ParamMarkerExpr).Index != 0 || fields[1].Expr.(*ast.LiteralExpr).Value != "1.2e+03" || n.Options[0] != opt || &n.Options[0] != slot || opt.Expr != list || list.Values[0] != child || &list.Values[0] != childSlot || n.Span() != source || n.Text() != text || restoreStmt(t, n) != before {
			t.Fatal("retained fields, ownership or parser modes changed")
		}
	})
}
func TestReplicationValueConstructionAlignment(t *testing.T) {
	plus := mustParseOne(t, "SELECT +1").(*ast.SelectStmt).Fields.Items[0].Expr.(*ast.UnaryOperationExpr).Op
	for _, tc := range []struct{ name, key, raw, value string }{
		{name: "primary stream", key: "REQUIRE_TABLE_PRIMARY_KEY_CHECK", raw: "stream", value: "STREAM"},
		{name: "primary on", key: "REQUIRE_TABLE_PRIMARY_KEY_CHECK", raw: "ON", value: "ON"},
		{name: "primary off", key: "REQUIRE_TABLE_PRIMARY_KEY_CHECK", raw: "OFF", value: "OFF"},
		{name: "primary generate", key: "REQUIRE_TABLE_PRIMARY_KEY_CHECK", raw: "GENERATE", value: "GENERATE"},
		{name: "anonymous GTID off", key: "ASSIGN_GTIDS_TO_ANONYMOUS_TRANSACTIONS", raw: "OFF", value: "OFF"},
		{name: "anonymous GTID local", key: "ASSIGN_GTIDS_TO_ANONYMOUS_TRANSACTIONS", raw: "local", value: "LOCAL"},
		{name: "use GTID no", key: "MASTER_USE_GTID", raw: "NO", value: "NO"},
		{name: "use GTID current", key: "MASTER_USE_GTID", raw: "CURRENT_POS", value: "CURRENT_POS"},
		{name: "use GTID slave", key: "MASTER_USE_GTID", raw: "SLAVE_POS", value: "SLAVE_POS"},
		{name: "use GTID replica", key: "MASTER_USE_GTID", raw: "REPLICA_POS", value: "REPLICA_POS"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			const prefix = "CHANGE MASTER TO "
			sql := prefix + tc.key + "=" + tc.raw
			n := mustParseOne(t, sql).(*ast.ChangeMasterStmt)
			if n.Replica || n.HasConnectionName || n.ConnectionName != "" || n.HasChannel || n.Channel != "" || n.Options == nil || len(n.Options) != 1 {
				t.Fatal("CHANGE defaults changed")
			}
			opt := n.Options[0]
			v := opt.Expr.(*ast.ReplicationOptionValue)
			span := loc.Span{Start: loc.ByteOffset(len(prefix) + len(tc.key) + 1), End: loc.ByteOffset(len(sql))}
			if v.Keyword != tc.value || v.Values != nil || v.User != nil || v.Span() != span || v.Text() != "" || opt.Text() != "" {
				t.Fatal("keyword fields, nilness or source changed")
			}
			assertSourceIdent(t, sql, opt.Name, tc.key, tc.key, lex.QuoteUnquoted, false)
			if raw, err := opt.Span().Slice(sql); err != nil || raw != tc.key+"="+tc.raw {
				t.Fatalf("option source=%q err=%v", raw, err)
			}
			wantEnter, wantLeave := []ast.Node{n, opt, v}, []ast.Node{v, opt, n}
			var entered, left []ast.Node
			out, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) { entered = append(entered, node); return node, false }, leave: func(node ast.Node) (ast.Node, bool) { left = append(left, node); return node, true }})
			if !ok || out != n || len(entered) != 3 || len(left) != 3 {
				t.Fatal("keyword visitor result changed")
			}
			for i := range wantEnter {
				if entered[i] != wantEnter[i] || left[i] != wantLeave[i] {
					t.Fatalf("keyword visitor pointer order %d", i)
				}
			}
			assertVisitorControls(t, n, func(node ast.Node) bool { return node == v })
			wrong := &ast.DefaultExpr{}
			if out, ok := v.Accept(syntaxVisitor{enter: func(ast.Node) (ast.Node, bool) { return wrong, false }}); ok || out != wrong {
				t.Fatal("keyword concrete Enter guard lost")
			}
			if raw, err := n.Span().Slice(sql); err != nil || raw != sql || n.Text() != sql || restoreStmt(t, n) != prefix+tc.key+"="+tc.value {
				t.Fatal("keyword source or Restore changed")
			}
		})
	}
	for _, tc := range []struct {
		name, key, raw, value, restored, text string
		kind                                  pkast.LiteralKind
	}{
		{name: "unsigned plus integer", key: "MASTER_PORT", raw: "3306", value: "3306", restored: "3306", text: "3306", kind: pkast.LiteralInteger},
		{name: "unsigned plus fraction truncates", key: "MASTER_LOG_POS", raw: "4.5", value: "4", restored: "4", text: "4.5", kind: pkast.LiteralInteger},
		{name: "unsigned plus exponent truncates", key: "MASTER_RETRY_COUNT", raw: "12e2", value: "12", restored: "12", text: "12e2", kind: pkast.LiteralInteger},
		{name: "unsigned plus uint64 maximum", key: "MASTER_RETRY_COUNT", raw: "18446744073709551615", value: "18446744073709551615", restored: "18446744073709551615", text: "18446744073709551615", kind: pkast.LiteralInteger},
		{name: "unsigned plus overflow saturates", key: "MASTER_RETRY_COUNT", raw: "18446744073709551616", value: "18446744073709551615", restored: "18446744073709551615", text: "18446744073709551616", kind: pkast.LiteralInteger},
		{name: "unsigned plus leading decimal point", key: "MASTER_PORT", raw: ".5", value: "0", restored: "0", text: ".5", kind: pkast.LiteralInteger},
		{name: "unsigned plus huge exponent prefix", key: "MASTER_PORT", raw: "1e9999", value: "1", restored: "1", text: "1e9999", kind: pkast.LiteralInteger},
		{name: "heartbeat plus decimal retains fraction", key: "MASTER_HEARTBEAT_PERIOD", raw: "0.001", value: "0.001", restored: "0.001", kind: pkast.LiteralDecimal},
		{name: "heartbeat plus float retains exponent", key: "MASTER_HEARTBEAT_PERIOD", raw: "1e-3", value: "1e-03", restored: "1e-03", kind: pkast.LiteralFloat},
	} {
		t.Run(tc.name, func(t *testing.T) {
			const prefix = "CHANGE MASTER 'fake-conn' TO "
			sql := prefix + tc.key + "=+" + tc.raw
			n := mustParseOne(t, sql).(*ast.ChangeMasterStmt)
			if n.Replica || !n.HasConnectionName || n.ConnectionName != "fake-conn" || n.HasChannel || n.Channel != "" || n.Options == nil || len(n.Options) != 1 {
				t.Fatal("MariaDB plus defaults changed")
			}
			opt := n.Options[0]
			u := opt.Expr.(*ast.UnaryOperationExpr)
			v := u.Expr.(*ast.LiteralExpr)
			span := loc.Span{Start: loc.ByteOffset(len(prefix) + len(tc.key) + 2), End: loc.ByteOffset(len(sql))}
			if u.Op != plus || u.Span() != loc.InvalidSpan() || u.Text() != "" || v.Kind != tc.kind || v.Value != tc.value || v.Raw != tc.raw || v.Text() != tc.text || v.Quote != lex.QuoteUnquoted || v.Introducer != (lex.Ident{}) || v.Span() != span {
				t.Fatal("plus wrapper, literal carrier or source changed")
			}
			assertSourceIdent(t, sql, opt.Name, tc.key, tc.key, lex.QuoteUnquoted, false)
			if raw, err := opt.Span().Slice(sql); err != nil || raw != tc.key+"=+"+tc.raw || opt.Text() != "" {
				t.Fatalf("plus option span=%q err=%v", raw, err)
			}
			wantEnter, wantLeave := []ast.Node{n, opt, u, v}, []ast.Node{v, u, opt, n}
			var entered, left []ast.Node
			out, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) { entered = append(entered, node); return node, false }, leave: func(node ast.Node) (ast.Node, bool) { left = append(left, node); return node, true }})
			if !ok || out != n || len(entered) != 4 || len(left) != 4 {
				t.Fatal("plus visitor result changed")
			}
			for i := range wantEnter {
				if entered[i] != wantEnter[i] || left[i] != wantLeave[i] {
					t.Fatalf("plus visitor pointer order %d", i)
				}
			}
			assertVisitorControls(t, n, func(node ast.Node) bool { return node == v })
			if raw, err := n.Span().Slice(sql); err != nil || raw != sql || n.Text() != sql || restoreStmt(t, n) != prefix+tc.key+"=+"+tc.restored {
				t.Fatal("plus source or actual Restore changed")
			}
		})
	}
	t.Run("duplicate keyword pointers and broad Leave writeback", func(t *testing.T) {
		n := mustParseOne(t, "CHANGE MASTER TO REQUIRE_TABLE_PRIMARY_KEY_CHECK=ON, REQUIRE_TABLE_PRIMARY_KEY_CHECK=ON").(*ast.ChangeMasterStmt)
		a, b := n.Options[0], n.Options[1]
		v := a.Expr.(*ast.ReplicationOptionValue)
		if a == b || a.Expr == b.Expr {
			t.Fatal("distinct keyword instances aliased")
		}
		alias := n.Options
		replacement := *a
		if _, ok := n.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
			if node == a {
				return &replacement, true
			}
			return node, true
		}}); !ok || alias[0] != &replacement || replacement.Expr != v {
			t.Fatal("option slice writeback lost")
		}
		defaultValue := &ast.DefaultExpr{}
		if _, ok := n.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
			if node == v {
				return defaultValue, true
			}
			return node, true
		}}); !ok || replacement.Expr != defaultValue {
			t.Fatal("broad ExprNode replacement rejected")
		}
		plusStmt := mustParseOne(t, "CHANGE MASTER TO MASTER_PORT=+1").(*ast.ChangeMasterStmt)
		u := plusStmt.Options[0].Expr.(*ast.UnaryOperationExpr)
		old := u.Expr
		if _, ok := plusStmt.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
			if node == old {
				return defaultValue, true
			}
			return node, true
		}}); !ok || u.Expr != defaultValue {
			t.Fatal("unary child Leave writeback lost")
		}
		for _, child := range []ast.Node{plusStmt, plusStmt.Options[0], u} {
			wrong := &ast.DefaultExpr{}
			if _, ok := plusStmt.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				if node == child {
					return wrong, false
				}
				return node, false
			}}); ok {
				t.Fatal("cross concrete Enter accepted")
			}
		}
	})
	for _, tc := range []struct {
		name, want string
		restore    func(*dformat.RestoreCtx) error
	}{
		{name: "empty replication value unsupported", want: "Invalid replication option value", restore: (&ast.ReplicationOptionValue{}).Restore},
		{name: "missing unary operand unsupported", want: "UnaryOperationExpr.Expr is nil", restore: (&ast.UnaryOperationExpr{}).Restore},
	} {
		t.Run(tc.name, func(t *testing.T) {
			var out strings.Builder
			err := tc.restore(dformat.NewRestoreCtx(dformat.DefaultRestoreFlags, &out))
			if err == nil || err.Error() != tc.want || out.Len() != 0 {
				t.Fatalf("unsupported Restore=%q err=%v", out.String(), err)
			}
		})
	}
	for _, tc := range []struct{ name, sql string }{
		{name: "quoted primary keyword rejected", sql: "CHANGE MASTER TO REQUIRE_TABLE_PRIMARY_KEY_CHECK='ON'"},
		{name: "UUID guard retained", sql: "CHANGE MASTER TO ASSIGN_GTIDS_TO_ANONYMOUS_TRANSACTIONS='fake-invalid'"},
		{name: "privilege current user guard retained", sql: "CHANGE MASTER TO PRIVILEGE_CHECKS_USER=CURRENT_USER()"},
		{name: "duplicate use GTID guard retained", sql: "CHANGE MASTER TO MASTER_USE_GTID=NO, MASTER_USE_GTID=NO"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			if _, err := parserpkg.New().ParseOneStmt(tc.sql); err == nil {
				t.Fatal("existing value guard disappeared")
			}
		})
	}
	t.Run("exact EOF with trailing whitespace", func(t *testing.T) {
		_, err := parserpkg.New().ParseOneStmt("CHANGE MASTER TO MASTER_HEARTBEAT_PERIOD=+ \n  ")
		if err == nil || err.Error() != "line 2 column 3 near \"\" " || reflect.TypeOf(err).String() != "*errors.withStack" {
			t.Fatalf("EOF=%T %v", err, err)
		}
		root := err
		for {
			wrapped, ok := root.(interface {
				Cause() error
				Unwrap() error
			})
			if !ok {
				break
			}
			if wrapped.Cause() != wrapped.Unwrap() || wrapped.Unwrap() == nil || wrapped.Unwrap().Error() != err.Error() {
				t.Fatal("EOF Cause/Unwrap chain changed")
			}
			root = wrapped.Unwrap()
		}
		if reflect.TypeOf(root).String() != "*errors.errorString" {
			t.Fatalf("EOF root=%T", root)
		}
	})
	t.Run("native float overflow error carrier", func(t *testing.T) {
		_, err := parserpkg.New().ParseOneStmt("CHANGE MASTER TO MASTER_HEARTBEAT_PERIOD=+1e309")
		const want = "ERROR 1367 (22007): Illegal double '1e309' value found during parsing"
		if err == nil || err.Error() != want || reflect.TypeOf(err).String() != "*errors.withStack" {
			t.Fatalf("native error=%T %v", err, err)
		}
		root := err
		for {
			wrapped, ok := root.(interface {
				Cause() error
				Unwrap() error
			})
			if !ok {
				break
			}
			if wrapped.Cause() != wrapped.Unwrap() || wrapped.Unwrap() == nil || wrapped.Unwrap().Error() != want {
				t.Fatal("native Cause/Unwrap chain changed")
			}
			root = wrapped.Unwrap()
		}
		native, ok := root.(*mysql.SQLError)
		if !ok || native.Code != mysql.ErrIllegalValueForType || native.Message != "Illegal double '1e309' value found during parsing" || native.State != mysql.MySQLState[mysql.ErrIllegalValueForType] {
			t.Fatalf("native root=%T", root)
		}
	})
	t.Run("retained value after parser failure and success", func(t *testing.T) {
		p := parserpkg.New()
		node, err := p.ParseOneStmt("CHANGE MASTER '假' TO MASTER_LOG_POS=+4.5")
		if err != nil {
			t.Fatal(err)
		}
		n := node.(*ast.ChangeMasterStmt)
		opt, slot := n.Options[0], &n.Options[0]
		u := opt.Expr.(*ast.UnaryOperationExpr)
		child := u.Expr
		before, source, text := restoreStmt(t, n), n.Span(), n.Text()
		literal := child.(*ast.LiteralExpr)
		start := strings.LastIndex(text, "4.5")
		if n.ConnectionName != "假" || !n.HasConnectionName || literal.Span() != (loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(len(text))}) || literal.Raw != "4.5" || literal.Value != "4" || literal.Text() != "4.5" || u.Op != plus || u.Span() != loc.InvalidSpan() {
			t.Fatal("multibyte source offsets or native plus fields changed")
		}
		assertSourceIdent(t, text, opt.Name, "MASTER_LOG_POS", "MASTER_LOG_POS", lex.QuoteUnquoted, false)
		if _, err := p.ParseOneStmt("CHANGE MASTER TO MASTER_HEARTBEAT_PERIOD=+1e309"); err == nil {
			t.Fatal("float overflow accepted")
		}
		again, err := p.ParseOneStmt("SELECT ?, 12e2")
		if err != nil {
			t.Fatal(err)
		}
		fields := again.(*ast.SelectStmt).Fields.Items
		if fields[0].Expr.(*ast.ParamMarkerExpr).Index != 0 || fields[1].Expr.(*ast.LiteralExpr).Value != "1.2e+03" || n.Options[0] != opt || &n.Options[0] != slot || opt.Expr != u || u.Expr != child || n.Span() != source || n.Text() != text || restoreStmt(t, n) != before {
			t.Fatal("retained source/ownership or parser state changed")
		}
	})
}
func TestResetConstructionAlignment(t *testing.T) {
	for _, tc := range []struct {
		name, sql, want, argument, channel, text string
		kind                                     ast.ResetStmtType
		all, hasChannel, ifExists                bool
		parts                                    int
	}{
		{name: "master", sql: "RESET MASTER", want: "RESET MASTER", kind: ast.ResetMaster},
		{name: "master zero", sql: "RESET MASTER TO 0", want: "RESET MASTER TO 0", argument: "0", kind: ast.ResetMaster},
		{name: "master uint64", sql: "RESET MASTER TO 18446744073709551615", want: "RESET MASTER TO 18446744073709551615", argument: "18446744073709551615", kind: ast.ResetMaster},
		{name: "slave absent channel", sql: "RESET SLAVE", want: "RESET SLAVE", kind: ast.ResetSlave},
		{name: "slave explicit empty channel", sql: "RESET SLAVE ALL FOR CHANNEL ''", want: "RESET SLAVE ALL FOR CHANNEL ''", kind: ast.ResetSlave, all: true, hasChannel: true},
		{name: "replica absent channel", sql: "RESET REPLICA", want: "RESET REPLICA", kind: ast.ResetReplica},
		{name: "replica channel", sql: "RESET REPLICA ALL FOR CHANNEL '通道'", want: "RESET REPLICA ALL FOR CHANNEL '通道'", kind: ast.ResetReplica, all: true, hasChannel: true, channel: "通道"},
		{name: "binary logs", sql: "RESET BINARY LOGS AND GTIDS", want: "RESET BINARY LOGS AND GTIDS", kind: ast.ResetBinaryLogsAndGTIDs},
		{name: "binary logs uint64", sql: "RESET BINARY LOGS AND GTIDS TO 18446744073709551615", want: "RESET BINARY LOGS AND GTIDS TO 18446744073709551615", argument: "18446744073709551615", kind: ast.ResetBinaryLogsAndGTIDs},
		{name: "query cache", sql: "RESET QUERY CACHE", want: "RESET QUERY CACHE", kind: ast.ResetQueryCache},
		{name: "persist all", sql: "RESET PERSIST", want: "RESET PERSIST", kind: ast.ResetPersist},
		{name: "persist quoted", sql: "RESET PERSIST `变``量`", want: "RESET PERSIST `变``量`", kind: ast.ResetPersist, parts: 1},
		{name: "persist if exists dotted", sql: "RESET PERSIST IF EXISTS `域`.`变量`", want: "RESET PERSIST IF EXISTS `域`.`变量`", kind: ast.ResetPersist, parts: 2, ifExists: true, text: "/*前*/ RESET PERSIST IF EXISTS `域`.`变量`"},
		{name: "persist default dotted", sql: "RESET PERSIST DEFAULT.`变量`", want: "RESET PERSIST DEFAULT.`变量`", kind: ast.ResetPersist, parts: 2, text: "/*前*/ RESET PERSIST DEFAULT.`变量`"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parserpkg.New()
			sql := "/*前*/ " + tc.sql + " ;"
			wantText := sql
			if tc.text != "" {
				wantText = tc.text
			}
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			n := stmt.(*ast.ResetStmt)
			if n.Tp != tc.kind || n.Options != nil || n.All != tc.all || n.Channel != tc.channel || n.HasChannel != tc.hasChannel || n.IfExists != tc.ifExists || len(n.PersistName.Parts) != tc.parts {
				t.Fatalf("RESET fields = %#v", n)
			}
			if tc.argument == "" {
				if n.Args != nil {
					t.Fatal("absent arguments became non-nil")
				}
			} else {
				if len(n.Args) != 1 || n.Args[0].(*ast.LiteralExpr).Value != tc.argument {
					t.Fatalf("arguments = %#v", n.Args)
				}
				if raw, err := n.Args[0].Span().Slice(sql); err != nil || raw != tc.argument {
					t.Fatalf("argument span = %q/%v", raw, err)
				}
			}
			for _, ident := range n.PersistName.Parts {
				if raw, err := ident.Span.Slice(sql); err != nil || raw != ident.Raw || !ident.Present() {
					t.Fatalf("persist identifier = %#v/%v", ident, err)
				}
			}
			if tc.name == "persist quoted" {
				assertSourceIdent(t, sql, n.PersistName.Parts[0], "变`量", "`变``量`", lex.QuoteBacktick, true)
			}
			if raw, err := n.Span().Slice(sql); err != nil || raw != tc.sql {
				t.Fatalf("root span = %q/%v", raw, err)
			}
			if got := restoreStmt(t, n); got != tc.want {
				t.Fatalf("Restore = %q, want %q", got, tc.want)
			}
			entered, left := 0, 0
			if _, ok := n.Accept(syntaxVisitor{enter: func(x ast.Node) (ast.Node, bool) { entered++; return x, true }, leave: func(x ast.Node) (ast.Node, bool) { left++; return x, true }}); !ok || entered != 1 || left != 1 {
				t.Fatal("root skip/Leave contract changed")
			}
			if _, ok := n.Accept(syntaxVisitor{enter: func(ast.Node) (ast.Node, bool) { return &ast.ReturnStmt{}, true }}); ok {
				t.Fatal("cross-type Enter accepted")
			}
			text, span := strings.Clone(n.Text()), n.Span()
			if _, err := p.ParseOneStmt("RESET"); err == nil {
				t.Fatal("accepted incomplete RESET")
			}
			if _, err := p.ParseOneStmt("RESET MASTER"); err != nil {
				t.Fatal(err)
			}
			if n.Text() != text || text != wantText || n.Span() != span || restoreStmt(t, n) != tc.want {
				t.Fatal("reuse changed retained RESET")
			}
		})
	}
	t.Run("duplicate options ownership and visitor", func(t *testing.T) {
		n := mustParseOne(t, "RESET MASTER TO 1, MASTER TO 1, QUERY CACHE").(*ast.ResetStmt)
		if len(n.Options) != 3 || n.Args != nil || n.Options[0] == n.Options[1] || &n.Options[0].Args[0] == &n.Options[1].Args[0] || n.Options[0].Args[0] == n.Options[1].Args[0] {
			t.Fatal("options or argument slices share ownership")
		}
		if got := restoreStmt(t, n); got != "RESET MASTER TO 1, MASTER TO 1, QUERY CACHE" {
			t.Fatal(got)
		}
		first, second := n.Options[0], n.Options[1]
		var seen []ast.Node
		if _, ok := n.Accept(syntaxVisitor{enter: func(x ast.Node) (ast.Node, bool) { seen = append(seen, x); return x, false }}); !ok || !reflect.DeepEqual(seen, []ast.Node{n, first, first.Args[0], second, second.Args[0], n.Options[2]}) {
			t.Fatalf("Visitor = %#v/%v", seen, ok)
		}
		old := first.Args[0]
		replacement := &ast.ColumnRef{}
		if _, ok := n.Accept(syntaxVisitor{leave: func(x ast.Node) (ast.Node, bool) {
			if x == old {
				return replacement, true
			}
			return x, true
		}}); !ok || first.Args[0] != replacement || second.Args[0] == replacement {
			t.Fatal("ExprNode Leave writeback changed ownership")
		}
		if _, ok := n.Accept(syntaxVisitor{leave: func(x ast.Node) (ast.Node, bool) {
			if x == second {
				return &ast.ReturnStmt{}, true
			}
			return x, true
		}}); ok || n.Options[1] != second {
			t.Fatal("incompatible option accepted")
		}
	})
	t.Run("native missing reset option", func(t *testing.T) {
		_, err := parserpkg.New().ParseOneStmt("RESET")
		if err == nil || err.Error() != "line 1 column 5 near \"\" " || reflect.TypeOf(err).String() != "*errors.withStack" {
			t.Fatalf("diagnostic = %T/%v", err, err)
		}
		carrier, ok := err.(interface {
			Cause() error
			Unwrap() error
		})
		if !ok || carrier.Cause() != carrier.Unwrap() || reflect.TypeOf(carrier.Cause()).String() != "*errors.errorString" || carrier.Cause().Error() != err.Error() {
			t.Fatalf("carrier = %T/%v", err, err)
		}
	})
}
func TestBinaryLogConstructionAlignment(t *testing.T) {
	for _, tc := range []struct {
		name, sql, want, value, text string
		binary                       bool
	}{
		{name: "purge binary", sql: "PURGE BINARY LOGS", want: "PURGE BINARY LOGS", binary: true, text: "/*前*/ PURGE BINARY LOGS"},
		{name: "purge master", sql: "PURGE MASTER LOGS", want: "PURGE MASTER LOGS", text: "/*前*/ PURGE MASTER LOGS"},
		{name: "binlog empty", sql: "BINLOG ''", want: "BINLOG ''", text: "/*前*/ BINLOG ''"},
		{name: "binlog decoded multibyte", sql: "BINLOG '日''志'", want: "BINLOG '日''志'", value: "日'志", text: "/*前*/ BINLOG '日''志'"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parserpkg.New()
			sql := "/*前*/ " + tc.sql + " ;"
			wantText := sql
			if tc.text != "" {
				wantText = tc.text
			}
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			switch n := stmt.(type) {
			case *ast.PurgeStmt:
				if n.Binary != tc.binary {
					t.Fatalf("Binary = %v", n.Binary)
				}
			case *ast.BinlogStmt:
				if n.Str != tc.value {
					t.Fatalf("Str = %q", n.Str)
				}
			default:
				t.Fatalf("statement = %T", stmt)
			}
			if raw, err := stmt.Span().Slice(sql); err != nil || raw != tc.sql {
				t.Fatalf("span = %q/%v", raw, err)
			}
			if got := restoreStmt(t, stmt); got != tc.want {
				t.Fatalf("Restore = %q, want %q", got, tc.want)
			}
			entered, left := 0, 0
			if _, ok := stmt.Accept(syntaxVisitor{enter: func(x ast.Node) (ast.Node, bool) {
				entered++
				if x != stmt {
					t.Fatalf("unexpected child %T", x)
				}
				return x, true
			}, leave: func(x ast.Node) (ast.Node, bool) { left++; return x, true }}); !ok || entered != 1 || left != 1 {
				t.Fatal("leaf Visitor changed")
			}
			if _, ok := stmt.Accept(syntaxVisitor{enter: func(ast.Node) (ast.Node, bool) { return &ast.ReturnStmt{}, false }}); ok {
				t.Fatal("cross-type Enter accepted")
			}
			text, span := strings.Clone(stmt.Text()), stmt.Span()
			if _, err := p.ParseOneStmt("BINLOG"); err == nil {
				t.Fatal("accepted missing payload")
			}
			if _, err := p.ParseOneStmt("BINLOG 'later'"); err != nil {
				t.Fatal(err)
			}
			if stmt.Text() != text || text != wantText || stmt.Span() != span || restoreStmt(t, stmt) != tc.want {
				t.Fatal("reuse changed retained statement")
			}
		})
	}
	t.Run("purge target unsupported by frozen grammar", func(t *testing.T) {
		if _, err := parserpkg.New().ParseOneStmt("PURGE BINARY LOGS TO 'x'"); err == nil {
			t.Fatal("unexpected PURGE target support")
		}
	})
	t.Run("native missing binlog payload", func(t *testing.T) {
		_, err := parserpkg.New().ParseOneStmt("BINLOG")
		if err == nil || err.Error() != "line 1 column 6 near \"\" " || reflect.TypeOf(err).String() != "*errors.withStack" {
			t.Fatalf("diagnostic = %T/%v", err, err)
		}
		carrier, ok := err.(interface {
			Cause() error
			Unwrap() error
		})
		if !ok || carrier.Cause() != carrier.Unwrap() || reflect.TypeOf(carrier.Cause()).String() != "*errors.errorString" || carrier.Cause().Error() != err.Error() {
			t.Fatalf("carrier = %T/%v", err, err)
		}
	})
}
func TestHandlerConstructionAlignment(t *testing.T) {
	for _, tc := range []struct {
		name, sql, want, alias, index, count, offset, text string
		kind                                               ast.HandlerStmtType
		direction                                          ast.HandlerReadDirection
		op                                                 pkast.Operator
		values                                             int
		where                                              bool
	}{
		{name: "open defaults", sql: "HANDLER `t` OPEN", want: "HANDLER `t` OPEN", kind: ast.HandlerOpen},
		{name: "open bare alias", sql: "HANDLER `t` OPEN `h`", want: "HANDLER `t` OPEN AS `h`", alias: "h", kind: ast.HandlerOpen, text: "/*前*/ HANDLER `t` OPEN `h`"},
		{name: "open quoted alias", sql: "HANDLER `库`.`表` OPEN AS `游``标`", want: "HANDLER `库`.`表` OPEN AS `游``标`", alias: "游`标", kind: ast.HandlerOpen, text: "/*前*/ HANDLER `库`.`表` OPEN AS `游``标`"},
		{name: "close quoted", sql: "HANDLER `游``标` CLOSE", want: "HANDLER `游``标` CLOSE", kind: ast.HandlerClose, text: "/*前*/ HANDLER `游``标` CLOSE"},
		{name: "primary first", sql: "HANDLER `t` READ FIRST", want: "HANDLER `t` READ FIRST", kind: ast.HandlerRead, direction: ast.HandlerReadFirst},
		{name: "primary next zero limit", sql: "HANDLER `t` READ NEXT WHERE 1 LIMIT 0", want: "HANDLER `t` READ NEXT WHERE 1 LIMIT 0", kind: ast.HandlerRead, direction: ast.HandlerReadNext, where: true, count: "0"},
		{name: "index first count", sql: "HANDLER `t` READ `i` FIRST LIMIT 7", want: "HANDLER `t` READ `i` FIRST LIMIT 7", kind: ast.HandlerRead, direction: ast.HandlerReadFirst, index: "i", count: "7"},
		{name: "index next comma limit", sql: "HANDLER `t` READ `i` NEXT LIMIT 2, 7", want: "HANDLER `t` READ `i` NEXT LIMIT 2,7", kind: ast.HandlerRead, direction: ast.HandlerReadNext, index: "i", offset: "2", count: "7", text: "/*前*/ HANDLER `t` READ `i` NEXT LIMIT 2, 7"},
		{name: "index prev offset limit", sql: "HANDLER `t` READ `i` PREV LIMIT 7 OFFSET 2", want: "HANDLER `t` READ `i` PREV LIMIT 2,7", kind: ast.HandlerRead, direction: ast.HandlerReadPrev, index: "i", offset: "2", count: "7", text: "/*前*/ HANDLER `t` READ `i` PREV LIMIT 7 OFFSET 2"},
		{name: "index last", sql: "HANDLER `t` READ `i` LAST", want: "HANDLER `t` READ `i` LAST", kind: ast.HandlerRead, direction: ast.HandlerReadLast, index: "i"},
		{name: "comparison equal duplicate values", sql: "HANDLER `t` READ `i` = (1, 1)", want: "HANDLER `t` READ `i` = (1, 1)", kind: ast.HandlerRead, index: "i", op: pkast.OperatorEQ, values: 2},
		{name: "comparison ge", sql: "HANDLER `t` READ `i` >= (1)", want: "HANDLER `t` READ `i` >= (1)", kind: ast.HandlerRead, index: "i", op: pkast.OperatorGE, values: 1},
		{name: "comparison le", sql: "HANDLER `t` READ `i` <= (1)", want: "HANDLER `t` READ `i` <= (1)", kind: ast.HandlerRead, index: "i", op: pkast.OperatorLE, values: 1},
		{name: "comparison gt", sql: "HANDLER `t` READ `i` > (1)", want: "HANDLER `t` READ `i` > (1)", kind: ast.HandlerRead, index: "i", op: pkast.OperatorGT, values: 1},
		{name: "comparison lt filter", sql: "HANDLER `t` READ `i` < (1) WHERE 1 LIMIT 3", want: "HANDLER `t` READ `i` < (1) WHERE 1 LIMIT 3", kind: ast.HandlerRead, index: "i", op: pkast.OperatorLT, values: 1, where: true, count: "3"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parserpkg.New()
			sql := "/*前*/ " + tc.sql + " ;"
			wantText := sql
			if tc.text != "" {
				wantText = tc.text
			}
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			n := stmt.(*ast.HandlerStmt)
			if n.Tp != tc.kind || n.Table == nil || n.Direction != tc.direction || n.Op != tc.op || n.Alias.Name != tc.alias || n.Index.Name != tc.index || len(n.Values) != tc.values || (n.Where != nil) != tc.where || (n.Limit != nil) != (tc.count != "") {
				t.Fatalf("HANDLER = %#v", n)
			}
			if n.Values != nil && tc.values == 0 {
				t.Fatal("absent comparison values became non-nil")
			}
			if tc.values == 2 && (n.Values[0] == n.Values[1] || &n.Values[0] == &n.Values[1]) {
				t.Fatal("duplicate values share ownership")
			}
			if tc.alias == "" && n.Alias.Span.Valid() || tc.index == "" && n.Index.Span.Valid() {
				t.Fatal("absent identifier span became valid")
			}
			for _, part := range n.Table.Name.Parts {
				if raw, err := part.Span.Slice(sql); err != nil || raw != part.Raw {
					t.Fatalf("table identifier = %#v/%v", part, err)
				}
			}
			if tc.name == "open quoted alias" {
				assertSourceIdent(t, sql, n.Alias, "游`标", "`游``标`", lex.QuoteBacktick, true)
			}
			if n.Limit != nil {
				if n.Limit.Count.(*ast.LiteralExpr).Value != tc.count || (n.Limit.Offset != nil) != (tc.offset != "") {
					t.Fatalf("limit = %#v", n.Limit)
				}
				if tc.offset != "" && (n.Limit.Offset.(*ast.LiteralExpr).Value != tc.offset || n.Limit.Offset == n.Limit.Count) {
					t.Fatal("offset value/ownership changed")
				}
				if raw, err := n.Limit.Span().Slice(sql); err != nil || !strings.HasPrefix(raw, "LIMIT ") {
					t.Fatalf("limit span = %q/%v", raw, err)
				}
			}
			if raw, err := n.Span().Slice(sql); err != nil || raw != tc.sql {
				t.Fatalf("root span = %q/%v", raw, err)
			}
			if got := restoreStmt(t, n); got != tc.want {
				t.Fatalf("Restore = %q, want %q", got, tc.want)
			}
			entered, left := 0, 0
			if _, ok := n.Accept(syntaxVisitor{enter: func(x ast.Node) (ast.Node, bool) { entered++; return x, true }, leave: func(x ast.Node) (ast.Node, bool) { left++; return x, true }}); !ok || entered != 1 || left != 1 {
				t.Fatal("skip/Leave contract changed")
			}
			if _, ok := n.Accept(syntaxVisitor{enter: func(ast.Node) (ast.Node, bool) { return &ast.ReturnStmt{}, true }}); ok {
				t.Fatal("cross-type Enter accepted")
			}
			text, span := strings.Clone(n.Text()), n.Span()
			if _, err := p.ParseOneStmt("HANDLER"); err == nil {
				t.Fatal("accepted incomplete HANDLER")
			}
			if _, err := p.ParseOneStmt("HANDLER t READ FIRST"); err != nil {
				t.Fatal(err)
			}
			if n.Text() != text || text != wantText || n.Span() != span || restoreStmt(t, n) != tc.want {
				t.Fatal("reuse changed retained HANDLER")
			}
		})
	}
	t.Run("visitor concrete order broad writeback and rejection", func(t *testing.T) {
		n := mustParseOne(t, "HANDLER t READ i = (1, 2) WHERE 3 LIMIT 4, 5").(*ast.HandlerStmt)
		first, second, where := n.Values[0], n.Values[1], n.Where
		var seen []ast.Node
		want := []ast.Node{n, n.Table, first, second, where, n.Limit, n.Limit.Count, n.Limit.Offset}
		if _, ok := n.Accept(syntaxVisitor{enter: func(x ast.Node) (ast.Node, bool) { seen = append(seen, x); return x, false }}); !ok || !reflect.DeepEqual(seen, want) {
			t.Fatalf("Visitor = %#v/%v", seen, ok)
		}
		replacement := &ast.ColumnRef{}
		if _, ok := n.Accept(syntaxVisitor{leave: func(x ast.Node) (ast.Node, bool) {
			if x == first {
				return replacement, true
			}
			return x, true
		}}); !ok || n.Values[0] != replacement || n.Values[1] != second || n.Where != where {
			t.Fatal("broad ExprNode Leave writeback changed ownership")
		}
		table := n.Table
		if _, ok := n.Accept(syntaxVisitor{leave: func(x ast.Node) (ast.Node, bool) {
			if x == table {
				return &ast.ReturnStmt{}, true
			}
			return x, true
		}}); ok || n.Table != table {
			t.Fatal("incompatible table accepted")
		}
	})
	t.Run("native grammar constraints", func(t *testing.T) {
		for _, sql := range []string{"HANDLER t READ PREV", "HANDLER t READ i != (1)", "HANDLER t READ i = ()", "HANDLER t READ FIRST LIMIT -1"} {
			if _, err := parserpkg.New().ParseOneStmt(sql); err == nil {
				t.Fatalf("accepted %q", sql)
			}
		}
	})
	t.Run("unsupported manual direction and operator restore", func(t *testing.T) {
		n := mustParseOne(t, "HANDLER t READ FIRST").(*ast.HandlerStmt)
		n.Direction = ast.HandlerReadPrev
		var out strings.Builder
		err := n.Restore(dformat.NewRestoreCtx(dformat.DefaultRestoreFlags, &out))
		if err == nil || err.Error() != "restore HandlerStmt: primary key reads only support FIRST and NEXT" {
			t.Fatalf("direction Restore = %v", err)
		}
		n = mustParseOne(t, "HANDLER t READ i = (1)").(*ast.HandlerStmt)
		n.Op = pkast.Operator(-1)
		out.Reset()
		err = n.Restore(dformat.NewRestoreCtx(dformat.DefaultRestoreFlags, &out))
		if err == nil || err.Error() != "restore HandlerStmt: operator not supported by HANDLER READ" {
			t.Fatalf("operator Restore = %v", err)
		}
	})
	t.Run("native missing handler table", func(t *testing.T) {
		_, err := parserpkg.New().ParseOneStmt("HANDLER")
		if err == nil || err.Error() != "line 1 column 7 near \"\" " || reflect.TypeOf(err).String() != "*errors.withStack" {
			t.Fatalf("diagnostic = %T/%v", err, err)
		}
		carrier, ok := err.(interface {
			Cause() error
			Unwrap() error
		})
		if !ok || carrier.Cause() != carrier.Unwrap() || reflect.TypeOf(carrier.Cause()).String() != "*errors.errorString" || carrier.Cause().Error() != err.Error() {
			t.Fatalf("carrier = %T/%v", err, err)
		}
	})
}
func TestIndexCacheConstructionAlignment(t *testing.T) {
	for _, tc := range []struct {
		name, sql, want, text       string
		load, partitionAll, ignore  bool
		tables, indexes, partitions int
		target                      ast.CacheIndexTargetType
	}{
		{name: "cache absent indexes", sql: "CACHE INDEX `t` IN DEFAULT", want: "CACHE INDEX `t` IN DEFAULT", tables: 1, indexes: -1, partitions: -1, target: ast.CacheIndexDefaultTarget, text: "/*前*/ CACHE INDEX `t` IN DEFAULT"},
		{name: "cache explicit empty", sql: "CACHE INDEX `t` KEY () IN DEFAULT", want: "CACHE INDEX `t` INDEX () IN DEFAULT", tables: 1, partitions: -1, target: ast.CacheIndexDefaultTarget, text: "/*前*/ CACHE INDEX `t` KEY () IN DEFAULT"},
		{name: "cache duplicate indexes quoted target", sql: "CACHE INDEX `t` INDEX (`索``引`, `索``引`) IN `default`", want: "CACHE INDEX `t` INDEX (`索``引`, `索``引`) IN `default`", tables: 1, indexes: 2, partitions: -1, target: ast.CacheIndexIdentifierTarget, text: "/*前*/ CACHE INDEX `t` INDEX (`索``引`, `索``引`) IN `default`"},
		{name: "cache duplicate tables", sql: "CACHE INDEX `t`, `t` IN ``", want: "CACHE INDEX `t`, `t` IN ``", tables: 2, indexes: -1, partitions: -1, target: ast.CacheIndexIdentifierTarget, text: "/*前*/ CACHE INDEX `t`, `t` IN ``"},
		{name: "cache partition all", sql: "CACHE INDEX `t` PARTITION (ALL) INDEX () IN DEFAULT", want: "CACHE INDEX `t` PARTITION (ALL) INDEX () IN DEFAULT", tables: 1, partitionAll: true, target: ast.CacheIndexDefaultTarget, text: "/*前*/ CACHE INDEX `t` PARTITION (ALL) INDEX () IN DEFAULT"},
		{name: "cache named partitions", sql: "CACHE INDEX `表` PARTITION (`分区`, `分区`) IN `缓存`", want: "CACHE INDEX `表` PARTITION(`分区`, `分区`) IN `缓存`", tables: 1, indexes: -1, partitions: 2, target: ast.CacheIndexIdentifierTarget, text: "/*前*/ CACHE INDEX `表` PARTITION (`分区`, `分区`) IN `缓存`"},
		{name: "load absent indexes", sql: "LOAD INDEX INTO CACHE `t`", want: "LOAD INDEX INTO CACHE `t`", load: true, tables: 1, indexes: -1, partitions: -1},
		{name: "load explicit empty", sql: "LOAD INDEX INTO CACHE `t` INDEX ()", want: "LOAD INDEX INTO CACHE `t` INDEX ()", load: true, tables: 1, partitions: -1},
		{name: "load duplicate indexes ignore", sql: "LOAD INDEX INTO CACHE `t` KEY (`i`, `i`) IGNORE LEAVES", want: "LOAD INDEX INTO CACHE `t` INDEX (`i`, `i`) IGNORE LEAVES", load: true, tables: 1, indexes: 2, partitions: -1, ignore: true},
		{name: "load duplicate tables", sql: "LOAD INDEX INTO CACHE `t`, `t`", want: "LOAD INDEX INTO CACHE `t`, `t`", load: true, tables: 2, indexes: -1, partitions: -1},
		{name: "load partition all", sql: "LOAD INDEX INTO CACHE `t` PARTITION (ALL) IGNORE LEAVES", want: "LOAD INDEX INTO CACHE `t` PARTITION (ALL) IGNORE LEAVES", load: true, tables: 1, indexes: -1, partitionAll: true, ignore: true, text: "/*前*/ LOAD INDEX INTO CACHE `t` PARTITION (ALL) IGNORE LEAVES"},
		{name: "load named partitions", sql: "LOAD INDEX INTO CACHE `表` PARTITION (`分区`, `分区`) INDEX ()", want: "LOAD INDEX INTO CACHE `表` PARTITION(`分区`, `分区`) INDEX ()", load: true, tables: 1, partitions: 2},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parserpkg.New()
			sql := "/*前*/ " + tc.sql + " ;"
			wantText := sql
			if tc.text != "" {
				wantText = tc.text
			}
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			var table *ast.TableName
			var indexes []lex.Ident
			var entry ast.Node
			var all, ignore bool
			switch n := stmt.(type) {
			case *ast.CacheIndexStmt:
				if tc.load || len(n.Tables) != tc.tables || n.Target == nil || n.Target.Kind != tc.target {
					t.Fatalf("CACHE = %#v", n)
				}
				if tc.target == ast.CacheIndexDefaultTarget && (n.Target.Name.Present() || n.Target.Name.Span.Valid()) {
					t.Fatal("DEFAULT acquired identifier")
				}
				if tc.target == ast.CacheIndexIdentifierTarget && !n.Target.Name.Present() {
					t.Fatal("quoted target absent")
				}
				if tc.tables == 2 && (n.Tables[0] == n.Tables[1] || n.Tables[0].Table == n.Tables[1].Table || &n.Tables[0].Table.Name.Parts[0] == &n.Tables[1].Table.Name.Parts[0]) {
					t.Fatal("duplicate tables share ownership")
				}
				table, indexes, all, entry = n.Tables[0].Table, n.Tables[0].IndexNames, n.Tables[0].PartitionAll, n.Tables[0]
			case *ast.LoadIndexStmt:
				if !tc.load || len(n.Tables) != tc.tables {
					t.Fatalf("LOAD INDEX = %#v", n)
				}
				if tc.tables == 2 && (n.Tables[0] == n.Tables[1] || n.Tables[0].Table == n.Tables[1].Table || &n.Tables[0].Table.Name.Parts[0] == &n.Tables[1].Table.Name.Parts[0]) {
					t.Fatal("duplicate tables share ownership")
				}
				table, indexes, all, ignore, entry = n.Tables[0].Table, n.Tables[0].IndexNames, n.Tables[0].PartitionAll, n.Tables[0].IgnoreLeaves, n.Tables[0]
			default:
				t.Fatalf("statement = %T", stmt)
			}
			if all != tc.partitionAll || ignore != tc.ignore {
				t.Fatal("partition/ignore flags changed")
			}
			if tc.indexes < 0 {
				if indexes != nil {
					t.Fatal("omitted index list became non-nil")
				}
			} else if indexes == nil || len(indexes) != tc.indexes {
				t.Fatalf("indexes = %#v", indexes)
			}
			if tc.partitions < 0 {
				if table.PartitionNames != nil {
					t.Fatal("omitted partitions became non-nil")
				}
			} else if table.PartitionNames == nil || len(table.PartitionNames) != tc.partitions {
				t.Fatalf("partitions = %#v", table.PartitionNames)
			}
			for _, ident := range append(append([]lex.Ident{}, indexes...), table.PartitionNames...) {
				if raw, err := ident.Span.Slice(sql); err != nil || raw != ident.Raw {
					t.Fatalf("identifier = %#v/%v", ident, err)
				}
			}
			if tc.name == "cache duplicate indexes quoted target" {
				assertSourceIdent(t, sql, indexes[0], "索`引", "`索``引`", lex.QuoteBacktick, false)
			}
			if tc.partitions >= 0 {
				if raw, err := table.Span().Slice(sql); err != nil || !strings.Contains(raw, "PARTITION") {
					t.Fatalf("extended table span = %q/%v", raw, err)
				}
			}
			if !entry.Span().Valid() {
				t.Fatal("entry has no span")
			}
			if raw, err := stmt.Span().Slice(sql); err != nil || raw != tc.sql {
				t.Fatalf("root span = %q/%v", raw, err)
			}
			if got := restoreStmt(t, stmt); got != tc.want {
				t.Fatalf("Restore = %q, want %q", got, tc.want)
			}
			entered, left := 0, 0
			if _, ok := stmt.Accept(syntaxVisitor{enter: func(x ast.Node) (ast.Node, bool) { entered++; return x, true }, leave: func(x ast.Node) (ast.Node, bool) { left++; return x, true }}); !ok || entered != 1 || left != 1 {
				t.Fatal("root skip/Leave changed")
			}
			if _, ok := stmt.Accept(syntaxVisitor{enter: func(ast.Node) (ast.Node, bool) { return &ast.ReturnStmt{}, true }}); ok {
				t.Fatal("cross-type Enter accepted")
			}
			text, span := strings.Clone(stmt.Text()), stmt.Span()
			if _, err := p.ParseOneStmt("CACHE INDEX"); err == nil {
				t.Fatal("accepted incomplete CACHE INDEX")
			}
			if _, err := p.ParseOneStmt("LOAD INDEX INTO CACHE later"); err != nil {
				t.Fatal(err)
			}
			if stmt.Text() != text || text != wantText || stmt.Span() != span || restoreStmt(t, stmt) != tc.want {
				t.Fatal("reuse changed retained index statement")
			}
		})
	}
	t.Run("cache visitor order concrete writeback and rejection", func(t *testing.T) {
		n := mustParseOne(t, "CACHE INDEX t, t IN DEFAULT").(*ast.CacheIndexStmt)
		first, second, target := n.Tables[0], n.Tables[1], n.Target
		var seen []ast.Node
		if _, ok := n.Accept(syntaxVisitor{enter: func(x ast.Node) (ast.Node, bool) { seen = append(seen, x); return x, false }}); !ok || !reflect.DeepEqual(seen, []ast.Node{n, first, first.Table, second, second.Table, target}) {
			t.Fatalf("Visitor = %#v/%v", seen, ok)
		}
		replacement := *first.Table
		old := first.Table
		if _, ok := n.Accept(syntaxVisitor{leave: func(x ast.Node) (ast.Node, bool) {
			if x == old {
				return &replacement, true
			}
			return x, true
		}}); !ok || first.Table != &replacement || second.Table == &replacement {
			t.Fatal("concrete table writeback changed ownership")
		}
		if _, ok := n.Accept(syntaxVisitor{leave: func(x ast.Node) (ast.Node, bool) {
			if x == target {
				return &ast.ReturnStmt{}, true
			}
			return x, true
		}}); ok || n.Target != target {
			t.Fatal("incompatible target accepted")
		}
	})
	t.Run("load visitor order entry writeback and rejection", func(t *testing.T) {
		n := mustParseOne(t, "LOAD INDEX INTO CACHE t, t").(*ast.LoadIndexStmt)
		first, second := n.Tables[0], n.Tables[1]
		var seen []ast.Node
		if _, ok := n.Accept(syntaxVisitor{enter: func(x ast.Node) (ast.Node, bool) { seen = append(seen, x); return x, false }}); !ok || !reflect.DeepEqual(seen, []ast.Node{n, first, first.Table, second, second.Table}) {
			t.Fatalf("Visitor = %#v/%v", seen, ok)
		}
		replacement := *first
		if _, ok := n.Accept(syntaxVisitor{leave: func(x ast.Node) (ast.Node, bool) {
			if x == first {
				return &replacement, true
			}
			return x, true
		}}); !ok || n.Tables[0] != &replacement || n.Tables[1] != second {
			t.Fatal("entry Leave writeback lost")
		}
		if _, ok := n.Accept(syntaxVisitor{leave: func(x ast.Node) (ast.Node, bool) {
			if x == second {
				return &ast.ReturnStmt{}, true
			}
			return x, true
		}}); ok || n.Tables[1] != second {
			t.Fatal("incompatible entry accepted")
		}
	})
	t.Run("native missing cache table", func(t *testing.T) {
		_, err := parserpkg.New().ParseOneStmt("CACHE INDEX")
		if err == nil || err.Error() != "line 1 column 11 near \"\" " || reflect.TypeOf(err).String() != "*errors.withStack" {
			t.Fatalf("diagnostic = %T/%v", err, err)
		}
		carrier, ok := err.(interface {
			Cause() error
			Unwrap() error
		})
		if !ok || carrier.Cause() != carrier.Unwrap() || reflect.TypeOf(carrier.Cause()).String() != "*errors.errorString" || carrier.Cause().Error() != err.Error() {
			t.Fatalf("carrier = %T/%v", err, err)
		}
	})
}
func TestLoadXMLConstructionAlignment(t *testing.T) {
	for _, tc := range []struct {
		name, sql, want, priority, tag, charset string
		local, hasTag, hasIgnore, rows          bool
		ignore                                  uint64
		duplicate                               ast.OnDuplicateKeyHandlingType
		targets, assignments, partitions        int
	}{
		{name: "native defaults", sql: "LOAD XML INFILE '目录/f.xml' INTO TABLE `表`", want: "LOAD XML INFILE '目录/f.xml' INTO TABLE `表`", duplicate: ast.OnDuplicateKeyHandlingError},
		{name: "low local replace", sql: "LOAD XML LOW_PRIORITY LOCAL INFILE '目录/f.xml' REPLACE INTO TABLE `表`", want: "LOAD XML LOW_PRIORITY LOCAL INFILE '目录/f.xml' REPLACE INTO TABLE `表`", priority: "LOW_PRIORITY", local: true, duplicate: ast.OnDuplicateKeyHandlingReplace},
		{name: "concurrent ignore", sql: "LOAD XML CONCURRENT INFILE '目录/f.xml' IGNORE INTO TABLE `表`", want: "LOAD XML CONCURRENT INFILE '目录/f.xml' IGNORE INTO TABLE `表`", priority: "CONCURRENT", duplicate: ast.OnDuplicateKeyHandlingIgnore},
		{name: "explicit empty tag", sql: "LOAD XML INFILE '目录/f.xml' INTO TABLE `表` ROWS IDENTIFIED BY ''", want: "LOAD XML INFILE '目录/f.xml' INTO TABLE `表` ROWS IDENTIFIED BY ''", hasTag: true, duplicate: ast.OnDuplicateKeyHandlingError},
		{name: "decoded tag", sql: "LOAD XML INFILE '目录/f.xml' INTO TABLE `表` ROWS IDENTIFIED BY '<行''>'", want: "LOAD XML INFILE '目录/f.xml' INTO TABLE `表` ROWS IDENTIFIED BY '<行''>'", hasTag: true, tag: "<行'>", duplicate: ast.OnDuplicateKeyHandlingError},
		{name: "explicit zero lines", sql: "LOAD XML INFILE '目录/f.xml' INTO TABLE `表` IGNORE 0 LINES", want: "LOAD XML INFILE '目录/f.xml' INTO TABLE `表` IGNORE 0 LINES", hasIgnore: true, duplicate: ast.OnDuplicateKeyHandlingError},
		{name: "uint64 rows", sql: "LOAD XML INFILE '目录/f.xml' INTO TABLE `表` IGNORE 18446744073709551615 ROWS", want: "LOAD XML INFILE '目录/f.xml' INTO TABLE `表` IGNORE 18446744073709551615 ROWS", hasIgnore: true, rows: true, ignore: ^uint64(0), duplicate: ast.OnDuplicateKeyHandlingError},
		{name: "explicit empty targets legacy loss", sql: "LOAD XML INFILE '目录/f.xml' INTO TABLE `表` ()", want: "LOAD XML INFILE '目录/f.xml' INTO TABLE `表`", duplicate: ast.OnDuplicateKeyHandlingError},
		{name: "duplicate columns and user target", sql: "LOAD XML INFILE '目录/f.xml' INTO TABLE `表` (`列`, `列`, @u)", want: "LOAD XML INFILE '目录/f.xml' INTO TABLE `表` (`列`, `列`, @`u`)", targets: 3, duplicate: ast.OnDuplicateKeyHandlingError},
		{name: "charset partition duplicate assignments", sql: "LOAD XML INFILE '目录/f.xml' INTO TABLE `表` PARTITION (`分区`) CHARACTER SET UTF8MB4 SET `列`=1, `列`=1", want: "LOAD XML INFILE '目录/f.xml' INTO TABLE `表` PARTITION(`分区`) CHARACTER SET `utf8mb4` SET `列`=1, `列`=1", charset: "utf8mb4", partitions: 1, assignments: 2, duplicate: ast.OnDuplicateKeyHandlingError},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parserpkg.New()
			sql := "/*前*/ " + tc.sql + " ;"
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			n := stmt.(*ast.LoadXMLStmt)
			if n.Path != "目录/f.xml" || n.Priority != tc.priority || n.IsLocal != tc.local || n.OnDuplicate != tc.duplicate || n.RowTag != tc.tag || n.HasRowTag != tc.hasTag || n.HasIgnoreLines != tc.hasIgnore || n.IgnoreRows != tc.rows || n.IgnoreLines != tc.ignore || n.Charset != tc.charset {
				t.Fatalf("XML modifiers = %#v", n)
			}
			if n.Columns != nil || n.FieldsInfo != nil || n.LinesInfo != nil {
				t.Fatal("XML gained LOAD DATA defaults")
			}
			if n.ColumnsAndUserVars == nil || len(n.ColumnsAndUserVars) != tc.targets || len(n.ColumnAssignments) != tc.assignments || len(n.Table.PartitionNames) != tc.partitions {
				t.Fatalf("XML lists = %#v", n)
			}
			if tc.assignments == 0 && n.ColumnAssignments != nil {
				t.Fatal("absent assignments became non-nil")
			}
			if tc.targets == 3 {
				first, second := n.ColumnsAndUserVars[0], n.ColumnsAndUserVars[1]
				if first == second || first.ColumnName == second.ColumnName || &first.ColumnName.Parts[0] == &second.ColumnName.Parts[0] || n.ColumnsAndUserVars[2].UserVar.Target.Kind != ast.VariableTargetUser {
					t.Fatal("target ownership/kind changed")
				}
				assertSourceIdent(t, sql, first.ColumnName.Parts[0], "列", "`列`", lex.QuoteBacktick, false)
			}
			if tc.assignments == 2 && (n.ColumnAssignments[0] == n.ColumnAssignments[1] || n.ColumnAssignments[0].Target == n.ColumnAssignments[1].Target || n.ColumnAssignments[0].Expr == n.ColumnAssignments[1].Expr) {
				t.Fatal("duplicate assignments share ownership")
			}
			assertSourceIdent(t, sql, n.Table.Name.Parts[0], "表", "`表`", lex.QuoteBacktick, false)
			if raw, err := n.Span().Slice(sql); err != nil || raw != tc.sql {
				t.Fatalf("XML span = %q/%v", raw, err)
			}
			if got := restoreStmt(t, n); got != tc.want {
				t.Fatalf("Restore = %q, want %q", got, tc.want)
			}
			entered, left := 0, 0
			if _, ok := n.Accept(syntaxVisitor{enter: func(x ast.Node) (ast.Node, bool) { entered++; return x, true }, leave: func(x ast.Node) (ast.Node, bool) { left++; return x, true }}); !ok || entered != 1 || left != 1 {
				t.Fatal("XML skip/Leave changed")
			}
			if _, ok := n.Accept(syntaxVisitor{enter: func(ast.Node) (ast.Node, bool) { return &ast.LoadDataStmt{}, true }}); ok {
				t.Fatal("XML accepted embedded base as Enter replacement")
			}
			text, span, table := strings.Clone(n.Text()), n.Span(), n.Table
			if _, err := p.ParseOneStmt("LOAD XML"); err == nil {
				t.Fatal("accepted incomplete XML")
			}
			if _, err := p.ParseOneStmt("LOAD XML INFILE 'later' INTO TABLE later"); err != nil {
				t.Fatal(err)
			}
			if n.Text() != text || text != sql || n.Span() != span || n.Table != table || restoreStmt(t, n) != tc.want {
				t.Fatal("reuse changed retained XML")
			}
		})
	}
	t.Run("visitor concrete order assignment writeback and rejection", func(t *testing.T) {
		n := mustParseOne(t, "LOAD XML INFILE 'f' INTO TABLE t (c, @u) SET c=1").(*ast.LoadXMLStmt)
		variable, assignment := n.ColumnsAndUserVars[1].UserVar, n.ColumnAssignments[0]
		var seen []ast.Node
		want := []ast.Node{n, n.Table, variable, variable.Target, assignment, assignment.Target, assignment.Expr}
		if _, ok := n.Accept(syntaxVisitor{enter: func(x ast.Node) (ast.Node, bool) { seen = append(seen, x); return x, false }}); !ok || !reflect.DeepEqual(seen, want) {
			t.Fatalf("Visitor = %#v/%v", seen, ok)
		}
		old := assignment.Expr
		replacement := &ast.ColumnRef{}
		if _, ok := n.Accept(syntaxVisitor{leave: func(x ast.Node) (ast.Node, bool) {
			if x == old {
				return replacement, true
			}
			return x, true
		}}); !ok || assignment.Expr != replacement {
			t.Fatal("broad assignment ExprNode Leave writeback lost")
		}
		if _, ok := n.Accept(syntaxVisitor{leave: func(x ast.Node) (ast.Node, bool) {
			if x == variable {
				return &ast.ReturnStmt{}, true
			}
			return x, true
		}}); ok || n.ColumnsAndUserVars[1].UserVar != variable {
			t.Fatal("incompatible user variable accepted")
		}
	})
	t.Run("legacy embedded fields omitted and invalid target restore", func(t *testing.T) {
		n := mustParseOne(t, "LOAD XML INFILE 'f' INTO TABLE t").(*ast.LoadXMLStmt)
		before := restoreStmt(t, n)
		n.FieldsInfo, n.LinesInfo = &ast.FieldsClause{}, &ast.LinesClause{}
		if restoreStmt(t, n) != before {
			t.Fatal("legacy XML embedded field/line omission changed")
		}
		n.ColumnsAndUserVars = []*ast.ColumnNameOrUserVar{{}}
		var out strings.Builder
		err := n.Restore(dformat.NewRestoreCtx(dformat.DefaultRestoreFlags, &out))
		if err == nil || err.Error() != "restore LoadXMLStmt.ColumnsAndUserVars[0]: missing or ambiguous target" {
			t.Fatalf("invalid target Restore = %v", err)
		}
	})
	t.Run("native missing XML infile", func(t *testing.T) {
		_, err := parserpkg.New().ParseOneStmt("LOAD XML")
		if err == nil || err.Error() != "line 1 column 8 near \"\" " || reflect.TypeOf(err).String() != "*errors.withStack" {
			t.Fatalf("diagnostic = %T/%v", err, err)
		}
		carrier, ok := err.(interface {
			Cause() error
			Unwrap() error
		})
		if !ok || carrier.Cause() != carrier.Unwrap() || reflect.TypeOf(carrier.Cause()).String() != "*errors.errorString" || carrier.Cause().Error() != err.Error() {
			t.Fatalf("carrier = %T/%v", err, err)
		}
	})
}
func TestPluginComponentConstructionAlignment(t *testing.T) {
	for _, tc := range []struct {
		name, sql, want, kind, plugin, soname, text string
		uris, sets                                  int
	}{
		{name: "install quoted plugin", sql: "INSTALL PLUGIN `插``件` SONAME '库''名.so'", want: "INSTALL PLUGIN `插``件` SONAME '库''名.so'", kind: "install plugin", plugin: "插`件", soname: "库'名.so", text: "/*前*/ INSTALL PLUGIN `插``件` SONAME '库''名.so'"},
		{name: "install empty quoted plugin", sql: "INSTALL PLUGIN `` SONAME ''", want: "INSTALL PLUGIN `` SONAME ''", kind: "install plugin", text: "/*前*/ INSTALL PLUGIN `` SONAME ''"},
		{name: "uninstall quoted plugin", sql: "UNINSTALL PLUGIN `插``件`", want: "UNINSTALL PLUGIN `插``件`", kind: "uninstall plugin", plugin: "插`件", text: "/*前*/ UNINSTALL PLUGIN `插``件`"},
		{name: "install component", sql: "INSTALL COMPONENT 'file://组件'", want: "INSTALL COMPONENT 'file://组件'", kind: "install component", uris: 1},
		{name: "install duplicate URIs", sql: "INSTALL COMPONENT '', ''", want: "INSTALL COMPONENT '', ''", kind: "install component", uris: 2},
		{name: "component global", sql: "INSTALL COMPONENT 'x' SET GLOBAL `变量`=1", want: "INSTALL COMPONENT 'x' SET GLOBAL `变量`=1", kind: "install component", uris: 1, sets: 1},
		{name: "component persist", sql: "INSTALL COMPONENT 'x' SET PERSIST `变量`=1", want: "INSTALL COMPONENT 'x' SET PERSIST `变量`=1", kind: "install component", uris: 1, sets: 1},
		{name: "component duplicate mixed scope", sql: "INSTALL COMPONENT 'x', 'x' SET GLOBAL `变``量`=1, PERSIST `变``量`=1", want: "INSTALL COMPONENT 'x', 'x' SET GLOBAL `变``量`=1, PERSIST `变``量`=1", kind: "install component", uris: 2, sets: 2},
		{name: "uninstall duplicate URIs", sql: "UNINSTALL COMPONENT 'file://组件', 'file://组件'", want: "UNINSTALL COMPONENT 'file://组件', 'file://组件'", kind: "uninstall component", uris: 2},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parserpkg.New()
			sql := "/*前*/ " + tc.sql + " ;"
			wantText := sql
			if tc.text != "" {
				wantText = tc.text
			}
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			var ident lex.Ident
			switch n := stmt.(type) {
			case *ast.InstallPluginStmt:
				if tc.kind != "install plugin" || n.Name.Name != tc.plugin || n.Soname != tc.soname {
					t.Fatalf("plugin = %#v", n)
				}
				ident = n.Name
			case *ast.UninstallPluginStmt:
				if tc.kind != "uninstall plugin" || n.Name.Name != tc.plugin {
					t.Fatalf("plugin = %#v", n)
				}
				ident = n.Name
			case *ast.InstallComponentStmt:
				if tc.kind != "install component" || n.URIs == nil || len(n.URIs) != tc.uris || len(n.SetValues) != tc.sets {
					t.Fatalf("component = %#v", n)
				}
				if tc.sets == 0 && n.SetValues != nil {
					t.Fatal("absent SET became non-nil")
				}
				if tc.uris == 2 && n.URIs[0] != n.URIs[1] {
					t.Fatal("duplicate URI conversion changed values")
				}
				for _, value := range n.SetValues {
					if value.Name == "" || value.Value.(*ast.LiteralExpr).Value != "1" {
						t.Fatalf("SET = %#v", value)
					}
					if raw, err := value.Span().Slice(sql); err != nil || !strings.Contains(raw, "=1") {
						t.Fatalf("SET span = %q/%v", raw, err)
					}
				}
				switch tc.name {
				case "component global":
					if n.SetValues[0].Scope != "GLOBAL" || n.SetValues[0].Name != "变量" {
						t.Fatal("GLOBAL fields changed")
					}
				case "component persist":
					if n.SetValues[0].Scope != "PERSIST" || n.SetValues[0].Name != "变量" {
						t.Fatal("PERSIST fields changed")
					}
				case "component duplicate mixed scope":
					first, second := n.SetValues[0], n.SetValues[1]
					if first == second || first.Value == second.Value || first.Scope != "GLOBAL" || second.Scope != "PERSIST" || first.Name != "变`量" || second.Name != first.Name {
						t.Fatal("duplicate SET ownership/scope changed")
					}
				}
			case *ast.UninstallComponentStmt:
				if tc.kind != "uninstall component" || n.URIs == nil || len(n.URIs) != tc.uris || n.URIs[0] != "file://组件" || n.URIs[0] != n.URIs[1] {
					t.Fatalf("uninstall = %#v", n)
				}
			default:
				t.Fatalf("statement = %T", stmt)
			}
			if tc.kind == "install plugin" || tc.kind == "uninstall plugin" {
				if !ident.Present() || ident.Quote != lex.QuoteBacktick {
					t.Fatalf("plugin spelling = %#v", ident)
				}
				if raw, err := ident.Span.Slice(sql); err != nil || raw != ident.Raw {
					t.Fatalf("plugin span = %q/%v", raw, err)
				}
			}
			if raw, err := stmt.Span().Slice(sql); err != nil || raw != tc.sql {
				t.Fatalf("root span = %q/%v", raw, err)
			}
			if got := restoreStmt(t, stmt); got != tc.want {
				t.Fatalf("Restore = %q, want %q", got, tc.want)
			}
			entered, left := 0, 0
			if _, ok := stmt.Accept(syntaxVisitor{enter: func(x ast.Node) (ast.Node, bool) { entered++; return x, true }, leave: func(x ast.Node) (ast.Node, bool) { left++; return x, true }}); !ok || entered != 1 || left != 1 {
				t.Fatal("skip/Leave contract changed")
			}
			if _, ok := stmt.Accept(syntaxVisitor{enter: func(ast.Node) (ast.Node, bool) { return &ast.ReturnStmt{}, true }}); ok {
				t.Fatal("cross-type Enter accepted")
			}
			text, span := strings.Clone(stmt.Text()), stmt.Span()
			if _, err := p.ParseOneStmt("INSTALL PLUGIN"); err == nil {
				t.Fatal("accepted incomplete plugin")
			}
			if _, err := p.ParseOneStmt("INSTALL COMPONENT 'later'"); err != nil {
				t.Fatal(err)
			}
			if stmt.Text() != text || text != wantText || stmt.Span() != span || restoreStmt(t, stmt) != tc.want {
				t.Fatal("reuse changed retained plugin/component")
			}
		})
	}
	t.Run("component visitor order broad writeback and concrete rejection", func(t *testing.T) {
		n := mustParseOne(t, "INSTALL COMPONENT 'x' SET GLOBAL a=1, PERSIST a=1").(*ast.InstallComponentStmt)
		first, second := n.SetValues[0], n.SetValues[1]
		var seen []ast.Node
		if _, ok := n.Accept(syntaxVisitor{enter: func(x ast.Node) (ast.Node, bool) { seen = append(seen, x); return x, false }}); !ok || !reflect.DeepEqual(seen, []ast.Node{n, first, first.Value, second, second.Value}) {
			t.Fatalf("Visitor = %#v/%v", seen, ok)
		}
		old := first.Value
		replacement := &ast.ColumnRef{}
		if _, ok := n.Accept(syntaxVisitor{leave: func(x ast.Node) (ast.Node, bool) {
			if x == old {
				return replacement, true
			}
			return x, true
		}}); !ok || first.Value != replacement || second.Value == replacement {
			t.Fatal("broad value Leave writeback changed ownership")
		}
		if _, ok := n.Accept(syntaxVisitor{leave: func(x ast.Node) (ast.Node, bool) {
			if x == second {
				return &ast.ReturnStmt{}, true
			}
			return x, true
		}}); ok || n.SetValues[1] != second {
			t.Fatal("incompatible SET node accepted")
		}
	})
	t.Run("missing manual plugin name restore", func(t *testing.T) {
		n := &ast.InstallPluginStmt{Soname: "x"}
		var out strings.Builder
		err := n.Restore(dformat.NewRestoreCtx(dformat.DefaultRestoreFlags, &out))
		if err == nil || err.Error() != "restore InstallPluginStmt: missing plugin name" || out.Len() != 0 {
			t.Fatalf("Restore = %q/%v", out.String(), err)
		}
	})
	t.Run("native missing plugin name", func(t *testing.T) {
		_, err := parserpkg.New().ParseOneStmt("INSTALL PLUGIN")
		if err == nil || err.Error() != "line 1 column 14 near \"\" " || reflect.TypeOf(err).String() != "*errors.withStack" {
			t.Fatalf("diagnostic = %T/%v", err, err)
		}
		carrier, ok := err.(interface {
			Cause() error
			Unwrap() error
		})
		if !ok || carrier.Cause() != carrier.Unwrap() || reflect.TypeOf(carrier.Cause()).String() != "*errors.errorString" || carrier.Cause().Error() != err.Error() {
			t.Fatalf("carrier = %T/%v", err, err)
		}
	})
}
func TestCloneConstructionAlignment(t *testing.T) {
	for _, tc := range []struct {
		name, sql, restored, dir, user, host, password, ssl string
		local, current                                      bool
		port                                                uint64
	}{
		{name: "local equals", sql: "CLONE LOCAL DATA DIRECTORY = '/é'", restored: "CLONE LOCAL DATA DIRECTORY = '/é'", local: true, dir: "/é"},
		{name: "local empty without equals", sql: "CLONE LOCAL DATA DIRECTORY ''", restored: "CLONE LOCAL DATA DIRECTORY = ''", local: true},
		{name: "default host", sql: "CLONE INSTANCE FROM 'u':0 IDENTIFIED BY ''", restored: "CLONE INSTANCE FROM 'u'@'%':0 IDENTIFIED BY ''", user: "u", host: "%"},
		{name: "ssl", sql: "CLONE INSTANCE FROM '用'@'主':3306 IDENTIFIED BY 'p' REQUIRE SSL", restored: "CLONE INSTANCE FROM '用'@'主':3306 IDENTIFIED BY 'p' REQUIRE SSL", user: "用", host: "主", port: 3306, password: "p", ssl: "REQUIRE SSL"},
		{name: "directory no ssl", sql: "CLONE INSTANCE FROM 'u'@'h':1 IDENTIFIED BY 'p' DATA DIRECTORY '/é' REQUIRE NO SSL", restored: "CLONE INSTANCE FROM 'u'@'h':1 IDENTIFIED BY 'p' DATA DIRECTORY = '/é' REQUIRE NO SSL", user: "u", host: "h", port: 1, password: "p", dir: "/é", ssl: "REQUIRE NO SSL"},
		{name: "empty remote directory loss", sql: "CLONE INSTANCE FROM 'u'@'h':1 IDENTIFIED BY 'p' DATA DIRECTORY = ''", restored: "CLONE INSTANCE FROM 'u'@'h':1 IDENTIFIED BY 'p'", user: "u", host: "h", port: 1, password: "p"},
		{name: "current user", sql: "CLONE INSTANCE FROM CURRENT_USER():1 IDENTIFIED BY 'p'", restored: "CLONE INSTANCE FROM CURRENT_USER:1 IDENTIFIED BY 'p'", current: true, port: 1, password: "p"},
		{name: "int64 maximum", sql: "CLONE INSTANCE FROM 'u':9223372036854775807 IDENTIFIED BY 'p'", restored: "CLONE INSTANCE FROM 'u'@'%':9223372036854775807 IDENTIFIED BY 'p'", user: "u", host: "%", port: 9223372036854775807, password: "p"},
		{name: "uint64 carrier", sql: "CLONE INSTANCE FROM 'u':9223372036854775808 IDENTIFIED BY 'p'", restored: "CLONE INSTANCE FROM 'u'@'%':9223372036854775808 IDENTIFIED BY 'p'", user: "u", host: "%", port: 9223372036854775808, password: "p"},
		{name: "uint64 maximum", sql: "CLONE INSTANCE FROM 'u':18446744073709551615 IDENTIFIED BY 'p' DATA DIRECTORY = '/x'", restored: "CLONE INSTANCE FROM 'u'@'%':18446744073709551615 IDENTIFIED BY 'p' DATA DIRECTORY = '/x'", user: "u", host: "%", port: 18446744073709551615, password: "p", dir: "/x"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			const prefix = "/*é*/\n"
			sql := prefix + tc.sql
			p := parserpkg.New()
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			n, ok := stmt.(*ast.CloneStmt)
			if !ok {
				t.Fatalf("root = %T", stmt)
			}
			if n.Local != tc.local || n.DataDir != tc.dir || n.Port != tc.port || n.Password != tc.password || n.SSL != tc.ssl {
				t.Fatalf("clone fields = %#v", n)
			}
			if tc.local {
				if n.User != nil {
					t.Fatal("local clone acquired user")
				}
			} else {
				if n.User == nil || n.User.Username != tc.user || n.User.Hostname != tc.host || n.User.CurrentUser != tc.current || n.User.AuthUsername != "" || n.User.AuthHostname != "" {
					t.Fatalf("identity = %#v", n.User)
				}
			}
			span := n.Span()
			if span.Start != loc.ByteOffset(len(prefix)) || span.End != loc.ByteOffset(len(sql)) {
				t.Fatalf("byte span = %v", span)
			}
			if raw, err := span.Slice(sql); err != nil || raw != tc.sql || n.Text() != sql {
				t.Fatalf("source = %q/%q, %v", raw, n.Text(), err)
			}
			if got := restoreStmt(t, n); got != tc.restored {
				t.Fatalf("Restore = %q, want %q", got, tc.restored)
			}
			entered, left := 0, 0
			if _, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				entered++
				if node != n {
					t.Fatalf("identity became AST child: %T", node)
				}
				return node, false
			}, leave: func(node ast.Node) (ast.Node, bool) { left++; return node, true }}); !ok || entered != 1 || left != 1 {
				t.Fatalf("leaf traversal = %d/%d", entered, left)
			}
			copyNode := *n
			if got, ok := n.Accept(syntaxVisitor{enter: func(ast.Node) (ast.Node, bool) { return &copyNode, true }}); !ok || got != &copyNode || copyNode.User != n.User {
				t.Fatal("same-type replacement lost identity sharing")
			}
			if _, ok := n.Accept(syntaxVisitor{enter: func(ast.Node) (ast.Node, bool) { return &ast.BackupStmt{}, false }}); ok {
				t.Fatal("wrong concrete Enter accepted")
			}
			if _, ok := n.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) { return node, false }}); ok {
				t.Fatal("Leave rejection lost")
			}
			if _, err := p.ParseOneStmt("CLONE\n  "); err == nil {
				t.Fatal("accepted incomplete clone")
			}
			again, err := p.ParseOneStmt(tc.sql)
			if err != nil {
				t.Fatal(err)
			}
			other := again.(*ast.CloneStmt)
			if !tc.local {
				if other.User == n.User {
					t.Fatal("parser reuse shared identity")
				}
				other.User.Username = "changed"
				if n.User.Username != tc.user {
					t.Fatal("identity mutation leaked")
				}
			}
			if n.Span() != span || n.Text() != sql || restoreStmt(t, n) != tc.restored {
				t.Fatal("success-failure-success changed retained node")
			}
		})
	}
	t.Run("EOF carrier", func(t *testing.T) {
		_, err := parserpkg.New().ParseOneStmt("CLONE\n  ")
		const want = "line 2 column 3 near \"\" "
		if err == nil || err.Error() != want {
			t.Fatalf("diagnostic = %v", err)
		}
		carrier, ok := err.(interface {
			Cause() error
			Unwrap() error
		})
		if !ok || reflect.TypeOf(err).String() != "*errors.withStack" || carrier.Cause() == nil || carrier.Cause() != carrier.Unwrap() || carrier.Cause().Error() != want || reflect.TypeOf(carrier.Cause()).String() != "*errors.errorString" {
			t.Fatalf("carrier = %T/%v", err, err)
		}
	})
}

func TestFlushConstructionAlignment(t *testing.T) {
	for _, tc := range []struct {
		name, sql, restored string
		tp                  ast.FlushStmtType
		noWrite, readLock   bool
		tables              []string
	}{
		{name: "privileges", sql: "FLUSH PRIVILEGES", restored: "FLUSH PRIVILEGES", tp: ast.FlushPrivileges},
		{name: "status", sql: "FLUSH STATUS", restored: "FLUSH STATUS", tp: ast.FlushStatus},
		{name: "local alias", sql: "FLUSH LOCAL STATUS", restored: "FLUSH NO_WRITE_TO_BINLOG STATUS", tp: ast.FlushStatus, noWrite: true},
		{name: "no write", sql: "FLUSH NO_WRITE_TO_BINLOG PRIVILEGES", restored: "FLUSH NO_WRITE_TO_BINLOG PRIVILEGES", tp: ast.FlushPrivileges, noWrite: true},
		{name: "empty tables", sql: "FLUSH TABLES", restored: "FLUSH TABLES", tp: ast.FlushTables, tables: []string{}},
		{name: "empty tables lock", sql: "FLUSH TABLE WITH READ LOCK", restored: "FLUSH TABLES WITH READ LOCK", tp: ast.FlushTables, readLock: true, tables: []string{}},
		{name: "duplicate qualified tables", sql: "FLUSH TABLE `库`.`表`, `库`.`表` WITH READ LOCK", restored: "FLUSH TABLES `库`.`表`, `库`.`表` WITH READ LOCK", tp: ast.FlushTables, readLock: true, tables: []string{"`库`.`表`", "`库`.`表`"}},
		{name: "no write tables", sql: "FLUSH NO_WRITE_TO_BINLOG TABLES t", restored: "FLUSH NO_WRITE_TO_BINLOG TABLES `t`", tp: ast.FlushTables, noWrite: true, tables: []string{"t"}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			const prefix = "/*é*/\n"
			sql := prefix + tc.sql
			p := parserpkg.New()
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			n := stmt.(*ast.FlushStmt)
			if n.Tp != tc.tp || n.NoWriteToBinLog != tc.noWrite || n.ReadLock != tc.readLock || (n.Tables == nil) != (tc.tables == nil) || len(n.Tables) != len(tc.tables) {
				t.Fatalf("flush fields = %#v", n)
			}
			wantEnter, wantLeave := []ast.Node{n}, []ast.Node{}
			for i, table := range n.Tables {
				if table == nil {
					t.Fatal("nil table")
				}
				if raw, err := table.Span().Slice(sql); err != nil || raw != tc.tables[i] {
					t.Fatalf("table source = %q, %v", raw, err)
				}
				for _, part := range table.Name.Parts {
					if raw, err := part.Span.Slice(sql); err != nil || raw != part.Raw {
						t.Fatalf("name source = %#v/%v", part, err)
					}
				}
				wantEnter = append(wantEnter, table)
				wantLeave = append(wantLeave, table)
			}
			wantLeave = append(wantLeave, n)
			if len(n.Tables) == 2 {
				if n.Tables[0] == n.Tables[1] || &n.Tables[0].Name.Parts[0] == &n.Tables[1].Name.Parts[0] {
					t.Fatal("duplicate tables shared ownership")
				}
				part := n.Tables[0].Name.Parts[0]
				if part.Name != "库" || part.Raw != "`库`" || part.Quote != lex.QuoteBacktick {
					t.Fatalf("quoted table name = %#v", part)
				}
			}
			var entered, left []ast.Node
			if _, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) { entered = append(entered, node); return node, false }, leave: func(node ast.Node) (ast.Node, bool) { left = append(left, node); return node, true }}); !ok || !reflect.DeepEqual(entered, wantEnter) || !reflect.DeepEqual(left, wantLeave) {
				t.Fatal("concrete Visitor order changed")
			}
			entered, left = nil, nil
			if _, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) { entered = append(entered, node); return node, true }, leave: func(node ast.Node) (ast.Node, bool) { left = append(left, node); return node, true }}); !ok || len(entered) != 1 || len(left) != 1 {
				t.Fatal("root skip changed")
			}
			if _, ok := n.Accept(syntaxVisitor{enter: func(ast.Node) (ast.Node, bool) { return &ast.BackupStmt{}, false }}); ok {
				t.Fatal("wrong root Enter accepted")
			}
			if _, ok := n.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) { return node, false }}); ok {
				t.Fatal("Leave rejection lost")
			}
			span := n.Span()
			if span.Start != loc.ByteOffset(len(prefix)) || span.End != loc.ByteOffset(len(sql)) {
				t.Fatalf("byte span = %v", span)
			}
			if raw, err := span.Slice(sql); err != nil || raw != tc.sql || n.Text() != sql {
				t.Fatalf("root source = %q/%q, %v", raw, n.Text(), err)
			}
			if got := restoreStmt(t, n); got != tc.restored {
				t.Fatalf("Restore = %q, want %q", got, tc.restored)
			}
			if _, err := p.ParseOneStmt("FLUSH\n  "); err == nil {
				t.Fatal("accepted incomplete flush")
			}
			if _, err := p.ParseOneStmt("FLUSH STATUS"); err != nil {
				t.Fatal(err)
			}
			if n.Span() != span || n.Text() != sql || restoreStmt(t, n) != tc.restored {
				t.Fatal("parser reuse changed retained flush")
			}
		})
	}
	t.Run("table writeback and shared slice", func(t *testing.T) {
		stmt, err := parserpkg.New().ParseOneStmt("FLUSH TABLES t, t")
		if err != nil {
			t.Fatal(err)
		}
		n := stmt.(*ast.FlushStmt)
		copyNode := *n
		original, duplicate := n.Tables[0], n.Tables[1]
		replacement := *original
		if got, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			if node == n {
				return &copyNode, false
			}
			return node, false
		}, leave: func(node ast.Node) (ast.Node, bool) {
			if node == original {
				return &replacement, true
			}
			return node, true
		}}); !ok || got != &copyNode || copyNode.Tables[0] != &replacement || n.Tables[0] != &replacement || n.Tables[1] != duplicate {
			t.Fatal("table writeback or slice sharing changed")
		}
		if _, ok := n.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
			if _, ok := node.(*ast.TableName); ok {
				return &ast.DoStmt{}, true
			}
			return node, true
		}}); ok {
			t.Fatal("non-table child Leave accepted")
		}
		if _, ok := original.Accept(syntaxVisitor{enter: func(ast.Node) (ast.Node, bool) { return &ast.BackupStmt{}, false }}); ok {
			t.Fatal("table leaf accepted wrong Enter type")
		}
	})
	t.Run("EOF carrier", func(t *testing.T) {
		_, err := parserpkg.New().ParseOneStmt("FLUSH\n  ")
		const want = "line 2 column 3 near \"\" "
		if err == nil || err.Error() != want {
			t.Fatalf("diagnostic = %v", err)
		}
		carrier, ok := err.(interface {
			Cause() error
			Unwrap() error
		})
		if !ok || reflect.TypeOf(err).String() != "*errors.withStack" || carrier.Cause() == nil || carrier.Cause() != carrier.Unwrap() || carrier.Cause().Error() != want || reflect.TypeOf(carrier.Cause()).String() != "*errors.errorString" {
			t.Fatalf("carrier = %T/%v", err, err)
		}
	})
}

func TestCallDoConstructionAlignment(t *testing.T) {
	for _, tc := range []struct {
		name, sql, restored string
		raw, values         []string
		call                bool
	}{
		{name: "bare call", sql: "CALL p", restored: "CALL `p`()", call: true, raw: []string{}, values: []string{}},
		{name: "empty qualified call", sql: "CALL `库`.`过``程`()", restored: "CALL `库`.`过``程`()", call: true, raw: []string{}, values: []string{}},
		{name: "call markers", sql: "CALL p(?, ?)", restored: "CALL `p`(?, ?)", call: true, raw: []string{"?", "?"}, values: []string{"", ""}},
		{name: "call literal duplicates", sql: "CALL p('é', 'é', 18446744073709551615)", restored: "CALL `p`('é', 'é', 18446744073709551615)", call: true, raw: []string{"'é'", "'é'", "18446744073709551615"}, values: []string{"é", "é", "18446744073709551615"}},
		{name: "do marker", sql: "DO ?", restored: "DO ?", raw: []string{"?"}, values: []string{""}},
		{name: "do duplicates", sql: "DO 'é', 'é', 0", restored: "DO 'é', 'é', 0", raw: []string{"'é'", "'é'", "0"}, values: []string{"é", "é", "0"}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			const prefix = "/*é*/\n"
			sql := prefix + tc.sql
			p := parserpkg.New()
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			var exprs []ast.ExprNode
			wantEnter, wantLeave := []ast.Node{stmt}, []ast.Node{}
			switch n := stmt.(type) {
			case *ast.CallStmt:
				if !tc.call || n.Name == nil {
					t.Fatalf("call fields = %#v", n)
				}
				exprs = n.Args
				wantEnter = append(wantEnter, n.Name)
				wantLeave = append(wantLeave, n.Name)
				for _, part := range n.Name.Name.Parts {
					if raw, err := part.Span.Slice(sql); err != nil || raw != part.Raw {
						t.Fatalf("routine source = %#v/%v", part, err)
					}
				}
				if tc.name == "empty qualified call" {
					parts := n.Name.Name.Parts
					if len(parts) != 2 || parts[0].Name != "库" || parts[1].Name != "过`程" || parts[1].Raw != "`过``程`" || parts[1].Quote != lex.QuoteBacktick {
						t.Fatalf("routine name = %#v", parts)
					}
				}
			case *ast.DoStmt:
				if tc.call {
					t.Fatal("CALL became DO")
				}
				exprs = n.Exprs
			default:
				t.Fatalf("root = %T", stmt)
			}
			if exprs == nil || len(exprs) != len(tc.raw) {
				t.Fatalf("expression slice = %#v", exprs)
			}
			marker := 0
			for i, expr := range exprs {
				if raw, err := expr.Span().Slice(sql); err != nil || raw != tc.raw[i] {
					t.Fatalf("expression source = %q, %v", raw, err)
				}
				switch n := expr.(type) {
				case *ast.ParamMarkerExpr:
					if tc.raw[i] != "?" || n.Index != marker {
						t.Fatalf("marker = %#v", n)
					}
					marker++
				case *ast.LiteralExpr:
					if n.Value != tc.values[i] || n.Raw != tc.raw[i] {
						t.Fatalf("literal = %#v", n)
					}
					if strings.HasPrefix(tc.raw[i], "'") && (n.Kind != pkast.LiteralString || n.Quote != lex.QuoteSingle) {
						t.Fatal("string literal metadata lost")
					}
				default:
					t.Fatalf("expression = %T", expr)
				}
				for j := 0; j < i; j++ {
					if expr == exprs[j] {
						t.Fatal("duplicate expressions shared pointers")
					}
				}
				wantEnter = append(wantEnter, expr)
				wantLeave = append(wantLeave, expr)
			}
			wantLeave = append(wantLeave, stmt)
			var entered, left []ast.Node
			if _, ok := stmt.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) { entered = append(entered, node); return node, false }, leave: func(node ast.Node) (ast.Node, bool) { left = append(left, node); return node, true }}); !ok || !reflect.DeepEqual(entered, wantEnter) || !reflect.DeepEqual(left, wantLeave) {
				t.Fatal("concrete Visitor order changed")
			}
			entered, left = nil, nil
			if _, ok := stmt.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) { entered = append(entered, node); return node, true }, leave: func(node ast.Node) (ast.Node, bool) { left = append(left, node); return node, true }}); !ok || len(entered) != 1 || len(left) != 1 {
				t.Fatal("root skip changed")
			}
			if _, ok := stmt.Accept(syntaxVisitor{enter: func(ast.Node) (ast.Node, bool) { return &ast.BackupStmt{}, false }}); ok {
				t.Fatal("wrong root Enter accepted")
			}
			if _, ok := stmt.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) { return node, false }}); ok {
				t.Fatal("Leave rejection lost")
			}
			span := stmt.Span()
			if span.Start != loc.ByteOffset(len(prefix)) || span.End != loc.ByteOffset(len(sql)) {
				t.Fatalf("byte span = %v", span)
			}
			if raw, err := span.Slice(sql); err != nil || raw != tc.sql || stmt.Text() != sql {
				t.Fatalf("root source = %q/%q, %v", raw, stmt.Text(), err)
			}
			if got := restoreStmt(t, stmt); got != tc.restored {
				t.Fatalf("Restore = %q, want %q", got, tc.restored)
			}
			if _, err := p.ParseOneStmt("CALL\n  "); err == nil {
				t.Fatal("accepted incomplete call")
			}
			recovered, err := p.ParseOneStmt("DO ?")
			if err != nil {
				t.Fatal(err)
			}
			if recovered.(*ast.DoStmt).Exprs[0].(*ast.ParamMarkerExpr).Index != 0 {
				t.Fatal("parameter index not reset")
			}
			if stmt.Span() != span || stmt.Text() != sql || restoreStmt(t, stmt) != tc.restored {
				t.Fatal("parser reuse changed retained statement")
			}
		})
	}
	for _, tc := range []struct{ name, sql string }{
		{name: "call expression writeback", sql: "CALL p('é', 'é')"},
		{name: "do expression writeback", sql: "DO 'é', 'é'"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			stmt, err := parserpkg.New().ParseOneStmt(tc.sql)
			if err != nil {
				t.Fatal(err)
			}
			var exprs []ast.ExprNode
			var replacementRoot ast.Node
			switch n := stmt.(type) {
			case *ast.CallStmt:
				copyNode := *n
				exprs, replacementRoot = n.Args, &copyNode
			case *ast.DoStmt:
				copyNode := *n
				exprs, replacementRoot = n.Exprs, &copyNode
			}
			first, second := exprs[0], exprs[1]
			replacement := ast.NewParamMarkerExpr(7)
			if got, ok := stmt.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				if node == stmt {
					return replacementRoot, false
				}
				return node, false
			}, leave: func(node ast.Node) (ast.Node, bool) {
				if node == first {
					return replacement, true
				}
				return node, true
			}}); !ok || got != replacementRoot || exprs[0] != replacement || exprs[1] != second {
				t.Fatal("ExprNode Leave writeback or shared slice lost")
			}
			if _, ok := first.Accept(syntaxVisitor{enter: func(ast.Node) (ast.Node, bool) { return replacement, false }}); ok {
				t.Fatal("literal leaf accepted wrong concrete Enter")
			}
			if _, ok := stmt.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
				if node == replacement {
					return &ast.BackupStmt{}, true
				}
				return node, true
			}}); ok {
				t.Fatal("non-expression Leave accepted")
			}
		})
	}
	t.Run("EOF carrier", func(t *testing.T) {
		_, err := parserpkg.New().ParseOneStmt("CALL\n  ")
		const want = "line 2 column 3 near \"\" "
		if err == nil || err.Error() != want {
			t.Fatalf("diagnostic = %v", err)
		}
		carrier, ok := err.(interface {
			Cause() error
			Unwrap() error
		})
		if !ok || reflect.TypeOf(err).String() != "*errors.withStack" || carrier.Cause() == nil || carrier.Cause() != carrier.Unwrap() || carrier.Cause().Error() != want || reflect.TypeOf(carrier.Cause()).String() != "*errors.errorString" {
			t.Fatalf("carrier = %T/%v", err, err)
		}
	})
}

func TestTablespaceConstructionAlignment(t *testing.T) {
	parse := func(t *testing.T, body, restored string) ast.StmtNode {
		t.Helper()
		const prefix = "/*é*/\n"
		sql := prefix + body
		p := parserpkg.New()
		stmt, err := p.ParseOneStmt(sql)
		if err != nil {
			t.Fatal(err)
		}
		span := stmt.Span()
		if span.Start != loc.ByteOffset(len(prefix)) || span.End != loc.ByteOffset(len(sql)) {
			t.Fatalf("byte span = %v", span)
		}
		if raw, err := span.Slice(sql); err != nil || raw != body || stmt.Text() != sql {
			t.Fatalf("root source = %q/%q, %v", raw, stmt.Text(), err)
		}
		if got := restoreStmt(t, stmt); got != restored {
			t.Fatalf("Restore = %q, want %q", got, restored)
		}
		entered, left := 0, 0
		if _, ok := stmt.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) { entered++; return node, true }, leave: func(node ast.Node) (ast.Node, bool) { left++; return node, true }}); !ok || entered != 1 || left != 1 {
			t.Fatal("root skip changed")
		}
		if _, ok := stmt.Accept(syntaxVisitor{enter: func(ast.Node) (ast.Node, bool) { return &ast.BackupStmt{}, false }}); ok {
			t.Fatal("wrong root Enter accepted")
		}
		if _, ok := stmt.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) { return node, false }}); ok {
			t.Fatal("Leave rejection lost")
		}
		if _, err := p.ParseOneStmt("CREATE TABLESPACE\n  "); err == nil {
			t.Fatal("accepted incomplete tablespace")
		}
		if _, err := p.ParseOneStmt("CREATE TABLESPACE next_space"); err != nil {
			t.Fatal(err)
		}
		if stmt.Span() != span || stmt.Text() != sql || restoreStmt(t, stmt) != restored {
			t.Fatal("success-failure-success changed retained node")
		}
		return stmt
	}
	checkIdent := func(t *testing.T, sql string, got lex.Ident, name, raw string) {
		t.Helper()
		quote := lex.QuoteUnquoted
		if strings.HasPrefix(raw, "`") {
			quote = lex.QuoteBacktick
		}
		if got.Name != name || got.Raw != raw || got.Quote != quote {
			t.Fatalf("identifier = %#v", got)
		}
		if text, err := got.Span.Slice(sql); err != nil || text != raw {
			t.Fatalf("identifier byte source = %q, %v", text, err)
		}
	}
	for _, tc := range []struct {
		name, sql, restored string
		tp                  ast.TablespaceOptionType
		str                 string
		val                 uint64
	}{
		{name: "datafile", sql: "ADD DATAFILE 'é.ibd'", restored: "ADD DATAFILE 'é.ibd'", tp: ast.TablespaceOptionDataFile, str: "é.ibd"},
		{name: "file block zero", sql: "FILE_BLOCK_SIZE = 0", restored: "FILE_BLOCK_SIZE = 0", tp: ast.TablespaceOptionFileBlockSize},
		{name: "extent int64 maximum", sql: "EXTENT_SIZE 9223372036854775807", restored: "EXTENT_SIZE = 9223372036854775807", tp: ast.TablespaceOptionExtentSize, val: 9223372036854775807},
		{name: "initial uint64 carrier", sql: "INITIAL_SIZE = 9223372036854775808", restored: "INITIAL_SIZE = 9223372036854775808", tp: ast.TablespaceOptionInitialSize, val: 9223372036854775808},
		{name: "autoextend", sql: "AUTOEXTEND_SIZE 8", restored: "AUTOEXTEND_SIZE = 8", tp: ast.TablespaceOptionAutoextendSize, val: 8},
		{name: "max uint64", sql: "MAX_SIZE = 18446744073709551615", restored: "MAX_SIZE = 18446744073709551615", tp: ast.TablespaceOptionMaxSize, val: 18446744073709551615},
		{name: "nodegroup", sql: "NODEGROUP 7", restored: "NODEGROUP = 7", tp: ast.TablespaceOptionNodegroup, val: 7},
		{name: "wait", sql: "WAIT", restored: "WAIT", tp: ast.TablespaceOptionWait},
		{name: "no wait", sql: "NO WAIT", restored: "NO WAIT", tp: ast.TablespaceOptionNoWait},
		{name: "empty comment", sql: "COMMENT = ''", restored: "COMMENT = ''", tp: ast.TablespaceOptionComment},
		{name: "quoted engine", sql: "ENGINE = `引``擎`", restored: "ENGINE = `引``擎`", tp: ast.TablespaceOptionEngine},
	} {
		t.Run(tc.name, func(t *testing.T) {
			n := parse(t, "CREATE TABLESPACE `表` "+tc.sql, "CREATE TABLESPACE `表` "+tc.restored).(*ast.CreateTablespaceStmt)
			if n.Undo || n.Options == nil || len(n.Options) != 1 {
				t.Fatalf("tablespace = %#v", n)
			}
			checkIdent(t, n.Text(), n.Name, "表", "`表`")
			opt := n.Options[0]
			if opt == nil || opt.Tp != tc.tp || opt.Str != tc.str || opt.Val != tc.val {
				t.Fatalf("option = %#v", opt)
			}
			if raw, err := opt.Span().Slice(n.Text()); err != nil || raw != tc.sql {
				t.Fatalf("option byte source = %q, %v", raw, err)
			}
			if tc.tp == ast.TablespaceOptionEngine {
				checkIdent(t, n.Text(), opt.Engine, "引`擎", "`引``擎`")
			} else if opt.Engine != (lex.Ident{Span: loc.InvalidSpan()}) {
				t.Fatalf("absent engine = %#v", opt.Engine)
			}
			var entered, left []ast.Node
			if _, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) { entered = append(entered, node); return node, false }, leave: func(node ast.Node) (ast.Node, bool) { left = append(left, node); return node, true }}); !ok || !reflect.DeepEqual(entered, []ast.Node{n, opt}) || !reflect.DeepEqual(left, []ast.Node{opt, n}) {
				t.Fatal("option Visitor order changed")
			}
			if _, ok := opt.Accept(syntaxVisitor{enter: func(ast.Node) (ast.Node, bool) { return &ast.BackupStmt{}, false }}); ok {
				t.Fatal("leaf accepted wrong concrete Enter")
			}
			if _, ok := opt.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) { return node, true }, leave: func(node ast.Node) (ast.Node, bool) { return node, false }}); ok {
				t.Fatal("leaf skip lost Leave rejection")
			}
		})
	}
	for _, tc := range []struct{ name, sql, restored string }{
		{name: "create absent options", sql: "CREATE TABLESPACE `表`", restored: "CREATE TABLESPACE `表`"},
		{name: "create undo", sql: "CREATE UNDO TABLESPACE `表` WAIT", restored: "CREATE UNDO TABLESPACE `表` WAIT"},
		{name: "alter absent options", sql: "ALTER TABLESPACE `表`", restored: "ALTER TABLESPACE `表`"},
		{name: "alter undo options", sql: "ALTER UNDO TABLESPACE `表` NO WAIT", restored: "ALTER UNDO TABLESPACE `表` NO WAIT"},
		{name: "alter rename", sql: "ALTER TABLESPACE `表` RENAME TO ``", restored: "ALTER TABLESPACE `表` RENAME TO ``"},
		{name: "drop absent option", sql: "DROP UNDO TABLESPACE `表`", restored: "DROP UNDO TABLESPACE `表`"},
		{name: "drop option", sql: "DROP TABLESPACE `表` ENGINE innodb", restored: "DROP TABLESPACE `表` ENGINE = `innodb`"},
		{name: "discard spec", sql: "ALTER TABLE `表` DISCARD TABLESPACE", restored: "ALTER TABLE `表` DISCARD TABLESPACE"},
		{name: "import spec", sql: "ALTER TABLE `表` IMPORT TABLESPACE", restored: "ALTER TABLE `表` IMPORT TABLESPACE"},
		{name: "import paths duplicates", sql: "IMPORT TABLE FROM 'é', 'é', ''", restored: "IMPORT TABLE FROM 'é', 'é', ''"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			stmt := parse(t, tc.sql, tc.restored)
			switch n := stmt.(type) {
			case *ast.CreateTablespaceStmt:
				checkIdent(t, n.Text(), n.Name, "表", "`表`")
				if n.Options == nil {
					t.Fatal("create options became nil")
				}
				switch tc.name {
				case "create absent options":
					if n.Undo || len(n.Options) != 0 {
						t.Fatal("create defaults changed")
					}
				case "create undo":
					if !n.Undo || len(n.Options) != 1 || n.Options[0].Tp != ast.TablespaceOptionWait {
						t.Fatal("undo create fields changed")
					}
				}
			case *ast.AlterTablespaceStmt:
				checkIdent(t, n.Text(), n.Name, "表", "`表`")
				switch tc.name {
				case "alter rename":
					if n.Undo || n.Options != nil {
						t.Fatal("rename acquired options")
					}
					checkIdent(t, n.Text(), n.RenameTo, "", "``")
				case "alter absent options":
					if n.Undo || n.Options == nil || len(n.Options) != 0 || n.RenameTo != (lex.Ident{Span: loc.InvalidSpan()}) {
						t.Fatal("alter defaults changed")
					}
				case "alter undo options":
					if !n.Undo || n.Options == nil || len(n.Options) != 1 || n.Options[0].Tp != ast.TablespaceOptionNoWait || n.RenameTo != (lex.Ident{Span: loc.InvalidSpan()}) {
						t.Fatal("undo alter fields changed")
					}
				}
			case *ast.DropTablespaceStmt:
				checkIdent(t, n.Text(), n.Name, "表", "`表`")
				switch tc.name {
				case "drop absent option":
					if !n.Undo || n.Option != nil {
						t.Fatal("drop defaults changed")
					}
				case "drop option":
					if n.Undo || n.Option == nil || n.Option.Tp != ast.TablespaceOptionEngine {
						t.Fatal("drop option fields changed")
					}
					old := n.Option
					var entered, left []ast.Node
					if _, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) { entered = append(entered, node); return node, false }, leave: func(node ast.Node) (ast.Node, bool) { left = append(left, node); return node, true }}); !ok || !reflect.DeepEqual(entered, []ast.Node{n, old}) || !reflect.DeepEqual(left, []ast.Node{old, n}) {
						t.Fatal("drop option Visitor order changed")
					}
					copyOption := *old
					if _, ok := n.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
						if node == old {
							return &copyOption, true
						}
						return node, true
					}}); !ok || n.Option != &copyOption {
						t.Fatal("drop option writeback lost")
					}
				}
			case *ast.AlterTableStmt:
				if len(n.Specs) != 1 {
					t.Fatalf("specs = %#v", n.Specs)
				}
				spec := n.Specs[0]
				wantType, wantRaw := ast.AlterTableDiscardTablespace, "DISCARD TABLESPACE"
				if tc.name == "import spec" {
					wantType, wantRaw = ast.AlterTableImportTablespace, "IMPORT TABLESPACE"
				}
				if spec.Tp != wantType || spec.Options != nil || spec.NewColumns != nil || spec.Constraint != nil || spec.Default != nil || spec.NewTable != nil || spec.Position != nil || spec.Name != (lex.Ident{}) || spec.Num != 0 || spec.Partition != nil {
					t.Fatalf("tablespace spec defaults = %#v", spec)
				}
				if raw, err := spec.Span().Slice(n.Text()); err != nil || raw != wantRaw {
					t.Fatalf("spec byte source = %q, %v", raw, err)
				}
				var entered []ast.Node
				if _, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) { entered = append(entered, node); return node, false }}); !ok || !reflect.DeepEqual(entered, []ast.Node{n, n.Table, spec}) {
					t.Fatal("alter table Visitor order changed")
				}
				if _, ok := spec.Accept(syntaxVisitor{enter: func(ast.Node) (ast.Node, bool) { return &ast.BackupStmt{}, false }}); ok {
					t.Fatal("spec accepted wrong Enter")
				}
			case *ast.ImportTableStmt:
				if n.Paths == nil || !reflect.DeepEqual(n.Paths, []string{"é", "é", ""}) {
					t.Fatalf("import paths = %#v", n.Paths)
				}
				entered, left := 0, 0
				if _, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) {
					entered++
					if node != n {
						t.Fatal("path became AST child")
					}
					return node, false
				}, leave: func(node ast.Node) (ast.Node, bool) { left++; return node, true }}); !ok || entered != 1 || left != 1 {
					t.Fatal("import leaf traversal changed")
				}
				copyNode := *n
				if got, ok := n.Accept(syntaxVisitor{enter: func(ast.Node) (ast.Node, bool) { return &copyNode, false }}); !ok || got != &copyNode || &copyNode.Paths[0] != &n.Paths[0] {
					t.Fatal("import slice sharing changed")
				}
				copyNode.Paths[0] = "changed"
				if n.Paths[0] != "changed" || n.Paths[1] != "é" {
					t.Fatal("duplicate path slots aliased")
				}
			default:
				t.Fatalf("root = %T", stmt)
			}
		})
	}
	for _, tc := range []struct{ name, sql, restored, rewritten string }{
		{name: "create duplicate options ownership and writeback", sql: "CREATE TABLESPACE t WAIT WAIT", restored: "CREATE TABLESPACE `t` WAIT WAIT", rewritten: "CREATE TABLESPACE `t` NO WAIT WAIT"},
		{name: "alter duplicate options ownership and writeback", sql: "ALTER UNDO TABLESPACE t WAIT WAIT", restored: "ALTER UNDO TABLESPACE `t` WAIT WAIT", rewritten: "ALTER UNDO TABLESPACE `t` NO WAIT WAIT"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			stmt := parse(t, tc.sql, tc.restored)
			var options []*ast.TablespaceOption
			var copyRoot ast.Node
			switch n := stmt.(type) {
			case *ast.CreateTablespaceStmt:
				copyNode := *n
				options, copyRoot = n.Options, &copyNode
			case *ast.AlterTablespaceStmt:
				copyNode := *n
				options, copyRoot = n.Options, &copyNode
			}
			if len(options) != 2 || options[0] == options[1] {
				t.Fatal("duplicate options merged")
			}
			original, duplicate := options[0], options[1]
			replacement := *original
			replacement.Tp = ast.TablespaceOptionNoWait
			if got, ok := stmt.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				if node == stmt {
					return copyRoot, false
				}
				return node, false
			}, leave: func(node ast.Node) (ast.Node, bool) {
				if node == original {
					return &replacement, true
				}
				return node, true
			}}); !ok || got != copyRoot || options[0] != &replacement || options[1] != duplicate || duplicate.Tp != ast.TablespaceOptionWait {
				t.Fatal("option writeback or shared slice changed")
			}
			if restoreStmt(t, stmt) != tc.rewritten {
				t.Fatal("rewritten option not restored")
			}
			if _, ok := stmt.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
				if _, ok := node.(*ast.TablespaceOption); ok {
					return &ast.DoStmt{}, true
				}
				return node, true
			}}); ok {
				t.Fatal("non-option child Leave accepted")
			}
		})
	}
	t.Run("EOF carrier", func(t *testing.T) {
		_, err := parserpkg.New().ParseOneStmt("CREATE TABLESPACE\n  ")
		const want = "line 2 column 3 near \"\" "
		if err == nil || err.Error() != want {
			t.Fatalf("diagnostic = %v", err)
		}
		carrier, ok := err.(interface {
			Cause() error
			Unwrap() error
		})
		if !ok || reflect.TypeOf(err).String() != "*errors.withStack" || carrier.Cause() == nil || carrier.Cause() != carrier.Unwrap() || carrier.Cause().Error() != want || reflect.TypeOf(carrier.Cause()).String() != "*errors.errorString" {
			t.Fatalf("carrier = %T/%v", err, err)
		}
	})
}

func TestServerConstructionAlignment(t *testing.T) {
	type optionWant struct{ name, raw, value, source string }
	for _, tc := range []struct {
		name, sql, restored, wrapper string
		options                      []optionWant
		exists                       bool
	}{
		{name: "create empty options", sql: "CREATE SERVER `服` FOREIGN DATA WRAPPER ''", restored: "CREATE SERVER `服` FOREIGN DATA WRAPPER ''", options: []optionWant{}},
		{name: "create names and values", sql: "CREATE SERVER `服` FOREIGN DATA WRAPPER 'é' OPTIONS(database '库', `DATABASE` 'é', `任``意` '')", restored: "CREATE SERVER `服` FOREIGN DATA WRAPPER 'é' OPTIONS(DATABASE '库', `DATABASE` 'é', `任``意` '')", wrapper: "é", options: []optionWant{{name: "DATABASE", raw: "database", value: "库", source: "database '库'"}, {name: "DATABASE", raw: "`DATABASE`", value: "é", source: "`DATABASE` 'é'"}, {name: "任`意", raw: "`任``意`", source: "`任``意` ''"}}},
		{name: "alter empty options", sql: "ALTER SERVER `服`", restored: "ALTER SERVER `服`", options: []optionWant{}},
		{name: "alter duplicates", sql: "ALTER SERVER `服` OPTIONS(custom 'é', custom 'é')", restored: "ALTER SERVER `服` OPTIONS(`custom` 'é', `custom` 'é')", options: []optionWant{{name: "custom", raw: "custom", value: "é", source: "custom 'é'"}, {name: "custom", raw: "custom", value: "é", source: "custom 'é'"}}},
		{name: "drop", sql: "DROP SERVER `服`", restored: "DROP SERVER `服`"},
		{name: "drop if exists", sql: "DROP SERVER IF EXISTS `服`", restored: "DROP SERVER IF EXISTS `服`", exists: true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			const prefix = "/*é*/\n"
			sql := prefix + tc.sql
			p := parserpkg.New()
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			var name lex.Ident
			var options []*ast.ServerOption
			switch n := stmt.(type) {
			case *ast.CreateServerStmt:
				name, options = n.Name, n.Options
				if n.Wrapper != tc.wrapper {
					t.Fatalf("wrapper = %q", n.Wrapper)
				}
			case *ast.AlterServerStmt:
				name, options = n.Name, n.Options
			case *ast.DropServerStmt:
				name = n.Name
				if n.IfExists != tc.exists {
					t.Fatal("IF EXISTS changed")
				}
			default:
				t.Fatalf("root = %T", stmt)
			}
			if name.Name != "服" || name.Raw != "`服`" || name.Quote != lex.QuoteBacktick {
				t.Fatalf("server name = %#v", name)
			}
			if raw, err := name.Span.Slice(sql); err != nil || raw != "`服`" {
				t.Fatalf("name byte source = %q, %v", raw, err)
			}
			if (options == nil) != (tc.options == nil) || len(options) != len(tc.options) {
				t.Fatalf("options = %#v", options)
			}
			wantEnter, wantLeave := []ast.Node{stmt}, []ast.Node{}
			for i, opt := range options {
				want := tc.options[i]
				if opt == nil || opt.Name.Name != want.name || opt.Name.Raw != want.raw || opt.Value != want.value {
					t.Fatalf("option = %#v", opt)
				}
				quote := lex.QuoteUnquoted
				if strings.HasPrefix(want.raw, "`") {
					quote = lex.QuoteBacktick
				}
				if opt.Name.Quote != quote {
					t.Fatal("option quoting lost")
				}
				if raw, err := opt.Name.Span.Slice(sql); err != nil || raw != want.raw {
					t.Fatalf("option name byte source = %q, %v", raw, err)
				}
				if raw, err := opt.Span().Slice(sql); err != nil || raw != want.source {
					t.Fatalf("option byte source = %q, %v", raw, err)
				}
				for j := 0; j < i; j++ {
					if opt == options[j] {
						t.Fatal("duplicate options shared pointers")
					}
				}
				if _, ok := opt.Accept(syntaxVisitor{enter: func(ast.Node) (ast.Node, bool) { return &ast.BackupStmt{}, false }}); ok {
					t.Fatal("leaf accepted wrong concrete Enter")
				}
				if _, ok := opt.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) { return node, true }, leave: func(node ast.Node) (ast.Node, bool) { return node, false }}); ok {
					t.Fatal("leaf skip lost Leave rejection")
				}
				wantEnter = append(wantEnter, opt)
				wantLeave = append(wantLeave, opt)
			}
			wantLeave = append(wantLeave, stmt)
			var entered, left []ast.Node
			if _, ok := stmt.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) { entered = append(entered, node); return node, false }, leave: func(node ast.Node) (ast.Node, bool) { left = append(left, node); return node, true }}); !ok || !reflect.DeepEqual(entered, wantEnter) || !reflect.DeepEqual(left, wantLeave) {
				t.Fatal("concrete Visitor order changed")
			}
			entered, left = nil, nil
			if _, ok := stmt.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) { entered = append(entered, node); return node, true }, leave: func(node ast.Node) (ast.Node, bool) { left = append(left, node); return node, true }}); !ok || len(entered) != 1 || len(left) != 1 {
				t.Fatal("root skip changed")
			}
			if _, ok := stmt.Accept(syntaxVisitor{enter: func(ast.Node) (ast.Node, bool) { return &ast.BackupStmt{}, false }}); ok {
				t.Fatal("wrong root Enter accepted")
			}
			if _, ok := stmt.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) { return node, false }}); ok {
				t.Fatal("Leave rejection lost")
			}
			span := stmt.Span()
			if span.Start != loc.ByteOffset(len(prefix)) || span.End != loc.ByteOffset(len(sql)) {
				t.Fatalf("byte span = %v", span)
			}
			if raw, err := span.Slice(sql); err != nil || raw != tc.sql || stmt.Text() != sql {
				t.Fatalf("root source = %q/%q, %v", raw, stmt.Text(), err)
			}
			if got := restoreStmt(t, stmt); got != tc.restored {
				t.Fatalf("Restore = %q, want %q", got, tc.restored)
			}
			if _, err := p.ParseOneStmt("CREATE SERVER\n  "); err == nil {
				t.Fatal("accepted incomplete server")
			}
			if _, err := p.ParseOneStmt("ALTER SERVER s"); err != nil {
				t.Fatal(err)
			}
			if stmt.Span() != span || stmt.Text() != sql || restoreStmt(t, stmt) != tc.restored {
				t.Fatal("parser reuse changed retained server")
			}
		})
	}
	for _, tc := range []struct{ name, sql string }{
		{name: "create option writeback", sql: "CREATE SERVER s FOREIGN DATA WRAPPER 'mysql' OPTIONS(custom 'é', custom 'é')"},
		{name: "alter option writeback", sql: "ALTER SERVER s OPTIONS(custom 'é', custom 'é')"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			stmt, err := parserpkg.New().ParseOneStmt(tc.sql)
			if err != nil {
				t.Fatal(err)
			}
			var options []*ast.ServerOption
			var copyRoot ast.Node
			switch n := stmt.(type) {
			case *ast.CreateServerStmt:
				copyNode := *n
				options, copyRoot = n.Options, &copyNode
			case *ast.AlterServerStmt:
				copyNode := *n
				options, copyRoot = n.Options, &copyNode
			}
			original, duplicate := options[0], options[1]
			if original == duplicate {
				t.Fatal("duplicate options merged")
			}
			replacement := *original
			replacement.Value = "changed"
			if got, ok := stmt.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				if node == stmt {
					return copyRoot, false
				}
				return node, false
			}, leave: func(node ast.Node) (ast.Node, bool) {
				if node == original {
					return &replacement, true
				}
				return node, true
			}}); !ok || got != copyRoot || options[0] != &replacement || options[1] != duplicate || duplicate.Value != "é" {
				t.Fatal("option writeback or slice sharing lost")
			}
			if _, ok := stmt.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
				if _, ok := node.(*ast.ServerOption); ok {
					return &ast.DoStmt{}, true
				}
				return node, true
			}}); ok {
				t.Fatal("non-option Leave accepted")
			}
		})
	}
	t.Run("EOF carrier", func(t *testing.T) {
		_, err := parserpkg.New().ParseOneStmt("CREATE SERVER\n  ")
		const want = "line 2 column 3 near \"\" "
		if err == nil || err.Error() != want {
			t.Fatalf("diagnostic = %v", err)
		}
		carrier, ok := err.(interface {
			Cause() error
			Unwrap() error
		})
		if !ok || reflect.TypeOf(err).String() != "*errors.withStack" || carrier.Cause() == nil || carrier.Cause() != carrier.Unwrap() || carrier.Cause().Error() != want || reflect.TypeOf(carrier.Cause()).String() != "*errors.errorString" {
			t.Fatalf("carrier = %T/%v", err, err)
		}
	})
}

func TestResourceGroupConstructionAlignment(t *testing.T) {
	type rangeWant struct {
		from, to uint64
		raw      string
	}
	zero, two, large := 0, 2, 1000
	for _, tc := range []struct {
		name, sql, restored, typeName, typeRaw string
		vcpu                                   []rangeWant
		priority                               *int
		state                                  int
		force                                  bool
	}{
		{name: "create defaults", sql: "CREATE RESOURCE GROUP `组` TYPE = user", restored: "CREATE RESOURCE GROUP `组` TYPE = USER", typeName: "user", typeRaw: "user", vcpu: []rangeWant{}},
		{name: "quoted type", sql: "CREATE RESOURCE GROUP `组` TYPE `USER`", restored: "CREATE RESOURCE GROUP `组` TYPE = `USER`", typeName: "USER", typeRaw: "`USER`", vcpu: []rangeWant{}},
		{name: "custom type and ranges", sql: "CREATE RESOURCE GROUP `组` TYPE = custom VCPU = 0,3-7", restored: "CREATE RESOURCE GROUP `组` TYPE = `custom` VCPU = 0,3-7", typeName: "custom", typeRaw: "custom", vcpu: []rangeWant{{from: 0, to: 0, raw: "0"}, {from: 3, to: 7, raw: "3-7"}}},
		{name: "reversed and equal native ranges", sql: "CREATE RESOURCE GROUP `组` TYPE system VCPU 9-2,2-2 THREAD_PRIORITY = 0 ENABLE", restored: "CREATE RESOURCE GROUP `组` TYPE = SYSTEM VCPU = 9-2,2 THREAD_PRIORITY = 0 ENABLE", typeName: "system", typeRaw: "system", priority: &zero, state: ast.ResourceGroupStateEnable, vcpu: []rangeWant{{from: 9, to: 2, raw: "9-2"}, {from: 2, to: 2, raw: "2-2"}}},
		{name: "uint64 VCPU widths", sql: "CREATE RESOURCE GROUP `组` TYPE user VCPU = 9223372036854775807,9223372036854775808-18446744073709551615", restored: "CREATE RESOURCE GROUP `组` TYPE = USER VCPU = 9223372036854775807,9223372036854775808-18446744073709551615", typeName: "user", typeRaw: "user", vcpu: []rangeWant{{from: 9223372036854775807, to: 9223372036854775807, raw: "9223372036854775807"}, {from: 9223372036854775808, to: 18446744073709551615, raw: "9223372036854775808-18446744073709551615"}}},
		{name: "alter defaults", sql: "ALTER RESOURCE GROUP `组`", restored: "ALTER RESOURCE GROUP `组`", vcpu: []rangeWant{}},
		{name: "alter duplicates disable", sql: "ALTER RESOURCE GROUP `组` VCPU = 1,1 THREAD_PRIORITY 2 DISABLE", restored: "ALTER RESOURCE GROUP `组` VCPU = 1,1 THREAD_PRIORITY = 2 DISABLE", priority: &two, state: ast.ResourceGroupStateDisable, vcpu: []rangeWant{{from: 1, to: 1, raw: "1"}, {from: 1, to: 1, raw: "1"}}},
		{name: "native priority no server range validation", sql: "ALTER RESOURCE GROUP `组` THREAD_PRIORITY = 1000", restored: "ALTER RESOURCE GROUP `组` THREAD_PRIORITY = 1000", priority: &large, vcpu: []rangeWant{}},
		{name: "drop defaults", sql: "DROP RESOURCE GROUP `组`", restored: "DROP RESOURCE GROUP `组`"},
		{name: "drop force", sql: "DROP RESOURCE GROUP `组` FORCE", restored: "DROP RESOURCE GROUP `组` FORCE", force: true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			const prefix = "/*é*/\n"
			sql := prefix + tc.sql
			p := parserpkg.New()
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			var name lex.Ident
			var vcpu []*ast.ResourceGroupVCPU
			var priority *int
			var state int
			switch n := stmt.(type) {
			case *ast.CreateResourceGroupStmt:
				name, vcpu, priority, state = n.Name, n.VCPU, n.ThreadPriority, n.State
				quote := lex.QuoteUnquoted
				if strings.HasPrefix(tc.typeRaw, "`") {
					quote = lex.QuoteBacktick
				}
				if n.Type.Name != tc.typeName || n.Type.Raw != tc.typeRaw || n.Type.Quote != quote {
					t.Fatalf("type = %#v", n.Type)
				}
				if raw, err := n.Type.Span.Slice(sql); err != nil || raw != tc.typeRaw {
					t.Fatalf("type byte source = %q, %v", raw, err)
				}
			case *ast.AlterResourceGroupStmt:
				name, vcpu, priority, state = n.Name, n.VCPU, n.ThreadPriority, n.State
			case *ast.DropResourceGroupStmt:
				name = n.Name
				if n.Force != tc.force {
					t.Fatal("FORCE changed")
				}
			default:
				t.Fatalf("root = %T", stmt)
			}
			if name.Name != "组" || name.Raw != "`组`" || name.Quote != lex.QuoteBacktick {
				t.Fatalf("name = %#v", name)
			}
			if raw, err := name.Span.Slice(sql); err != nil || raw != "`组`" {
				t.Fatalf("name byte source = %q, %v", raw, err)
			}
			if (vcpu == nil) != (tc.vcpu == nil) || len(vcpu) != len(tc.vcpu) || state != tc.state || (priority == nil) != (tc.priority == nil) {
				t.Fatal("VCPU/priority/state defaults changed")
			}
			if priority != nil && (*priority != *tc.priority || priority == tc.priority) {
				t.Fatal("priority value or ownership changed")
			}
			wantEnter, wantLeave := []ast.Node{stmt}, []ast.Node{}
			for i, r := range vcpu {
				if r == nil || r.From != tc.vcpu[i].from || r.To != tc.vcpu[i].to {
					t.Fatalf("VCPU = %#v", r)
				}
				if raw, err := r.Span().Slice(sql); err != nil || raw != tc.vcpu[i].raw {
					t.Fatalf("VCPU byte source = %q, %v", raw, err)
				}
				for j := 0; j < i; j++ {
					if r == vcpu[j] {
						t.Fatal("duplicate VCPU shared pointer")
					}
				}
				if _, ok := r.Accept(syntaxVisitor{enter: func(ast.Node) (ast.Node, bool) { return &ast.BackupStmt{}, false }}); ok {
					t.Fatal("VCPU leaf accepted wrong Enter")
				}
				if _, ok := r.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) { return node, true }, leave: func(node ast.Node) (ast.Node, bool) { return node, false }}); ok {
					t.Fatal("VCPU leaf skip lost Leave rejection")
				}
				wantEnter, wantLeave = append(wantEnter, r), append(wantLeave, r)
			}
			wantLeave = append(wantLeave, stmt)
			var entered, left []ast.Node
			if _, ok := stmt.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) { entered = append(entered, node); return node, false }, leave: func(node ast.Node) (ast.Node, bool) { left = append(left, node); return node, true }}); !ok || !reflect.DeepEqual(entered, wantEnter) || !reflect.DeepEqual(left, wantLeave) {
				t.Fatal("concrete Visitor order changed")
			}
			entered, left = nil, nil
			if _, ok := stmt.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) { entered = append(entered, node); return node, true }, leave: func(node ast.Node) (ast.Node, bool) { left = append(left, node); return node, true }}); !ok || len(entered) != 1 || len(left) != 1 {
				t.Fatal("root skip changed")
			}
			if _, ok := stmt.Accept(syntaxVisitor{enter: func(ast.Node) (ast.Node, bool) { return &ast.BackupStmt{}, false }}); ok {
				t.Fatal("wrong root Enter accepted")
			}
			if _, ok := stmt.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) { return node, false }}); ok {
				t.Fatal("Leave rejection lost")
			}
			span := stmt.Span()
			if span.Start != loc.ByteOffset(len(prefix)) || span.End != loc.ByteOffset(len(sql)) {
				t.Fatalf("byte span = %v", span)
			}
			if raw, err := span.Slice(sql); err != nil || raw != tc.sql || stmt.Text() != sql {
				t.Fatalf("root source = %q/%q, %v", raw, stmt.Text(), err)
			}
			if got := restoreStmt(t, stmt); got != tc.restored {
				t.Fatalf("Restore = %q, want %q", got, tc.restored)
			}
			if _, err := p.ParseOneStmt("CREATE RESOURCE GROUP\n  "); err == nil {
				t.Fatal("accepted incomplete resource group")
			}
			again, err := p.ParseOneStmt(tc.sql)
			if err != nil {
				t.Fatal(err)
			}
			if priority != nil {
				var other *int
				switch n := again.(type) {
				case *ast.CreateResourceGroupStmt:
					other = n.ThreadPriority
				case *ast.AlterResourceGroupStmt:
					other = n.ThreadPriority
				}
				if other == nil || other == priority {
					t.Fatal("parser reuse shared priority")
				}
				*other = 17
				if *priority != *tc.priority {
					t.Fatal("priority mutation leaked")
				}
			}
			if stmt.Span() != span || stmt.Text() != sql || restoreStmt(t, stmt) != tc.restored {
				t.Fatal("parser reuse changed retained resource group")
			}
		})
	}
	for _, tc := range []struct{ name, sql string }{
		{name: "create VCPU writeback", sql: "CREATE RESOURCE GROUP r TYPE custom VCPU 1,1 THREAD_PRIORITY 0"},
		{name: "alter VCPU writeback", sql: "ALTER RESOURCE GROUP r VCPU 1,1 THREAD_PRIORITY 0"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			stmt, err := parserpkg.New().ParseOneStmt(tc.sql)
			if err != nil {
				t.Fatal(err)
			}
			var vcpu []*ast.ResourceGroupVCPU
			var copyRoot ast.Node
			switch n := stmt.(type) {
			case *ast.CreateResourceGroupStmt:
				copyNode := *n
				if copyNode.ThreadPriority != n.ThreadPriority {
					t.Fatal("priority pointer sharing lost")
				}
				vcpu, copyRoot = n.VCPU, &copyNode
			case *ast.AlterResourceGroupStmt:
				copyNode := *n
				if copyNode.ThreadPriority != n.ThreadPriority {
					t.Fatal("priority pointer sharing lost")
				}
				vcpu, copyRoot = n.VCPU, &copyNode
			}
			original, duplicate := vcpu[0], vcpu[1]
			if original == duplicate {
				t.Fatal("duplicate ranges merged")
			}
			replacement := *original
			replacement.From, replacement.To = 2, 3
			if got, ok := stmt.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				if node == stmt {
					return copyRoot, false
				}
				return node, false
			}, leave: func(node ast.Node) (ast.Node, bool) {
				if node == original {
					return &replacement, true
				}
				return node, true
			}}); !ok || got != copyRoot || vcpu[0] != &replacement || vcpu[1] != duplicate || duplicate.From != 1 || duplicate.To != 1 {
				t.Fatal("VCPU writeback or slice sharing lost")
			}
			if _, ok := stmt.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
				if _, ok := node.(*ast.ResourceGroupVCPU); ok {
					return &ast.BackupStmt{}, true
				}
				return node, true
			}}); ok {
				t.Fatal("non-VCPU child Leave accepted")
			}
		})
	}
	for _, tc := range []struct{ name, sql, want string }{
		{name: "EOF carrier", sql: "CREATE RESOURCE GROUP\n  ", want: "line 2 column 3 near \"\" "},
		{name: "priority overflow native guard", sql: "CREATE RESOURCE GROUP rg TYPE custom THREAD_PRIORITY 18446744073709551615", want: "line 1 column 73 near \"18446744073709551615\"thread priority is out of range "},
	} {
		t.Run(tc.name, func(t *testing.T) {
			_, err := parserpkg.New().ParseOneStmt(tc.sql)
			if err == nil || err.Error() != tc.want {
				t.Fatalf("diagnostic = %v, want %q", err, tc.want)
			}
			carrier, ok := err.(interface {
				Cause() error
				Unwrap() error
			})
			if !ok || reflect.TypeOf(err).String() != "*errors.withStack" || carrier.Cause() == nil || carrier.Cause() != carrier.Unwrap() || carrier.Cause().Error() != tc.want || reflect.TypeOf(carrier.Cause()).String() != "*errors.errorString" {
				t.Fatalf("carrier = %T/%v", err, err)
			}
		})
	}
}
func TestLogfileGroupConstructionAlignment(t *testing.T) {
	parse := func(t *testing.T, body, restored string) ast.StmtNode {
		t.Helper()
		const prefix = "/*é*/\n"
		sql := prefix + body
		p := parserpkg.New()
		stmt, err := p.ParseOneStmt(sql)
		if err != nil {
			t.Fatal(err)
		}
		span := stmt.Span()
		if span.Start != loc.ByteOffset(len(prefix)) || span.End != loc.ByteOffset(len(sql)) {
			t.Fatalf("byte span = %v", span)
		}
		if raw, err := span.Slice(sql); err != nil || raw != body || stmt.Text() != sql {
			t.Fatalf("root source = %q/%q, %v", raw, stmt.Text(), err)
		}
		if got := restoreStmt(t, stmt); got != restored {
			t.Fatalf("Restore = %q, want %q", got, restored)
		}
		entered, left := 0, 0
		if _, ok := stmt.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) { entered++; return node, true }, leave: func(node ast.Node) (ast.Node, bool) { left++; return node, true }}); !ok || entered != 1 || left != 1 {
			t.Fatal("root skip changed")
		}
		if _, ok := stmt.Accept(syntaxVisitor{enter: func(ast.Node) (ast.Node, bool) { return &ast.BackupStmt{}, false }}); ok {
			t.Fatal("wrong root Enter accepted")
		}
		if _, ok := stmt.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) { return node, false }}); ok {
			t.Fatal("Leave rejection lost")
		}
		if _, err := p.ParseOneStmt("CREATE LOGFILE GROUP\n  "); err == nil {
			t.Fatal("accepted incomplete logfile group")
		}
		if _, err := p.ParseOneStmt("DROP LOGFILE GROUP next_group"); err != nil {
			t.Fatal(err)
		}
		if stmt.Span() != span || stmt.Text() != sql || restoreStmt(t, stmt) != restored {
			t.Fatal("success-failure-success changed retained logfile group")
		}
		return stmt
	}
	checkIdent := func(t *testing.T, sql string, got lex.Ident, name, raw string) {
		t.Helper()
		quote := lex.QuoteUnquoted
		if strings.HasPrefix(raw, "`") {
			quote = lex.QuoteBacktick
		}
		if got.Name != name || got.Raw != raw || got.Quote != quote {
			t.Fatalf("identifier = %#v", got)
		}
		if text, err := got.Span.Slice(sql); err != nil || text != raw {
			t.Fatalf("identifier byte source = %q, %v", text, err)
		}
	}
	for _, tc := range []struct {
		name, sql, restored string
		tp                  ast.LogfileGroupOptionType
		str                 string
		val                 uint64
	}{
		{name: "initial zero", sql: "INITIAL_SIZE = 0", restored: "INITIAL_SIZE = 0", tp: ast.LogfileGroupOptionInitialSize},
		{name: "undo buffer int64 maximum", sql: "UNDO_BUFFER_SIZE 9223372036854775807", restored: "UNDO_BUFFER_SIZE = 9223372036854775807", tp: ast.LogfileGroupOptionUndoBufferSize, val: 9223372036854775807},
		{name: "redo buffer uint64 maximum", sql: "REDO_BUFFER_SIZE = 18446744073709551615", restored: "REDO_BUFFER_SIZE = 18446744073709551615", tp: ast.LogfileGroupOptionRedoBufferSize, val: 18446744073709551615},
		{name: "nodegroup uint64 carrier", sql: "NODEGROUP 9223372036854775808", restored: "NODEGROUP = 9223372036854775808", tp: ast.LogfileGroupOptionNodegroup, val: 9223372036854775808},
		{name: "wait", sql: "WAIT", restored: "WAIT", tp: ast.LogfileGroupOptionWait},
		{name: "comment", sql: "COMMENT = 'é'", restored: "COMMENT = 'é'", tp: ast.LogfileGroupOptionComment, str: "é"},
		{name: "quoted engine", sql: "ENGINE = `引``擎`", restored: "ENGINE = `引``擎`", tp: ast.LogfileGroupOptionEngine},
	} {
		t.Run(tc.name, func(t *testing.T) {
			n := parse(t, "CREATE LOGFILE GROUP `组` ADD UNDOFILE 'é' "+tc.sql, "CREATE LOGFILE GROUP `组` ADD UNDOFILE 'é' "+tc.restored).(*ast.CreateLogfileGroupStmt)
			checkIdent(t, n.Text(), n.Name, "组", "`组`")
			if n.UndoFile != "é" || n.Options == nil || len(n.Options) != 1 {
				t.Fatalf("logfile group = %#v", n)
			}
			opt := n.Options[0]
			if opt == nil || opt.Tp != tc.tp || opt.Str != tc.str || opt.Val != tc.val {
				t.Fatalf("option = %#v", opt)
			}
			if raw, err := opt.Span().Slice(n.Text()); err != nil || raw != tc.sql {
				t.Fatalf("option byte source = %q, %v", raw, err)
			}
			if tc.tp == ast.LogfileGroupOptionEngine {
				checkIdent(t, n.Text(), opt.Engine, "引`擎", "`引``擎`")
			} else if opt.Engine != (lex.Ident{Span: loc.InvalidSpan()}) {
				t.Fatalf("absent engine = %#v", opt.Engine)
			}
			var entered, left []ast.Node
			if _, ok := n.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) { entered = append(entered, node); return node, false }, leave: func(node ast.Node) (ast.Node, bool) { left = append(left, node); return node, true }}); !ok || !reflect.DeepEqual(entered, []ast.Node{n, opt}) || !reflect.DeepEqual(left, []ast.Node{opt, n}) {
				t.Fatal("option Visitor order changed")
			}
			if _, ok := opt.Accept(syntaxVisitor{enter: func(ast.Node) (ast.Node, bool) { return &ast.BackupStmt{}, false }}); ok {
				t.Fatal("leaf accepted wrong concrete Enter")
			}
			if _, ok := opt.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) { return node, true }, leave: func(node ast.Node) (ast.Node, bool) { return node, false }}); ok {
				t.Fatal("leaf skip lost Leave rejection")
			}
		})
	}
	for _, tc := range []struct {
		name, sql, restored, undo string
		options                   int
	}{
		{name: "create absent options", sql: "CREATE LOGFILE GROUP `组` ADD UNDOFILE ''", restored: "CREATE LOGFILE GROUP `组` ADD UNDOFILE ''"},
		{name: "alter absent options", sql: "ALTER LOGFILE GROUP `组` ADD UNDOFILE 'é'", restored: "ALTER LOGFILE GROUP `组` ADD UNDOFILE 'é'", undo: "é"},
		{name: "drop absent options", sql: "DROP LOGFILE GROUP `组`", restored: "DROP LOGFILE GROUP `组`"},
		{name: "alter comment", sql: "ALTER LOGFILE GROUP `组` ADD UNDOFILE '' COMMENT ''", restored: "ALTER LOGFILE GROUP `组` ADD UNDOFILE '' COMMENT = ''", options: 1},
		{name: "drop multiple options", sql: "DROP LOGFILE GROUP `组` WAIT ENGINE custom", restored: "DROP LOGFILE GROUP `组` WAIT ENGINE = `custom`", options: 2},
	} {
		t.Run(tc.name, func(t *testing.T) {
			stmt := parse(t, tc.sql, tc.restored)
			var name lex.Ident
			var options []*ast.LogfileGroupOption
			switch n := stmt.(type) {
			case *ast.CreateLogfileGroupStmt:
				name, options = n.Name, n.Options
				if n.UndoFile != tc.undo {
					t.Fatal("create undo file changed")
				}
			case *ast.AlterLogfileGroupStmt:
				name, options = n.Name, n.Options
				if n.UndoFile != tc.undo {
					t.Fatal("alter undo file changed")
				}
			case *ast.DropLogfileGroupStmt:
				name, options = n.Name, n.Options
			default:
				t.Fatalf("root = %T", stmt)
			}
			checkIdent(t, stmt.Text(), name, "组", "`组`")
			if options == nil || len(options) != tc.options {
				t.Fatalf("option list = %#v", options)
			}
			switch tc.name {
			case "alter comment":
				if options[0].Tp != ast.LogfileGroupOptionComment || options[0].Str != "" || options[0].Val != 0 {
					t.Fatal("empty comment presence changed")
				}
			case "drop multiple options":
				if options[0].Tp != ast.LogfileGroupOptionWait || options[1].Tp != ast.LogfileGroupOptionEngine {
					t.Fatal("drop options order changed")
				}
				checkIdent(t, stmt.Text(), options[1].Engine, "custom", "custom")
			}
			wantEnter, wantLeave := []ast.Node{stmt}, []ast.Node{}
			for _, opt := range options {
				wantEnter = append(wantEnter, opt)
				wantLeave = append(wantLeave, opt)
			}
			wantLeave = append(wantLeave, stmt)
			var entered, left []ast.Node
			if _, ok := stmt.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) { entered = append(entered, node); return node, false }, leave: func(node ast.Node) (ast.Node, bool) { left = append(left, node); return node, true }}); !ok || !reflect.DeepEqual(entered, wantEnter) || !reflect.DeepEqual(left, wantLeave) {
				t.Fatal("root/option Visitor order changed")
			}
		})
	}
	for _, tc := range []struct{ name, sql, restored string }{
		{name: "create duplicate ownership and writeback", sql: "CREATE LOGFILE GROUP g ADD UNDOFILE '' WAIT WAIT", restored: "CREATE LOGFILE GROUP `g` ADD UNDOFILE '' WAIT WAIT"},
		{name: "alter duplicate ownership and writeback", sql: "ALTER LOGFILE GROUP g ADD UNDOFILE '' WAIT WAIT", restored: "ALTER LOGFILE GROUP `g` ADD UNDOFILE '' WAIT WAIT"},
		{name: "drop duplicate ownership and writeback", sql: "DROP LOGFILE GROUP g WAIT WAIT", restored: "DROP LOGFILE GROUP `g` WAIT WAIT"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			stmt := parse(t, tc.sql, tc.restored)
			var options []*ast.LogfileGroupOption
			var copyRoot ast.Node
			switch n := stmt.(type) {
			case *ast.CreateLogfileGroupStmt:
				copyNode := *n
				options, copyRoot = n.Options, &copyNode
			case *ast.AlterLogfileGroupStmt:
				copyNode := *n
				options, copyRoot = n.Options, &copyNode
			case *ast.DropLogfileGroupStmt:
				copyNode := *n
				options, copyRoot = n.Options, &copyNode
			}
			if len(options) != 2 || options[0] == options[1] {
				t.Fatal("duplicate options merged")
			}
			original, duplicate := options[0], options[1]
			replacement := *original
			replacement.Tp, replacement.Str = ast.LogfileGroupOptionComment, "changed"
			if got, ok := stmt.Accept(syntaxVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				if node == stmt {
					return copyRoot, false
				}
				return node, false
			}, leave: func(node ast.Node) (ast.Node, bool) {
				if node == original {
					return &replacement, true
				}
				return node, true
			}}); !ok || got != copyRoot || options[0] != &replacement || options[1] != duplicate || duplicate.Tp != ast.LogfileGroupOptionWait {
				t.Fatal("option writeback or shared slice changed")
			}
			if _, ok := stmt.Accept(syntaxVisitor{leave: func(node ast.Node) (ast.Node, bool) {
				if _, ok := node.(*ast.LogfileGroupOption); ok {
					return &ast.BackupStmt{}, true
				}
				return node, true
			}}); ok {
				t.Fatal("non-option child Leave accepted")
			}
		})
	}
	t.Run("EOF carrier", func(t *testing.T) {
		_, err := parserpkg.New().ParseOneStmt("CREATE LOGFILE GROUP\n  ")
		const want = "line 2 column 3 near \"\" "
		if err == nil || err.Error() != want {
			t.Fatalf("diagnostic = %v", err)
		}
		carrier, ok := err.(interface {
			Cause() error
			Unwrap() error
		})
		if !ok || reflect.TypeOf(err).String() != "*errors.withStack" || carrier.Cause() == nil || carrier.Cause() != carrier.Unwrap() || carrier.Cause().Error() != want || reflect.TypeOf(carrier.Cause()).String() != "*errors.errorString" {
			t.Fatalf("carrier = %T/%v", err, err)
		}
	})
}
