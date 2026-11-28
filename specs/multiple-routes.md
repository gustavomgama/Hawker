## Goal

The hawker route map draws, for every waiting request that has a pin, the legs
accepting it would add: `[before, request, after]`, using the same insertion
point `accept!` uses, so the drawn shape and the row's `adds N.N km` agree.

## Non-goals

- No per-candidate colours, labels, or full alternative routes (accepted route
  stays the one continuous line).
- No new endpoint, job, broadcast, or query. Proposals ride the existing
  `#workspace` locals and are recomputed on the next replace.
- No client-side insertion maths; the server computes the geometry.
- No proposals on the customer map.

## Acceptance checks

- `ruby bin/rails test test/models/stop_test.rb` – passes, including new
  `detour_points` and `workspace_locals[:proposals]` cases.
- `ruby bin/rails test test/controllers/hawkers_controller_test.rb` – passes,
  including `data-route-map-proposals-value`.
- `ruby bin/ci` – exit 0.
- Browser, `:3001` on `hawker_test`: two pinned waiting requests draw two
  thin polylines; after a synthetic `hawker:position` the anchor point follows
  the dot.

## Files expected to change

- `app/models/stop.rb` – `detour_legs`, `detour_points`, `workspace_locals`.
- `app/views/hawkers/_workspace.html.erb` – proposals data attribute.
- `app/javascript/controllers/route_map_controller.js` – draw and rebase.
- `test/models/stop_test.rb`, `test/controllers/hawkers_controller_test.rb`.
- `AGENTS.md` §9, `TASK.md`.

## Impact

- `Stop#detour_km` keeps its signature and result; it now shares
  `detour_legs`, so both the number and the line come from one insertion
  point. `workspace_locals` gains a key; its two callers
  (`StopsController`, `Stop#broadcast_workspace`) pass locals wholesale.
- `hawkers/_workspace.html.erb` gains one attribute; no target ids move.
- Existing `data-route-map-*` assertions are untouched.

## Risks

- Proposal geometry is a snapshot at render time, like `adds N.N km`; the
  anchor point is rebased client-side on each live fix, the route stops are not.
- One extra `insertion_index` pass per pinned request per workspace render.
