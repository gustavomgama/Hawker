# Task backlog

Ordered. One unchecked item per loop iteration. Procedure: `docs/loop-prompt.md`.

## Backlog

- [x] Root route and customer screen: reads the singleton `HawkerProfile`, renders "Your hawker is working" or "not working", with tests for both states
- [x] Customer request form: posts an address and items, creates the stop through `Stop.request!`, redirects, test
- [x] Refused request while offline: honest message, no record written, test
- [x] Hawker screen: toggle online/offline and pause/resume, tests
- [x] Guard the hawker screen: it is reachable by anyone until login exists
- [x] Hawker sees requested stops and can accept or decline, updating without a reload
- [x] Hawker route list: accepted stops in `sequence` order plus the requested-versus-accepted stop count, test
- [x] Stop lifecycle from the hawker screen: arrive, fulfil, test
- [x] Live availability: publish the profile state so the customer screen flips without a reload, test
- [x] `positions` table and an endpoint for the hawker app to post a position, pruned by a job, test
- [x] Customer sees the hawker's last known position and when it was recorded, test
- [x] A request reaches an open hawker screen without a reload: `Stop` broadcasts `#workspace` to `hawker_workspace`, test
- [x] Keep the expected test output in `AGENTS.md` §4 true: it quoted `55 runs, 202 assertions` while the suite ran `58 runs, 212 assertions`
- [x] Correct `AGENTS.md` where it claimed `cssbundling-rails` was installed: it is absent from both `Gemfile` and `Gemfile.lock`, so the trap is "no CSS toolchain at all"
- [x] Two stops on the route cannot share a `sequence`: a partial unique index over the accepted/arrived rows, so a race between accepts fails loudly instead of silently reordering the route, test
- [x] The hawker workspace reads every requested customer in one query instead of one per stop, guarded by a Prosopite assertion that survives the test query cache
- [x] A request with a blank name or address is refused with a customer-readable `alert` instead of the bare `422` Rails returns, and writes nothing, test
- [x] Stop `README.md` quoting a test count that drifts: the gate section now points at `AGENTS.md` §4 for expected output
- [x] The layout declares the page language: `<html lang="<%= I18n.locale %>">`, test
- [x] The customer stall flip is spoken to assistive tech: `home/index` wraps the `#stall` broadcast target in a stable `aria-live="polite"` div, so a hawker going online or offline announces instead of silently replacing an unmonitored node, test
- [x] The hawker workspace announces the same way: `hawkers/show` wraps the `#workspace` target in a stable `aria-live="polite"` div and the counts paragraph stops carrying the attribute it could never fire, test
- [x] A hawker screen left open on a second device keeps up when the day starts or ends elsewhere: `hawkers/_screen` carries `id="screen"` and `HawkerProfile` broadcasts a replace of it to `hawker_screen` on an availability change, so a tab never offers voided stops that answer `409`, test
- [x] The same tab keeps up when the hawker pauses or resumes elsewhere: the `#screen` broadcast also fires on a `broadcasting` change, so the stale `Broadcasting` label and `Pause` button are replaced instead of lying, test
- [x] Answers reach the other screen too: `Stop`'s `after_commit` broadcasts `#workspace` when a stop is created or its `status` changes, so an accept, decline, arrive or fulfil made elsewhere replaces the stale list instead of leaving a button that answers `409`; the offline cascade publishes nothing because the `#screen` replace removes the target, test
- [x] The route shows what each stop is for: accepted rows carry the customer's name and items, not just the address, so the hawker knows what to bring on arrival; `workspace_locals` preloads both lists' customers, test
- [x] Make the `POST /positions` instructions followable: `README` "Try it" step 5 claimed a bare `curl` answers `409`/`204`, but request forgery protection answers `422` to any caller without the page's CSRF token, and `AGENTS.md` §8 now states that instead

