# Web version (MS1 Task 12)

Owner: Danny. Everything for the browser version of the game is in this
folder.

## What it does

A browser page that plays the same game as the terminal version:

- Type your name for the leaderboard (blank is saved as Anonymous), then choose
  a 2, 5, or 10 minute game. The name is kept for the next run.
- One screen shows the day, headlines reached, the clock, today's headline,
  cash, and net worth at the bids, plus a row for each commodity with its live
  bid and ask, how many you own, a quantity box, and Buy and Sell buttons.
  Prices refresh every second and turn green or red when they move.
- A Buy or Sell button only shows when that trade can be made right now: Buy
  when you can afford the quantity typed at the ask, and Sell when you own that
  many. Both hide while paused or when the quantity isn't a positive whole
  number, and they update as you type and as prices move.
- Next headline, Pause, Resume, and End run buttons. While paused, the clock
  and prices stop, and Next headline is greyed out.
- A message log with each trade, rejected trades (with the same messages as
  the terminal), the daily fee, and each trading term the first time it comes
  up.
- Collapsible panels for the price history (the last 10 seconds of bids and
  asks, like the terminal's `history`), every trading term (like `glossary`),
  and how to play (like `help`).
- The run ends when time runs out, when you go bankrupt, or when you press End
  run. The game-over summary shows why it ended, headlines reached, the game
  length, and final cash, then the leaderboard for that game length, with the
  name of the player who got each score. Press
  Play again to choose a length for a new run.
- Scores are saved in the browser, so they are still there after the page is
  reloaded. They are separate from the terminal version's `scores.txt`.

## How it works

- `main.ml` is compiled to JavaScript (`main.bc.js`) by `js_of_ocaml`. It
  reuses `lib/` for every game rule: `Game` for trades, headlines, pause, price
  history, and settling; `Command.parse` to check the quantity typed;
  `Settlement` for the bankrupt check and end reasons; `Glossary` for the tips;
  and `Leaderboard` to save and rank scores. `main.ml` only builds the page,
  reacts to clicks, and runs the timers.
- Timers use `js_of_ocaml-lwt` (`Lwt_js.sleep`) instead of `lwt.unix`, which
  can't run in a browser. Like `bin/loop.ml`, bots tick and a price history
  snapshot is recorded once a second (not while paused), and the clock and the
  end of the run are checked every 0.25 seconds.
- Scores are saved with `Leaderboard.add_and_save`, like `bin/main.ml`. In a
  browser, js_of_ocaml keeps files in memory only, so the page copies
  `scores.txt` to and from the browser's `localStorage` around each save. It
  reads storage again just before saving, so runs finished in another tab are
  kept, unless the last save to storage failed (for example, storage was
  full): then the copy in memory is newer, so it is kept instead. If the
  browser blocks storage, scores last until the page is closed.
- `index.html` holds the page layout and styles, and loads `main.bc.js`.
- OCaml ints are 32 bits in a browser instead of 63, so the largest amount
  the page can hold is $21,474,836.47. A run can't get near that: even a
  player who knew every hidden price ended a 10 minute run below $26,000. The
  one visible difference is a quantity over 2,147,483,647, which the page
  rejects as "Quantity must be a positive whole number" instead of "Not enough
  cash for that trade."

## Build and open

From the `commodity-trader` folder:

```bash
dune build @web/all
open _build/default/web/index.html
```

Plain `dune build` skips this folder (see the root `dune` file), so the
terminal version still builds where js_of_ocaml can't. `dune build @web/all`
puts `index.html` next to `main.bc.js` in `_build/default/web/`. On Linux, use
`xdg-open` instead of `open`. It needs `js_of_ocaml`, `js_of_ocaml-lwt`, and
`js_of_ocaml-ppx` (see the main README).

## Manual check

1. Open the page, type a name, and choose **2 min**. The clock shows 2:00 and
   counts down, cash is $10000.00, and the prices change every second. Every
   Buy button shows, and no Sell button does, since you own nothing yet.
2. Type 3 next to wheat and press **Buy**. Cash drops by 3 times wheat's ask,
   "You own" shows 3, and wheat's Sell button appears. Type 4 next to wheat:
   Sell hides, since you only own 3. Type 1000 next to gold: gold's Buy
   hides, since that costs far more than your cash.
3. Press **Next headline**. The day goes to 1, a headline appears, and cash
   drops by the $200.00 daily fee.
4. Press **Pause**. PAUSED appears, the clock and prices stop, Buy and Sell
   hide, and Next headline is greyed out. Press **Resume** and they come back.
5. Open **Price history**. It has one row per second of play, newest first,
   and no rows were added while paused.
6. Press **End run**. The summary shows "You ended the run.", headlines
   reached 1, final cash, and this run on the leaderboard under your name.
7. Reload the page and play another 2 min run. The leaderboard still has the
   first run.
