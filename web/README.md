# Web version (MS1 Task 12)

Owner: Danny. Everything for the browser version of the game goes in this
folder.

## TODO (Task 12, Danny)

Build a browser page that plays the same game as the terminal version:

- One screen with the headline, the clock, cash, and a row for each commodity
  showing its live bid and ask, with Buy and Sell buttons and a quantity box.
- Next headline, Pause, and Resume buttons.
- The game-over summary.
- Prices that refresh on screen every second, without the player having to
  ask.

## Rules

- **Reuse `lib/`.** Never copy game rules into this folder. Call `Game`,
  `Command`, and the other modules the same way `bin/loop.ml` does. If the page
  needs something `lib/` doesn't provide, add it to `lib/` instead.
- **Use `lwt` for timers, through `js_of_ocaml-lwt`.** Don't use `lwt.unix`,
  which can't run in a browser.
- **Keep `dune build` and `dune test` passing** for the terminal version.

## Suggested steps

1. Add a `dune` file here with an executable built in `js` mode (using
   `js_of_ocaml` and `js_of_ocaml-lwt`, which are already installed in the
   course opam switch), plus an `index.html` that loads the compiled script.
   Get a page showing "hello" first.
2. Show the starting market from `Game.create` in a table.
3. Wire up the buttons with `Game.apply`, `Game.pause`, and `Game.resume`.
4. Add a one-second timer that calls `Game.tick_bots` and redraws the table.
5. Add the clock and the game-over screen.
6. Document how to build and open the page in the main `README.md`.
