# Enforce the comment rule everywhere hard rule 1 names

## Goal

Hard rule 1 lists `app/`, `config/routes.rb`, `config/importmap.rb`, `config/ci.rb` and
`db/migrate` as files the app owns, but `test/comment_convention_test.rb` only scanned
`app/**`. A comment added to `config/routes.rb` passed the gate while the law forbade it.
The test now scans every path rule 1 names, so the rule is enforced instead of
remembered. `Dockerfile` moves from the guarded list to rule 1's exemptions: it is the
`rails new` scaffold whose dead Node/yarn block is host-blocked (`docker` is a hanging
shim here), so neither its code lines nor its comments can be verified by editing (§16).

## Non-goals

- Editing `Dockerfile`. Its dead Node/yarn lines and the comments explaining them stay
  until a Docker build can be run.
- Widening the scan to `test/`, `lib/`, `db/seeds.rb` or `Gemfile`. Rule 1 does not name
  them; `lib/` and `test/` are unguarded today and changing that is its own slice.
- Widening `COMMENT_LINE` to Markdown or YAML comment syntax.

## Acceptance checks

| Command | Expected |
| --- | --- |
| `ruby bin/rails test test/comment_convention_test.rb` | `1 runs, 2 assertions, 0 failures` |
| probe: append `# mutation probe` to `config/importmap.rb`, rerun | `Expected ["config/importmap.rb:6"] to be empty` |
| `ruby bin/rails test` | `80 runs, 290 assertions, 0 failures` |
| `ruby bin/ci` | exit `0`, all steps pass |

## Files expected to change

- `test/comment_convention_test.rb`: a frozen `GUARDED` list replaces the single `app/**`
  glob.
- `AGENTS.md`: rule 1 drops `Dockerfile` from the guarded list and adds it to the
  exemptions; §13 states the test's real scope; §16 records why the Dockerfile fix is
  host-blocked.
- `TASK.md`: ticked item.

## Impact

- Only the test and the documents it enforces change; no application code is touched, so
  no caller, route, schema or behaviour moves.
- The scan is still one glob pass over a handful of small files, so suite time is
  unchanged.
- A future comment in any newly guarded file now fails the gate. That is the point, and
  no such comment exists today: all four added paths were verified comment-free before the
  probe.

## Risks

- `db/migrate/*.rb` is a flat glob; a migration in a subdirectory would escape it. Rails
  does not generate subdirectories, and the schema-dump step would surface one anyway.
- The probe proves the new paths are scanned; it does not prove every path rule 1 could
  name in future is covered. Rule 1 and the `GUARDED` list must move together.
