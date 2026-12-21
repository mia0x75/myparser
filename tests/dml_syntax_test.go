package parser_test

import (
	"encoding/json"

	"github.com/mia0x75/myparser/ast"
	parserpkg "github.com/mia0x75/myparser/parser"

	"reflect"
	"sort"
	"strings"
	"testing"
	"unsafe"

	pkast "github.com/mia0x75/parserkit/ast"
	"github.com/mia0x75/parserkit/lex"
	"github.com/mia0x75/parserkit/loc"
)

func TestDMLRelationUnwrapsOnlyEmptyRoot(t *testing.T) {
	t.Parallel()
	for _, tc := range []struct {
		name, target string
		join         bool
	}{
		{"empty_root", "t", false}, {"right", "t,u", true}, {"type", "t INNER JOIN u ON t.id=u.id", true},
		{"on", "t LEFT JOIN u ON t.id=u.id", true}, {"using", "t JOIN u USING(id)", true},
		{"natural", "t NATURAL JOIN u", true}, {"straight", "t STRAIGHT_JOIN u", true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := "UPDATE " + tc.target + " SET t.a=1"
			stmt := mustParseOne(t, sql).(*ast.UpdateStmt)
			root, join := stmt.Table.(*ast.JoinExpr)
			if join != tc.join {
				t.Fatalf("relation=%T, want join=%v", stmt.Table, tc.join)
			}
			if raw, err := stmt.Table.Span().Slice(sql); err != nil || raw != tc.target {
				t.Fatalf("relation raw=%q error=%v", raw, err)
			}
			if join {
				if root.Left == nil || root.Right == nil {
					t.Fatal("join side was unwrapped or lost")
				}
				switch tc.name {
				case "on":
					if root.On == nil || root.Type != pkast.JoinTypeLeft {
						t.Fatalf("join metadata=%+v", root)
					}
				case "using":
					if len(root.Using) != 1 || root.Using[0].Parts[0].Name != "id" {
						t.Fatalf("using=%v", root.Using)
					}
				case "natural":
					if !root.Natural {
						t.Fatal("lost natural join")
					}
				case "straight":
					if !root.StraightJoin {
						t.Fatal("lost straight join")
					}
				}
			}
			if _, err := parserpkg.New().ParseOneStmt(restoreStmt(t, stmt)); err != nil {
				t.Fatalf("join round trip: %v", err)
			}
		})
	}
	t.Run("missing_left", func(t *testing.T) {
		if stmt, err := parserpkg.New().ParseOneStmt("UPDATE SET a=1"); err == nil || stmt != nil {
			t.Fatal("accepted missing DML relation")
		}
	})
}