- [x] Guard the paused half of decision 5: a paused hawker still takes a request and keeps the accepted route, so pausing the map can never be mistaken for going offline, test
- [x] Delete `app/javascript/controllers/hello_controller.js`: no view carries `data-controller` or `data-action`, so the scaffolding controller was dead weight; Stimulus and Turbo stay wired and both screens load with zero console errors and zero 4xx
- [x] Remove the generator scaffolding the app never reaches: `app/views/pwa/` held only a Web Push service worker and a manifest nothing routed or linked, so both are gone with their commented-out route and layout lines, and every comment left in `app/`, `config/routes.rb`, `config/importmap.rb` and `config/ci.rb` is stripped; `test/comment_convention_test.rb` fails if a comment comes back
- [x] Enforce both state columns twice: `hawker_profiles.availability` and `stops.status` gain DB check constraints (added `validate: false`, validated by their own follow-up migration as `strong_migrations` demands), and `HawkerProfile` gains the `availability` inclusion validation it never had, so a hand-written value can no longer make the hawker invisibly offline or hide a stop from `on_route`
- [x] Enforce the coordinate range twice: `positions.latitude`/`longitude` gain check constraints behind the existing model validations, so a hand-written ping can no longer store a point the customer screen would render as a pin in the wrong country
- [x] Make the schema dump stable: the state constraints and the route-sequence partial index stated their value sets with `IN (...)`, which PostgreSQL dumps as an `ARRAY[...]::text[]` that stores differently when re-executed, so `bin/ci` diffed its own schema dump against itself; rewriting the three predicates as plain `col = 'a' OR col = 'b'` comparisons makes `db/schema.rb` a fixed point, with the trap documented in `AGENTS.md` A§17
- [x] Make the workspace's customer read loud: `AGENTS.md` §15 asked for `strict_loading` on hot associations and `Stop#customer` was never marked, so a view that forgot `includes(:customer)` added a query per row silently; a lazy `stop.customer` now raises, the one test that read it lazily preloads, test
- [x] Take "What you want" out of the request: the form asked for items, `Stop.request!` stored them and both workspace rows showed them, but product decision 13 already says the order contents are not the point of a stop, so the label, the permit key, the keyword, the seed values and the item assertions are gone; `stops.items` stays in the schema because dropping a column is the owner's call

- [x] Make broadcasting impossible while offline: `hawker_profiles.broadcasting` could be hand-set to `true` with `availability = 'offline'`, a state no intent method produces but the database allowed, and `PositionsController` answers `204` on `broadcasting?` alone, so such a row accepted position pings for a hawker the customer screen called not working; `HawkerProfile` now validates the pair and the table carries the matching check constraint, added `validate: false` and validated by its own follow-up migration
- [x] Name the row a repeated button answers: the workspace rendered one `Accept`/`Decline` per request and one `Arrive`/`Fulfill` per route row with no accessible name, so a screen reader heard the same verb a dozen times with no way to tell the stops apart; each submit now carries an `aria-label` naming the stop's address, with tests for both lists

- [x] Cover every refused transition: only "cannot be accepted twice" was tested, so `requested.arrive!`, `requested.fulfill!`, `requested.drop!`, `accepted.void!`, `accepted.decline!`, `accepted.fulfill!`, `arrived.accept!` and `arrived.decline!` could each stop raising without a failing test; one test drives all eight and reloads the rows to prove a refused call wrote nothing, and mutating a single `ensure_status!` guard makes it fail

- [x] Delete the phone-identity path the decision already dropped: `Stop.request!` still accepted a `customer_phone:` nothing passed, deduplicated customers by it, and a test kept the path alive, although the customer screen collects only a name, an address and the items and `AGENTS.md` 12 records "no customer identity by phone"; the keyword and `find_or_build_customer` are gone, so a request now creates its own customer row, while `customers.phone`, its unique index and the seeded rows stay because dropping a column is irreversible and is the user's call

- [x] Enforce the comment rule where hard rule 1 says it applies: the guard test only scanned `app/`, so a comment in `config/routes.rb`, `config/importmap.rb`, `config/ci.rb` or `db/migrate` passed the gate while the law forbade it; it now scans all four (a probe comment in `config/importmap.rb` fails it), and `Dockerfile` moved to rule 1's exemptions because it is the `rails new` scaffold whose dead Node/yarn block cannot be verified while `docker` here is a hanging shim, recorded in 16
- [x] Keep a resumed hawker's pings: `PrunePositionsJob` called `Position.delete_all`, so a prune still sitting in the queue when the hawker went back online wiped every ping recorded since and the customer's "Last seen at" line vanished under a hawker who was broadcasting; the job now carries the timestamp it was enqueued with and deletes only the positions recorded up to it, test (mutating the job back to `delete_all` fails it)
- [x] Move the sample data to Curitiba: the dev seed dataset named São Paulo streets with DDD 11 phones and three São Paulo points, and the tests carried either São Paulo literals or arbitrary `(1, 2)` pings, so the seeds now use Curitiba addresses, DDD 41 numbers and centre coordinates and every test position is a real Curitiba point

