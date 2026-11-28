## Goal

Make the position pipe real: while the hawker screen is broadcasting, the page watches the device position and posts each fix to `POST /positions`, so the customer map and any future ETA read a position that something actually sends.

## Non-goals

- No background tracking, no service worker, no retry queue when the POST fails.
- No change to `PositionsController`, to the `positions` table or to `PrunePositionsJob`.
- No ETA in this change.

## Acceptance checks

- `ruby bin/rails test test/controllers/hawkers_controller_test.rb` → 0 failures, the new ping-client test passes.
- `ruby bin/ci` → `EXIT=0`, `0 failures`, `no offenses`, `No warnings found`.
- Browser: `/hawker` with `geolocation` permission granted posts `/positions` (204) and `Position.count` grows; pausing removes the controller from `main`.

## Files expected to change

- `app/javascript/controllers/position_controller.js`: new, `watchPosition` plus the CSRF-carrying POST.
- `app/views/hawkers/_screen.html.erb`: mounts the controller on `main` while broadcasting.
- `test/controllers/hawkers_controller_test.rb`: mounted while broadcasting, absent while paused.
- `AGENTS.md`, `TASK.md`: the endpoint now has its caller.

## Impact

- `_screen` is replaced on every availability/broadcasting change, so the watcher starts and stops with the broadcast state.
- `POST /positions` already answers `204`, `409` when paused and `422` for a bad fix; nothing server-side changes.
- Same-origin `fetch` reuses the basic-auth credentials the browser already holds for the page.

## Risks

- `navigator.geolocation` needs a secure context: `localhost` works, a plain-HTTP LAN address does not. Production is behind `force_ssl`.
- A denied permission stops the customer map moving with no in-app message; the fix is a screen note, not a silent retry.
- A fix that lands just after pausing answers `409` and is dropped, which is the intended answer.