func TestDMLOriginalSixteenCanonical(t *testing.T) {
	t.Parallel()
	for _, tc := range []struct{ name, sql, canonical string }{
		{"select_control", "SELECT /*+ MAX_EXECUTION_TIME(1) */ a FROM t ORDER BY a", "SELECT /*+ MAX_EXECUTION_TIME(1)*/ `a` FROM `t` ORDER BY `a`"},
		{"update_single", "UPDATE `db.dot`.`表` PARTITION(p0) AS x USE INDEX(idx) SET x.a=?, x.b=2 WHERE x.c=? ORDER BY x.a LIMIT 1 RETURNING x.*", "UPDATE `db.dot`.`表` PARTITION(`p0`) AS `x` USE INDEX (`idx`) SET `x`.`a`=?, `x`.`b`=2 WHERE `x`.`c`=? ORDER BY `x`.`a` LIMIT 1 RETURNING `x`.*"},
		{"update_join", "UPDATE t1 LEFT JOIN t2 USING(id) SET t1.a=t2.a WHERE t1.id=1", "UPDATE `t1` LEFT JOIN `t2` USING (`id`) SET `t1`.`a`=`t2`.`a` WHERE `t1`.`id`=1"},
		{"update_comma", "UPDATE t1,t2 SET t1.a=t2.a WHERE t1.id=t2.id", "UPDATE (`t1`) JOIN `t2` SET `t1`.`a`=`t2`.`a` WHERE `t1`.`id`=`t2`.`id`"},
		{"update_derived", "UPDATE (SELECT a FROM t) AS s SET a=1", "UPDATE (SELECT `a` FROM `t`) AS `s` SET `a`=1"},
		{"update_values", "UPDATE (VALUES ROW(1)) AS v(a) SET a=2", "UPDATE (VALUES ROW(1)) AS `v` (`a`) SET `a`=2"},
		{"update_json", "UPDATE JSON_TABLE('[1]', '$[*]' COLUMNS(a INT PATH '$')) AS jt SET a=2", "UPDATE JSON_TABLE('[1]', '$[*]' COLUMNS (`a` INT PATH '$')) AS `jt` SET `a`=2"},
		{"update_with", "WITH c AS (SELECT 1 AS a) UPDATE t JOIN c USING(a) SET t.a=1 RETURNING t.*", "WITH `c` AS (SELECT 1 AS `a`) UPDATE `t` JOIN `c` USING (`a`) SET `t`.`a`=1 RETURNING `t`.*"},
		{"delete_single", "DELETE FROM `db.dot`.`表` PARTITION(p0) USE INDEX(idx) WHERE a=? ORDER BY a LIMIT 1 RETURNING `db.dot`.*", "DELETE FROM `db.dot`.`表` PARTITION(`p0`) USE INDEX (`idx`) WHERE `a`=? ORDER BY `a` LIMIT 1 RETURNING `db.dot`.*"},
		{"delete_before", "DELETE t1,t2 FROM t1 JOIN t2 USING(id) WHERE t1.a=1", "DELETE `t1`,`t2` FROM `t1` JOIN `t2` USING (`id`) WHERE `t1`.`a`=1"},
		{"delete_using", "WITH c AS (SELECT 1 AS a) DELETE FROM t1,t2 USING t1 JOIN t2 USING(id),c WHERE t1.a=c.a ORDER BY t1.a LIMIT 1", "WITH `c` AS (SELECT 1 AS `a`) DELETE FROM `t1`,`t2` USING (`t1` JOIN `t2` USING (`id`)) JOIN `c` WHERE `t1`.`a`=`c`.`a` ORDER BY `t1`.`a` LIMIT 1"},
		{"delete_star", "DELETE t.* FROM t JOIN s USING(a)", "DELETE `t` FROM `t` JOIN `s` USING (`a`)"},
		{"hint_update", "UPDATE /*+ MAX_EXECUTION_TIME(1) */ t SET a=1", "UPDATE /*+ MAX_EXECUTION_TIME(1)*/ `t` SET `a`=1"},
		{"hint_delete", "DELETE /*+ MAX_EXECUTION_TIME(1) */ FROM t WHERE a=1", "DELETE /*+ MAX_EXECUTION_TIME(1)*/ FROM `t` WHERE `a`=1"},
		{"hint_multi", "DELETE /*+ MAX_EXECUTION_TIME(1) */ t FROM t WHERE a=1", "DELETE /*+ MAX_EXECUTION_TIME(1)*/ `t` FROM `t` WHERE `a`=1"},
		{"delete_with", "WITH c AS (SELECT 1 AS a) DELETE FROM t WHERE a IN (SELECT a FROM c) RETURNING a", "WITH `c` AS (SELECT 1 AS `a`) DELETE FROM `t` WHERE `a` IN (SELECT `a` FROM `c`) RETURNING `a`"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			t.Parallel()
			RunRestoreTest(t, tc.sql, tc.canonical, true)
		})
	}
}

