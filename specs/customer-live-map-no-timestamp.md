## Goal

Stop printing a timestamp on the customer screen while the map is live: `Last seen at`
was rendered once with the page and never replaced by a ping, so a customer watching a
moving pin read a time that belonged to a position the map had already left behind.
`#live` now prints it only while the hawker is paused, where it is the only position
signal and cannot go stale.

## Non-goals

No change to the paused screen (still text-only, decision 11), no timestamp inside the
map or on the stop card, no new stream target, no change to `Position#broadcast_fix`.

## Acceptance checks

- `ruby bin/rails test test/controllers/home_controller_test.rb` → green, including
  "prints no time next to a live map" and "shows the last recorded position while paused"
- `ruby bin/ci` → `EXIT=0`, `116 runs, 386 assertions, 0 failures`,
  `56 files inspected, no offenses detected`, brakeman and audit clean

## Files expected to change

- `app/views/home/_live.html.erb` — the last-seen line also requires `!broadcasting?`
- `test/controllers/home_controller_test.rb` — the old "shows when the position was last
  recorded" test asserted the stale line; it now asserts the live map has none
- `AGENTS.md` §9, `TASK.md`, this file

## Impact

`home/_live` is rendered by `home/_stall` and by `HawkerProfile#broadcast_live`, so the
paused page and the pause replace both keep the line; the broadcasting page and the
resume replace drop it. `p.last-seen` appears only on a paused screen, which no other
template or test reads.

## Risks

A customer who lands while broadcasting and then has the hawker pause sees a new line
appear under the map (the pause replace). That is the intended paused state.
