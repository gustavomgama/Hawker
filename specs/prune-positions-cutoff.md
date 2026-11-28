## Goal

`PrunePositionsJob` deletes only the positions recorded up to the moment it was
enqueued, so a prune that runs after the hawker went back online cannot wipe the
pings sent since.

## Non-goals

- No expiry of a single position, no `positions` cutoff column, no change to the
  retention rule ("until the hawker goes offline").
- `PositionsController` still refuses a ping while not broadcasting; nothing new
  writes positions.

## Acceptance checks

- `ruby bin/rails test test/jobs/prune_positions_job_test.rb` -> `2 runs, 3 assertions, 0 failures`
- `ruby bin/rails test` -> `81 runs, 291 assertions, 0 failures`
- Mutating `Position.where(created_at: ..cutoff)` back to `Position.delete_all` ->
  the "keeps a position recorded after the hawker went offline" test fails
  (`Expected: [15] Actual: []`).
- `ruby bin/ci` -> exit `0`.

## Files expected to change

- `app/jobs/prune_positions_job.rb` — `perform(cutoff)` deletes `created_at <= cutoff`.
- `app/models/hawker_profile.rb` — `prune_positions` enqueues `Time.current`.
- `test/jobs/prune_positions_job_test.rb` — two tests, one per side of the cutoff.
- `AGENTS.md` §4 test counts, §7 retention wording.
- `TASK.md` progress item.

## Risks

- The cutoff is captured in the model callback, so the job's clock and the app's
  clock must agree; both are the same process tree, so `Time.current` is fine.
- A ping that commits at the same instant as the offline sweep is kept rather
  than deleted. Invisible: the customer screen hides the last-seen line while
  the hawker is offline.
- `Position` grew a `Time` job argument; ActiveJob serialises `Time` natively, so
  no custom serialiser is needed.
