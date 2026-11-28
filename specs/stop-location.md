## Goal

A request can carry the customer's coordinates, taken from a click on the map the
customer screen already shows, so a later stage can order the hawker's route and
compute a distance instead of guessing from a typed address.

## Non-goals

- No geocoder, no maps API key, no autocomplete: the pin is the only source of geometry.
- The pin does not replace the typed address; both are kept, and the address stays the
  required, keyboard-reachable input so the form works without a map.
- No route ordering or ETA in this change (stages 3 and 4).
- No marker image assets: the pick is a `L.circleMarker`, like the hawker's fix.

## Acceptance checks

- `ruby bin/rails db:migrate` then `git diff --exit-code -- db/schema.rb` — empty diff.
- `ruby bin/rails test` — `0 failures`, including: a pick is stored, a half pair is
  refused, a coordinate outside ±90/±180 is refused by the model and by the database.
- `ruby bin/rubocop` — `no offenses detected`.
- `ruby bin/ci` — exit 0.
- Manual, in a browser: while broadcasting, clicking the map fills the form's hidden
  coordinates and leaves a marker; submitting stores them on the stop.

## Files expected to change

- `db/migrate/20261128220000_add_stop_location.rb`, `…220100_validate_stop_location.rb`
- `app/models/stop.rb`, `app/controllers/stops_controller.rb`
- `app/views/home/_stall.html.erb`, `app/javascript/controllers/map_controller.js`
- `test/models/stop_test.rb`, `test/controllers/stops_controller_test.rb`
- `AGENTS.md`, `TASK.md`, `README.md`

## Impact

- `Stop.request!` gains two optional keywords; every existing caller keeps passing two
  and still works (tests, seeds, `StopsController#create`).
- `stops` gains two nullable columns: the hawker workspace, `workspace_locals` and the
  broadcasts read whole rows and are unaffected.
- A bad coordinate is refused by the model and by the database; the controller's
  existing `RecordInvalid` rescue covers it, and its copy is not changed because the
  map cannot produce an out-of-range point.

## Risks

- While the hawker is paused there is no map on the customer screen (decision 11), so a
  request sent while paused carries no coordinates. The columns are nullable for exactly
  that reason; stage 3 must handle a stop without geometry.
- The pin is a pointer-only affordance; the typed address keeps the form usable without it.
