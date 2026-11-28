## Goal

Every place name and coordinate the app ships in its sample data is in Curitiba:
the dev seed dataset uses Curitiba streets, DDD 41 phone numbers and points
around the city centre, and every test position literal is a real Curitiba
coordinate instead of a São Paulo one or an arbitrary `(1, 2)`.

## Non-goals

- No behaviour change: the seeds keep the same eight stop states, sequence
  numbers, ages and the three position ages, and the tests assert the same
  things.
- Customer names, item text and count assertions are unchanged.
- No geocoding, no city column, no map integration.

## Acceptance checks

- `ruby bin/rails test` -> `81 runs, 291 assertions, 0 failures`
- `ruby bin/rails db:seed` on a database holding only the profile -> `8` stops,
  `8` customers, `3` positions, addresses starting `Rua XV de Novembro 120, ap 32`.
- `rg -n "23\.5505|-46\.63|55 11 9|5511990000" db test` -> no match.
- `ruby bin/ci` -> exit `0`.

## Files expected to change

- `db/seeds.rb` -- addresses, phone numbers, coordinates.
- `test/controllers/home_controller_test.rb`, `test/controllers/positions_controller_test.rb`,
  `test/models/position_test.rb`, `test/models/hawker_profile_test.rb`,
  `test/jobs/prune_positions_job_test.rb` -- coordinate literals.
- `TASK.md` -- progress item.

## Risks

- The seeds stay idempotent because their natural keys changed with the data:
  a dev database seeded before this change gains eight new stops and customers
  instead of updating the old ones. It is seed data in `Rails.env.local?` only.
- Coordinates are still only ever read back as decimals; no range check changes.
