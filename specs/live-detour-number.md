## Goal

The `adds N.N km` a hawker reads on a waiting request moves with the hawker's
live dot: `route_map_controller.js` already drags a proposal's anchored point to
each new fix, so the number under it must be recomputed from the same points
instead of staying at the value the last `#workspace` replace computed.

## Non-goals

- No client-side insertion maths. The insertion point stays the server's
  render-time choice; only the cost of that fixed insertion is recomputed.
- No new endpoint, broadcast, polling, or query.
- No new CSS, no customer-side change.

## Acceptance checks

- `ruby bin/rails test test/models/stop_test.rb test/controllers/hawkers_controller_test.rb`
  passes, including `workspace_locals[:proposals]` carrying each request's id
  and the row carrying `data-detour="<id>"`.
- `ruby bin/ci` — exit 0.
- Browser, `:3001` on `hawker_test`, here `(0,0)`, accepted stop `(0,0.03)`,
  waiting request `(0.01,0)`: the row reads `1.3`, and after a synthetic
  `hawker:position` at `(0,0.02)` the row reads `4.9` while the proposal line's
  anchor moved to the new dot.

## Files expected to change

- `app/models/stop.rb` – `workspace_locals` proposals become `{ id:, points: }`.
- `app/views/hawkers/_workspace.html.erb` – the km number in a `data-detour` span.
- `app/javascript/controllers/route_map_controller.js` – rewrite each row on a fix.
- `test/models/stop_test.rb`, `test/controllers/hawkers_controller_test.rb`.
- `AGENTS.md` §9, `TASK.md`.

## Impact

- `workspace_locals`'s two callers (`StopsController#show`, `Stop#broadcast_workspace`)
  pass the hash wholesale; the only consumers of `proposals` are
  `hawkers/_workspace.html.erb` and the map controller, both changed here.
- The detached proposal point on a `#workspace` replace cannot be written to:
  the span is looked up inside `this.element.closest("#workspace")` and skipped
  when a replace already removed it.

## Risks

- The client repeats the server's equirectangular leg (`cos(lat)` × 111 km/°),
  so a `ceil` boundary can disagree by 0.1 km. The float inputs are identical,
  so this is a last-bit risk only.
