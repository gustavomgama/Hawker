# Hawker — Rails 8.1 operating manual

Contract for anyone (human or agent) editing this repository. Every statement
below was verified against this tree. When the tree and this file disagree, the
tree wins: fix this file in the same change.

---

## 1. Hard rules

1. **No comments in code.** Names, structure and small methods carry intent. This covers every file the app owns: `app/`, `config/routes.rb`, `config/importmap.rb`, `config/ci.rb`, `db/migrate`. Three exemptions: Rails' own `config/environments/*.rb` and `config/initializers/*.rb` scaffolds keep their reference comments, since deleting them removes the only explanation of settings nothing else documents; `Dockerfile` is the `rails new` scaffold, and its stage comments are the only explanation of the dead Node/yarn block that cannot be fixed or verified while `docker` on this host is a hanging shim (§16); and `db/schema.rb` is generated, never hand-edited. Markdown (`AGENTS.md`, `README.md`, `specs/`) is documentation, not code.
2. **Never report done without running the gate in §4** and quoting the command and its result.
3. **Windows is the primary dev platform.** Run Rails as `ruby bin/rails …`. `bin/rails` has no `.exe` and PowerShell will not execute it directly.
4. **Never edit a migration that has already run.** Add a new one.
5. **Never hand-edit `db/schema.rb`.** It is generated from the database.
6. **Never commit** `config/master.key`, `.env*`, `coverage/`, `log/*`, `tmp/*`, `storage/*`.
7. **One change, one reason.** Do not reformat files you did not need to touch; it hides the real diff.
8. **Prefer deletion over abstraction.** A wrapper, option, or "for later" seam must earn its existence now.

---

## 2. Verified stack

| Piece | Value | Source of truth |
| --- | --- | --- |
| App / module | folder `Hawker`, module `Hawker` | `config/application.rb`, `config/database.yml` |
| Rails | 8.1.4.1, `config.load_defaults 8.1` | `Gemfile`, `config/application.rb` |
| Ruby | 4.0.10 | `.ruby-version`, `Dockerfile` `ARG RUBY_VERSION` |
| Database | PostgreSQL, db `hawker_development` / `_test` / `_production`, role `hawker` | `config/database.yml` |
| Web server | Puma (3 threads default), Thruster in front | `config/puma.rb`, `Dockerfile` |
| Assets | Propshaft (no build step), importmap pins | `Gemfile`, `config/importmap.rb` |
| Front end | ERB + Hotwire (Turbo, Stimulus) | `Gemfile`, `app/views` |
| Jobs / cable | `solid_queue` and `solid_cable` wired for production (own `queue`/`cable` databases); `solid_cache` installed, unwired | `config/environments/production.rb`, `config/cable.yml`, `db/queue_schema.rb`, `db/cable_schema.rb` |
| Deploy | Kamal + Docker multi-stage, non-root user, `/up` health check | `Dockerfile`, `config/routes.rb` |
| Lint / security / audit | `rubocop-rails-omakase`, `brakeman`, `bundler-audit`, `i18n-tasks`, `rubycritic`, `strong_migrations`, `prosopite` | `Gemfile`, `config/ci.rb` |
| CI | `bin/ci` locally and in GitHub Actions, 1 job, every branch, `postgres:16` service; Renovate weekly | `.github/workflows/ci.yml`, `.github/workflows/renovate.yml`, `renovate.json` |
| Tests | Minitest, transactional, no fixtures yet | `test/` |
| Agent config | `opencode.jsonc` (compaction), `.opencode/{agents,commands,plugins}` | repo root |

Check the interpreter before debugging anything else: `ruby -v` must match
`.ruby-version`. A mismatch surfaces as confusing native-gem failures, not as a
version error.

---

## 3. Identity: one name

The app, the Rails module, the databases and the image are all `Hawker`
(`Hawker::Application`, `hawker_*` databases, `hawker` image). There is one hawker
per deployment: no `hawkers` table, no `hawker_id` column, no tenant scoping.
`DriverTracker` is retired and must not reappear anywhere.

---

## 4. Gate: definition of done

Run in this order; cheapest first. Each is expected to pass with the stated output.

| Command | Proves | Expected |
| --- | --- | --- |
| `ruby bin/ci` | every check below in one run | all steps pass, exit `0` |
| `bundle check` | `Gemfile.lock` satisfies every Gemfile constraint; no drift or unresolved gems | `The Gemfile's dependencies are satisfied` |
| `ruby bin/rails zeitwerk:check` | autoloading/eager-load integrity, catches misplaced or misnamed files | `All is good!` |
| `ruby bin/rails db:test:prepare`, `ruby bin/rails db:migrate`, then `git diff --exit-code -- db/schema.rb` | `db/schema.rb` is what `db/migrate` produces; a migration without its schema update fails here | empty diff, exit `0` |
| `ruby bin/rubocop` | omakase style | `60 files inspected, no offenses detected` (count grows) |
| `ruby bin/rails test` | domain rules and state transitions | `143 runs, 459 assertions, 0 failures` (counts grow) |
| `ruby bin/brakeman --no-pager` | security static analysis | `No warnings found`, exit `0` |
| `ruby bin/bundler-audit check --update` | CVEs against `Gemfile.lock` via ruby-advisory-db | `No vulnerabilities found` |
| `ruby bin/importmap audit` | vulnerable pinned JS packages | `No vulnerable packages found` |
| `ruby bin/i18n-tasks missing` | keys used in code but absent from `config/locales` | `No translations are missing.` |
| `ruby bin/i18n-tasks unused` | keys in `config/locales` nothing reads | `Every translation is in use.` |
| `ruby bin/rubycritic --no-browser app lib config` | churn, complexity, duplication and smell report | writes `tmp/rubycritic/overview.html` |
| `ruby bin/rails routes` | route table still parses (run when routes change) | table prints |
| `ruby bin/rails db:migrate` | migration applies cleanly (run when `db/` changes) | `== … migrated` |

Notes:

