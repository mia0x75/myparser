#!/usr/bin/env python3
"""Produce a bounded, tracked-source parser alignment baseline and migration map."""
import hashlib
import json
import re
import sys
from pathlib import Path

ROOTS = [Path(p) for p in sys.argv[1:]]
if len(ROOTS) != 2:
    raise SystemExit("usage: parser_alignment_report.py MY_WORKTREE PG_WORKTREE")

# Each entry is an explicit disposition, not a name-based heuristic.
MIGRATION = {
    "defElemNames": ("semantic list inspection", "utility_syntax.go", "retain; used to inspect option ASTs"),
    "hasDefElem": ("semantic list inspection", "utility_syntax.go", "retain; option presence predicate"),
    "reindexObjectName": ("dialect enum-to-name conversion", "names.go", "retain"),
    "mergeWhenClauses": ("mechanical list filter", "grammar.y", "inline; preserve order and nil"),
    "alterTableSpecs": ("mechanical list filter", "grammar.y", "inline; preserve order and nil"),
    "objectTypeName": ("AST enum-to-SQL name conversion", "names.go", "retain"),
    "commentPtr": ("pure string-to-pointer field mapping", "grammar.y", "inline; preserve empty-string-to-nil"),
    "makeIndexColNameList": ("AST/list conversion with field defaults", "builder_ddl.go", "retain; two input node forms and Length=-1"),
    "commentNameParts": ("recursive comment target/name conversion", "comment_syntax.go", "retain; catalog qualifier rule"),
    "commentArgsSuffix": ("AST SQL restoration", "comment_syntax.go", "retain; Restore error behavior"),
    "commentNodeString": ("AST SQL restoration", "comment_syntax.go", "retain; Restore error behavior"),
    "exprList1": ("mechanical singleton list wrapper", "grammar.y", "inline; preserve nil input"),
    "exprList": ("mechanical expression-list wrapper", "grammar.y", "inline; preserve nil/empty and order"),
    "defElems": ("mechanical typed list filter", "grammar.y", "inline; preserve order and nil"),
    "defElemsToDatabaseOptions": ("AST/domain value conversion", "utility_syntax.go", "retain; option-name/value/default mapping"),
    "nodeList": ("grammar value-to-List adapter", "grammar.y", "inline; preserve accepted variants and nil"),
    "jsonValueType": ("AST enum conversion", "grammar.y", "inline direct enum cast"),
    "exprOrNil": ("AST expression type filter", "expression_syntax.go", "retain; unsupported nodes map to nil"),
    "tableElements": ("multi-output typed-list partition", "builder_ddl.go", "retain; nil and category ordering"),
    "inheritTableNames": ("AST node/name conversion", "names.go", "retain; converts RangeVar and String forms"),
    "viewCheckOption": ("AST enum conversion", "utility_syntax.go", "retain; default-local behavior"),
    "defElemInt": ("AST numeric value extraction", "expression_syntax.go", "retain; supports Integer and ValueExpr"),
    "transactionModes": ("option-list semantic decoding", "transaction_syntax.go", "retain; case/value/default and pointer semantics"),
    "explainOptionList": ("option-list display conversion", "utility_syntax.go", "retain; string/integer formatting"),
    "inBraces": ("query-node mutation/wrapping", "query_syntax.go", "retain; node-kind-specific representation"),
    "databaseOptions": ("single-call forwarding wrapper", "grammar.y", "inline by calling defElemsToDatabaseOptions directly"),
    "truncateOnly": ("statement option interpretation", "utility_syntax.go", "retain; first item only"),
    "dropBehaviorName": ("AST enum-to-SQL name conversion", "utility_syntax.go", "retain; default RESTRICT"),
    "showStmtType": ("keyword alias-to-AST enum conversion", "utility_syntax.go", "retain; case folding and aliases"),
    "indexIncludeNames": ("mechanical typed-list mapping", "grammar.y", "inline; preserve both input forms/order"),
    "doExprs": ("DO option/body semantic conversion", "do_syntax.go", "retain; wraps source text in ValueExpr"),
    "doLanguage": ("DO option extraction", "do_syntax.go", "retain; first matching string option"),
    "routineDropTargets": ("recursive/list normalization and span repair", "routine_syntax.go", "retain; nil signature and invalid synthetic spans"),
    "serverOptions": ("AST field mapping over option list", "grammar.y", "inline; preserve filtering and string-only value"),
    "resourceGroupVCPU": ("resource-group numeric/list decoding", "resource_group_syntax.go", "retain; bounds, forms, and uint conversion"),
    "resourceGroupThreadPriority": ("resource-group validation/diagnostic", "resource_group_syntax.go", "retain; range check and lexer error"),
    "resourceGroupState": ("resource-group value-to-enum conversion", "resource_group_syntax.go", "retain; disable/default semantics"),
    "exprIntValue": ("AST numeric value extraction", "expression_syntax.go", "retain; signed/unsigned conversions"),
    "resultSetNodeOf": ("AST interface type adapter", "query_syntax.go", "retain; only TableSource/Join are accepted"),
}