func TestDMLStatementAndRelationByteSpans(t *testing.T) {
	t.Parallel()
	for _, tc := range []struct{ name, sql, relation string }{
		{"update_ref", "UPDATE `库`.`表` /*a*/ AS x USE INDEX(i) SET a=? WHERE b=? ORDER BY a LIMIT 1 RETURNING x.*", "`库`.`表` /*a*/ AS x USE INDEX(i)"},
		{"update_refs", "UPDATE t1, /*j*/ t2 SET t1.a=t2.a WHERE t1.id=? RETURNING t1.*", "t1, /*j*/ t2"},
		{"delete_single", "DELETE FROM `库`.`表` /*p*/ PARTITION(p0) USE INDEX(i) WHERE a=? ORDER BY a LIMIT 1 RETURNING a", "`库`.`表` /*p*/ PARTITION(p0) USE INDEX(i)"},
		{"delete_before", "DELETE t1,t2 FROM t1 /*j*/ JOIN t2 USING(id) WHERE a=?", "t1 /*j*/ JOIN t2 USING(id)"},
		{"delete_using", "DELETE FROM t1,t2 USING t1 /*j*/ JOIN t2 USING(id) WHERE a=? ORDER BY a LIMIT 1", "t1 /*j*/ JOIN t2 USING(id)"},
		{"with_update", "WITH `公` AS (SELECT 1 AS a) UPDATE t JOIN `公` USING(a) SET t.a=? RETURNING t.*", "t JOIN `公` USING(a)"},
		{"with_delete", "WITH `公` AS (SELECT 1 AS a) DELETE FROM t USING t JOIN `公` USING(a) WHERE t.a=? ORDER BY a LIMIT 1", "t JOIN `公` USING(a)"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			t.Parallel()
			prefix := "  /* 外部 */ \n"
			sql := prefix + tc.sql + ";  "
			n := mustParseOne(t, sql)
			want := loc.Span{Start: loc.ByteOffset(len(prefix)), End: loc.ByteOffset(len(prefix) + len(tc.sql))}
			if n.Span() != want {
				t.Fatalf("statement span=%v want %v", n.Span(), want)
			}
			var relation ast.ResultSetNode
			switch n := n.(type) {
			case *ast.UpdateStmt:
				relation = n.Table
				if n.MultipleTable || len(n.Assignments) == 0 {
					t.Fatal("assignment or legacy MultipleTable semantics changed")
				}
			case *ast.DeleteStmt:
				relation = n.Table
				if n.IsMultiTable {
					relation = n.Using
					if n.Table != nil || len(n.Targets) == 0 {
						t.Fatal("multi-delete mixed target and source roles")
					}
				} else if _, ok := n.Table.(*ast.TableSource); !ok || n.Using != nil || len(n.Targets) != 0 {
					t.Fatal("single-delete lost its actual source outer")
				}
			}
			start := strings.Index(sql, tc.relation)
			wantRelation := loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(tc.relation))}
			if start < 0 || relation == nil || relation.Span() != wantRelation {
				t.Fatalf("relation=%T span=%v want %v", relation, relation.Span(), wantRelation)
			}
		})
	}
	parts := []string{"UPDATE `一` SET a=?", "DELETE FROM `二` WHERE b=?"}
	sql := " /*头*/ " + parts[0] + ";\n /*中*/ " + parts[1] + "; "
	stmts, _, err := parserpkg.New().ParseWithWarnings(sql)
	if err != nil || len(stmts) != 2 {
		t.Fatalf("multi-statement parse: %v", err)
	}
	for i, n := range stmts {
		start := strings.Index(sql, parts[i])
		if n.Span() != (loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(parts[i]))}) {
			t.Fatalf("statement %d span=%v", i, n.Span())
		}
	}
}

func TestDMLSourceAndTargetRoles(t *testing.T) {
	t.Parallel()
	for _, sql := range []string{"DELETE FROM t", "DELETE FROM t PARTITION(p0)", "DELETE FROM t USE INDEX(i)"} {
		t.Run(sql, func(t *testing.T) {
			n := mustParseOne(t, sql).(*ast.DeleteStmt)
			source, ok := n.Table.(*ast.TableSource)
			if !ok || source == nil || n.Using != nil || n.IsMultiTable || n.BeforeFrom || len(n.Targets) != 0 {
				t.Fatalf("single table role changed: %#v", n)
			}
			if _, ok := source.Source.(*ast.TableName); !ok {
				t.Fatalf("single-delete source=%T", source.Source)
			}
		})
	}
	for _, tc := range []struct {
		name, sql string
		before    bool
	}{
		{"before", "DELETE `d.dot`.`t`,s.* FROM `d.dot`.`t` JOIN s USING(a)", true},
		{"using", "DELETE FROM `d.dot`.`t`,s.* USING `d.dot`.`t` JOIN s USING(a)", false},
	} {
		t.Run(tc.name, func(t *testing.T) {
			n := mustParseOne(t, tc.sql).(*ast.DeleteStmt)
			join, ok := n.Using.(*ast.JoinExpr)
			if n.Table != nil || !n.IsMultiTable || n.BeforeFrom != tc.before || len(n.Targets) != 2 || !ok || len(join.Using) != 1 {
				t.Fatalf("multi-delete role/target loss: %#v", n)
			}
			if len(n.Targets[0].Name.Parts) != 2 || n.Targets[0].Name.Parts[0].Name != "d.dot" || n.Targets[1].Name.Parts[0].Name != "s" {
				t.Fatal("qualified target segments or original order lost")
			}
			var events []ast.Node
			_, ok = n.Accept(extensionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				events = append(events, node)
				return node, false
			}})
			if !ok {
				t.Fatal("visitor stopped")
			}
			index := func(want ast.Node) int {
				for i, node := range events {
					if node == want {
						return i
					}
				}
				return -1
			}
			if index(n.Using) < 1 || index(n.Targets[0]) <= index(n.Using) || index(n.Targets[1]) <= index(n.Targets[0]) {
				t.Fatal("source-before-target visitor order changed")
			}
		})
	}
}

