## Goal

Tell the hawker what accepting a waiting request costs, so the route can be planned
as requests arrive: each request row in `hawkers/_workspace` gains
`adds N.N km` — the extra distance from the hawker's last position through the route
with that request inserted at the cheapest place the accept would use.

## Non-goals

No travel time per request, no route reordering before an accept, no line when the
hawker has no position or the request has no pin, no change to the customer screen,
no change to how `accept!` chooses its place.

## Acceptance checks

- `ruby bin/ci` → `EXIT=0`, including `116 runs … 0 failures`,
  `no offenses detected`, brakeman and audit clean
- `ruby bin/rails test test/models/stop_test.rb` → the kilometres test passes for the
  known geometry (1.4 km) and both `nil` cases pass

## Files expected to change

- `app/models/stop.rb` — `insertion_index` takes an optional start position,
  public `detour_km`, `workspace_locals` adds a `detours` hash
- `app/views/hawkers/_workspace.html.erb` — the request row prints the detour
- `app/views/hawkers/_screen.html.erb` — pass `detours` through to the workspace
- `test/models/stop_test.rb`, `test/controllers/hawkers_controller_test.rb` — value, nil, row
- `AGENTS.md` §8/§9, `TASK.md`, this file

## Impact

`insertion_index` is called by `place_on_route!` only; the new argument is optional and
defaults to the same `HawkerProfile#last_position` read, so accepting a stop chooses the
same place. `workspace_locals` gains a key, and its three render paths
(`HawkersController#show`, `HawkerProfile#broadcast_screen`, `Stop#broadcast_workspace`)
all go through it; `_screen` must forward the key or the partial raises. One
`last_position` read and one `route.to_a` per render, no query per request.

## Risks

The distance is straight-line, like the ETA, so it under-reports real detours. The
cheapest place is chosen with the existing squared-degree metric, so the kilometres
describe that place, not a different one. A request without a pin still shows no line.
