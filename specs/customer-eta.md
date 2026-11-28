## Goal

The customer's map shows the hawker and nothing else, and the customer is told
roughly when the hawker gets to them. Today the last-seen position and the stop
count are the whole answer; decision 2 in `docs/product-idea.md` said an ETA does
not matter and the owner has overruled it. `Stop#eta_minutes` sums the straight
lines from the hawker's last position through the pinned stops ahead to this
stop, divides by `PACE_KM_PER_HOUR`, and rounds up to a five-minute bucket with a
five-minute floor. The accepted card shows `About N min away` when it can, and
falls back to the stop count when the geometry is missing. `Position#broadcast_fix`
also rebroadcasts every on-route card, so the number moves while the pin moves.

## Non-goals

- No route line, no other stops, no other customers on the customer's map. It
  already draws tiles plus one hawker `circleMarker`, and stays that way.
- No promised arrival time, no schedule, no push. `About N min` is a coarse
  estimate from a straight-line pace, not a contract; the route may still reorder.
- No stored ETA column, no ETA on the hawker screen, no change to `stops`.
- No ETA while paused or offline: there is no map then either (decision 11).

## Acceptance checks

- `ruby bin/rails test` → 0 failures, including the new `eta_minutes` and card tests.
- `ruby bin/ci` → `EXIT=0`, `no offenses`, `No warnings found`, i18n clean.
- Browser: accept a pinned stop, `/` shows `About N min away`; move the hawker
  (a new ping) and the card's number changes without a reload.

## Files expected to change

- `app/models/stop.rb`: `PACE_KM_PER_HOUR`, `eta_minutes`, `km_between`.
- `app/models/position.rb`: rebroadcast the on-route cards after a fix.
- `app/views/home/_stop.html.erb`: the accepted branch prefers the ETA.
- `test/models/stop_test.rb`, `test/controllers/home_controller_test.rb`.
- `docs/product-idea.md` decision 2 and the feature table: record the override.
- `AGENTS.md` §4 counts, §8 card bullet, §9 map bullet; `README.md`; `TASK.md`.

## Impact

- `Stop#eta_minutes` reads `HawkerProfile.instance.last_position` and the route
  relation: called per card render, so a ping now costs O(route) renders and
  queries. Add a stored last-eta column if cable traffic ever matters.
- `Position#broadcast_fix` gains a broadcast on `stop_<id>` streams. Its existing
  `hawker_profile` replaces are untouched; `position_controller_test` asserts only
  the response status.
- `home_controller_test` "counts the stops ahead" keeps passing because a stop
  without a pin has no ETA, which is exactly the fallback being tested.
- `specs/customer-stop-state.md` non-goal "No ETA in minutes" becomes false and is
  amended in place, keeping the file as the audit trail.

## Risks

- Straight-line legs under-measure a real street route, so the ETA reads short.
  The `About` wording and five-minute buckets absorb that; it is not a promise.
- An unpinned stop ahead is skipped, which also under-counts. Same mitigation.
- Every ping re-renders each on-route card. A day's route is small, and the
  alternative (a stale number next to a moving pin) is worse for the customer.
