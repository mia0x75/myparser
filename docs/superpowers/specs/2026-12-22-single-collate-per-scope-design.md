# Single COLLATE per Scope

## Intent

Reject repeated `COLLATE` clauses in one SQL syntax scope during parsing. The parser intentionally applies this rule even when MySQL or MariaDB accepts the input.

## Scope

- Reject a second column `COLLATE` in `CREATE TABLE` and `ALTER TABLE` column definitions.
- Reject repeated `COLLATE` in one `CREATE DATABASE`/`ALTER DATABASE` option list and one table option list.
- Reject chaining a second `COLLATE` onto an already collated expression.
- Keep one `COLLATE` valid in each scope. Independent columns, options, and expression operands remain independent.
- Do not change unrelated source, parserkit, or CI behavior.

## Approach

Enforce the rule in shared grammar reductions so all parser entry points return a parse error. Remove the now-redundant MySQL-only duplicate-column compatibility scan and update tests that currently expect duplicate clauses to parse.

## Verification

Add failing parse tests for each affected grammar scope, then run the repository build, vet, race tests, lint, and generated-parser consistency check.
