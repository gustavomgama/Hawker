## Goal

A request submitted without a dropped pin gets a position from its typed
address, so the hawker's route map, the detour numbers and the customer's ETA
work for a customer who never touched the map. The lookup runs in a job, so the
customer's submit does not wait on the network, and a failed lookup leaves the
stop pinless exactly as today.

## Non-goals

- No geocoder gem, no API key, no new datastore. One `Net::HTTP` call.
- No change to the customer form, the pin picker or the "tap the map" hint.
- No reverse geocoding, no address canonicalisation, no caching of lookups.
- No backfill of production data; the dev rows are filled by a one-off runner.

## Acceptance checks

- `ruby bin/rails test test/models/stop_test.rb test/jobs/pin_stop_job_test.rb test/lib/geocode_test.rb` → `0 failures`
- `ruby bin/ci` → exit `0`
- `ruby bin/rails runner "Stop.where(latitude: nil).count"` in development → `0`

## Files expected to change

- `lib/geocode.rb` (new), `app/jobs/pin_stop_job.rb` (new)
- `app/models/stop.rb` (enqueue on a pinless create, broadcast on a pin change)
- `test/models/stop_test.rb`, `test/jobs/pin_stop_job_test.rb`, `test/lib/geocode_test.rb`
- `AGENTS.md` §4, §7, §10, §17

## Impact

- `StopsController#create` is unchanged; `Stop.request!` keeps its signature.
- `broadcast_changes` now also fires on a coordinate change, so the pin reaches
  an open `#workspace` and the customer's `#stop-card` without a reload.
- Test environment uses the `:test` job adapter, so the suite never touches the
  network and existing tests are untouched.

## Risks

- Nominatim is a free external service with a 1 request/second policy; a burst
  of requests can be refused. A refusal leaves the stop pinless behind the
  existing "N stops have no pin" hint rather than failing the request.
- No retry: a transient network failure loses the pin for that stop.
