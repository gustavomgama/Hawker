# Name the row a repeated button answers

## Goal

Every action button the hawker workspace repeats once per row says which stop it acts on,
through an `aria-label`, so a screen reader user hears "Accept the request at Rua A 10"
instead of a wall of identical "Accept" buttons.

## Non-goals

- Changing the visible label, the form target, the `state` value or the response codes.
- Labelling anything unique on the screen: `Start working`, `Stop working`, `Pause` and
  `Resume` already say what they do.

## Acceptance checks

| Command | Expected |
| --- | --- |
| `ruby bin/rails test test/controllers/hawkers_controller_test.rb` | `20 runs, 85 assertions, 0 failures` |
| `ruby bin/ci` | exit `0`, all steps pass |

## Files expected to change

- `app/views/hawkers/_workspace.html.erb`: `aria: { label: … }` on the four alternating
  submit buttons; the route button branches on `stop.status` so the label matches the verb.
- `test/controllers/hawkers_controller_test.rb`: two tests, request rows and route rows.
- `AGENTS.md`: §4 counts, §9 rule.
- `TASK.md`: ticked item.

## Risks

- The label interpolates the customer's address, which ERB escapes in the attribute like
  anywhere else; no `html_safe`.
- A label longer than the visible text is expected here: the accessible name is the
  distinguishing context, the visible text stays short.
