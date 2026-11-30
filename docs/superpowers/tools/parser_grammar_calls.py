#!/usr/bin/env python3
"""Report parser helper calls inside tracked yacc action blocks."""
import json
import re
import sys
from pathlib import Path


def mask_go(text):
    out = list(text)
    i = 0
    state = "code"
    while i < len(text):
        c = text[i]
        n = text[i + 1] if i + 1 < len(text) else ""
        if state == "code":
            if c == "/" and n == "/":
                out[i] = out[i + 1] = " "
                i += 2
                state = "line"
                continue
            if c == "/" and n == "*":
                out[i] = out[i + 1] = " "
                i += 2
                state = "block"
                continue
            if c in ('"', "'", "`"):
                out[i] = " "
                state = {"\"": "string", "'": "rune", "`": "raw"}[c]
        elif state == "line":
            if c == "\n":
                state = "code"
            else:
                out[i] = " "
        elif state == "block":
            if c == "*" and n == "/":
                out[i] = out[i + 1] = " "
                i += 2
                state = "code"
                continue
            if c != "\n":
                out[i] = " "
        elif state in ("string", "rune"):
            if c == "\\":
                out[i] = " "
                if i + 1 < len(text):
                    if text[i + 1] != "\n":
                        out[i + 1] = " "
                    i += 2
                    continue
            elif (state == "string" and c == '"') or (state == "rune" and c == "'"):
                out[i] = " "
                state = "code"
            elif c != "\n":
                out[i] = " "
        elif state == "raw":
            if c == "`":
                out[i] = " "
                state = "code"
            elif c != "\n":
                out[i] = " "
        i += 1
    return "".join(out)


def actions(source):
    start = source.find("%%")
    if start < 0:
        raise ValueError("grammar has no first %% separator")
    end = source.find("%%", start + 2)
    if end < 0:
        raise ValueError("grammar has no second %% separator")
    source = source[:end]
    i = start + 2
    depth = 0
    action_start = None
    state = "grammar"
    quote = ""
    result = []
    while i < len(source):
        c = source[i]
        n = source[i + 1] if i + 1 < len(source) else ""
        if state == "grammar":
            if c == "/" and n == "/":
                state = "line"
                i += 2
                continue
            if c == "/" and n == "*":
                state = "block"
                i += 2
                continue
            if c in ('"', "'", "`"):
                quote = c
                state = "quoted"
            elif c == "{":
                depth = 1
                action_start = i + 1
                state = "action"
        elif state == "line":
            if c == "\n":
                state = "grammar"
        elif state == "block":
            if c == "*" and n == "/":
                state = "grammar"
                i += 2
                continue
        elif state == "quoted":
            if c == "\\":
                i += 2
                continue
            if c == quote:
                state = "grammar"
        elif state == "action":
            if c == "/" and n == "/":
                state = "action-line"
                i += 2
                continue
            if c == "/" and n == "*":
                state = "action-block"
                i += 2
                continue
            if c in ('"', "'", "`"):
                quote = c
                state = "action-quoted"
            elif c == "{":
                depth += 1
            elif c == "}":
                depth -= 1
                if depth == 0:
                    result.append((action_start, i, source[action_start:i]))
                    state = "grammar"
        elif state == "action-line":
            if c == "\n":
                state = "action"
        elif state == "action-block":
            if c == "*" and n == "/":
                state = "action"
                i += 2
                continue
        elif state == "action-quoted":
            if c == "\\":
                i += 2
                continue
            if c == quote:
                state = "action"
        i += 1
    if depth != 0:
        raise ValueError("unterminated grammar action")
    return result


def main():
    if len(sys.argv) != 3:
        raise SystemExit("usage: parser_grammar_calls.py MY_WORKTREE PG_WORKTREE")
    inv = json.loads(Path("/tmp/opencode/parser_refactor_inventory.json").read_text())
    out = []
    for repo, root in zip(inv["repositories"], sys.argv[1:]):
        root = Path(root)
        grammar_path = root / "parser/grammar.y"
        source = grammar_path.read_text()
        funcs = {}
        for file in repo["parser_files"]:
            if file["path"].endswith("parser_generated.go"):
                continue
            for fn in file["functions"]:
                funcs.setdefault(fn["Name"], []).append(file["path"])
        rows = []
        for start, _, body in actions(source):
            masked = mask_go(body)
            first_line = source.count("\n", 0, start) + 1
            for name, definitions in funcs.items():
                for match in re.finditer(r"\b" + re.escape(name) + r"\s*\(", masked):
                    line = first_line + body.count("\n", 0, match.start())
                    rows.append({"name": name, "definitions": definitions, "line": line})
        counts = {}
        for row in rows:
            counts[row["name"]] = counts.get(row["name"], 0) + 1
        out.append({"repository": repo["name"], "root": str(root), "actions": len(actions(source)), "calls": rows, "counts": counts})
        print(f"{repo['name']}: action_blocks={len(actions(source))}, helper_calls={len(rows)}, helpers={len(counts)}")
        for name, count in sorted(counts.items()):
            print(f"  {name}: {count}")
    Path("/tmp/opencode/parser_grammar_calls.json").write_text(json.dumps(out, indent=2) + "\n")


def self_test():
    grammar = '''%token WORD\n%%\nstmt: WORD { $$.x = call("}"); /* } */ } ;\n%%\n'''
    found = actions(grammar)
    assert len(found) == 1, found
    assert 'call("}")' in found[0][2], found[0][2]
    assert len(actions(grammar + 'func after() { /* ignored */ }')) == 1


if __name__ == "__main__":
    self_test()
    main()
