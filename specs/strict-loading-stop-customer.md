## Goal

`AGENTS.md` §15 told the next reader to `Add strict_loading on hot associations`. The hawker workspace renders `stop.customer.name` for every row in both lists, so that association is the hot one and the rule was never wired. Mark it `strict_loading` so a view that forgets `includes(:customer)` raises instead of adding a query per stop.

## Non-goals

- No other association changes. `Customer#stops` is never rendered in a loop.
- No new view, route, or behaviour: the workspace already preloads through `Stop.workspace_locals`.

## Acceptance checks

- `ruby bin/rails test test/models/stop_test.rb` — `a stop read without its customer preloaded refuses to guess` raises `ActiveRecord::StrictLoadingViolationError`.
- `ruby bin/rails test` — `76 runs, 271 assertions, 0 failures`.
- `ruby bin/ci` — exit `0`.

## Files expected to change

- `app/models/stop.rb` — `belongs_to :customer, strict_loading: true`.
- `test/models/stop_test.rb` — the guard test.
- `test/controllers/stops_controller_test.rb` — one assertion read its customer lazily; it now preloads.
- `AGENTS.md` §4 test counts, §15 states the rule as fact.

## Risks

- Strict loading is per-record, so `Stop.first.customer` raises even in a console. That is the point; use `Stop.includes(:customer).first` there.
- Any future code path that reads `stop.customer` off an unpreloaded record now raises. The two lists in `_workspace` are the only production readers and both preload.
