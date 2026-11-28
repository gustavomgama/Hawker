## Goal

Make an open customer page follow a hawker pause or resume without a reload, without
losing what the customer has typed: the map, the pin-picker hint and the "Last seen at"
line move into their own `#live` region, and a `broadcasting` change replaces that region
instead of the whole `#stall`.

## Non-goals

No change to what a freshly rendered paused page shows (already text-only), no live
refresh of the "Last seen at" line per ping, no route line or other pins on the customer
map, no ETA change, no change to `POST /positions` or the pin fields.

## Acceptance checks

- `ruby bin/ci` → `EXIT=0`, including `118 runs, … 0 failures`,
  `56 files inspected, no offenses detected`, brakeman and audit clean
- `ruby bin/rails test test/models/hawker_profile_test.rb` → the pause test asserts the
  only `hawker_profile` replace is `live`, and `going online broadcasts the customer
  stall` still sees exactly one message targeting `stall`

## Files expected to change

- `app/views/home/_live.html.erb` — new: the map, the hint and the last-seen line
- `app/views/home/_stall.html.erb` — renders `home/live`, drops those three blocks
- `app/models/hawker_profile.rb` — `broadcast_live` on a `broadcasting` change
- `test/models/hawker_profile_test.rb` — the pause test replaces the "no broadcast" one
- `AGENTS.md` §9, `TASK.md`, this file

## Impact

`home/_stall` keeps its locals, and `home/index`, `home_controller` and the `#stall`
broadcast are untouched. The `hawker_profile` stream gains one `#live` replace per
pause/resume and none on an availability change, so `go_online!`/`go_offline!` still
send exactly one message and the existing size assertion holds.
`Position#broadcast_fix` targets `#hawker-fix` and `#map-waiting`, which live inside
`#live`: a ping still swaps them, and `map_controller` already removes its Leaflet map
and its observer in `disconnect`, so destroying the element on a pause leaks nothing.

## Risks

A pin picked before a pause keeps its value in the hidden inputs but loses its marker
when the map is rebuilt on resume. No JS test harness exists, so the replacement is
proven by the manual check on `:3001` and the gate cannot catch a JS regression.
