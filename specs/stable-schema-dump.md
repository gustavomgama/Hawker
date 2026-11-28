## Goal

Make `db/schema.rb` a fixed point of the gate's dump → load → dump round trip, so
`ruby bin/ci` stops failing on its own schema step. The predicates written with `IN (...)`
over a string column (`hawker_profiles.availability`, `stops.status`, the
`index_stops_on_sequence` filter) are dumped as `= ANY (ARRAY[...]::text[])`; executing
that text stores a different expression, which the next dump prints with extra `::text`
casts.

## Non-goals

No change to which values are allowed, to `Stop`/`HawkerProfile` behaviour, or to the
`positions` range constraints, whose `BETWEEN` predicates round-trip unchanged.

## Acceptance checks

- `ruby bin/rails db:migrate` → migrations apply, `db/schema.rb` prints the `OR` form.
- `ruby bin/rails db:test:prepare` then `RAILS_ENV=test ruby bin/rails db:migrate` then
  `git diff --exit-code -- db/schema.rb` → empty diff, exit `0`.
- `ruby bin/ci` → exit `0`, `75 runs, 270 assertions, 0 failures`.

## Files expected to change

- `db/migrate/20261128211000_rebuild_varchar_array_predicates.rb` (new)
- `db/migrate/20261128211100_validate_rebuilt_check_constraints.rb` (new)
- `db/schema.rb` (regenerated)
- `AGENTS.md` (§4 counts, §17 trap), `TASK.md` (tick)

## Impact

Both constraints and the partial index keep identical semantics: the same accepted value
sets, unique `sequence` over `accepted`/`arrived` only. The index is dropped and rebuilt
concurrently, so uniqueness is unenforced for the duration of that build on a single-hawker
database.

## Risks

An interrupted `disable_ddl_transaction!` migration leaves a constraint missing or
unvalidated; recovery is re-running the migration by hand.