def compress(lines):
    lines = sorted(set(lines))
    if not lines:
        return "—"
    parts = []
    start = last = lines[0]
    for line in lines[1:]:
        if line == last + 1:
            last = line
            continue
        parts.append(str(start) if start == last else f"{start}-{last}")
        start = last = line
    parts.append(str(start) if start == last else f"{start}-{last}")
    return ",".join(parts)


def exported(repo):
    rows = []
    for file in repo["parser_files"]:
        path = file["path"]
        for item in file["types"] + file["functions"] + file["var_declarations"]:
            if item["Name"][:1].isupper():
                rows.append({"path": path, "kind": item["Kind"], "name": item["Name"], "signature": item["Signature"]})
        for item in file["methods"]:
            if item["Name"][:1].isupper():
                rows.append({"path": path, "kind": "method", "receiver": item["Receiver"], "name": item["Name"], "signature": item["Signature"]})
        for group in file["const_declarations"]:
            for spec in group["specs"]:
                for index, name in enumerate(spec["names"]):
                    if not name[:1].isupper():
                        continue
                    values = spec.get("values") or []
                    value = values[index] if index < len(values) else "(inherited iota expression)"
                    signature = "const " + name
                    if spec.get("type"):
                        signature += " " + spec["type"]
                    if value:
                        signature += " = " + value
                    rows.append({"path": path, "kind": "constant", "name": name, "signature": signature})
    return rows


