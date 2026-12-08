# Commodity Trader

A single-player trading game for the terminal and the browser. Trade wheat,
oil, gold, lumber, and cattle against bots while news headlines move prices.
Get through as many headlines as you can before the clock runs out. Final cash
breaks ties.

Team **Traders**, CS 3110. See [AUTHORS.md](AUTHORS.md).

**Demo video:** [Commodity Trader on YouTube](https://www.youtube.com/watch?v=PwxnONXrq50)

## Build and run

For step-by-step setup from a fresh machine, including a short example game,
see [INSTALL.md](INSTALL.md). In short, install the dependencies once:

```bash
opam install dune lwt ounit2 bisect_ppx js_of_ocaml js_of_ocaml-lwt js_of_ocaml-ppx
```

Then:

```bash
dune build
```

```bash
dune exec commodity_trader
```

```bash
dune test
```

## Play in a browser

`web/` holds a web version of the same game. It runs the same rules from
`lib/`, compiled to JavaScript with js_of_ocaml. Plain `dune build` skips it,
so the terminal version builds even where js_of_ocaml can't. Build it and open
it from the `commodity-trader` folder:

```bash
dune build @web/all
open _build/default/web/index.html
```

On Linux, use `xdg-open` instead of `open`. Pick a game length, then use the
Buy and Sell buttons, Next headline, Pause, Resume, and End run. Prices update
every second. Scores are saved in the browser, separately from `scores.txt`.
See [web/README.md](web/README.md) for details.

## Test coverage

Run the tests with [bisect_ppx](https://github.com/aantron/bisect_ppx), then
make a report. Use `dune exec` rather than `dune test`, because `dune test`
runs in a sandbox and discards the coverage files.

```bash
dune exec --instrument-with bisect_ppx test/test_main.exe
bisect-ppx-report summary --per-file
bisect-ppx-report html
```

`summary` prints coverage per file. `html` writes a line-by-line report to
`_coverage/index.html`.

## How the game plays

1. Type your name for the leaderboard, then choose a 2, 5, or 10 minute game.
2. Each "day" shows a news headline. Bots quote a bid and an ask for every
   commodity, and the quotes move every second.
3. Type `buy <commodity> <qty>` or `sell <commodity> <qty>`, `status` to see
   the market, and `next` for the next headline. Each new day costs a $200.00
   living fee.
4. `pause` stops the clock and freezes prices until you type `resume`.
   `history` shows the last 10 seconds of prices, and `glossary` explains
   trading terms. Type `help` for every command.
5. The run ends when time runs out, when you `quit`, or when you go bankrupt
   (net worth at $0 or below). Everything you hold is sold at the next day's
   bids. Your score is headlines reached, then final cash.
6. Your score is saved to `scores.txt` under your name, and the leaderboard
   for that game length shows who got each score. Then you can play again.
