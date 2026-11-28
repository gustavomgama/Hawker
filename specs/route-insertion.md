## Goal

Accepting a request puts the stop where it costs the least extra travel from the
hawker's last known position, instead of always at the end of the route.

## Non-goals

- No solver, no optimiser over the whole route: only the new stop moves.
- No value reordering of stops without coordinates; they keep their relative order.
- No map on the hawker screen yet (next iteration).

## Acceptance checks

- `ruby bin/rails test test/models/stop_test.rb` → 0 failures.
- `ruby bin/ci` → `EXIT=0`.

## Files expected to change

- `app/models/stop.rb` — `accept!` places the stop by detour, two-phase renumber.
- `test/models/stop_test.rb` — insertion order and append fallbacks.
- `specs/route-insertion.md` — this file.

## Impact

- `StopsController#update` → `accept!` keeps its contract (accepted, `accepted_at`,
  a sequence); only the chosen number changes, so the workspace order and the
  partial unique index still hold.
- Stops without coordinates, a route without pinned stops, or no position: append,
  exactly as before, so the existing "appending" test stays green.
- `drop!` leaves gaps; ordering is by sequence, so nothing needs renumbering.

## Risks

- Two-phase renumber writes negative sequences inside the transaction; a reader
  outside it never sees them because the transaction commits atomically.
- The distance metric is planar with longitude scaled by cos(latitude): correct
  ordering at city scale, wrong across a continent — acceptable for one hawker.
