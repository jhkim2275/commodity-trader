# Web version

The browser version of the game (MS1 Task 12, owner: Danny). It plays the same
game as the terminal version, using the same rules from `lib/`.

## Build and open

From the `commodity-trader` folder:

```bash
dune build @web/all
open _build/default/web/index.html
```

On Linux, use `xdg-open` instead of `open`. Plain `dune build` skips this
folder, so the terminal version builds even without js_of_ocaml.

## How to play

Type your name, pick a 2, 5, or 10 minute game, then use the Buy and Sell
buttons, Next headline, Pause, Resume, and End run. Set how many units to
trade in the Quantity box. A button is greyed out when you can't use it, such
as Sell for something you don't own. Scores are saved in the browser,
separately from the terminal's `scores.txt`.

## How it works

- `main.ml` builds the page, handles clicks, and runs the timers. Every game
  rule comes from `lib/`.
- It is compiled to JavaScript with js_of_ocaml. Timers use
  `js_of_ocaml-lwt`, since `lwt.unix` can't run in a browser.
- Browsers can't write real files, so the scores file is copied to and from
  the browser's storage each time a score is saved.
- `index.html` has a few lines of styling and loads `main.bc.js`.
