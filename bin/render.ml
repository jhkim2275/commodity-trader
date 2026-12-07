open Commodity_trader

let welcome =
  String.concat "\n"
    [
      "=== Commodity Trader ===";
      "Trade wheat, oil, gold, lumber, and cattle as the news breaks.";
      "Reach as many headlines as you can before the clock runs out.";
    ]

(** [command_line usage what] is one line of the command list: [usage] in a
    column 25 characters wide, then what the command does. *)
let command_line usage what = Printf.sprintf "  %-25s%s" usage what

(* Keep this in sync with [Command.t] when commands are added. *)
let help =
  String.concat "\n"
    [
      "Commands:";
      command_line "buy <commodity> <qty>" "buy at the current ask";
      command_line "sell <commodity> <qty>" "sell at the current bid";
      command_line "next" "move on to the next headline";
      command_line "status" "show market, portfolio, and time left";
      command_line "history"
        (Printf.sprintf "show the last %d seconds of prices" History.capacity);
      command_line "glossary" "explain trading terms like bid and ask";
      command_line "pause" "stop the clock and freeze prices";
      command_line "resume" "start the clock again after a pause";
      command_line "help" "show this list";
      command_line "quit" "end the run";
      "Commodities: wheat, oil, gold, lumber, cattle";
      "While paused, you can't buy, sell, or move on until you resume.";
      Printf.sprintf
        "Each new day costs a %s living fee, taken when you type next."
        (Types.string_of_price Game.daily_fee);
      "If your net worth (cash plus holdings at the bid) falls to $0 or below,";
      "you go bankrupt and the run ends.";
    ]

(** [minutes_seconds total] is [total] seconds as ["m:ss"], e.g. ["2:05"] for
    [125]. Requires [total >= 0]. *)
let minutes_seconds total = Printf.sprintf "%d:%02d" (total / 60) (total mod 60)

(** [time_left secs] is [secs] as ["m:ss"]. It rounds up, so "0:00" shows only
    once time is up. NaN also shows "0:00". *)
let time_left secs =
  minutes_seconds
    (if not (secs > 0.) then 0 else int_of_float (Float.ceil secs))

(** [row name bid ask] is one line of the market table. *)
let row name bid ask = Printf.sprintf "  %-8s %10s %10s" name bid ask