- `ruby bin/ci` (`config/ci.rb`) runs every check below and reports at the end. It forces `RAILS_ENV=test`, needs the `hawker_test` database and a git checkout (the schema step is a `git diff`), runs all steps even after one fails, and exits non-zero if any failed. GitHub Actions runs the same command, so local and CI cannot drift.
- The schema steps are ordered on purpose: `db:test:prepare` loads `db/schema.rb`, `db:migrate` applies anything pending and dumps the schema back, `git diff` then proves the committed file is the one the migrations produce. Never reorder them.
- `config/i18n-tasks.yml` exists only to ignore `time.formats.*`: `l(record, format: :time)` is resolved at runtime, so the static scanner cannot see it. A new dynamically built key needs the same narrow ignore, not a deleted check.
- RubyCritic is a report, not a verdict: it always exits `0` unless it crashes. Read `tmp/rubycritic/overview.html`, never gate a merge on its score.

- `brakeman` prints `Process.fork is not supported by this Ruby` on Windows. It falls back to a serial scan. Harmless; exit code is still `0`.
- CI runs the same command on Linux using `.ruby-version`. If CI fails and local does not, suspect a platform assumption (paths, `fork`, case sensitivity, `.exe` binstubs), not the code.
- `.github/workflows/ci.yml` adds only setup and assertions around that one command: `permissions: contents: read`, `BUNDLE_FROZEN=true` (a `Gemfile` edit without its lockfile fails before any step runs), `concurrency` with `cancel-in-progress`, a 20-minute job timeout, checkout without persisted credentials, and a final `git diff --exit-code` proving no check modified a tracked file. Add no check there; add it to `config/ci.rb`.
- Two bot workflows sit outside the gate and cannot gate a merge. `.github/workflows/reviewdog.yml` re-reports RuboCop offenses on every push and pull request with `fail_level: none` (it never fails the run; `bin/ci` stays the gate) and `use_bundler: true` with `skip_install: true` so it uses the bundle from the `Gemfile.lock`. The reporter is chosen per event: `github-pr-review` on `pull_request` (inline diff comments, needs `pull-requests: write`) and `github-pr-check` on `push` (annotations on the commit's check run, needs `checks: write`), because a review comment cannot exist without a pull request. It uses the job's own `GITHUB_TOKEN`; there is no reviewdog secret. A pull request from a fork gets a read-only token and the reviewer step fails.
- `.github/workflows/renovate.yml` runs self-hosted Renovate weekly and on `workflow_dispatch`, with `RENOVATE_REPOSITORIES` pinned to this repository and `renovate.json` read from the repo (no checkout step). Its `token` is the repository secret `RENOVATE_TOKEN`: a classic PAT with `repo` and `workflow` scope, because the `github-actions` manager rewrites workflow files. Without that secret the job fails and opens no PRs — nothing else breaks. Renovate also pins every `uses:` to a commit SHA via `helpers:pinGitHubActionDigests`, so do not hand-pin.
- Dependabot is deliberately absent. `.github/dependabot.yml` was deleted when Renovate arrived; two bots open duplicate PRs for the same gem.
- If a check cannot run (no database, wrong interpreter), say so explicitly. Never silently skip.

---

## 5. Commands

| Task | Command |
| --- | --- |
| Install deps | `bundle install` |
| First-time setup | `ruby bin/setup --skip-server` |
| Dev server | `ruby bin/rails server` (or `ruby bin/dev`, which execs the same) |
| Console | `ruby bin/rails console` |
| DB create / migrate | `ruby bin/rails db:prepare`, `ruby bin/rails db:migrate` |
| DB rollback | `ruby bin/rails db:rollback` |
| Generate | `ruby bin/rails generate model|controller|migration|job|mailer …` |
| Routes | `ruby bin/rails routes` |
| Secrets | `ruby bin/rails credentials:edit` |
| Logs | `ruby bin/rails log:clear`; dev log at `log/development.log` |
| Assets | `ruby bin/rails assets:precompile` (rarely needed locally; Propshaft serves directly) |
| Full local gate | `bin/ci` (from PowerShell: `ruby bin/ci`) |

`bin/dev` is a single-process exec of `bin/rails server`. There is no
`Procfile.dev` and no foreman: when a JS/CSS build step is added, replace it
with a process manager instead of bolting onto the current script.

---

## 6. Where code goes

| Location | Holds | Does not hold |
| --- | --- | --- |
| `app/models` | ActiveRecord models, associations, validations, scopes, small POROs that own a rule | HTTP, sessions, view formatting |
| `app/controllers` | request parsing, authorization checks, one render/redirect | business rules, SQL strings |
| `app/jobs` | one class, one `perform`, idempotent | orchestration of other jobs |
| `app/mailers` + `app/views/<mailer>` | one method per email | inline HTML |
| `app/views` | ERB, partials | queries, mutations, `Model.all` in a loop |
| `app/helpers` | presentation helpers used by 2+ templates | domain logic |
| `app/models/concerns`, `app/controllers/concerns` | shared behaviour with **2+ concrete users** | speculative reuse |
| `lib/` | pure Ruby, autoloaded (`config.autoload_lib` ignores `assets` and `tasks`) | anything needing request context |
| `specs/` | Markdown specs (§20) | code |

- No service-object layer by default. Introduce a plain object in `app/models`
  (or `lib/`) when an action exceeds ~15 lines or one workflow touches two or
  more models — not before.
- A concern with one includer is indirection: inline it.
- Naming: models singular `CamelCase`, tables plural `snake_case`, jobs `<Verb>Job`
  with a single `perform`, scopes as adjectives or plural nouns (`active`,
  `recent`), predicates end in `?`, bang methods mutate or raise.

---

## 7. Data layer

- PostgreSQL is the only database. `pool` comes from `RAILS_MAX_THREADS` (default 5) and must be ≥ Puma threads.
- Migrations must be reversible. Use `change` with reversible operations; write `up`/`down` when it is not.
- Every foreign key gets `foreign_key: true` **and** an index. `add_reference :x, :y, foreign_key: true, index: true` is the default, not a nicety.
- Every column used in `where`, `order` or `join` on a production path gets an index. Composite indexes order columns by selectivity, then by the query's sort.
- Enforce invariants twice: model validation for the message, DB constraint for the truth (`null: false`, `default:`, unique index behind `validates uniqueness:`, `add_check_constraint` behind an enum-like column). A check constraint is added with `validate: false` and validated by its own follow-up migration, because `strong_migrations` refuses to lock the table.
- `string` columns: set `limit:` when the real-world limit is known.
- No `default_scope`. It leaks into every association and cannot be escaped reliably. Use named scopes.
- No business logic in `after_save`/`before_create`. Side effects (mail, jobs, cache busting) go in `after_commit`, and only when the effect needs committed data.
- No raw `connection.execute` for anything ActiveRecord can express.
- Seeds must be idempotent: `find_or_create_by!` / `upsert_all`, never bare `create!` that explodes on rerun.
- `db/queue_schema.rb` and `db/cable_schema.rb` are the Solid schemas; `db:prepare` loads each into its own production database (`hawker_production_queue`, `hawker_production_cable`, `migrations_paths` already in `database.yml`). Change them with a migration in `db/queue_migrate`/`db/cable_migrate`, not by editing the schema file.
- `positions` is append-only: `latitude`/`longitude` decimals with the range enforced in the model and by a check constraint, `created_at` is the recorded time and is indexed. `PrunePositionsJob` deletes only the positions recorded up to the timestamp it was enqueued with, so a prune that runs after the hawker resumed cannot wipe the pings sent since; `HawkerProfile`'s `after_update_commit` enqueues it with `Time.current` when availability leaves `online` — retention is exactly "until the hawker goes offline".
- `broadcasting` cannot be on while the hawker is offline: `HawkerProfile` validates it and `hawker_profiles` carries the matching check constraint (`broadcasting = false OR availability = 'online'`), so a hand-written value cannot make `PositionsController` accept pings for a hawker the customer screen says is not working. Pausing still leaves `availability` at `online`, which is why the two columns stay separate.
- `stops.latitude`/`longitude` are nullable decimals, written from the pin the customer drops on the map. They are optional on purpose: the map is drawn only while the hawker is broadcasting, so a request sent while paused has no geometry and stage 3 must handle it. `Stop` validates both-or-neither and the ±90/±180 range, and `stops` carries the matching check constraints (`stops_latitude_range_check`, `stops_longitude_range_check`, `stops_location_pair_check`), so half a pin cannot be stored even by a hand-written update.
- A stop created without a pin is geocoded from its typed address by `PinStopJob`, never on the request path: `Stop`'s `after_commit on: :create` enqueues it only while both coordinates are nil, and the job writes `latitude`/`longitude` with `update!` only when a lookup hits, so a request is stored instantly and gains geometry a second later. `Geocode` (`lib/geocode.rb`) is one `Net::HTTP` call to Nominatim with a `User-Agent`, and — when the hawker has a last position — a `viewbox` of ±0.15° around it with `bounded: 1`, so an ambiguous address resolves inside the working area or not at all. No match, a refused or slow request, or a non-JSON body returns `nil` and leaves the stop pinless behind the "N stops have no pin" hint; no gem, no key, no retry, no throttle. `Stop#broadcast_changes` also fires on `saved_change_to_latitude?`, so the filled pin reaches an open `#workspace` and the customer's `#stop-card` without a reload.
- `strong_migrations` is installed and guards `db:migrate` in every environment: it raises on operations that lock a table or rewrite it unsafely. Never disable it to push a migration through — split the migration instead.

---

## 8. Controllers and routing

- RESTful resources only: `index show new create edit update destroy`. A new verb means a new resource, not an eighth action.
- `resources :x, only: %i[…]` — never expose actions you do not implement.
- Strong params live in a private method: `params.require(:x).permit(:a, :b)`. `permit!` is a bug.
- Exactly one `render`/`redirect_to` per action path. Turbo Stream responses replace re-rendering whole pages.
- Authorization happens in a `before_action` and returns `404`/`403` — never hide the control in the view only.
- Status codes: `200` read, `201` created, `204` no content, `302` redirect after form, `422` validation failure, `404` missing or unauthorized resource.
- Keep `get "up" => "rails/health#show"` as `:rails_health_check`. Deploy health checks depend on it.
- `root "home#index"` is the customer screen: `HomeController` reads `HawkerProfile.instance` and renders the working/not-working state, plus the request form only while working. While working it also renders `Last seen at HH:MM` from `HawkerProfile#last_position` (newest `Position` by `created_at`, formatted with the `time.formats.time` locale entry), and nothing while offline — paused included, since pausing is not offline. `resources :stops, only: :create` turns a submitted request into a `Stop`, remembers it in `cookies.signed[:stop_id]` and redirects home; `HomeController` loads it back, so `/` renders `#stop-card` from `home/_stop` with that stop's state — waiting, `About N min away` from `Stop#eta_minutes` (the straight-line legs from `HawkerProfile#last_position` through the pinned stops ahead to this stop, at `PACE_KM_PER_HOUR`, rounded up to a five-minute bucket with a five-minute floor, computed by `Stop.eta_minutes_from` in one walk over the route so a screenful of cards costs one query; it falls back to `You are next` or `N stops ahead` from `Stop#stops_ahead` when the hawker has no position or the stop has no pin), at your address, done, declined, or closed after the hawker stopped — and `Stop#broadcast_changes` replaces that card on `stop_<id>` after any status change, with no reload; a submission that arrives after the hawker stopped is refused with an `alert` and writes nothing, and one that carries a blank name or address is refused with its own `alert` instead of a bare `422`. `create` permits `latitude`/`longitude` alongside the name and address and passes them to `Stop.request!`, so the stop keeps the pin the customer dropped; a coordinate outside ±90/±180 is refused by the model and by the database, and shares the existing `RecordInvalid` alert because the map cannot produce one. The layout renders both flashes.
- `resources :stops, only: %i[create update]` also carries the hawker's answer: `update` takes one `state` param (`accepted`, `declined`, `arrived`, `fulfilled`), calls `accept!`/`decline!`/`arrive!`/`fulfill!`, answers `400` for anything else and `409` when `Stop::InvalidTransition` says the row already moved. With Turbo it replaces `#workspace` from `hawkers/_workspace`; without it, a redirect to `hawker_path`. `#workspace` is the whole answerable surface — counts, `Stop.requested` in creation order, and `Stop.on_route` in `sequence` order — so replacing it is the only way the lists and the counts cannot drift; each request row also prints `adds N.N km`, the extra travel from the last position with that request inserted where `accept!` would put it, rounded up to 0.1 and omitted when the hawker has no position or the request has no pin, computed once per render from the `detours` hash `Stop.workspace_locals` supplies so a screen with ten requests adds no query per row; request rows carry `dom_id(stop)` and route rows `dom_id(stop, :route)`, so a stop on the route never collides with a request's id. The same partial and the same locals come from `Stop.workspace_locals`, and `Stop`'s `after_commit` broadcasts a replace of `#workspace` to `hawker_workspace` when a stop is created or its `status` changes, so a new request and an answer given on another device both land on an open hawker screen without a reload; nothing is broadcast once the hawker is offline, because the `#screen` replace that follows removes the target. `accept!` puts the stop on the leg that costs the least extra travel from `HawkerProfile#last_position` - stops without a pin are skipped for geometry, and the stop itself appends when it has no pin, the route has none, or there is no position - then renumbers the whole route twice inside the transaction (temporary negatives, then `1..n`), because shifting positives in place would trip the partial unique index over the `accepted`/`arrived` rows, which is what still makes two stops sharing a place impossible. `fulfill!` and `drop!` run the same renumber after they take a stop off the route, so the numbers a hawker reads stay contiguous (`1..n`) instead of leaving a hole where the finished stop was.
- `resource :hawker, only: %i[show update]` is the hawker's own screen: `show` renders both states from `hawkers/_screen`, which carries `id="screen"`; `HawkerProfile`'s `after_update_commit` broadcasts a replace of `#screen` to `hawker_screen` whenever `availability` or `broadcasting` changes, so a hawker screen left open on a second device stops offering stops that were voided when the hawker went offline elsewhere instead of answering them `409`, and stops claiming `Broadcasting` with a `Pause` button when the hawker paused somewhere else. `update` takes one `state` param (`working`, `stopped`, `paused`, `broadcasting`) and calls the matching `HawkerProfile` intent method, answering `400` for anything else. The route is inferred as `HawkersController` because singular resources still pluralise the controller.
- `resources :positions, only: :create` is the hawker app's position ping: `before_action :authenticate_hawker`, `204` after storing, `409` and nothing written unless `HawkerProfile#broadcasting?` (paused or offline refuses server-side), `422` for a coordinate outside ±90/±180. Request forgery protection also answers `422` to a call that carries no CSRF token; the caller is `position_controller.js` on the hawker screen, which sends the page's meta token in `X-CSRF-Token`, so the endpoint needs no exemption and a bare `curl` still answers `422`.
- Both hawker actions, `StopsController#update` and `PositionsController#create` are behind `authenticate_hawker` (`ApplicationController`): HTTP basic, compared by Rails' `http_basic_authenticate_or_request_with`, credentials read per request from `HAWKER_USERNAME`/`HAWKER_PASSWORD`. Missing variables raise on the request, not at boot. `HomeController` and `StopsController#create` stay open — customers have no credentials.

---

## 9. Views, front end, assets

- ERB only. Turbo Drive is automatic on links and forms; Turbo Frames scope partial navigation; Turbo Streams update after mutations; Stimulus adds isolated behaviour. No React/Vue/jQuery, no client-side router.
- **Hotwire is wired.** `config/importmap.rb` pins Turbo, Stimulus, `app/javascript/controllers` and `leaflet` (`vendor/javascript/leaflet.js`, an ESM build with named exports — `import * as L from "leaflet"`, there is no default export); `app/javascript/application.js` imports them; the layout renders `javascript_importmap_tags`. Add a package with `ruby bin/importmap pin <name>`, add a Stimulus controller under `app/javascript/controllers/`, and `bin/importmap audit` runs in the gate. Leaflet is `await import("leaflet")`-ed inside `map_controller.js#connect`, so a page with no map never downloads its 173KB.
- The customer screen subscribes with `turbo_stream_from "hawker_profile"`; `HawkerProfile` broadcasts a replace of `home/_stall` (target `stall`) after any change to `availability`, so going online or offline flips the page without a reload; `home/index` wraps that target in a stable `aria-live="polite"` div, because a node that is replaced cannot announce itself, so the flip is spoken. Pausing changes `broadcasting`, not `availability`, and replaces only the `#live` region (`home/_live`: the map, the pin hint and the "Last seen at" line) through `HawkerProfile#broadcast_live`, so an open page drops its map and hint on a pause and gets them back on a resume while a half-typed request survives — a stall replace would empty those fields. The picked pin goes with the map rather than with the surviving form: `map_controller.js#disconnect` clears the hidden `stop[latitude]`/`stop[longitude]` fields when it drew a pick, so a paused page cannot submit coordinates it no longer shows. That callback is skipped when `availability` also changed, because `broadcast_stall` already re-renders `#live` inside the stall, and a second message would break the "one broadcast on going online" rule. The page also subscribes to `stop_<id>` once the cookie names a stop, and `Stop#broadcast_changes` re-broadcasts the cards of the rest of the route on any stop change, because a fulfilment moves the count for everyone behind it. This runs on the development `async` adapter and, in production, on `solid_cable` over its own database (§10).
- The customer map moves without reloading the page and without touching the form: while `broadcasting?`, `home/_stall` renders `#map` → `home/_map_body`, which draws `#map-canvas[data-controller=map]` around the newest `#hawker-fix` span, or `#map-waiting` when no position exists yet. `Position#broadcast_fix` (`after_create_commit`, guarded on `broadcasting?`) sends two replaces to `hawker_profile`: `#hawker-fix` from `home/_fix` (the pin's coordinates) and `#map-waiting` from `home/_map_body` (installs the map on a page that rendered without one); it also rebroadcasts the on-route cards on their own `stop_<id>` streams, but only the ones whose five-minute estimate actually moved: `Stop.eta_minutes_from(position)` walks `on_route` once for the position before the ping and once for the ping itself, and a card whose bucket is unchanged is left alone, so a phone reporting every second no longer re-renders the route for numbers that change about once a kilometre, and the customer's `aria-live` region is not filled with identical "About 10 min away". A first ping after a positionless spell sees an empty "before" map, so the cards that gain an estimate are broadcast in full. Once the map exists the `#map-waiting` target is gone, so later pings only move the pin — a replace of `#stall` or `#map-canvas` would re-initialise Leaflet on every ping. `map_controller.js` watches its own element with a `MutationObserver({ childList: true })` and re-reads `#hawker-fix` on each swap, so no custom stream action is needed; `connect` bails on `!this.element.isConnected` after the lazy import, because a pause replaces `#live` and going offline replaces `#stall` mid-download, and the resumed continuation would otherwise build a Leaflet map and a `MutationObserver` on a node nothing will ever tear down. The map is passive (`dragging`, `scrollWheelZoom`, `doubleClickZoom`, `touchZoom`, `zoomControl`, `attributionControl` off), draws a `L.circleMarker` so no marker image assets are needed, uses OSM tiles darkened by a CSS `filter`, and repeats the required credit as a plain link. While paused or offline there is no map, only the "Last seen at" text (decision 11); while broadcasting the text is left out entirely, because a ping replaces the pin and never the text, so a printed time would name a position the map had already left. While the form is present the same map is also the pin picker: the form carries hidden `stop[latitude]`/`stop[longitude]` fields and the hint sits under the map inside `#live`, so a pause takes the hint away with the map, `map_controller.js#mark` turns a click into a bone-coloured `L.circleMarker` plus those two values (read from `document`, because the fields are siblings of `#map-canvas`, not children), and `follow()` stops re-centring once a pick exists so a ping cannot drag the view off the chosen point. Without a map there is no pin and the request is stored without one; the typed address stays required, so the form never depends on a pointer.
- The hawker screen subscribes to `hawker_screen` always and to `hawker_workspace` while working; `HawkerProfile` replaces `#screen` when availability or broadcasting changes and `Stop` replaces `#workspace` when a request is created or a stop's status changes (§8); it publishes only while the hawker is working, so the offline cascade gets no workspace broadcast, only the `#screen` replace that removes the target. `hawkers/_screen` wraps the `#workspace` target in a stable `aria-live="polite"` div for the same reason as the stall, so a new request or an accept is spoken rather than silently swapped in. The screen is also the position client: `main#screen` carries `data-controller="position"` only while `broadcasting?`, and `position_controller.js` runs `navigator.geolocation.watchPosition` and posts each fix to `/positions` with the CSRF meta token, clearing the watch on disconnect; a pause replaces `#screen` and the watch ends with the controller, so the browser never sends a ping the server would refuse `409`.
- The hawker screen also draws the route: while the hawker has a last position or anything on screen has a pin — a waiting request alone counts — `hawkers/_workspace` renders `.map` → `.map-canvas[data-controller=route-map]`, whose `data-route-map-here-value` is the last position, `data-route-map-stops-value` the pinned route stops in `sequence` order, `data-route-map-numbers-value` each of those stops' `sequence`, `data-route-map-requests-value` the pinned waiting requests and `data-route-map-proposals-value` the legs accepting each pinned request would add (all JSON, from the lists `Stop.workspace_locals` supplies with the `last_position`; a proposal is `Stop#detour_points`' `[before, request, after]`, two points when the request appends, and shares `detour_legs` with `detour_km` so the drawn shape and the row's `adds N.N km` cannot come from different insertion points), and `data-route-map-ids-value` the id of each of those pinned stops in the same order, so the client can find the row that carries each estimate. Each pinned route row prints `about N min` inside a `span[data-eta=<id>]` from the `etas` hash `Stop.workspace_locals` supplies, the same one-pass estimate the customer already reads on `#stop-card`, and a route row without a pin prints nothing. `route_map_controller.js` lazily imports Leaflet, marks the hawker in lamp, each route stop as a bone dot carrying that `sequence` so the map prints the same number as the list below and a stop without a pin cannot shift the rest, and each waiting request as a hollow dashed lamp ring kept out of the polyline, draws each proposal as a thin sparse lamp polyline over the accepted one, joins the hawker and the route stops with a dashed polyline in `sequence` order and fits everything with `maxZoom: 15`; it re-initialises whenever `#workspace` is replaced, and a first import that resolves after the replace detached the element bails on `element.isConnected` instead of drawing an orphan map that would leak its `hawker:position` listener, since Stimulus has already run `disconnect`; between those replaces it follows the hawker's own fix: `position_controller.js` dispatches a `hawker:position` document event with each fix before it posts, and the map moves the hawker marker, rebuilds the polyline, moves any proposal point that sat on the previous position onto the new one (a proposal is server geometry, so it is never recomputed between replaces and the stops in it stay where they were rendered) without re-initialising Leaflet, and refits only when the fix lands outside the view it framed, so a driving hawker's dot is not frozen at the position the last replace rendered while no stop changed and the map does not rescale on every ping. Each followed fix also rewrites every route row's `data-eta` from the new position, so the numbers under the map track the dot; that bucket formula now exists twice — `Stop.eta_minutes_from` and `route_map_controller.js#minutes` — and the two expressions must move together, since only the server one is covered by the suite. The listener is browser-local and removed on disconnect; a hawker screen on a second device still moves only on the next `#workspace` replace. With no pin on screen the map still draws the hawker's own dot rather than disappearing, and `.hint` under it counts the stops that have none, because a request may legitimately arrive without geometry (§7) and a silently absent map reads as a broken screen.
- Styles: the app's stylesheet is `app/assets/stylesheets/application.css`, linked with `stylesheet_link_tag :app`. **`:app` is correct** in Rails 8.1 — verified to resolve to `application.css` with a digest. Do not "fix" it to `"application"`. Second is `leaflet`, served from `vendor/assets/stylesheets/leaflet.css` (the untouched upstream file, BSD-2 licence header included) and linked **before** `:app` so the app's map rules win. It sits in `vendor/` because the comment rule (§1) covers `app/**/*.css` and would reject a licence header a vendored file must keep; add vendored CSS there, never under `app/`.
- No CSS build step. There is no `cssbundling-rails`, no `package.json` and no JS toolchain; Propshaft serves `app/assets/stylesheets/application.css` as written. Do not assume Tailwind/Sass is available.
- No inline `<script>` or `<style>`. The CSP initializer is fully commented out, so nothing is protecting inline content today — enable `content_security_policy` before adding third-party scripts.
- Partials: `_name.html.erb`, locals passed explicitly, no reliance on controller instance variables.
- Extract a partial when a template exceeds ~50 lines or a block repeats twice.
- Accessibility is not optional: `<html lang>` names the page language, every input has a `<label>`, dynamic regions announce with `aria-live`, heading order is logical, focus is visible, color is never the only signal, tap targets ≥ 44px, and a control repeated once per row carries an `aria-label` naming that row, because twenty identical `Accept` buttons are indistinguishable when read aloud.
- Forms: `form_with model:`; never hand-roll CSRF tokens or method overrides.

---

## 10. Jobs, cache, cable

Current state, verified: `solid_queue` and `solid_cable` are wired for production.
`solid_cache` is installed and still unwired. `bin/jobs` runs the queue worker
standalone; `SOLID_QUEUE_IN_PUMA=1` runs it inside Puma.

| Environment | Cache | Jobs | Cable |
| --- | --- | --- | --- |
| development | `:memory_store` | default (`:async`) | `:async` |
| test | `:null_store` | default (`:test`) | `:test` |
| production | defaults to memory until wired | `:solid_queue`, own `hawker_production_queue` database | `:solid_cable`, own `hawker_production_cable` database |

Wired by: `config.active_job.queue_adapter = :solid_queue` plus
`config.solid_queue.connects_to = { database: { writing: :queue } }` and the
`solid_cable` adapter in `config/cable.yml`. The install tasks produced
`config/queue.yml`, `config/recurring.yml`, `bin/jobs`, `db/queue_schema.rb` and
`db/cable_schema.rb`; `db:prepare` builds the tables.

Still unwired, only if it is needed: `config.cache_store = :solid_cache_store`
and `ruby bin/rails solid_cache:install`.

Job rules:

- Idempotent. A job may run twice; use a natural key or `find_or_create_by`.
- `PinStopJob` is the one job a customer action depends on: a pinless request is stored with no geometry and painted without it, so a slow or refused Nominatim lookup degrades a row, never the submission. It needs the same production worker as `PrunePositionsJob` (`bin/jobs`, or `SOLID_QUEUE_IN_PUMA=1`); with no worker a pinless request stays pinless until someone runs the job by hand.
- Small arguments. Pass GlobalID records (`record`) or scalars, never large objects or files.
- `retry_on` with exponential backoff for transient failures; `discard_on` for permanent ones. Never retry on argument errors.
- `limits_concurrency` for anything hitting a rate-limited external API.
- Enqueue from `after_commit` when the job reads the row it was enqueued from. Rails 8 defers enqueue-until-commit only for adapters that advertise it, so do not rely on that.

---

## 11. Config and secrets

- Credentials: `config/credentials.yml.enc` is committed; `config/master.key` is not. In production, inject `RAILS_MASTER_KEY`. Read with `Rails.application.credentials.dig(:section, :key)`.
- **`.env` is inert.** `dotenv` appears in the lockfile only as a Kamal dependency, and Kamal is `require: false`. Nothing loads `.env` at boot, so `GOOGLE_MAPS_API_KEY` in it is not visible to Rails. Either export variables in the shell (`$env:GOOGLE_MAPS_API_KEY = "…"` in PowerShell) or add `dotenv-rails` deliberately and say so.
- `ENV.fetch("X")` for required settings (fail fast), `ENV["X"]` for optional ones. No hardcoded hosts, ports, passwords or keys.
- Production database password: `HAWKER_DATABASE_PASSWORD`. `DATABASE_URL` merges over `database.yml` and is the portable way to configure any environment.
- `config/application.rb` holds app-wide settings; `config/environments/*.rb` override them later. Keep `assume_ssl` and `force_ssl` enabled in production — they were intentionally restored and are the last defense if a proxy is misconfigured.
- Changing `config/` requires a server restart; changing `app/` does not (reloading is on in development).

---

## 12. Security

- Brakeman is the gate. Do not silence a warning — fix the code. If a warning is genuinely a false positive, add it to `.brakeman.ignore` with a written reason and mention it in the report.
- Never `raw`/`html_safe` on user input. ERB escapes by default; keep it that way.
- Never interpolate into SQL: `where("name = '#{x}'")` is a bug. Use `where(name: x)` or a placeholder array. Escape `LIKE` patterns with `sanitize_sql_like`.
- Mass assignment: explicit `permit` keys only. No `params.to_h` into `create`.
- File uploads: validate content type and size in the model. `image_processing` is commented out in the `Gemfile`, so `variant` calls raise — add it before using transformations.
- `config/initializers/filter_parameter_logging.rb` already filters passwords and tokens. Add new sensitive params there, not in a `logger` call.
- Auth is HTTP basic for the hawker surface, decided by the user as the answer, not an interim: `authenticate_hawker` guards `HawkersController`, `StopsController#update` and `PositionsController#create`, credentials come from `HAWKER_USERNAME`/`HAWKER_PASSWORD` on each request, and Rails compares them in constant time. There is no session, no logout and no customer identity — by decision, not omission: `bcrypt` stays commented out, `hawker_profiles` has no `password_digest`, and requests carry only the name and address the customer typed. Reopening either question is a product decision, not a cleanup (`docs/product-idea.md` §2 decisions 11-12).
- Active Storage, Action Text and Action Mailbox engines are required in `config/application.rb` but no tables exist (`db/` has no migrations). Any `has_one_attached`, rich text field or inbound mailbox raises until you run the corresponding `:install` task and migrate.
- Redirects to user-supplied URLs need an allowlist. Brakeman flags these; so do reviewers.

---

## 13. Tests

Minitest is enabled (`rails/test_unit/railtie`), `test/` exists, and the suite runs
inside the gate. Transactional tests, no fixtures yet: each test builds what it needs.
`test/comment_convention_test.rb` fails on a comment line in any guarded path - `app/`, `config/routes.rb`, `config/importmap.rb`, `config/ci.rb`, `db/migrate` - so hard rule 1 is enforced instead of remembered everywhere except the `Dockerfile` exemption in §1.

- Every domain rule gets a test. The state machine is the current subject: going
  offline voids requested stops and drops accepted ones, a stop cannot be accepted
  twice, a request is refused while offline.
- `ruby bin/rails db:test:prepare` loads `db/schema.rb` into `hawker_test`. It is a
  step in `bin/ci`, so a fresh clone needs no manual setup.
- `test/test_helper.rb` exposes `profile`, the singleton `HawkerProfile`. Use it
  instead of `HawkerProfile.instance` in tests.
- The same helper's `setup` puts that singleton back to `offline`/not broadcasting
  before every test, because the row survives between runs (a browser proof against
  `hawker_test` used to leave it online and fail an unrelated test). Rows a proof
  created are not rolled back either: delete them by hand (`Stop.delete_all`,
  `Customer.delete_all`, `Position.delete_all`) before the gate.
- Minitest 6 shipped no `minitest/mock`, so `stub` does not exist. Use
  `with_stub(Geocode, :coordinates, [-25.4, -49.2])` from `test_helper.rb`; it
  re-defines the singleton method and restores the original in `ensure`. Pass a
  `->(*) { raise … }` lambda when the call must not happen.
- The test environment's job adapter is `:test`, so an enqueued `PinStopJob` never
  runs in the suite and never reaches the network; test the job with
  `PinStopJob.perform_now(stop)` and a stubbed `Geocode`.
- Test the boundary, not the framework: model rules, state transitions, controller
  status. Never assert Rails' own behavior.
- Fixtures over factories until a second test needs the same graph.
- The test database is `hawker_test`, connects over `localhost` as the `hawker` role,
  and is wiped by test runs.
- CI runs a `postgres:16` service container with the same `hawker` role. If a test
  passes locally and fails in CI, compare the connection host first.

---

## 14. Style

- `rubocop-rails-omakase` is inherited with no overrides (`.rubocop.yml`). Adding an override requires a reason in the change description; do not add one to make a warning disappear.
- Ruby: 2-space indent, double quotes, trailing commas in multi-line literals, `%i[]` for symbol arrays, `&.` instead of `try`, no `and`/`or` for control flow, no `unless … else`.
- Do not sprinkle `# frozen_string_literal: true` where the repo does not already use it.
- ERB: tight `%>`, no trailing whitespace, `<%= … %>` only when output is wanted.
- Remove `puts`, `p`, `binding.break`, and `logger.debug` scaffolding before finishing. Use `Rails.logger.info { … }` (block form keeps it lazy).
- Timestamps in the app stay in UTC. Nothing but presentation converts to a zone.
- Commits: imperative subject under 72 characters; body explains why, not what.

---

## 15. Performance

- Fix N+1 with `includes`/`preload`/`eager_load` before touching anything else; `verbose_query_logs` and query log tags are already on in development.
- `prosopite` is wired into development (`config/initializers/prosopite.rb`): it appends a page footer listing detected N+1s and reports them for Turbo/XHR responses too. It raises in the test environment, but only inside a scan — nothing scans by default, and the test query cache marks every repeated query `cached`, which Prosopite skips. Guard a hot read with `ActiveRecord::Base.uncached { Prosopite.n_plus_one_queries { … } }` and assert the result is empty (`test/models/stop_test.rb`). A footer warning is a bug, not noise.
- `Stop`'s customer is `strict_loading`: a lazy `stop.customer` raises `ActiveRecord::StrictLoadingViolationError`, so a view that forgets `includes(:customer)` fails loudly instead of quietly adding a query per row; the workspace's two lists preload it via `Stop.workspace_locals`.
- Index first, cache second, denormalize third. Never cache to hide a missing index.
- A broadcast that fires on every ping must prove something changed: `Position#broadcast_fix` compares `Stop.eta_minutes_from` for the previous position against the new one and renders only the cards whose five-minute bucket moved, because a phone reports far more often than an estimate changes and every replace lands in the customer's `aria-live` region.
- `find_each` for batches, `pluck` instead of `map` on a column, `select` only needed columns on wide tables.
- Counter cache for `count` on a hot parent page.
- Fragment cache keyed on `[record, I18n.locale]` so an update busts it automatically.
- Measure before optimizing: log durations or `Benchmark.realtime`. No speculative `Rails.cache` calls.

---

## 16. Deploy

- Kamal + Thruster, multi-stage `Dockerfile`, non-root `rails` user (uid 1000), entrypoint runs `db:prepare`, `CMD` is `./bin/thrust ./bin/rails server`.
- **The Docker build is broken today.** The build stage copies `package.json` and `yarn.lock` and runs `yarn install --immutable`, but neither file exists in this repo. With no JS toolchain in the app, the `ARG NODE_VERSION`/`ARG YARN_VERSION` lines, the `node-build` download, `corepack enable && yarn set version …`, and both yarn lines are dead weight — remove them before the first deploy. That fix is host-blocked: `docker` on this machine is a shim that hangs, so neither the dead lines nor the comments around them can be verified and the comments stay (§1).
- `BUNDLE_WITHOUT="development"` does not exclude the `development, test` group, so `debug`, `brakeman` and `rubocop-rails-omakase` are installed in the image. Add `test` to `BUNDLE_WITHOUT` if image size matters.
- Assets precompile in the build stage with `SECRET_KEY_BASE_DUMMY=1`; no Node needed for Propshaft.
- Solid queue and cable are wired (§10), so deploys get durable jobs and a working position stream; `solid_cache` is still memory. `db:prepare` in the entrypoint builds the queue and cable tables on first boot, so the production Postgres role needs rights on all three databases.
- `config/deploy.yml` does not exist yet. Adding Kamal deploy config is its own task with its own spec.

---

## 17. Known traps (all verified in this tree)

| Trap | Reality | What to do |
| --- | --- | --- |
| `bin/rails …` in PowerShell | not executable, no `.exe` | `ruby bin/rails …` |
| `bin/*` shebangs | must stay `#!/usr/bin/env ruby`; `app:update` can regress them to `ruby.exe`, breaking Linux CI and Docker | revert any such change |
| Local interpreter | machine has Ruby 4.0.9 at `C:\Ruby40-x64`; project pins 4.0.10 | install 4.0.10 before debugging gem errors |
| `bundle outdated` | lists `marcel 1.2.1` and `net-ssh 7.3.10` | capped by `activestorage (~> 1.0)` and `ed25519 (~> 7.3)`; not upgradable, do not force |
| `db/queue_schema.rb`, `db/cable_schema.rb` | generated by the Solid install tasks, production-only | never hand-edit; add a migration under `db/queue_migrate`/`db/cable_migrate` |
| `db:prepare` fails | `fe_sendauth: no password supplied` on `localhost:5432` | set `DATABASE_URL` or `database.yml` credentials |
| `.env` | never loaded (no `dotenv-rails`) | export in the shell |
| `HAWKER_USERNAME` / `HAWKER_PASSWORD` unset | every hawker action raises `KeyError` on the request (boot and `zeitwerk:check` stay clean) | export both in the shell; tests default them to `hawker` / `secret` in `test/test_helper.rb` |
| CSS toolchain | no `cssbundling-rails`, no `package.json`, no build step | plain CSS in `app/assets/stylesheets`; Tailwind needs the gem *and* a build |
| Migration file name | must be 14 contiguous digits: `20261128041500_create_positions.rb`; `2026_11_28_041500_…` fails with `wrong constant name 1128041500CreatePositions` | rename with contiguous digits and re-run |
| Solid trio | `solid_queue` + `solid_cable` wired for production only; dev/test keep `:async`/`:test` and have no queue/cable database | do not expect real background execution or cross-process streams locally |
| Active Storage / Text / Mailbox | engines required, no tables | run `:install` + migrate before using |
| `bcrypt`, `image_processing` | commented out in the `Gemfile` | uncomment before `has_secure_password` / `variant` |
| `coverage/` | untracked build output at repo root | now gitignored; do not `git add -A` it back |
| `git` on PATH | shimmed on this machine | if it misbehaves use `C:\Program Files\Git\cmd\git.exe` |
| Brakeman on Windows | prints `Process.fork is not supported by this Ruby` | serial fallback, exit `0`, ignore |
| `stylesheet_link_tag :app` | resolves to `application.css` + digest | correct for Rails 8.1, leave it |
| `zeitwerk:check` | eager-loads the whole app | any failure here blocks everything else |
| Check constraint or partial index written `IN (...)` on a string column | not a `db/schema.rb` fixed point: the dump prints `= ANY (ARRAY[...]::text[])`, and executing that text stores a differently cast expression, so the schema step diff shows its own dump | write the predicate as `col = 'a' OR col = 'b'`; `BETWEEN` over a numeric column round-trips unchanged |
| New file under `vendor/assets/` | Propshaft globs its load path at boot, so a dev server started before `vendor/assets/stylesheets/` existed resolves `stylesheet_link_tag "leaflet"` to `Propshaft::MissingAssetError` (500 on every page) and a 404 on the asset itself; `to_prepare` does not re-glob a directory that did not exist | restart that server once after adding the first vendored asset; a fresh boot finds it, `bin/ci` is unaffected |
| A broadcast target id on a wrapper the broadcast replaces | the replace sends the partial, so the wrapper and its id are gone after the first message and every later broadcast lands nowhere while the page looks fine | put the target id on the partial root (`#stop-card` on `home/_stop`, `#workspace` on `hawkers/_workspace`), never on a wrapper in the caller; `test/models/stop_test.rb` asserts both |
| Nominatim `viewbox` without `bounded` | it is only a hint: three Curitiba addresses came back pinned in Sorocaba, São Paulo and Portugal, 100+ km outside the area | always send `bounded: 1` beside the `viewbox`; a lookup with no match inside the box must return nothing, because a pin in the wrong city is worse than the "N stops have no pin" hint |
| Nominatim request policy | it rejects a request with no `User-Agent` and throttles above ~1 req/s; both failures look like "no result" | keep the `User-Agent` in `Geocode`, keep the job off the request path, and sleep between bulk lookups in a `runner` backfill |
| Leftover `hawker_test` rows | test runs are transactional but `rails runner` and browser proofs are not, and the `hawker_profiles` singleton persists: an online profile from a proof failed an unrelated offline test | `test_helper.rb`'s `setup` resets the profile; still delete `Stop`/`Customer`/`Position` rows by hand with `RAILS_ENV=test ruby bin/rails runner "…"` before the gate |
| `minitest/mock` | Minitest 6 shipped without it, so `Object#stub` raises `NoMethodError` | use `with_stub(owner, name, value)` from `test/test_helper.rb` |

---

## 18. Reject in review

- A service object, form object, presenter or concern with exactly one caller.
- `default_scope`, `permit!`, `update_column`/`update_all` without a stated reason, `rescue => e; nil`.
- Callbacks that send mail or enqueue jobs before commit.
- Query builders or `Model.find` inside views/helpers.
- `raw`/`html_safe`/`sanitize` on user input; SQL built with string interpolation.
- A new gem before checking Ruby stdlib, Rails and the already-installed set.
- `data-turbo="false"` used to work around a Turbo problem instead of fixing it.
- Generated boilerplate committed without reading it (`app:update` rewrites `bin/*` and production SSL settings — review its diff).
- A spec or a documented check that no command can verify.
- Commented-out code left in place "for reference".

---

## 19. Stop and ask before

- Dropping or renaming a column or table that holds data.
- Changing authentication, sessions, or authorization rules.
- Money, currency, tax or billing math.
- Changing a public route or response shape another client depends on.
- Any irreversible migration (destructive `change_column`, type narrowing, `drop_table`).
- Adding a dependency that changes the deploy shape (Redis, Node, a second datastore, Sidekiq).
- Overriding `.rubocop.yml` or adding `.brakeman.ignore` entries.
- Wiring `solid_cache` or adding Active Storage tables (schema-level, hard to reverse).

---

## 20. Specs for larger changes

Any change touching 3+ files, adding behavior, or altering a public surface gets
`specs/<slug>.md` **before** the edit, with exactly:

```markdown
## Goal
## Non-goals
## Acceptance checks
## Files expected to change
## Risks
```

Acceptance checks must be runnable commands with expected output (§4). Keep the
file after completion — it is the audit trail. Precedent: `specs/upgrade-to-latest.md`.
