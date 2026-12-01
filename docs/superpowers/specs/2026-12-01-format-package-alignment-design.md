# Format package alignment

Status: approved on December 1, 2026; the user selected "Proceed with the design" through the confirmation tool.

## Goal

Align the complete public facade and test responsibilities of myparser/format and pgparser/format over the existing parserkit/format implementation. Preserve each dialect's SQL output, quoting, escaping, flag priorities, and writer errors.

## Starting evidence

- parserkit: f1f049a0d860b7899028c4ec01cd1c02a4b33f6b.
- myparser: 02356b667d4b7cc546920de246d25fafc385b6c3.
- pgparser: be36080eff54985f684f95474a7c3f215dff4f59.
- Both dialect directories contain format.go and format_test.go.
- Both already alias Formatter, RestoreFlags, and RestoreCtx from parserkit and forward context creation to a zero DialectConfig with caller-supplied flags.
- MySQL exposes IndentFormatter, FlatFormatter, and OutputFormat as functions. PostgreSQL exposes them as assignable function variables. A current source search found no reassignment of these entry points in the three repositories.
- MySQL has TestFormat and TestRestoreCtx; PostgreSQL has TestRestoreCtx. Both restore-context tests already cover dialect defaults and flag priorities.
- Fresh go test -count=1 ./format passed in all three repositories. Parserkit used GOWORK=off; dialects used the existing external temporary workspace resolving unpublished parserkit v1.1.0.
- The three relevant format files and dialect tests have no recorded graph coverage issue. Exact source reads provide the current declaration and behavior evidence; the graph remains best-effort.

## Approaches

1. Keep both dialect facades and align their declaration kinds, signatures, and contract coverage. PostgreSQL's three function variables become forwarding functions matching MySQL. Keep shared algorithms in parserkit. This is the recommended approach because it stays within one directory's responsibilities and preserves call syntax.
2. Remove the facades and update callers to import parserkit/format directly with explicit dialect configuration. This removes a layer but spreads changes across AST, parser, opcode, and types callers and moves dialect policy into many locations. Defer this separate architecture change.

## Proposed design

- Inventory every exported declaration in both facades and classify each difference before editing. Keep existing names, including RestoreKeyWordUppercase/Lowercase, and current argument order.
- Use real functions for all four callable facade entry points in both dialects. Add no registration hooks, mutable defaults, compatibility aliases, or formatting implementation copies.
- Retain MySQL's backtick identifiers and escaped backslashes, and PostgreSQL's double-quoted identifiers and unchanged backslashes. Explicit zero flags must continue to request no implicit quote policy.
- Align public forwarding tests for IndentFormatter, FlatFormatter, and OutputFormat. Preserve existing restore-context cases, assertions, flag precedence, and dialect-specific expected values. Add only facade-level checks missing from the current suites; keep algorithm tests in parserkit.
- Verify that writer failures remain observable through the shared context. Change parserkit code only if a regression demonstrates a shared defect; otherwise it remains read-only.
- Do not change grammar, generated parsers, AST models, module versions, checksums, or dependency wiring. Protect PostgreSQL's seven existing unstaged document deletions.

## Scope and compatibility

Expected production change: pgparser/format/format.go. Tests and completion records may change in both dialect repositories. Changes to shared formatting algorithms or caller APIs beyond the three declaration kinds require a new finding and an explicit scope note.

Callers keep the same function names and signatures. Code assigning new implementations to PostgreSQL's three exported variables will stop compiling; no such assignments were found in this workspace, and the established project policy requires no compatibility shim. Formatting output remains unchanged.

## Verification

- Save declaration kinds/signatures, existing test entries, target-file hashes, grammar/generated-file hashes, and starting Git status.
- Run focused facade tests, then build, vet, race/shuffle tests, and lint in affected repositories; run lints sequentially.
- Run both generated-parser checks separately from tests and compare protected grammar/generated hashes.
- Verify consumers with GOWORK=off and temporary modfiles; commit no local replacements and fabricate no release checksums.
- Complete ponytail-review, address material findings, and repeat the applicable gates after code changes.
- Record the exact scope, intentional dialect differences, preserved tests and deletions, and verified revisions. Do not push, publish, or tag.

This is a small facade alignment, not a formatting rewrite or performance project. Continue with the established inline execution method.