(* Shows only the bots' quotes, never the hidden true values. *)
let market g =
  let rows =
    List.map
      (fun (c, ({ bid; ask } : Types.quote)) ->
        row (Commodity.to_string c)
          (Types.string_of_price bid)
          (Types.string_of_price ask))
      (Game.quotes g)
  in
  String.concat "\n"
    ("Market (you sell at the bid, buy at the ask):" :: row "" "Bid" "Ask"
   :: rows)

(* Lists holdings in [Commodity.all] order, so they stay put between trades. *)
let portfolio (g : Game.t) =
  let lines =
    List.filter_map
      (fun c ->
        match Portfolio.holding g.portfolio c with
        | 0 -> None
        | qty ->
            Some
              (Printf.sprintf "  %-8s %d %s" (Commodity.to_string c) qty
                 (if qty = 1 then "unit" else "units")))
      Commodity.all
  in
  String.concat "\n"
    (("Cash: " ^ Types.string_of_price (Portfolio.cash g.portfolio))
    :: (if lines = [] then [ "Holdings: none" ] else "Holdings:" :: lines))

(** [headline_line g] is today's headline, or a hint to type next on day 0. *)
let headline_line (g : Game.t) =
  match g.headline with
  | None -> "No headline yet. Type next for the first one."
  | Some h -> "Headline: " ^ h.text

(** [paused_marker g] is [" [PAUSED]"] while [g] is paused, and [""] while it is
    playing. *)
let paused_marker (g : Game.t) =
  match g.phase with
  | Paused -> " [PAUSED]"
  | Playing -> ""

let status ~now (g : Game.t) =
  String.concat "\n"
    [
      headline_line g;
      Printf.sprintf "Day %d | Headlines reached: %d | Time left: %s%s" g.day
        g.headlines_reached
        (time_left (Clock.remaining g.clock ~now))
        (paused_marker g);
      "";
      market g;
      "";
      portfolio g;
    ]

(* [Game.settle] is the final cash, which is also what the leaderboard saves. It
   sells at the next day's bids, so the note about holdings appears only when
   there were holdings to sell. *)
let game_over reason (g : Game.t) =
  let sold_note =
    if Portfolio.holdings g.portfolio = [] then []
    else [ "Your holdings were sold at the next day's bids." ]
  in
  String.concat "\n"
    ([
       "=== Game over ===";
       Settlement.reason_to_string reason;
       Printf.sprintf "Headlines reached: %d" g.headlines_reached;
       "Game length: " ^ Types.string_of_duration g.duration;
       Printf.sprintf "Final cash: %s (you started with %s)"
         (Types.string_of_price (Game.settle g))
         (Types.string_of_price Game.starting_cash);
     ]
    @ sold_note)

(** [width s] is how many characters [s] takes up on screen, counting each UTF-8
    character once (a byte from 0x80 to 0xBF continues the character before it),
    so a name like "Zoë" lines up with the others. *)
let width s =
  String.fold_left
    (fun n ch -> if Char.code ch land 0xC0 = 0x80 then n else n + 1)
    0 s

(** [table ~indent rows] is [rows] laid out as text columns, one line per row,
    each starting with [indent]. Every cell is right-aligned in a column as wide
    as that column's widest cell, with two spaces between columns. Requires
    [rows] to be nonempty, with the same number of cells in every row. *)
let table ~indent rows =
  let widths =
    List.fold_left
      (List.map2 (fun w cell -> max w (width cell)))
      (List.map (fun _ -> 0) (List.hd rows))
      rows
  in
  let pad w cell = String.make (w - width cell) ' ' ^ cell in
  List.map
    (fun row -> indent ^ String.concat "  " (List.map2 pad widths row))
    rows

(** [dollars p] is the amount [p] in dollars without the ["$"] sign, e.g.
    ["5.94"] for [594]. Requires [p >= 0]. *)
let dollars p = Printf.sprintf "%d.%02d" (p / 100) (p mod 100)

(** [history_row s] is the cells of one history row for [s]: the day, the time
    played as ["m:ss"], and ["bid/ask"] for each commodity in display order, or
    ["-"] for a commodity [s] has no quote for. *)
let history_row (s : History.snapshot) =
  string_of_int s.day :: minutes_seconds s.elapsed
  :: List.map
       (fun c ->
         match List.assoc_opt c s.quotes with
         | Some ({ bid; ask } : Types.quote) -> dollars bid ^ "/" ^ dollars ask
         | None -> "-")
       Commodity.all

let history h =
  match History.to_list h with
  | [] -> "No price history yet. Prices are recorded every second you play."
  | snapshots ->
      let header =
        "Day" :: "Time" :: List.map Commodity.to_string Commodity.all
      in
      String.concat "\n"
        (Printf.sprintf "Prices for the last %d seconds of play, newest first."
           History.capacity
        :: "Time is how long you had played; prices are bid/ask in dollars."
        :: table ~indent:"" (header :: List.map history_row snapshots))

let glossary () =
  String.concat "\n"
    ("Trading terms:"
    :: List.map
         (fun t ->
           Printf.sprintf "  %s: %s" (Glossary.name t) (Glossary.definition t))
         Glossary.all_terms)

(** How many runs the leaderboard shows. *)
let leaderboard_size = 10

(** [rank e entries] is [e]'s place among [entries]: one more than the number of
    runs in [entries] that rank strictly better than [e]. Runs with the same
    headlines and cash share a place, so ranks can go 1, 1, 3. *)
let rank e entries =
  1
  + List.length
      (List.filter (fun x -> Leaderboard.compare_entries x e < 0) entries)

let leaderboard d entries =
  let title =
    Printf.sprintf "Leaderboard for %s games (most headlines, then most cash):"
      (Types.string_of_duration d)
  in
  match
    List.filteri (fun i _ -> i < leaderboard_size) (Leaderboard.top d entries)
  with
  | [] -> title ^ "\n  No saved runs yet."
  | best ->
      let rows =
        List.map
          (fun (e : Leaderboard.entry) ->
            [
              string_of_int (rank e best);
              e.name;
              string_of_int e.headlines;
              Types.string_of_price e.final_cash;
            ])
          best
      in
      String.concat "\n"
        (title
        :: table ~indent:"  "
             ([ "Rank"; "Name"; "Headlines"; "Final cash" ] :: rows))