func TestDMLNestedRelationCombinations(t *testing.T) {
	t.Parallel()
	for _, tc := range []struct {
		name, sql         string
		joins, sources    int
		natural, straight bool
	}{
		{"natural_left", "UPDATE t NATURAL LEFT JOIN s SET t.a=1", 1, 2, true, false},
		{"straight", "UPDATE t STRAIGHT_JOIN s ON t.a=s.a SET t.a=1", 1, 2, false, true},
		{"right", "UPDATE t RIGHT JOIN s USING(a) SET t.a=1", 1, 2, false, false},
		{"right_group", "UPDATE t LEFT JOIN (s JOIN q ON s.a=q.a) ON t.a=s.a SET t.a=1", 2, 3, false, false},
		{"left_group", "UPDATE (t LEFT JOIN s ON t.a=s.a) JOIN q ON s.a=q.a SET t.a=1", 2, 3, false, false},
		{"comma_chain", "UPDATE t,s,q SET t.a=s.a WHERE s.a=q.a", 3, 3, false, false},
		{"lateral_select", "UPDATE t,LATERAL (SELECT 1 AS a) AS q SET t.a=q.a", 2, 2, false, false},
		{"lateral_set", "UPDATE t,LATERAL (SELECT 1 AS a UNION SELECT 2) AS q SET t.a=q.a", 2, 2, false, false},
		{"derived_set", "UPDATE (SELECT 1 AS a UNION SELECT 2) AS q SET a=1", 0, 1, false, false},
		{"delete_group", "DELETE x,y FROM t AS x LEFT JOIN (s AS y JOIN q ON y.a=q.a) ON x.a=y.a", 2, 3, false, false},
		{"delete_lateral", "DELETE FROM x USING t AS x,LATERAL (SELECT 1) AS q", 2, 2, false, false},
	} {
		t.Run(tc.name, func(t *testing.T) {
			t.Parallel()
			n := mustParseOne(t, tc.sql)
			var joins, sources int
			var natural, straight bool
			_, ok := n.Accept(extensionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				switch node := node.(type) {
				case *ast.JoinExpr:
					joins++
					natural = natural || node.Natural
					straight = straight || node.StraightJoin
				case *ast.TableSource:
					sources++
				}
				return node, false
			}})
			if !ok || joins != tc.joins || sources != tc.sources || natural != tc.natural || straight != tc.straight {
				t.Fatalf("relation shape: joins=%d sources=%d natural=%v straight=%v", joins, sources, natural, straight)
			}
			var root ast.ResultSetNode
			switch node := n.(type) {
			case *ast.UpdateStmt:
				root = node.Table
			case *ast.DeleteStmt:
				root = node.Using
			}
			if tc.name == "right_group" || tc.name == "delete_group" {
				join := root.(*ast.JoinExpr)
				_, left := join.Left.(*ast.TableSource)
				_, right := join.Right.(*ast.JoinExpr)
				if !left || !right {
					t.Fatal("right-associated join group was flattened or reordered")
				}
			}
			if tc.name == "left_group" {
				join := root.(*ast.JoinExpr)
				_, left := join.Left.(*ast.JoinExpr)
				_, right := join.Right.(*ast.TableSource)
				if !left || !right {
					t.Fatal("left-associated join group was flattened or reordered")
				}
			}
			canonical := restoreStmt(t, n)
			again := mustParseOne(t, canonical)
			if restoreStmt(t, again) != canonical {
				t.Fatal("relation parentheses or association is not canonical-stable")
			}
		})
	}
}

