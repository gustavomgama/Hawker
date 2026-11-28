# Broadcasting requires a working hawker

## Goal

`hawker_profiles.broadcasting` can only be true while `availability = 'online'`, enforced
by a model validation and by a DB check constraint, so a row the app cannot produce
cannot make `PositionsController` accept position pings for an offline hawker.

## Non-goals

- Merging the two columns. Pausing still leaves the hawker online (§2 of the product doc).
- Changing any route, response code or broadcast.
- Changing `PrunePositionsJob` or the "Last seen at" gating.

## Acceptance checks

| Command | Expected |
| --- | --- |
| `ruby bin/rails test test/models/hawker_profile_test.rb` | `17 runs, 43 assertions, 0 failures` |
| `ruby bin/rails db:migrate`, then `git diff --exit-code -- db/schema.rb` | empty diff, exit `0` |
| `ruby bin/ci` | exit `0`, all steps pass |

## Files expected to change

- `app/models/hawker_profile.rb`: `validate :broadcasting_requires_working`.
- `db/migrate/20261128212000_add_broadcasting_check_constraint.rb`: constraint, `validate: false`.
- `db/migrate/20261128212100_validate_broadcasting_check_constraint.rb`: validates it.
- `db/schema.rb`: regenerated.
- `test/models/hawker_profile_test.rb`: model refusal and database refusal.
- `AGENTS.md`: §4 counts, §7 invariant.
- `TASK.md`: ticked item.

## Risks

- `go_online!` assigns both columns in one update, so validation sees the new availability;
  `go_offline!` assigns both too; `pause!`/`resume!` never set broadcasting on while offline.
  A future intent method that sets `broadcasting` before `availability` would now fail.
- The predicate is written `OR` form, the only shape that round-trips through `db/schema.rb`
  (AGENTS.md §17).
