# Hawker

The storefront of one hawker: a cart, a bicycle, a person on foot. Customers open
it to see whether their hawker is working, watch the hawker move on a live map while
broadcasting, and ask for a stop, dropping a pin so the hawker knows exactly where to
find them. The hawker sees the requests, accepts them, and works a route.

One hawker per deployment. No marketplace, no second seller, no customer ETA, no
push to customers.

## Requirements

- Ruby 4.0.10 (`.ruby-version`)
- PostgreSQL with a `hawker` role that can create `hawker_development`,
  `hawker_test` and `hawker_production` (plus the `_queue` and `_cable` databases
  production uses)
- Nothing else: no Node, no CSS build step, Propshaft serves the stylesheet as is

## Setup

```sh
bundle install
ruby bin/rails db:prepare
ruby bin/rails db:seed
ruby bin/dev
```

On Windows always call Rails as `ruby bin/rails …`; `bin/rails` has no `.exe` and
PowerShell will not run it directly.

## Seed data

`db:seed` runs automatically when `db:prepare` creates an empty database. Outside
production it leaves you with a working hawker and enough data for every screen
and control to have something behind it:

| Seeded | What it is for |
| --- | --- |
| the hawker, `online` and `broadcasting` | `/` says working and shows a fresh `Last seen at` |
| 8 customers, one stop each | 2 `requested`, 1 `accepted` (route position 1), 1 `arrived` (position 2), 1 `fulfilled`, 1 `declined`, 1 `dropped`, 1 `voided` |
| 3 positions, 9, 5 and 1 minutes old | the `Last seen at` readout, and pruning when the hawker stops |

So `/` renders the form and `/hawker` renders `2 waiting · 2 on the route`.

Production seeds only the profile record and stays offline.

## Try it

Start `ruby bin/dev` with `HAWKER_USERNAME` and `HAWKER_PASSWORD` exported, then:

1. Open `/`. The hawker is working, `Last seen at` is recent, and the request form
   is there. Ask for a stop with any name and address. `/` now starts with a card
   naming that address and its state: waiting for the hawker to accept.
2. Open `/hawker` with basic auth. The request is listed under the counts with
   **Accept** and **Decline**.
3. Accept it — the stop moves onto the route with the next position number, and the
   card on `/` says about how many minutes away the hawker is, or how many stops
   are ahead when the hawker has no position or the stop has no pin, without a
   reload. The pin moves on its own as the hawker page posts positions, and the
   card's number moves with it.
   Arrive it — the card says the hawker is at your address. Fulfil it — the card
   says done. Declining says so on the card instead.
4. Decline a request — it leaves the list.
5. Pause — `/` still says working and keeps `Last seen at`. While the hawker page is
   open and broadcasting it posts its own position from the browser (allow location
   when asked), so `Last seen at` and the pin on `/` keep moving without a reload.
   Position pings stop being stored while paused: `POST /positions` answers `409`
   and stores nothing while paused,
   `204` while broadcasting — but only for a caller that sends HTTP basic credentials
   *and* Rails' CSRF token. A bare `curl` sends no token and answers `422`.
6. Stop working with a stop on the route — requested stops become `voided`, route
   stops `dropped`, positions are pruned, `Last seen at` disappears, and any open
   customer tab flips to not working without a reload. The form is gone, and a
   request posted anyway is refused with nothing written.
7. `/up` returns `200`; `/hawker` without credentials returns `401`.

Seeding never overwrites a stop you have already moved, and re-seeding an existing
database adds nothing. Use `ruby bin/rails db:reset` for a pristine dataset — it
drops the database, so keep it away from anything you want to keep.

## Credentials

The hawker surface is behind HTTP basic auth. Export both variables before starting
the server; missing ones raise on the first hawker request rather than at boot.

```sh
export HAWKER_USERNAME=hawker
export HAWKER_PASSWORD=choose-something
```

PowerShell: `$env:HAWKER_USERNAME = "hawker"`. `.env` is not loaded — there is no
`dotenv-rails` — so exporting in the shell is the only way in.

`DATABASE_URL` overrides `config/database.yml` if you would rather configure the
connection that way.

## Screens

| Path | Who | Notes |
| --- | --- | --- |
| `/` | customers | "Your hawker is working" or "not working", the request form, `Last seen at HH:MM`, and above them the state of the stop this browser asked for |
| `/hawker` | the hawker | availability and broadcast toggles, requested stops, the route |
| `/up` | load balancer | boots the app and returns 200 |

## Two states, independent of each other

| | Means | Customer effect |
| --- | --- | --- |
| availability `online` / `offline` | whether the hawker works at all | offline: no requests, no form, nothing |
| broadcast `broadcasting` / `paused` | whether position pings are stored | paused: requests and the route continue |

Going offline voids requested stops and drops accepted ones without asking. The
customer sees "The hawker stopped working".

## Tests and checks

```sh
ruby bin/ci
```

That is the whole gate: autoloading, rubocop, the test suite, brakeman, gem and
importmap audits, i18n, rubycritic. It is green when it exits `0`; every step's
expected output, test counts included, is listed in `AGENTS.md` §4.

Single file, faster loop:

```sh
ruby bin/rails test test/controllers/home_controller_test.rb
```

## Deployment

Kamal and a multi-stage `Dockerfile`; Thruster fronts Puma; the entrypoint runs
`db:prepare` so the queue and cable tables appear on first boot. `RAILS_MASTER_KEY`
and `HAWKER_DATABASE_PASSWORD` come from the environment.

The image build is not usable yet: it copies `package.json` and `yarn.lock` that do
not exist in this repo. See `AGENTS.md` §16 before the first deploy.

## Where the rules live

- `AGENTS.md` — conventions, the gate, known traps. Read before editing.
- `docs/product-idea.md` — the frozen product contract (§2) and open questions (§9).
- `TASK.md` — the backlog, and the one surviving progress file.
- `specs/` — one spec per larger change.