func TestDMLKeepsParametersAndASTAcrossReuse(t *testing.T) {
	t.Parallel()
	for _, sql := range []string{
		"UPDATE `库.dot`.`表``名` PARTITION(p0) AS `别` USE INDEX(i) SET a=?,b=? WHERE c=? ORDER BY a LIMIT ? RETURNING ?",
		"WITH c AS (SELECT ?) DELETE FROM `库.dot`.`表``名` PARTITION(p0) USE INDEX(i) WHERE a=? ORDER BY b LIMIT ? RETURNING ?",
	} {
		t.Run(sql, func(t *testing.T) {
			p := parserpkg.New()
			n, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			canonical := restoreStmt(t, n)
			var params []*ast.ParamMarkerExpr
			var nodes []ast.Node
			_, ok := n.Accept(extensionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				nodes = append(nodes, node)
				if param, ok := node.(*ast.ParamMarkerExpr); ok {
					params = append(params, param)
				}
				return node, false
			}})
			if !ok || len(params) != strings.Count(sql, "?") {
				t.Fatal("parameters not all visited exactly once")
			}
			sort.Slice(params, func(i, j int) bool { return params[i].Span().Start < params[j].Span().Start })
			spans := make([]loc.Span, len(nodes))
			texts := make([]string, len(nodes))
			for i, node := range nodes {
				spans[i] = node.Span()
				texts[i] = node.Text()
			}
			syntax, err := json.Marshal(n)
			if err != nil {
				t.Fatal(err)
			}
			for i, param := range params {
				span := param.Span()
				if param.Index != i || !span.Valid() || sql[span.Start:span.End] != "?" {
					t.Fatalf("parameter %d index=%d span=%v", i, param.Index, span)
				}
			}
			for _, next := range []string{"UPDATE other SET a=9", "DELETE FROM", "SELECT ? FROM q", "DELETE FROM other WHERE a=2"} {
				_, _ = p.ParseOneStmt(next)
				if got := restoreStmt(t, n); got != canonical {
					t.Fatalf("reuse changed old AST: %s", got)
				}
				for i, node := range nodes {
					if node.Span() != spans[i] || node.Text() != texts[i] {
						t.Fatal("reuse changed original node span or text")
					}
				}
				again, err := json.Marshal(n)
				if err != nil || string(again) != string(syntax) {
					t.Fatal("reuse changed syntax data, including Raw/Quote or name segments")
				}
				for i, param := range params {
					if param.Index != i || sql[param.Span().Start:param.Span().End] != "?" {
						t.Fatal("reuse changed parameter index or source range")
					}
				}
			}
		})
	}
}

func TestDMLOuterFieldContracts(t *testing.T) {
	t.Parallel()
	update := reflect.TypeFor[ast.UpdateStmt]()
	deleteStmt := reflect.TypeFor[ast.DeleteStmt]()
	for _, tc := range []struct {
		name   string
		typ    reflect.Type
		base   reflect.Type
		fields []string
	}{
		{"update", update, reflect.TypeFor[pkast.BaseUpdateStmt](), []string{"BaseUpdateStmt", "With", "Priority", "IgnoreErr", "MultipleTable", "TableHints"}},
		{"delete", deleteStmt, reflect.TypeFor[pkast.BaseDeleteStmt](), []string{"BaseDeleteStmt", "With", "Targets", "Priority", "IgnoreErr", "Quick", "IsMultiTable", "BeforeFrom", "TableHints"}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			if tc.typ.NumField() != len(tc.fields) || tc.typ.Field(0).Type != tc.base || !tc.typ.Field(0).Anonymous {
				t.Fatal("outer shape or value embedding changed")
			}
			for i, name := range tc.fields {
				if tc.typ.Field(i).Name != name {
					t.Fatalf("field %d=%s want %s", i, tc.typ.Field(i).Name, name)
				}
			}
		})
	}
	if field, _ := deleteStmt.FieldByName("Targets"); field.Type != reflect.TypeFor[[]*ast.TableName]() {
		t.Fatal("targets lost their concrete type")
	}
	var order *ast.OrderByClause
	var limit *ast.Limit
	if order.OrderByClauseCore() != nil || limit.LimitCore() != nil {
		t.Fatal("typed-nil clause core is not safe")
	}
}

