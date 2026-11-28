# Cover every transition the state machine refuses

## Goal

`AGENTS.md` §13 asks for a test per domain rule and names the state machine as the
current subject, but only "a stop cannot be accepted twice" was covered. One test now
drives all eight refusals: `requested` cannot arrive, fulfil or drop; `accepted` cannot
void, decline or fulfil; `arrived` cannot accept or decline. The three stops are then
reloaded to prove a refused call wrote nothing.

## Non-goals

- Changing `Stop` — `ensure_status!` already guards every pair; a mutation of one guard
  makes the new test fail, so no production code moved.
- The `expired` status: nothing produces it, and whether anything should is a user
  decision recorded in `TASK.md`.

## Acceptance checks

| Command | Expected |
| --- | --- |
| `ruby bin/rails test test/models/stop_test.rb` | `16 runs, 56 assertions, 0 failures` |
| `ruby bin/rails test` | `81 runs, 292 assertions, 0 failures` |
| `ruby bin/ci` | exit `0`, all steps pass |

## Files expected to change

- `test/models/stop_test.rb`: `"a stop cannot skip ahead or move twice"`.
- `AGENTS.md`: §4 run and assertion counts.
- `TASK.md`: ticked item.

## Risks

- `Stop::InvalidTransition` is raised before any write, so `assert_raises` needs no nested
  transaction and cannot abort the surrounding test.
- The test pins the statuses as illegal, not the error message; changing wording stays
  free.
