## Goal

Let the hawker see where a waiting request is before deciding, so a route can be
chosen on the way rather than after the fact. `hawkers/_workspace` passes the
pinned waiting requests to the route map as their own value, and
`route_map_controller.js` draws each one as a hollow dashed ring, excluded from
the route polyline. The map now appears whenever anything on the screen has a
pin — a waiting request alone counts — so a hawker at a stop with no accepted
stops yet still sees the incoming request.

## Non-goals

- No change to the customer screen: its map keeps drawing the hawker alone.
- No automatic accept, no suggested detour figure, no reordering of the waiting
  list: the hawker still decides, and `accept!` still places the stop.
- No pin for an unpinned request: there is no geometry to draw, and the address
  row stays the only answer there.
- No new colour, style or partial for the marker: same `circleMarker`, hollow.

## Acceptance checks

- `ruby bin/rails test test/controllers/hawkers_controller_test.rb` → 0 failures,
  including the new request-pin assertion.
- `ruby bin/ci` → `EXIT=0`, `no offenses`, `No warnings found`, i18n clean.
- Browser on `/hawker`: request a pinned stop from `/`, the request appears on the
  hawker map as a hollow ring at that point while it is still waiting.

## Files expected to change

- `app/views/hawkers/_workspace.html.erb`: `request_pins`, both `data-…-value` pairs.
- `app/javascript/controllers/route_map_controller.js`: `requests` value, marker, bounds.
- `test/controllers/hawkers_controller_test.rb`: the new assertion.
- `AGENTS.md` §9 route-map bullet; `TASK.md` item.

## Impact

- `hawkers/_workspace` iterates `requests` a second time to collect pins. The
  relation is already loaded for the list, so no extra query.
- The map's guard changes from "a route stop has a pin" to "anything has a pin".
  A hawker screen with only unpinned requests still renders no map, unchanged.
- `route_map_controller.js` gains a value and an early-return condition. The
  existing `stops`/`here` values keep their meaning, so the polyline and the
  fitted bounds behave as before when no request is pinned.
- `Position#broadcast_fix` never redraws this map, so per-ping cost is unchanged.

## Risks

- The map is passive (no drag, no zoom), so a far-away request pin shrinks the
  drawn route. Accepted: the hawker reads the address list for the detail.
- A request pin looks like a waypoint; the dashed hollow ring plus its absence
  from the polyline is the only distinction on a small screen.