COUNTERPARTS = {
    "defElemNames": "No direct helper; MySQL options are built from its own grammar value forms.",
    "hasDefElem": "No direct helper; MySQL grammar matches its own option productions.",
    "reindexObjectName": "PG-only REINDEX grammar; no MySQL production found.",
    "mergeWhenClauses": "PG MERGE action; My grammar has no MERGE statement production (MERGE token is used as a view algorithm).",
    "alterTableSpecs": "My `AlterTableStmt` assigns the already-typed `AlterTableSpecList` directly in `grammar.y`.",
    "objectTypeName": "No equivalent name converter found; PG ObjectType enum is used by PG utility statements.",
    "commentPtr": "My comment fields are assigned inline; PG COMMENT ON statement has no MySQL counterpart.",
    "makeIndexColNameList": "My index AST uses its own index-key grammar/actions; no same helper found.",
    "commentNameParts": "PG COMMENT ON target-name lowering; no MySQL COMMENT ON production.",
    "commentArgsSuffix": "PG COMMENT ON routine signatures; no matching MySQL signature helper.",
    "commentNodeString": "PG COMMENT ON restore-text helper; no matching MySQL helper.",
    "exprList1": "No same helper; My grammar constructs expression slices inline.",
    "exprList": "No same helper; My grammar constructs expression slices inline.",
    "defElems": "No same helper; My grammar uses typed option productions and direct slices.",
    "defElemsToDatabaseOptions": "My database option parsing uses its own grammar/AST options, not PG DefElem conversion.",
    "nodeList": "No same helper; My grammar constructs concrete AST list/slice forms inline.",
    "jsonValueType": "No equivalent enum conversion helper found; JSON AST representations differ.",
    "exprOrNil": "No same helper; My grammar's expression values are typed directly.",
    "tableElements": "My CREATE TABLE action builds the MySQL table AST directly; there is no List partition helper.",
    "inheritTableNames": "PG INHERITS syntax; no MySQL inheritance production found.",
    "viewCheckOption": "My `ViewCheckOptionOpt` grammar production maps empty/CASCADED/LOCAL inline.",
    "defElemInt": "No DefElem equivalent; My has dialect-specific numeric conversion helpers.",
    "transactionModes": "No same helper; My transaction syntax/actions have their own option representation.",
    "explainOptionList": "My EXPLAIN options are interpreted through My-specific grammar/actions.",
    "inBraces": "My `parenQueryTail` handles its query parentheses representation.",
    "databaseOptions": "My database options are converted in My-specific grammar actions.",
    "truncateOnly": "PG TRUNCATE ONLY marker; My `TruncateTableStmt` has its own grammar action and no matching helper.",
    "dropBehaviorName": "No same helper; My drop behavior values are assigned by its own productions.",
    "showStmtType": "My SHOW target types are assigned by My-specific grammar productions.",
    "indexIncludeNames": "No same helper; PG INCLUDE index names are lowered from PG list nodes, while My index rules use My-specific AST inputs.",
    "doExprs": "My DO statement takes expressions; PG DO body text has different semantics.",
    "doLanguage": "PG DO LANGUAGE option has no equivalent in My's expression-based DO statement.",
    "routineDropTargets": "PG routine overload/signature adaptation; My uses different DROP routine syntax and AST.",
    "serverOptions": "My `ServerOption` grammar constructs its option nodes inline.",
    "resourceGroupVCPU": "My `ResourceGroupVCPU` actions use `getUint64FromNUM` inline; same concept, different numeric token model.",
    "resourceGroupThreadPriority": "My `ThreadPriorityOpt` performs its own `getUint64FromNUM`/`Atoi` range check inline.",
    "resourceGroupState": "My `ResourceGroupStateOpt` maps states in grammar; no shared helper.",
    "exprIntValue": "No same helper; PG ValueExpr numeric extraction is AST-specific.",
    "resultSetNodeOf": "No same helper; My query/result node representation uses different AST types.",
}


FOCUS_TESTS = {
    "mergeWhenClauses": "tests/parser_test.go: TestParseSQLMerge, TestParseSQLMergeStatement",
    "alterTableSpecs": "tests/advanced_test.go: TestParseSQLAlterTableSpecsAST, TestParseSQLAlterTableStructuredSpecsAST",
    "commentPtr": "tests/parser_test.go: TestParseSQLCommentOn; tests/comment_restore_test.go: TestRestoreCommentOperatorSignatures",
    "commentNameParts": "tests/parser_test.go: TestParseSQLCommentOn; tests/comment_restore_test.go: TestRestoreCommentOperatorSignatures",
    "commentArgsSuffix": "tests/comment_restore_test.go: TestRestoreCommentOperatorSignatures",
    "commentNodeString": "tests/parser_test.go: TestParseSQLCommentOn",
    "routineDropTargets": "tests/grammar_test.go: TestGrammarUnsignedRoutineDrop; tests/ddl_restore_test.go: TestRestoreRoutineDropTargets",
    "resourceGroupThreadPriority": "tests/ast_builder_util_test.go: TestResourceGroupThreadPriorityIntegerBounds",
    "databaseOptions": "tests/pg_correctness_test.go: TestRestoreDatabaseOptions",
    "makeIndexColNameList": "tests/parser_test.go: TestParseSQLCreateIndexOptionsAndDefaults",
    "viewCheckOption": "tests/ddl_names_test.go: TestConstraintAndViewNameSpelling",
    "inBraces": "tests/grammar_test.go: TestGrammarDisambiguation; full query tests",
    "serverOptions": "tests/server_restore_test.go: TestRestoreServerOptionNames",
}


