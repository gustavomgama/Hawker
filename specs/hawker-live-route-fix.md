## Goal

Move the hawker's own dot on their route map as their phone reports new fixes, without
re-initialising Leaflet and without a new server broadcast per ping.

## Non-goals

No second-device liveness for the hawker map (that still arrives with the next
`#workspace` replace), no per-leg travel time on the route rows, no route reordering
without an accept, no change to the customer screen.

## Acceptance checks

- `ruby bin/ci` → `EXIT=0`, including `112 runs, 380 assertions, 0 failures` and
  `56 files inspected, no offenses detected`
- Manual, test environment on `:3001`: with a pinned waiting request on screen, changing
  the browser's geolocation changes the SVG path of the hawker dot and the polyline while
  the number of Leaflet paths stays the same (no re-init), and one `POST /positions` is
  logged per fix.

## Files expected to change

- `app/javascript/controllers/position_controller.js` — dispatch `hawker:position` with the fix
- `app/javascript/controllers/route_map_controller.js` — keep the hawker marker and polyline, follow the event
- `AGENTS.md` §9 route-map bullet — describe following the fix instead of never moving
- `TASK.md` — ticked item
- `specs/hawker-live-route-fix.md` — this file

## Impact

`position_controller.js` is mounted only on `main#screen` while broadcasting; the added
document event has one listener (`route_map_controller.js`), so the customer screen and
the `POST /positions` contract are untouched. `route_map_controller.js` gains a document
listener removed in `disconnect`, so a `#workspace` replace cannot leak one. No Ruby, no
schema, no route, no test change.

## Risks

No JS test harness exists, so the movement is proven by the manual check above and the
gate cannot catch a JS regression. The `POST /positions` behind it was not exercised on
`:3001`: the test environment disables forgery protection, so `csrf_meta_tags` emits no
token and `report` throws at the post after dispatching. Refitting on every fix
re-frames the map; the stops dominate the bounds, so the shift is small. The event is
browser-local by design: a second screen watching the same hawker still waits for the
next workspace replace.
