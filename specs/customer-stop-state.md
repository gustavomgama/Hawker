## Goal

Let a customer see what happened to the stop they asked for. Today the request
leaves a flash and then nothing: whether the hawker accepted, declined, is at the
address or closed for the day is invisible unless the customer guesses from the
map. `StopsController#create` remembers the stop id in a signed cookie, `/`
renders that stop's state, and `Stop` broadcasts a replace of the card to
`stop_<id>` on every status change, including the offline cascade.

## Non-goals

- No ETA in minutes in this stage: decision 2 in `docs/product-idea.md` said it did
  not matter. The owner overruled that later; `specs/customer-eta.md` adds it, and
  this file stays as the record of what stage 4 shipped.
- No customer identity, login, list of past stops or notification. One cookie,
  one stop: the most recent request from this browser.
- No change to `stops` schema, to the hawker surface or to position pings.

## Acceptance checks

- `ruby bin/rails test` → 0 failures, including the new card tests.
- `ruby bin/ci` → `EXIT=0`, `no offenses`, `No warnings found`.
- Browser: request a stop, accept it, fulfil it — `/` says the new state without
  a reload; `go_offline!` from another tab closes the card in place.

## Files expected to change

- `app/controllers/stops_controller.rb`: store the new stop in `cookies.signed`.
- `app/controllers/home_controller.rb`: load that stop for `/`.
- `app/views/home/index.html.erb`, `app/views/home/_stop.html.erb`: card and stream.
- `app/models/stop.rb`: `stops_ahead`, broadcast the card on any stop change and
  rebroadcast the route's cards because a fulfilment moves everyone's count.
- `app/assets/stylesheets/application.css`: `.stop-card`.
- `test/controllers/home_controller_test.rb`, `test/models/stop_test.rb`.

## Impact

- `stops_controller_test.rb` asserts the flash `Your request is with the hawker.`
  which the card replaces; that assertion changes.
- `Stop#after_commit` gains a second broadcast. Existing workspace tests still see
  one `hawker_workspace` stream; the card stream is a different name.
- No caller reads `cookies.signed[:stop_id]` today, so nothing else breaks.

## Risks

- A browser without cookies gets no card; the form already needs cookies, so this
  is the same failure mode.
- Rebroadcasting every on-route card on each status change is O(route) renders per
  event; the route is a day's stops, so this is cheap and avoids a stale count.