inventory = json.loads(Path("/tmp/opencode/parser_refactor_inventory.json").read_text())
grammar_calls = json.loads(Path("/tmp/opencode/parser_grammar_calls.json").read_text())
result = {"repositories": [], "pg_helper_migration": []}
markdown = ["# Parser package baseline", "", "## Baseline", ""]
for repo, root, grammar in zip(inventory["repositories"], ROOTS, grammar_calls):
    grammar_path = root / "parser/grammar.y"
    generated_path = root / "parser/parser_generated.go"
    source = grammar_path.read_text()
    first, second = source.find("%%"), source.find("%%", source.find("%%") + 2)
    acts = []
    for start, end, body in __import__("parser_grammar_calls").actions(source):
        acts.append((start - 1, end + 1))
    skeleton = source
    for begin, end in reversed(acts):
        skeleton = skeleton[:begin] + "{<ACTION>}" + skeleton[end:]
    rules_text = source[first + 2:second]
    rules_skeleton = rules_text
    for begin, end in reversed(acts):
        if first + 2 <= begin and end <= second:
            rel_begin, rel_end = begin - (first + 2), end - (first + 2)
            rules_skeleton = rules_skeleton[:rel_begin] + " <ACTION> " + rules_skeleton[rel_end:]
    # Rule terminators are semicolons outside quoted grammar literals and comments.
    terminators = 0
    index = 0
    quote = None
    line_comment = block_comment = False
    while index < len(rules_skeleton):
        ch = rules_skeleton[index]
        nxt = rules_skeleton[index + 1] if index + 1 < len(rules_skeleton) else ""
        if line_comment:
            if ch == "\n":
                line_comment = False
        elif block_comment:
            if ch == "*" and nxt == "/":
                block_comment = False
                index += 1
        elif quote:
            if ch == "\\":
                index += 1
            elif ch == quote:
                quote = None
        elif ch == "/" and nxt == "/":
            line_comment = True
            index += 1
        elif ch == "/" and nxt == "*":
            block_comment = True
            index += 1
        elif ch in ('"', "'", "`"):
            quote = ch
        elif ch == ";":
            terminators += 1
        index += 1
    public_api = exported(repo)
    hash_grammar = hashlib.sha256(grammar_path.read_bytes()).hexdigest()
    hash_generated = hashlib.sha256(generated_path.read_bytes()).hexdigest()
    entry = {
        "repository": repo["name"], "root": str(root), "tracked_go_files": repo["tracked_go_file_count"],
        "parser_go_files": len(repo["parser_files"]), "tests_go_files": len(repo["tests_files"]),
        "test_functions": sum(len(f["test_functions"]) for f in repo["tests_files"]),
        "grammar_sha256": hash_grammar, "generated_sha256": hash_generated,
        "grammar_action_blocks": len(acts), "grammar_rule_terminators": terminators,
        "grammar_skeleton_sha256": hashlib.sha256(skeleton.encode()).hexdigest(),
        "grammar_preamble_sha256": hashlib.sha256(source[:first].encode()).hexdigest(),
        "exported_api_count": len(public_api),
        "exported_api": public_api,
    }
    result["repositories"].append(entry)
    markdown.extend([
        f"### {repo['name']}", "",
        f"- Tracked Go files: {repo['tracked_go_file_count']}; parser files: {len(repo['parser_files'])}; test files: {len(repo['tests_files'])}; test/benchmark/fuzz declarations: {entry['test_functions']}.",
        f"- Grammar actions: {entry['grammar_action_blocks']}; grammar rule terminators: {entry['grammar_rule_terminators']}.",
        f"- `grammar.y`: `{hash_grammar}`; action-masked grammar skeleton: `{entry['grammar_skeleton_sha256']}`; declaration preamble: `{entry['grammar_preamble_sha256']}`.",
        f"- `parser_generated.go`: `{hash_generated}`.",
        f"- Exported parser API declarations (including generated exported token constants): {len(public_api)}; full name/signature inventory is in `parser_alignment_baseline.json`.",
    ])
    markdown.append("")

