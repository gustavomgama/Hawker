# State check constraints

## Goal

`hawker_profiles.availability` and `stops.status` gain DB check constraints, and
`HawkerProfile` gains the model validation it never had, so §7's "enforce
invariants twice" holds for both state columns instead of `status` only.

## Non-goals

- No constraint on `broadcasting` (a boolean is already typed).
- No new status value, no expiry job: `expired` stays declared and unused.
- No `NOT NULL`/type change on any existing column.

## Acceptance checks

- `ruby bin/rails test test/models/hawker_profile_test.rb test/models/stop_test.rb`
  → passes; each new test first fails with `ActiveRecord::StatementInvalid` not raised.
- `ruby bin/ci` → exit 0, `45 files inspected`, counts grow by 2 runs.
- `git diff -- db/schema.rb` shows both `check_constraint` lines after
  `ruby bin/rails db:migrate`.

## Files expected to change

- `db/migrate/20261128200000_add_state_check_constraints.rb`
- `app/models/hawker_profile.rb`
- `test/models/hawker_profile_test.rb`, `test/models/stop_test.rb`
- `db/schema.rb` (generated), `AGENTS.md` §4/§7, `TASK.md`

## Impact

- `Stop.request!`, `accept!`, `arrive!`, `fulfill!`, `decline!`, `void!`, `drop!`
  write only declared statuses — unaffected.
- `HawkerProfile#go_online!`, `go_offline!`, `pause!`, `resume!` write only
  `online`/`offline` — unaffected.
- `db:prepare` on an existing database validates the constraint against current
  rows; every row was written through those methods, so it passes. A database
  holding a hand-inserted value would fail the migration loudly, which is the
  point.

## Risks

- strong_migrations takes an `ACCESS EXCLUSIVE` lock to validate; on this
  single-row table that is free, and splitting into `validate: false` plus a
  second migration would be ceremony for four rows.
