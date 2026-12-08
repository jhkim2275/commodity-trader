# Installing Commodity Trader

These steps take you from a fresh copy of the code to playing the game, in
the terminal and in a browser. The game needs no data files, accounts, or
external services: the headlines and prices are built in.

## Supported systems

| | |
| --- | --- |
| OCaml | 5.3.0 (the `opam` file allows 5.0 or later, but only 5.3.0 was tested) |
| Tested setup | macOS 26.6 on an Intel Mac, opam 2.5.2, OCaml 5.3.0, dune 3.24.2 |
| Tested by a teammate | Danny Lin followed these steps on a fresh clone and a fresh opam switch: macOS 15.3 on an Apple Silicon Mac, OCaml 5.3.0 |
| Should also work | Linux (e.g. Ubuntu 22.04 or later), and Windows through WSL2 with Ubuntu, following the same steps. These were not tested. |

The browser version works in any current browser (Chrome, Firefox, Safari,
Edge).

## 1. Install system tools

You need `git`, `opam`, and a C compiler. Skip this step if you already set
up OCaml for CS 3110.

**macOS** (with [Homebrew](https://brew.sh)):

```bash
xcode-select --install
brew install git opam
```

**Linux or WSL2 (Ubuntu):**

```bash
sudo apt update
sudo apt install -y build-essential git curl unzip bubblewrap opam
```

Then set up opam once (it asks no questions with these flags):

```bash
opam init --bare -a -y
```

## 2. Get the code

Run these from the folder where you want the project to live:

```bash
git clone https://github.com/jhkim2275/commodity-trader.git
cd commodity-trader
```

If you have the code as a zip file instead, unzip it and `cd` into the
`commodity-trader` folder. **Every command from here on is run from that
`commodity-trader` folder** (the one with `dune-project` in it).

## 3. Create an opam switch and install packages

A switch is a separate OCaml installation, so this project can't break any
other one. Creating it builds OCaml from source, which takes about 10
minutes.

```bash
opam switch create commodity-trader ocaml-base-compiler.5.3.0 -y
eval $(opam env --switch=commodity-trader)
```

Install the OCaml packages the game, its tests, and the browser version use:

```bash
opam install -y dune lwt ounit2 bisect_ppx js_of_ocaml js_of_ocaml-lwt js_of_ocaml-ppx
```

Each time you open a new terminal, run
`eval $(opam env --switch=commodity-trader)` again before building.

## 4. Build and run the tests

```bash
dune build
```

```bash
dune test
```

`dune build` should print nothing. `dune test` should print how many tests
ran, then `OK`.

## 5. Try it in the terminal

To play with buttons instead of typed commands, skip to
[6. Try it in a browser](#6-try-it-in-a-browser).

```bash
dune exec commodity_trader
```

The game asks for your name and a game length, then shows the market. Type
one command per line and press Enter. Here is a short game to try, typing
each line below at the `>` prompt:

```text
Ana
2
buy wheat 10
next
sell wheat 10
quit
n
```

What should happen:

1. `Ana` is your name for the leaderboard, and `2` picks a 2 minute game. The
   clock starts at 2:00, and you see the five commodities with a bid and an
   ask each, $10000.00 in cash, and no holdings. The game also explains the
   words bid, ask, spread, and portfolio the first time they come up.
2. `buy wheat 10` buys 10 wheat at the ask, for example
   `Bought 10 wheat at $6.06 each.`
3. `next` shows the first headline (for example
   `Day 1: People are looking for assets other than cash`), takes the $200.00
   daily living fee, and shows the new prices and your 10 wheat.
4. `sell wheat 10` sells them at the bid.
5. `quit` ends the run. The game-over summary shows 1 headline reached, your
   final cash (a little under $10000.00, mostly from the $200.00 fee), and the
   leaderboard for 2 minute games with your run on it, under Ana.
6. `n` answers "Play again?" with no, and the program exits.

Prices and headlines are random each game, so your numbers will differ from
the examples. Your score is saved to `scores.txt` in the folder you ran the
game from, and the leaderboard reads it on later runs. Delete that file to
clear the leaderboard.

Other things to try: `status` shows the market and time left, `pause` and
`resume` stop and restart the clock, `history` shows the last 10 seconds of
prices, `glossary` explains trading terms, and `help` lists every command. If
you do nothing, the run ends by itself when the clock reaches 0:00.

## 6. Try it in a browser

The browser version plays the same game with buttons. Build it and open the
page:

```bash
dune build @web/all
open _build/default/web/index.html
```

On Linux, use `xdg-open` instead of `open`. In WSL, use
`explorer.exe "$(wslpath -w _build/default/web/index.html)"`. You can also
open `_build/default/web/index.html` from your browser's File menu.

Type a name and press **2 min**. Type 10 in the Quantity box, press wheat's
**Buy**, press **Next headline**, then press wheat's **Sell** and **End
run**. You should see the same kinds of results as in the terminal
example. Buy and Sell are greyed out when you can't make that trade, such as
selling something you don't own. Browser scores are saved in the browser,
separately from `scores.txt`.

## Optional: test coverage

```bash
dune exec --instrument-with bisect_ppx test/test_main.exe
bisect-ppx-report summary --per-file
bisect-ppx-report html
```

The last command writes a report you can open at `_coverage/index.html`.

## Troubleshooting

- **`dune: command not found`, or a missing library error:** the switch isn't
  active in this terminal. Run `eval $(opam env --switch=commodity-trader)`.
- **The browser page says "Loading the game..." and nothing happens:** the
  page was opened from `web/` instead of `_build/default/web/`, or
  `dune build @web/all` hasn't been run.