pg = next(r for r in inventory["repositories"] if r["name"] == "pgparser")
pg_grammar = next(r for r in grammar_calls if r["repository"] == "pgparser")
my = next(r for r in inventory["repositories"] if r["name"] == "myparser")
my_grammar = next(r for r in grammar_calls if r["repository"] == "myparser")
my_functions = {}
for file in my["parser_files"]:
    for fn in file["functions"]:
        my_functions.setdefault(fn["Name"], []).append(file["path"])

pg_util_names = {
    fn["Name"]
    for file in pg["parser_files"] if file["path"] == "parser/ast_builder_util.go"
    for fn in file["functions"]
}
assert pg_util_names == set(MIGRATION), f"classification mismatch: {pg_util_names ^ set(MIGRATION)}"

markdown += ["## PG `ast_builder_util.go` migration table", "", "| Helper | Category / disposition | Proposed target | Call sites | My counterpart | Focus / risk |", "|---|---|---|---|---|---|"]
for file in pg["parser_files"]:
    if file["path"] != "parser/ast_builder_util.go":
        continue
    for fn in file["functions"]:
        name = fn["Name"]
        category, target, disposition = MIGRATION[name]
        g_lines = [row["line"] for row in pg_grammar["calls"] if row["name"] == name]
        go_lines = {}
        for source_file in pg["parser_files"]:
            if source_file["path"] in ("parser/grammar.y", "parser/parser_generated.go"):
                continue
            lines = [c["line"] for c in source_file["calls"] if c["name"] == name]
            if lines:
                go_lines[source_file["path"]] = lines
        call_text = f"grammar.y:{compress(g_lines)} ({len(g_lines)})"
        if go_lines:
            call_text += "; " + "; ".join(f"{p}:{compress(lines)} ({len(lines)})" for p, lines in go_lines.items())
        counterpart = COUNTERPARTS[name]
        focus_tests = FOCUS_TESTS.get(name, "full parser package suite; preserve nil/order/default/conversion behavior")
        markdown.append(f"| `{name}` | {category}; {disposition} | `{target}` | {call_text} | {counterpart} | {focus_tests} |")
        result["pg_helper_migration"].append({
            "helper": name, "category": category, "disposition": disposition, "target": target,
            "grammar_lines": g_lines, "grammar_call_count": len(g_lines), "go_call_lines": go_lines,
            "my_counterpart": counterpart, "focused_tests": focus_tests,
            "my_same_name_definitions": my_functions.get(name, []),
        })
markdown += ["", "## Baseline test results", "", "- myparser: `GOWORK=off go test ./...` passed (baseline log: `/tmp/opencode/myparser-parser-package-alignment-baseline-test.log`).", "- pgparser: `GOWORK=off go test ./...` passed (baseline log: `/tmp/opencode/pgparser-parser-package-alignment-baseline-test.log`).", "- Graph evidence caveat: PG index status reports partial/unusable files outside the parser scope and is not the source of completeness claims; exact helper lists/call sites were collected from tracked source AST and grammar scanning. Both grammars are read directly because `.y` files are not indexed.", ""]
Path("/tmp/opencode/parser_alignment_baseline.json").write_text(json.dumps(result, indent=2) + "\n")
Path("/tmp/opencode/parser_alignment_baseline.md").write_text("\n".join(markdown))
print(f"wrote parser_alignment_baseline.md/json; PG helper rows={len(result['pg_helper_migration'])}")
