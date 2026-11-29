## Goal

A position ping replaces only the customer cards whose five-minute estimate
actually moved, and every estimate on the route is computed in one pass over
`Stop.on_route` instead of one query per card. Today `Position#broadcast_fix`
re-renders every on-route card on each ping, and `Stop#eta_minutes` issues its
own `sequence <` query per card, so a phone reporting once a second re-renders
the route once a second for numbers that only change about once a kilometre.
Every one of those replaces also lands inside the customer's `aria-live`
region, so a screen reader announces an unchanged "About 10 min away".

## Non-goals

- No stored ETA column, no cache, no new table.
- No change to the ETA arithmetic, the five-minute bucket, the floor, or the
  card's fallbacks.
- No change to when a card broadcasts on a status change: `broadcast_changes`
  keeps re-broadcasting the rest of the route because a fulfilment moves the
  stop count for everyone behind it.
- No request-path change, no geolocation throttle in this item.

## Acceptance checks

- `ruby bin/rails test test/models/position_test.rb test/models/stop_test.rb` → `0 failures`
- `ruby bin/ci` → exit `0`
- A ping that keeps every estimate broadcasts nothing on `stop_<id>`; one that
  crosses a bucket broadcasts exactly that stop's card.

## Files expected to change

- `app/models/stop.rb` — `Stop.eta_minutes_from(position)`, one pass;
  `km_between`/`leg_distance` lifted to class methods so the pass can use them.
- `app/models/position.rb` — compare the estimates before and after the ping and
  broadcast only the cards that changed.
- `test/models/position_test.rb`, `test/models/stop_test.rb`
- `AGENTS.md` §7, §9, §15

## Impact

- `Stop#eta_minutes` keeps its signature and result (the per-stop card and the
  existing tests read it); it becomes a lookup in the one-pass hash.
- `detour_km`, `detour_points` and `insertion_index` keep their results; they
  call the same two helpers, now as `Stop.km_between`/`Stop.leg_distance`.
- `Position#broadcast_fix` still sends both `hawker_profile` replaces
  unconditionally and still sends nothing while not broadcasting.
- A first ping after a day with no position sees an empty "before" hash, so the
  cards that gain an estimate are still broadcast in full.

## Risks

- The comparison uses the previous `Position` row rather than a stored estimate;
  a ping created while another is in flight can compare against the wrong
  neighbour, which at worst rebroadcasts one unchanged card.
- The hash only covers pinned on-route stops; an unpinned stop is skipped, so
  it gains no estimate and broadcasts nothing, exactly as today.