- [x] Show the hawker moving on the customer screen: the customer only ever read "Last seen at 14:03", never where, so `Position#broadcast_fix` now replaces a `#hawker-fix` span and, on the first ping of a page that rendered without a map, a `#map-waiting` span that installs a passive Leaflet map of OSM tiles, while `#map` is rendered only while the hawker is broadcasting (paused and offline stay text-only, decision 11), the pin moves without a reload and without touching the request form, and the map re-reads the swapped coordinates through a `MutationObserver` instead of re-initialising Leaflet on every ping, tests

- [x] Let a request carry the customer's coordinates: the hawker route and any ETA need geometry, so `stops.latitude`/`longitude` are nullable decimals with ±90/±180 range and both-or-neither enforced by `Stop` and by three check constraints, `StopsController#create` permits and forwards them, the request form carries hidden `stop[latitude]`/`stop[longitude]` fields plus a one-line hint, and clicking the map the customer screen already draws fills them and leaves a bone-coloured marker, without turning the typed address into an optional field, tests

- [x] Put a new stop where it costs the least detour: accepting always appended to the end of the route, so a request behind the hawker waited out the whole tour; `accept!` now inserts the stop on the leg with the smallest extra travel from `HawkerProfile#last_position` and renumbers the route in two phases, while an unpinned stop, a route with no geometry or a hawker with no position still appends, tests

- [x] Show the hawker the day's route on a map: the screen listed addresses in order but never where they were, so `hawkers/_workspace` draws the last position and the pinned stops with `route_map_controller.js`, refreshed with every workspace replace and absent until a stop on the route has a pin, tests

- [x] Post the hawker's position from the screen that has it: nothing in the app ever called `POST /positions`, so the customer's map could only move if a hand-written `curl` sent a ping, which no phone does; `main#screen` now carries `data-controller="position"` while broadcasting and `position_controller.js` reports `navigator.geolocation.watchPosition` fixes with the page's CSRF token, so the controller leaves the page on a pause and no exemption is needed on the endpoint, test

- [x] Tell the customer what happened to their own stop: the request left a flash and then nothing, so whether the hawker accepted, declined, arrived or closed for the day was invisible unless the customer read it off the map; `StopsController#create` now remembers the stop in `cookies.signed[:stop_id]`, `/` renders `#stop-card` from `home/_stop` with that stop's state, and `Stop#broadcast_changes` replaces the card on `stop_<id>` after any status change — re-broadcasting the rest of the route's cards too, because a fulfilment moves the count for everyone behind it — while the answer at the time was a stop count and never an ETA in minutes, because decision 2 in `docs/product-idea.md` then stood; the owner overruled it in the next item, tests

- [x] Answer the customer with an ETA: the owner overruled decision 2, so `Stop#eta_minutes` sums the straight lines from `HawkerProfile#last_position` through the pinned stops ahead in `sequence` order to the customer's stop, divides by `PACE_KM_PER_HOUR` and rounds up to a five-minute bucket with a five-minute floor; the accepted card reads `About N min away` and falls back to the stop count when the hawker has no position or the stop has no pin, `Position#broadcast_fix` also rebroadcasts every on-route card on its own `stop_<id>` stream so the number moves with the pin, and the customer's map still draws the hawker alone — no route line, no other pins, tests

- [x] Show the hawker where a waiting request is: a request was an address with no location until it was accepted, so the detour could only be judged after the fact; `hawkers/_workspace` passes the pinned waiting requests as `data-route-map-requests-value` and `route_map_controller.js` draws each as a hollow dashed lamp ring kept out of the polyline, so the map now appears when only a request has a pin and a route can be judged before accepting, test

- [x] Keep the hawker's own dot moving between requests: the route map only read the position the last `#workspace` replace rendered, so while the hawker drove with no stop changing, their marker and the line to the first stop stayed at the spot they left; `position_controller.js` now dispatches a `hawker:position` document event with each fix before posting it, and `route_map_controller.js` moves the hawker marker, rebuilds the polyline and refits from that event without re-initialising Leaflet, removing the listener in `disconnect` so a workspace replace cannot leak one; no server work per ping, and a second hawker screen still moves on the next replace

- [x] Tell the hawker what a waiting request costs: the map drew a request as a ring but the rows said only a name, so planning the route as orders arrived meant guessing; `Stop#detour_km` measures the extra travel from `HawkerProfile#last_position` with the request inserted at the place `accept!` would choose, `Stop.workspace_locals` precomputes one `detours` hash per render (one position read, one route read, no query per row) and each request row prints `adds N.N km`, rounded up to 0.1 and omitted without a position or a pin, tests

