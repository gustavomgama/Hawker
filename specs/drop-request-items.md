## Goal

Remove the "What you want" field from the customer request form, and every place
that reads or writes it: the permit, `Stop.request!`'s keyword, both workspace
rows, the seeds and the tests.

## Non-goals

Drop `stops.items`. Nothing would hold data after the last writer goes, but a
column drop is irreversible and `AGENTS.md` §19 reserves it for its owner. The
column stays, nullable, with no reader and no writer.

## Acceptance checks

- `ruby bin/rails test` — the suite passes without an `items:` argument anywhere.
- `ruby bin/rubocop` — no offenses.
- `ruby bin/rails db:seed` on a reset database — 8 stops, none carrying items.
- `ruby bin/ci` — exit `0`.

## Files expected to change

- `app/views/home/_stall.html.erb` — the label and text area go.
- `app/controllers/stops_controller.rb` — `:items` leaves the permit and the call.
- `app/models/stop.rb` — `request!` takes a name and an address only.
- `app/views/hawkers/_workspace.html.erb` — both rows show the customer's name.
- `db/seeds.rb` — the eight `items:` values and the assignment go.
- `test/models/stop_test.rb`, `test/models/hawker_profile_test.rb`,
  `test/controllers/stops_controller_test.rb`,
  `test/controllers/hawkers_controller_test.rb` — call sites and one assertion.
- `README.md`, `TASK.md` — the field is no longer part of a request.

## Impact

- `HomeController#index` still renders `home/_stall`; the form loses one control
  and keeps the name, the address and the submit.
- `StopsController#create` accepts a payload without `items`. A client still
  posting `items` is ignored by the permit, not rejected, so nothing breaks.
- `Stop.request!` loses a keyword: every caller is listed above and all are in
  the suite.
- `stops.items` stays in the schema dump, so migrations and the schema fixed
  point are untouched.
- The workspace shows the customer's name and address only; a stop no longer
  advertises what to bring, which is what product decision 13 already chose.

## Risks

- The hawker can no longer see an order's contents. That is the requested
  behaviour and matches `docs/product-idea.md` §2 decision 13; it reopens nothing
  else because no route, broadcast or state transition reads the column.
- Leaving the column keeps a text field nothing populates. Dropping it later is a
  one-line migration, unchanged by this work.
