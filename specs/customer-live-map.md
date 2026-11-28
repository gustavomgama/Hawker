# Customer live map

## Goal

The customer screen shows a map of the hawker's recorded position while the hawker
is broadcasting, moving the pin as new positions arrive, with no page reload and
without touching the request form.

## Non-goals

No stops, route or addresses on the customer map. No ETA yet (needs stop
coordinates, next spec). No geocoding, no tiles other than OpenStreetMap, no
hawker-side map. The paused state still reads "Last seen at" as text, as decided.

## Acceptance checks

- `ruby bin/rails test` passes, including the new position-broadcast and map-view tests.
- `ruby bin/importmap audit` reports `No vulnerable packages found` for the pinned Leaflet.
- `ruby bin/ci` exits `0`.
- In a browser on `/`: while broadcasting with a position, a tile map renders with a
  single pin; `POST /positions` through the console moves that pin.

## Files expected to change

- `config/importmap.rb`, `vendor/javascript/leaflet.js`, `vendor/assets/stylesheets/leaflet.css`
- `app/javascript/controllers/map_controller.js`
- `app/views/home/index.html.erb`, `_stall.html.erb`, new `_map_body.html.erb`, `_fix.html.erb`
- `app/views/layouts/application.html.erb`
- `app/assets/stylesheets/application.css`
- `app/models/position.rb`
- `test/models/position_test.rb`, `test/controllers/home_controller_test.rb`
- `AGENTS.md`, `TASK.md`, `README.md`, `docs/product-idea.md`

## Impact

`Position` gains an `after_create_commit` broadcast on `hawker_profile`; nothing else
creates or reads positions except seeds, `PrunePositionsJob` and the controller, so
no caller changes. `home/_stall` gains map markup; the stall broadcast and both
existing tests keep their text. The layout gains one stylesheet link.

## Risks

Per-ping broadcast could replace a node the customer is typing into: only the
`#hawker-fix` span is targeted, never `#stall`. Leaflet tiles are a third-party
network request, so the map fails gracefully to an empty box offline.
