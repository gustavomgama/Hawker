# Delete the phone-identity path

## Goal

`TASK.md` records the user's decision "no customer identity by phone", and the customer
screen collects a name, an address and the items — never a phone. `Stop.request!` still
took a `customer_phone:` keyword that no caller passed, and `find_or_build_customer`
existed only to reuse a `Customer` by that phone. Both are gone: a request now creates
its own customer row, which is what the no-phone path already did.

## Non-goals

- Dropping `customers.phone`, its unique index or the seeded rows. Deleting a column is
  irreversible and `AGENTS.md` §19 reserves that for the user; `db/seeds.rb` still builds
  its sample customers through the column.
- Any change to the request form, the notices, the customer count per request or the
  `Stop` state machine.

## Acceptance checks

| Command | Expected |
| --- | --- |
| `ruby bin/rails test` | `80 runs, 290 assertions, 0 failures` |
| `ruby bin/rails test test/models/stop_test.rb` | `15 runs, 54 assertions, 0 failures` |
| `ruby bin/ci` | exit `0`, all steps pass |

## Files expected to change

- `app/models/stop.rb`: `request!` loses `customer_phone:`; `find_or_build_customer` and
  its `private_class_method` are deleted.
- `test/models/stop_test.rb`: "a customer is reused by phone" is deleted with the path.
- `AGENTS.md`: §4 run and assertion counts.
- `TASK.md`: ticked item.

## Risks

- Nothing calls the removed keyword: the only references were the deleted test and the
  model itself, so no caller breaks. An outside caller passing it now gets an
  `ArgumentError` instead of silently ignoring the phone — the loud failure is correct.
- Blank-name requests behave as before: `Customer.create!` raises `RecordInvalid` inside
  the transaction, so no customer survives a refused request (the blank-address test
  already asserts the customer count does not move).
