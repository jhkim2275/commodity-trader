# Tasks

Who owns which part of the project, and how to work on it.

## Project layout

Game rules live in `lib/` as pure OCaml (no Lwt, no I/O), so every rule can
be unit tested. `lib/` is split into folders by topic (`core/`, `market/`,
`player/`, `game/`). The folders are only for organization: every module is
still used as `Commodity_trader.<Module>`, e.g. `Commodity_trader.Bot`.
The terminal app in `bin/` runs those rules live with Lwt, and the browser
version in `web/` runs the same rules with js_of_ocaml.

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

All of these are done as of MS3. The lists below record who built what.
Pause came first, since the other features build on it, then everything else
in parallel.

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

- `lib/core/glossary.ml`: the `seen` type, `name`, `definition`, and
  `introduce`.
- `lib/market/headline.ml`: `shuffle`, used when a game starts and each time
  the deck is refilled.
- `lib/player/settlement.ml`: `bankrupt` and the `Bankrupt` message.
- `lib/player/portfolio.ml`: `pay`, which takes the daily fee out of cash.
- Tests: `test/test_glossary.ml`, plus shuffle, bankrupt, and `pay` tests in
  `test_headline.ml`, `test_settlement.ml`, and `test_portfolio.ml`.

### Connie

- `lib/game/clock.ml`: `is_paused`, `pause`, and `resume`.
- `lib/core/command.ml`: parsing `pause`, `resume`, `history`, and
  `glossary`.
- `lib/game/history.ml`: the `t` type, `record`, and `to_list`.
- Tests: `test/test_history.ml`, pause tests in `test_clock.ml`, the new
  commands in `test_command.ml`, and whole-run pause and history tests in
  `test_integration.ml`.

### Danny

- `lib/game/leaderboard.ml`: `compare_entries`, `load`, `save`,
  `add_and_save`, and `top`.
- `bin/render.ml`: `history`, `glossary`, and `leaderboard`; the `[PAUSED]`
  marker in `status`; the `Bankrupt` reason and `Game.settle` cash in
  `game_over`; the new commands and the daily fee in `help`.
- Tests: `test/test_leaderboard.ml`.
- `web/`: the browser version, which plays the game with the same `lib/` code
  compiled to JavaScript with `js_of_ocaml` (see `web/README.md`).

### Junghoon

- `lib/game/game.ml`: `pause`, `resume`, `record_history`, `introduce`, and
  `settle`; rejecting buy, sell, and next while paused in `apply`; charging
  `daily_fee` each new day.
- Tests: `test_game.ml`, and the integration tests whose cash or messages
  changed with the fee.

### Wyatt

- `bin/loop.ml`: skipping ticks while paused and recording history each tick
  (`ticker`); ending the run on bankruptcy (`deadline_watcher`, and after each
  command); term tips the first time they appear; the new commands in
  `respond`.
- `bin/main.ml`: player names, saving the score and showing the leaderboard
  after each run, and playing again with a fresh game.

## Working on your part

- Each `.mli` file is the spec and the contract between teammates. Read it
  before you change the matching `.ml`. Discuss any change to an `.mli` with
  the team first, since other modules depend on it.
- Add tests for your module to its `test/test_<module>.ml`. Take expected
  values from the `.mli` spec, worked out by hand, not from the code.
- `dune build`, `dune test`, and `dune build @fmt` must pass before merging.
- Prices are whole cents (`int`).
- Randomness always comes from a `Random.State.t` passed in, so tests can
  use a fixed seed and get the same result every time.
