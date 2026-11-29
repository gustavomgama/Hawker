## Goal

The hawker sees how long until each stop on their route, from the last position,
and each number follows the hawker dot as it moves — the same estimate the
customer already reads on `#stop-card`.

## Non-goals

- No road routing, no turn-by-turn, no reordering of the route.
- No estimate for a route stop without a pin.
- No change to the customer side and no change to the five-minute bucket.

## Acceptance checks

- `ruby bin/rails test test/models/stop_test.rb test/controllers/hawkers_controller_test.rb`
  → `0 failures, 0 errors`
- `ruby bin/rails test` → the counts in `AGENTS.md` §4 grow, `0 failures`
- `ruby bin/ci *> tmp\ci.log; echo "EXIT=$LASTEXITCODE"` → `EXIT=0`
- Browser on `/hawker` (test database): a route row prints `about 10 min`, and a
  synthetic `hawker:position` fix closer to the stop rewrites it.

## Files expected to change

- `app/models/stop.rb` — `eta_minutes_from` takes an already-loaded route;
  `workspace_locals` supplies `etas`.
- `app/views/hawkers/_workspace.html.erb` — `data-eta` span per pinned route row,
  `data-route-map-ids-value`.
- `app/javascript/controllers/route_map_controller.js` — `ids` value, `writeEtas`,
  `minutes`.
- `test/models/stop_test.rb`, `test/controllers/hawkers_controller_test.rb`.
- `AGENTS.md` §9, `TASK.md`.

## Impact

- `Stop.eta_minutes_from` keeps its arity-safe default (`on_route`), so
  `Stop#eta_minutes`, `Position#broadcast_fix` and their tests are unchanged.
- `workspace_locals` gains one key; every caller passes locals straight to
  `hawkers/workspace`, so the partial must read `etas` (it is the only consumer).
- The ETA formula now exists twice: `Stop.eta_minutes_from` and
  `route_map_controller.js#minutes`. They must move together.
- `data-route-map-*` consumers: `route_map_controller.js#connect` only.

## Risks

- JS without a test harness: the client recompute is proven in the browser, and
  the server render is asserted by the integration tests.
- A drifting JS/server formula would make a row jump on the first fix; the two
  expressions are kept character-for-character identical.
