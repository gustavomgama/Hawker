## Goal

Show the hawker the day's route on a map: the last known position, the pinned stops in `sequence` order, and the line joining them, inside `#workspace` so it is replaced with every workspace broadcast.

## Non-goals

- No live follow of position pings on the hawker side; the map redraws on the next workspace replace.
- No requested stops on the map, no per-stop numbers, no routing over streets.
- No change to the customer map, to `PositionsController`, or to route ordering.

## Acceptance checks

- `ruby bin/rails test test/controllers/hawkers_controller_test.rb` → 0 failures, and the two new map tests pass.
- `ruby bin/ci` → `EXIT=0`, `95+ runs, 0 failures`, `no offenses`, `No warnings found`.

## Files expected to change

- `app/models/stop.rb`: `workspace_locals` gains `last_position`.
- `app/views/hawkers/_screen.html.erb`: passes `last_position` to the workspace partial.
- `app/views/hawkers/_workspace.html.erb`: renders the route map above the route list, only when a stop on the route has a pin.
- `app/javascript/controllers/route_map_controller.js`: new, draws the polyline and markers.
- `test/controllers/hawkers_controller_test.rb`: map present with pins, absent without.
- `AGENTS.md`, `TASK.md`, `docs/product-idea.md`: as-built notes.

## Impact

- `Stop.workspace_locals` is read by `StopsController#update`, `hawkers/show.html.erb` and `HawkerProfile`'s `#screen` broadcast. A new key is additive; all three merge it into locals.
- `hawkers/_screen` is the only renderer of `hawkers/workspace`, so the new local reaches the partial from both paths.
- One extra `Position` query per workspace render.

## Risks

- A workspace replace recreates the map, so Leaflet re-initialises on each accept or answer. Accepted: a handful of times a day, not per ping.
- The map's start point is the position at render time; a later ping does not move it until the next replace.