- [x] Keep an open customer page honest when the hawker pauses: the map was gated on `broadcasting?` but only an availability change rebroadcast the stall, so a pause left a frozen map and a "tap the map" hint on a page the hawker had stopped streaming to; the map, the hint and the last-seen line now live in `#live` (`home/_live`) and `HawkerProfile#broadcast_live` replaces just that region on a `broadcasting` change — skipped when `availability` also changed, so going online still sends one stall — which drops the map and hint on a pause and brings them back on a resume while a half-typed request survives, tests

- [x] Stop printing a timestamp the map has already left: a broadcasting page printed "Last seen at HH:MM" once and a ping replaces the pin but never the text, so a customer watching the hawker move read a time that named a position the map had passed; `home/_live` now prints it only while the hawker is paused, where it is the only position signal and cannot go stale, and a live page shows the map alone, test

- [x] Keep a broadcast target alive across its own replaces: the `#stop-card` and `#workspace` ids sat on a wrapper the stream replaced, so the first replace deleted the target and every later answer landed nowhere on an open page; both ids now sit on the partial root (`home/_stop`, `hawkers/_workspace`), and a test per target fails if a wrapper comes back, tests

- [x] Do not let a customer submit a pin they cannot see: the map and its hint are replaced by a pause, but the hidden `stop[latitude]`/`stop[longitude]` fields live in the form and kept the coordinates, so a page that had lost its map still sent the hawker to a marked point with no marker on screen; `map_controller.js#disconnect` now clears both fields when it drew a pick, so a pause drops the pin with the map and a resume starts empty, while a half-typed address still survives

## Blocked

* Decided (user): HTTP basic from `HAWKER_USERNAME`/`HAWKER_PASSWORD` **stays**. A password login with `has_secure_password` and a session does not replace it, so that item is dropped from the backlog. Recorded in `AGENTS.md` §12.
* Decided (user): **no customer identity by phone**. The name and address a customer types on the request are enough, so the phone-identity item is dropped. Recorded in `AGENTS.md` §12.
* Decided (user): positions are kept **until the hawker goes offline** — `PrunePositionsJob` deletes every row when `availability` leaves `online`, and a ping sent while not broadcasting is refused with `409` and writes nothing. `solid_queue` and `solid_cable` are wired for production (`AGENTS.md` §10); `solid_cache` stays unwired until something needs it.
* Decided (user): while paused the customer sees the last recorded position **as text** — "Last seen at 14:03" — never a map or a pin. `/` renders it from `HawkerProfile#last_position` gated on `working?`, and a pause pushes the same text to an open page by replacing the `#live` region, so nothing lingers once the hawker is offline and the positions are pruned.
* Blocked (host capability): the `Dockerfile` still installs Node and runs `yarn install --immutable` over a `package.json` and `yarn.lock` this repo does not have, so the image cannot build. Deleting those lines needs a Docker daemon to prove it, and `docker` on this machine is a shim that hangs without a daemon. Do not change the `Dockerfile` until `docker build .` can run.
* Blocked (secret): `.github/workflows/renovate.yml` needs the repository secret `RENOVATE_TOKEN` (classic PAT, `repo` + `workflow`). Until it exists the weekly job fails and opens no PRs; `bin/ci` is unaffected.
* Blocked (decision): the customer copy conflict in "Needs a decision" below is why `Your hawker is not working` stays in §3 and in its two test assertions. One answer settles both.


## Needs a decision from the user

Not checkboxes on purpose: an unanswered question must never block the loop from finishing.

* Does an unaccepted request expire while the hawker is still online, and after how long?
* Is the customer waiting at the address, or is this a delivery to a door?
* Is an order free text, or a catalogue with items and prices?
* How is payment taken: cash on arrival, in-app, or both?
* What area does the hawker serve, and is dropping a pin the primary address input where streets have no names?
* Is there a maximum number of stops, and what happens at the limit?
* Does the hawker see any internal timing per stop?
* What exactly does the offline customer screen say: `Your hawker is not working` (§3, line 33, which is what the app renders) or `The hawker stopped working` (decision 10 on line 53, line 134, line 287, and `docs/loop-prompt.md`)? The product doc contradicts itself, so the copy and its two test assertions stay where they are until one wins.
* Which time zone should `Last seen at 14:03` show? `config.time_zone` is unset, so it prints UTC for everyone; naming a zone is a one-line change plus a test.
* Which browsers must the customer screen serve? `ApplicationController` calls `allow_browser versions: :modern`, so `/` answers `406` to anything older (roughly Chrome and Edge before 120, Firefox before 121, Safari before 17.2), which on a phone is a browser the customer cannot update. Nobody chose that cutoff: it is the Rails 8 default. Keeping it is one line; loosening it to `:all` or a named set is also one line, but the answer decides which customers can order at all.
