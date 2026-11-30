# Parser structure verification

- Grammar action blocks: 2,344 in both worktrees.
- Action-masked grammar SHA-256: `b344a3c4bd6dc40548d74612a83d35f62556c4ce47093b8a27ac7bf52125c7ee`.
- Declaration/preamble SHA-256: `0fed6f06c00afd4bdd8194d958e7de230b4afd4fb43c09bd1a39b4fef47b1715`.
- PG generated parser is reproduced by `make generate-check`; only expected action-body changes remain.

Re-run the helper inventory with:

```sh
python3 docs/superpowers/parser_grammar_calls.py /path/to/myparser /path/to/pgparser
```