func TestSyntaxInsertColumns(t *testing.T) {
	for _, tc := range []struct {
		name, sql string
		absent    bool
	}{
		{"absent", "INSERT INTO t VALUES (1)", true}, {"empty", "INSERT INTO t () VALUES (1)", false},
	} {
		t.Run(tc.name, func(t *testing.T) {
			columns := mustParseOne(t, tc.sql).(*ast.InsertStmt).Columns
			if (columns == nil) != tc.absent || len(columns) != 0 {
				t.Fatalf("columns=%#v, want absent=%v", columns, tc.absent)
			}
		})
	}
	const sql = "INSERT INTO t (`a.b`.`列`) VALUES (1)"
	stmt := mustParseOne(t, sql).(*ast.InsertStmt)
	column, ok := stmt.Columns[0].(*ast.ColumnRef)
	if !ok || len(column.Name.Parts) != 2 || column.Name.Parts[0].Name != "a.b" || column.Name.Parts[1].Name != "列" || column.Span() != column.Name.Span {
		t.Fatalf("qualified column=%#v", stmt.Columns)
	}
	for i, want := range []string{"`a.b`", "`列`"} {
		part := column.Name.Parts[i]
		if part.Raw != want || part.Quote != lex.QuoteBacktick || unsafe.StringData(part.Raw) != unsafe.StringData(sql[part.Span.Start:]) {
			t.Fatalf("column identifier=%+v", part)
		}
	}
	if raw, err := column.Span().Slice(sql); err != nil || raw != "`a.b`.`列`" {
		t.Fatalf("column raw=%q error=%v", raw, err)
	}
}

func TestIndexNamesSyntax(t *testing.T) {
	for _, tc := range []struct {
		name, sql, hint string
		want            []string
	}{
		{"hint", "SELECT * FROM t USE INDEX (`索``名`, plain)", "USE INDEX (`索``名`, plain)", []string{"索`名", "plain"}},
		{"hint primary", "SELECT * FROM t FORCE INDEX FOR JOIN (primary)", "FORCE INDEX FOR JOIN (primary)", []string{"primary"}},
		{"hint empty", "SELECT * FROM t USE INDEX ()", "USE INDEX ()", nil},
		{"analyze", "ANALYZE TABLE t INDEX `索``名`, plain", "", []string{"索`名", "plain"}},
		{"analyze partition", "ANALYZE TABLE t PARTITION p INDEX `索``名`, plain WITH 2 BUCKETS", "", []string{"索`名", "plain"}},
		{"alter analyze", "ALTER TABLE t ANALYZE PARTITION p INDEX `索``名`, plain WITH 2 BUCKETS", "", []string{"索`名", "plain"}},
		{"persistent", "ANALYZE TABLE t PERSISTENT FOR COLUMNS () INDEXES (`索``名`, plain)", "", []string{"索`名", "plain"}},
		{"persistent all", "ANALYZE TABLE t PERSISTENT FOR COLUMNS ALL INDEXES ALL", "", nil},
		{"persistent empty", "ANALYZE TABLE t PERSISTENT FOR COLUMNS () INDEXES ()", "", []string{}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parserpkg.New()
			stmt, err := p.ParseOneStmt(tc.sql)
			if err != nil {
				t.Fatal(err)
			}
			get := func(stmt ast.StmtNode) []lex.Ident {
				switch n := stmt.(type) {
				case *ast.SelectStmt:
					hint := n.From.FromClauseCore().Table.(*ast.JoinExpr).Left.(*ast.TableSource).IndexHints[0]
					return hint.IndexNames
				case *ast.AnalyzeTableStmt:
					return n.IndexNames
				default:
					t.Fatalf("unexpected statement %T", stmt)
					return nil
				}
			}
			ids := get(stmt)
			if (ids == nil) != (tc.want == nil) || len(ids) != len(tc.want) {
				t.Fatalf("index list = %+v, want %+v (nil=%v)", ids, tc.want, tc.want == nil)
			}
			for i, id := range ids {
				if id.Name != tc.want[i] || !id.Present() {
					t.Fatalf("index %d = %+v, want %q", i, id, tc.want[i])
				}
				if got, err := id.Span.Slice(tc.sql); err != nil || got != id.Raw {
					t.Fatalf("identifier selects %q (%v), raw=%q", got, err, id.Raw)
				}
				if strings.HasPrefix(id.Raw, "`") {
					if id.Quote != lex.QuoteBacktick {
						t.Fatalf("quoted identifier lost quote: %+v", id)
					}
				} else if id.Name != id.Raw || id.Quote != lex.QuoteUnquoted || unsafe.StringData(id.Raw) != unsafe.StringData(tc.sql[id.Span.Start:]) {
					t.Fatalf("unquoted identifier lost input slicing: %+v", id)
				}
			}
			if tc.hint != "" {
				hint := stmt.(*ast.SelectStmt).From.FromClauseCore().Table.(*ast.JoinExpr).Left.(*ast.TableSource).IndexHints[0]
				if selected, err := hint.Span.Slice(tc.sql); err != nil || selected != tc.hint {
					t.Fatalf("hint span selects %q (%v), want %q", selected, err, tc.hint)
				}
			}
			snapshot := append([]lex.Ident(nil), ids...)
			canonical := restoreStmt(t, stmt)
			reparsed, err := p.ParseOneStmt(canonical)
			if err != nil {
				t.Fatalf("reparse %q: %v", canonical, err)
			}
			next := get(reparsed)
			if (next == nil) != (ids == nil) || len(next) != len(ids) {
				t.Fatal("round trip changed index list presence")
			}
			for i := range ids {
				if next[i].Name != ids[i].Name {
					t.Fatalf("round trip changed index %d: %q -> %q", i, ids[i].Name, next[i].Name)
				}
			}
			if !reflect.DeepEqual(ids, snapshot) && len(ids) != 0 || restoreStmt(t, stmt) != canonical {
				t.Fatal("parser reuse changed retained index syntax")
			}
		})
	}
}

