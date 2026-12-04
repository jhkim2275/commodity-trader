# Tasks

Who owns which part of the project, and how to work on it.

## Project layout

Game rules live in `lib/` as pure OCaml (no Lwt, no I/O), so every rule can
be unit tested. `lib/` is split into folders by topic (`core/`, `market/`,
`player/`, `game/`). The folders are only for organization: every module is
still used as `Commodity_trader.<Module>`, e.g. `Commodity_trader.Bot`.
The terminal app in `bin/` runs those rules live with Lwt.

| File | What it does | Owner |
| --- | --- | --- |
| `lib/core/types.ml` | Shared types: commodity, price (cents), quote, duration | Shreya |
| `lib/core/commodity.ml` | Names, parsing, starting values | Shreya |
| `lib/core/command.ml` | Parses what the player types | Connie |
| `lib/core/glossary.ml` | Trading-term explanations | Shreya |
| `lib/market/headline.ml` | Headlines and the deck | Junghoon |
| `lib/market/market.ml` | Hidden daily true values | Junghoon |
| `lib/market/bot.ml` | One bot per commodity quoting bid/ask | Wyatt |
| `lib/player/portfolio.ml` | Cash, holdings, buy/sell accounting | Shreya |
| `lib/player/settlement.ml` | End reasons and selling everything at the end | Shreya |
| `lib/game/clock.ml` | Countdown to the end of the run, with pause | Connie |
| `lib/game/history.ml` | Last 10 seconds of prices | Connie |
| `lib/game/leaderboard.ml` | Saved scores and ranking | Danny |
| `lib/game/game.ml` | Whole game state; ties every module together | Junghoon (`tick_bots`: Wyatt) |
| `bin/main.ml` | Entry point: pick a duration, play a run | Wyatt |
| `bin/loop.ml` | Lwt loop: input reader, bot ticker, deadline watcher | Wyatt |
| `bin/render.ml` | All terminal text | Danny |
| `web/` | Browser version of the game | Danny |
| `test/test_<module>.ml` | One test suite per `lib` module | module owner |

## Next features

Each function below is a stub labeled `TODO (Task N, Name)`. Search for
`TODO` and your name to find all of yours. Build in this order: pause first,
since the other features build on it, then everything else in parallel.

| Feature | MS1 task |
| --- | --- |
| Pause / resume | 6 |
| Trading-term tips (glossary) | 8 |
| Price history (last 10 seconds) | 7 |
| Next-day settlement, daily living fee, and bankrupt ending | 9 |
| Replay | 10 |
| Leaderboard | 11 |
| Deck shuffle | 3 |
| Web version | 12 |

### Shreya

- `lib/core/glossary.ml`: choose the `seen` type, then `name`,
  `definition`, and `introduce`.
- `lib/market/headline.ml`: `shuffle`; then use it in `Game.create` and when
  `Game.next_day` refills the deck (TODOs there), and update the two tests
  that expect the old fixed order (TODOs in `test_game.ml` and
  `test_integration.ml`).
- `lib/player/settlement.ml`: `bankrupt`, and the `Bankrupt` message in
  `reason_to_string`.
- `lib/player/portfolio.ml`: `pay`, which takes the daily fee out of cash.
- Tests: `test/test_glossary.ml`, plus shuffle, bankrupt, and `pay` tests in
  `test_headline.ml`, `test_settlement.ml`, and `test_portfolio.ml`.

### Connie

- `lib/game/clock.ml`: `is_paused`, `pause`, and `resume` (change the clock's
  representation as needed).
- `lib/core/command.ml`: parse `pause`, `resume`, `history`, and `glossary`.
- `lib/game/history.ml`: choose the `t` type, then `record` and `to_list`.
- Tests: `test/test_history.ml`, pause tests in `test_clock.ml`, new commands
  in `test_command.ml`, and whole-run pause and history tests in
  `test_integration.ml`.

### Danny

- `lib/game/leaderboard.ml`: `compare_entries`, `load`, `save`,
  `add_and_save`, and `top`.
- `bin/render.ml`: `history`, `glossary`, and `leaderboard`; a `[PAUSED]`
  marker in `status`; the `Bankrupt` reason and `Game.settle` cash in
  `game_over`; new commands and the daily fee in `help`.
- Tests: `test/test_leaderboard.ml`.
- `web/`: the web version, a browser page that plays the game using the same
  `lib/` code, compiled to JavaScript with `js_of_ocaml`. Steps are in
  `web/README.md`.

### Junghoon

- `lib/game/game.ml`: `pause`, `resume`, `record_history`, `introduce`, and
  `settle`; reject buy, sell, and next while paused in `apply`, and handle the
  new commands there; charge `daily_fee` each new day in `next_day`.
- Tests: `test_game.ml`, and update the two tests whose cash or messages
  change with the fee (TODOs in `test_game.ml` and `test_integration.ml`).

### Wyatt

- `bin/loop.ml`: skip ticks while paused and record history each tick
  (`ticker`); end the run when bankrupt (`deadline_watcher`); show term tips
  the first time they appear; handle the new commands in `respond`.
- `bin/main.ml`: save the score and show the leaderboard after each run; offer
  to play again with a fresh game.

## Working on your part

This is only a skeleton RIGHT NOW

- Each `.mli` file is the spec and the contract between teammates. Read it
  before you write the matching `.ml`. Discuss any change to an `.mli` with
  the team first, since other modules depend on it.
- In each `.ml`, every function body is a stub:
  `failwith "TODO (Task N, Name): ..."`. Search for `TODO` to find yours.
- Where a type is hidden in the `.mli` (e.g. `Portfolio.t`), the `.ml` has a
  placeholder `type t = unit`. Replace it with the representation you choose.
- Each `test/test_<module>.ml` has an empty `tests` list. Add your tests
  there.
- `dune build` and `dune test` pass with the stubs, and the current game
  still plays. A new feature only works once every stub it uses is filled in.
- Prices are whole cents (`int`).
- Randomness always comes from a `Random.State.t` passed in, so tests can
  use a fixed seed and get the same result every time.