func TestDMLConstructionAndReuse(t *testing.T) {
	for _, tc := range []struct{ name, sql string }{
		{"insert_values_options", "INSERT LOW_PRIORITY IGNORE INTO `表` PARTITION(p0) (`列`) VALUES (?) AS r(x) ON DUPLICATE KEY UPDATE `列`=? RETURNING `列`"},
		{"insert_select", "INSERT INTO t (a) SELECT ?"},
		{"insert_paren_select", "INSERT INTO t (a) (SELECT ?)"},
		{"insert_setop", "INSERT INTO t (a) SELECT ? UNION SELECT ?"},
		{"insert_with", "INSERT INTO t (a) WITH c AS (SELECT ?) SELECT * FROM c"},
		{"insert_paren_with", "INSERT INTO t (a) (WITH c AS (SELECT ?) SELECT * FROM c)"},
		{"insert_no_columns", "INSERT INTO t VALUES (?) AS r"},
		{"insert_set", "INSERT INTO t SET `列`=? AS r"},
		{"insert_empty_columns", "INSERT INTO t () VALUES (1)"},
		{"insert_empty_set", "INSERT INTO t SET"},
		{"update_single", "UPDATE /*+ MAX_EXECUTION_TIME(1) */ LOW_PRIORITY IGNORE t SET `列`=? WHERE a=? ORDER BY a LIMIT ? RETURNING `列`"},
		{"update_multi", "UPDATE LOW_PRIORITY IGNORE t,u SET t.a=? WHERE t.a=u.a RETURNING t.a"},
		{"update_with", "WITH c AS (SELECT ?) UPDATE t SET a=? RETURNING a"},
		{"delete_single", "DELETE /*+ MAX_EXECUTION_TIME(1) */ LOW_PRIORITY QUICK IGNORE FROM `表` PARTITION(p0) USE INDEX(i) WHERE a=? ORDER BY a LIMIT ? RETURNING a"},
		{"delete_before", "DELETE LOW_PRIORITY QUICK IGNORE t,u FROM t JOIN u USING(a) WHERE a=?"},
		{"delete_using", "DELETE LOW_PRIORITY QUICK IGNORE FROM t,u USING t JOIN u USING(a) WHERE a=? ORDER BY a LIMIT ?"},
		{"delete_with", "WITH c AS (SELECT ?) DELETE FROM t WHERE a=? RETURNING a"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parserpkg.New()
			n, err := p.ParseOneStmt(tc.sql)
			if err != nil {
				t.Fatal(err)
			}
			if raw, err := n.Span().Slice(tc.sql); err != nil || raw != tc.sql {
				t.Fatalf("statement raw=%q error=%v", raw, err)
			}
			var returning *ast.FieldList
			switch stmt := n.(type) {
			case *ast.InsertStmt:
				returning = stmt.Returning
				if tc.name == "insert_values_options" {
					table := stmt.Table.(*ast.TableName)
					if !stmt.IgnoreErr || stmt.Priority == 0 || len(table.PartitionNames) != 1 || stmt.RowAlias == nil || stmt.RowAlias.Name.Name != "r" || len(stmt.RowAlias.Columns) != 1 || len(stmt.OnDuplicate) != 1 {
						t.Fatalf("insert options lost: %#v", stmt)
					}
					if raw, err := table.Span().Slice(tc.sql); err != nil || raw != "`表` PARTITION(p0)" {
						t.Fatalf("insert target raw=%q error=%v", raw, err)
					}
				}
				if strings.Contains(tc.name, "select") || tc.name == "insert_setop" || strings.Contains(tc.name, "with") {
					if stmt.Query == nil || stmt.Values != nil || stmt.Assignments != nil || len(stmt.Columns) != 1 {
						t.Fatalf("query source slots changed: %#v", stmt)
					}
				}
				if tc.name == "insert_no_columns" && (stmt.Columns != nil || stmt.RowAlias == nil || len(stmt.Values) != 1) {
					t.Fatal("absent columns or VALUES row alias lost")
				}
				if tc.name == "insert_empty_columns" && (stmt.Columns == nil || len(stmt.Columns) != 0) {
					t.Fatal("explicit empty columns became absent")
				}
				if tc.name == "insert_empty_set" && (stmt.Assignments == nil || len(stmt.Assignments) != 0 || stmt.Values != nil) {
					t.Fatal("explicit empty SET became absent")
				}
				if tc.name == "insert_set" && (len(stmt.Assignments) != 1 || stmt.RowAlias == nil || stmt.Query != nil || stmt.Values != nil) {
					t.Fatal("SET source or row alias lost")
				}
			case *ast.UpdateStmt:
				returning = stmt.Returning
				if stmt.Table == nil || len(stmt.Assignments) != 1 || stmt.MultipleTable {
					t.Fatalf("update construction=%#v", stmt)
				}
				if tc.name == "update_single" && (stmt.Priority == 0 || !stmt.IgnoreErr || len(stmt.TableHints) != 1 || stmt.Where == nil || stmt.OrderBy == nil || stmt.Limit == nil) {
					t.Fatal("single UPDATE options lost")
				}
				if tc.name == "update_multi" && (stmt.Priority == 0 || !stmt.IgnoreErr || stmt.OrderBy != nil || stmt.Limit != nil) {
					t.Fatal("multi UPDATE options crossed variants")
				}
				if tc.name == "update_with" && stmt.With == nil {
					t.Fatal("UPDATE WITH lost")
				}
			case *ast.DeleteStmt:
				returning = stmt.Returning
				if tc.name == "delete_before" || tc.name == "delete_using" {
					if !stmt.IsMultiTable || stmt.BeforeFrom != (tc.name == "delete_before") || stmt.Table != nil || stmt.Using == nil || len(stmt.Targets) != 2 || stmt.Priority == 0 || !stmt.IgnoreErr || !stmt.Quick {
						t.Fatalf("multi DELETE roles/options=%#v", stmt)
					}
					if (stmt.OrderBy != nil) != (tc.name == "delete_using") || (stmt.Limit != nil) != (tc.name == "delete_using") {
						t.Fatal("multi DELETE tails crossed variants")
					}
				} else if stmt.IsMultiTable || stmt.Table == nil || stmt.Using != nil {
					t.Fatal("single DELETE roles changed")
				}
				if tc.name == "delete_single" {
					source := stmt.Table.(*ast.TableSource)
					if source.Alias.Present() || len(source.IndexHints) != 1 || stmt.Priority == 0 || !stmt.IgnoreErr || !stmt.Quick || len(stmt.TableHints) != 1 || stmt.Where == nil || stmt.OrderBy == nil || stmt.Limit == nil {
						t.Fatal("single DELETE options lost")
					}
					if raw, err := source.Span().Slice(tc.sql); err != nil || raw != "`表` PARTITION(p0) USE INDEX(i)" {
						t.Fatalf("delete source raw=%q error=%v", raw, err)
					}
				}
				if tc.name == "delete_with" && stmt.With == nil {
					t.Fatal("DELETE WITH lost")
				}
			default:
				t.Fatalf("statement=%T", n)
			}
			if i := strings.Index(tc.sql, " RETURNING "); i >= 0 {
				if returning == nil {
					t.Fatal("RETURNING lost")
				}
				if raw, err := returning.Span().Slice(tc.sql); err != nil || raw != tc.sql[i+len(" RETURNING "):] {
					t.Fatalf("returning raw=%q error=%v", raw, err)
				}
			}
			before := restoreStmt(t, n)
			if _, err := p.ParseOneStmt("DELETE FROM"); err == nil {
				t.Fatal("accepted missing DELETE target")
			}
			recovered, err := p.ParseOneStmt("SELECT ?")
			if err != nil || recovered.(*ast.SelectStmt).Fields.Items[0].Expr.(*ast.ParamMarkerExpr).Index != 0 {
				t.Fatalf("reuse parameter reset: %v", err)
			}
			if restoreStmt(t, n) != before {
				t.Fatal("reuse changed retained DML")
			}
		})
	}
}
