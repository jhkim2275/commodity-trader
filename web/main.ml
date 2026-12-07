(* The browser version of the game. Owner: Danny (Task 12). See web/README.md.

   The page plays the same game as the terminal version, using the rules in
   lib/. This file only builds the page, reacts to clicks, and runs the timers
   with js_of_ocaml-lwt, since lwt.unix can't run in a browser. *)

open Js_of_ocaml
open Commodity_trader
open Lwt.Syntax

type el = Dom_html.element Js.t

(** Seconds between bot quote updates, the same as the terminal version. *)
let tick_interval = 1.0

(** Seconds between checks for the end of the run. Each check also redraws the
    clock. *)
let deadline_poll = 0.25

(** How many recent messages the page shows. *)
let log_size = 8

(** How many runs the leaderboard shows, the same as the terminal version. *)
let leaderboard_size = 10

(** The browser storage key that keeps a copy of the saved scores. *)
let scores_key = Js.string "commodity-trader-scores"

(** [now ()] is the current time in seconds. *)
let now () = Js.to_float (new%js Js.date_now)##getTime /. 1000.

(** [node ?id tag children] is a new [tag] element holding [children]. *)
let node ?id tag (children : el list) : el =
  let e = Dom_html.document##createElement (Js.string tag) in
  Option.iter (fun i -> e##.id := Js.string i) id;
  List.iter (Dom.appendChild e) children;
  e

(** [set_text e s] replaces everything inside [e] with the text [s]. *)
let set_text (e : el) s = e##.textContent := Js.some (Js.string s)

(** [text ?id tag s] is a new [tag] element containing the text [s]. *)
let text ?id tag s =
  let e = node ?id tag [] in
  set_text e s;
  e

(** [button ?id label f] is a button showing [label] that runs [f ()] when it is
    clicked. *)
let button ?id label f =
  let b = text ?id "button" label in
  b##.onclick :=
    Dom_html.handler (fun _ ->
        f ();
        Js._false);
  b

(** [set_enabled b on] lets the button [b] be clicked when [on] is [true], and
    greys it out when it is [false]. *)
let set_enabled (b : el) on =
  if on then b##removeAttribute (Js.string "disabled")
  else b##setAttribute (Js.string "disabled") (Js.string "")

(** [input id value] is a text box with the given id and starting [value]. *)
let input id value =
  let i = Dom_html.createInput ~_type:(Js.string "text") Dom_html.document in
  i##.id := Js.string id;
  i##.value := Js.string value;
  i

(** [show children] replaces the whole page with [children]. *)
let show children =
  let app = Dom_html.getElementById_exn "app" in
  app##.innerHTML := Js.string "";
  List.iter (Dom.appendChild app) children

(** [table ?id header rows] is a table with a heading cell for each string in
    [header], then one row for each list of cells in [rows]. *)
let table ?id header rows =
  let row tag cells = node "tr" (List.map (fun c -> node tag [ c ]) cells) in
  node ?id "table"
    [
      node "thead" [ row "th" (List.map (text "span") header) ];
      node "tbody" (List.map (row "td") rows);
    ]

(** [price p] is the amount [p], in cents, as dollars, e.g. ["$12.34"]. *)
let price = Types.string_of_price

(** [clock_text secs] is [secs] seconds as ["m:ss"], rounded up, so ["0:00"]
    shows only once time is up. Zero, negative, or NaN input shows ["0:00"]. *)
let clock_text secs =
  let total = if not (secs > 0.) then 0 else int_of_float (Float.ceil secs) in
  Printf.sprintf "%d:%02d" (total / 60) (total mod 60)

(** [bid g c] is the current bid for [c] in [g]. *)
let bid g c = (Game.quote g c).bid

(* Scores. js_of_ocaml keeps files in memory only, so the scores file is copied
   to and from the browser's local storage around each save. *)

(** [storage ()] is the browser's local storage, or [None] if the browser
    doesn't have it or blocks it, as some private windows do. *)
let storage () =
  try Js.Optdef.to_option Dom_html.window##.localStorage
  with Js_error.Exn _ -> None

(** [storage_up_to_date] is whether browser storage holds every score in
    [Leaderboard.default_file]: true until a save to storage fails. *)
let storage_up_to_date = ref true

(** [restore_scores ()] copies the scores saved in browser storage into
    [Leaderboard.default_file], replacing it. It does nothing if storage can't
    be used, has no scores yet, or missed the last save, since replacing the
    file then would lose the runs saved only in memory. *)
let restore_scores () =
  match storage () with
  | Some s when !storage_up_to_date -> (
      try
        Js.Opt.iter
          (s##getItem scores_key)
          (fun saved ->
            Out_channel.with_open_text Leaderboard.default_file (fun oc ->
                Out_channel.output_string oc (Js.to_string saved)))
      with Js_error.Exn _ | Sys_error _ -> ())
  | _ -> ()

(** [keep_scores ()] copies [Leaderboard.default_file] into browser storage and
    records in [storage_up_to_date] whether that worked. *)
let keep_scores () =
  match storage () with
  | None -> ()
  | Some s -> (
      try
        let saved =
          In_channel.with_open_text Leaderboard.default_file
            In_channel.input_all
        in
        s##setItem scores_key (Js.string saved);
        storage_up_to_date := true
      with Js_error.Exn _ | Sys_error _ -> storage_up_to_date := false)

(* A run being played. *)

type row = {
  bid_cell : el;
  ask_cell : el;
  owned : el;
  buy : el;
  sell : el;
}
(** The changing cells of one commodity's row in the market table. *)

type run = {
  id : int;
  name : string;
  mutable game : Game.t;
  mutable messages : string list;
  status : el;
  headline : el;
  qty : Dom_html.inputElement Js.t;
  rows : (Types.commodity * row) list;
  next : el;
  pause : el;
  resume : el;
  log : el;
}
(** A run being played and the parts of the page that show it. [id] is unique to
    the run, so its timers can stop once it ends. [messages] is the message log,
    newest first. *)

(** The run being played, or [None] on the start and game-over screens. *)
let active : run option ref = ref None

(** How many runs have started on this page. *)
let run_count = ref 0

(** The name the player last typed, kept for the next run. *)
let player_name = ref ""

(** [is_active r] is whether [r] is still the run being played. *)
let is_active r =
  match !active with
  | Some a -> a.id = r.id
  | None -> false

(** [trade_command c verb qty] is [Command.parse] of the command to [verb]
    (["buy"] or ["sell"]) [qty] units of [c], the same check as the terminal. *)
let trade_command c verb qty =
  Command.parse (String.concat " " [ verb; Commodity.to_string c; qty ])

(** [can_trade g c verb qty] is whether that trade would go through right now:
    [g] is not paused, [qty] is valid, and the player has the cash or units. *)
let can_trade (g : Game.t) c verb qty =
  g.phase = Game.Playing
  &&
  let ({ bid; ask } : Types.quote) = Game.quote g c in
  match trade_command c verb qty with
  | Ok (Buy (_, qty)) -> Result.is_ok (Portfolio.buy g.portfolio c ~qty ~ask)
  | Ok (Sell (_, qty)) -> Result.is_ok (Portfolio.sell g.portfolio c ~qty ~bid)
  | Ok _ | Error _ -> false

(** [status_line g] is the time left, day, headlines reached, cash, and net
    worth of [g], on one line. *)
let status_line (g : Game.t) =
  Printf.sprintf
    "Time left %s%s | Day %d | Headlines %d | Cash %s | Net worth %s"
    (clock_text (Clock.remaining g.clock ~now:(now ())))
    (if g.phase = Game.Paused then " (paused)" else "")
    g.day g.headlines_reached
    (price (Portfolio.cash g.portfolio))
    (price (Portfolio.net_worth g.portfolio (bid g)))

(** [refresh r] redraws everything that shows [r]'s game, and greys out each
    button that can't be used right now. *)
let refresh r =
  let g = r.game in
  let playing = g.phase = Game.Playing in
  set_text r.status (status_line g);
  set_text r.headline
    (match g.headline with
    | Some h -> h.text
    | None -> "No headline yet. Press \"Next headline\" for the first one.");
  let qty = Js.to_string r.qty##.value in
  List.iter
    (fun (c, row) ->
      let ({ bid; ask } : Types.quote) = Game.quote g c in
      set_text row.bid_cell (price bid);
      set_text row.ask_cell (price ask);
      set_text row.owned (string_of_int (Portfolio.holding g.portfolio c));
      set_enabled row.buy (can_trade g c "buy" qty);
      set_enabled row.sell (can_trade g c "sell" qty))
    r.rows;
  set_enabled r.next playing;
  set_enabled r.pause playing;
  set_enabled r.resume (not playing)

(** [say r lines] adds [lines] to the top of [r]'s message log. *)
let say r lines =
  if lines <> [] then begin
    r.messages <- List.filteri (fun i _ -> i < log_size) (lines @ r.messages);
    r.log##.innerHTML := Js.string "";
    List.iter (fun m -> Dom.appendChild r.log (text "li" m)) r.messages
  end

(** [tips r terms] marks each of [terms] as explained, and is the explanation of
    each one that comes up for the first time this run. *)
let tips r terms =
  List.filter_map
    (fun term ->
      let g, tip = Game.introduce term r.game in
      r.game <- g;
      tip)
    terms

(** [apply r cmd] runs [cmd] (a buy, sell, or next) and shows its messages and
    any new term tips, the same terms as the terminal version. *)
let apply r (cmd : Command.t) =
  let g, messages = Game.apply cmd r.game in
  r.game <- g;
  let terms =
    match cmd with
    | Buy _ -> Glossary.[ Ask; Portfolio ]
    | Sell _ -> Glossary.[ Bid ]
    | _ -> Glossary.[ Bid; Ask; Spread; Portfolio ]
  in
  say r (messages @ tips r terms);
  refresh r

(** [trade r c verb] buys or sells, for [verb] ["buy"] or ["sell"], the quantity
    typed, or shows why it can't. *)
let trade r c verb =
  match trade_command c verb (Js.to_string r.qty##.value) with
  | Ok cmd -> apply r cmd
  | Error msg -> say r [ msg ]

(** [timed r f] runs [Game.pause] or [Game.resume] at the current time. When the
    game has just been paused, the message points to the Resume button instead
    of the terminal's "resume" command. *)
let timed r f =
  let was_playing = r.game.phase = Game.Playing in
  let g, messages = f ~now:(now ()) r.game in
  r.game <- g;
  say r
    (if was_playing && g.phase = Game.Paused then
       [ "Paused. Press Resume to continue." ]
     else messages);
  refresh r

(** [rank e entries] is [e]'s place among [entries]: tied runs share a place. *)
let rank e entries =
  1
  + List.length
      (List.filter (fun x -> Leaderboard.compare_entries x e < 0) entries)

(** [leaderboard d entries] is a table of the best runs of length [d]. *)
let leaderboard d entries =
  let best =
    List.filteri (fun i _ -> i < leaderboard_size) (Leaderboard.top d entries)
  in
  table ~id:"leaderboard"
    [ "Rank"; "Name"; "Headlines"; "Final cash" ]
    (List.map
       (fun (e : Leaderboard.entry) ->
         List.map (text "span")
           [
             string_of_int (rank e best);
             e.name;
             string_of_int e.headlines;
             price e.final_cash;
           ])
       best)

(** [rules ()] is the short list of rules shown on the start screen. *)
let rules () =
  node "ul"
    (List.map (text "li")
       [
         "Each headline moves prices. Bots quote a bid and an ask for every \
          commodity, and the quotes change every second.";
         "You buy at the ask and sell at the bid.";
         Printf.sprintf "Each new day costs a %s living fee."
           (price Game.daily_fee);
         "If your net worth falls to $0 or below, you go bankrupt.";
         "When the run ends, your holdings are sold at the next day's bids. \
          Score: headlines reached, then final cash.";
       ])

(** [show_start ()] shows the start screen: a name box and the game lengths. *)
let rec show_start () =
  let name_box = input "player-name" !player_name in
  name_box##.maxLength := Leaderboard.max_name_length;
  let length d id =
    button ~id (Types.string_of_duration d) (fun () ->
        player_name := Js.to_string name_box##.value;
        start d)
  in
  show
    [
      text "h1" "Commodity Trader";
      text "p"
        "Trade wheat, oil, gold, lumber, and cattle as the news breaks. Reach \
         as many headlines as you can before the clock runs out.";
      node "p"
        [ text "label" "Name: "; (name_box :> el); text "span" " (optional)" ];
      node "p"
        [
          text "span" "Game length: ";
          length Types.Two_min "start-2";
          length Types.Five_min "start-5";
          length Types.Ten_min "start-10";
        ];
      text "h2" "Rules";
      rules ();
    ]

(** [start d] starts a new run of length [d] and shows the game screen. *)
and start d =
  incr run_count;
  let t = now () in
  let qty = input "qty" "1" in
  qty##.size := 6;
  qty##.oninput :=
    Dom_html.handler (fun _ ->
        when_playing refresh ();
        Js._true);
  let make_row c =
    let name = Commodity.to_string c in
    let trade_button verb label =
      button
        ~id:(verb ^ "-" ^ name)
        label
        (when_playing (fun r -> trade r c verb))
    in
    ( c,
      {
        bid_cell = text "span" "";
        ask_cell = text "span" "";
        owned = text "span" "";
        buy = trade_button "buy" "Buy";
        sell = trade_button "sell" "Sell";
      } )
  in
  let rows = List.map make_row Commodity.all in
  let r =
    {
      id = !run_count;
      name = Leaderboard.clean_name !player_name;
      game = Game.create ~seed:(int_of_float t) ~duration:d ~now:t;
      messages = [];
      status = text ~id:"status" "p" "";
      headline = text ~id:"headline" "p" "";
      qty;
      rows;
      next =
        button ~id:"next" "Next headline"
          (when_playing (fun r -> apply r Command.Next));
      pause =
        button ~id:"pause" "Pause" (when_playing (fun r -> timed r Game.pause));
      resume =
        button ~id:"resume" "Resume"
          (when_playing (fun r -> timed r Game.resume));
      log = node ~id:"log" "ul" [];
    }
  in
  show
    [
      text "h1" "Commodity Trader";
      r.status;
      r.headline;
      table ~id:"market"
        [ "Commodity"; "Bid"; "Ask"; "You own"; "" ]
        (List.map
           (fun (c, row) ->
             [
               text "span" (Commodity.to_string c);
               row.bid_cell;
               row.ask_cell;
               row.owned;
               node "span" [ row.buy; row.sell ];
             ])
           rows);
      node "p" [ text "label" "Quantity: "; (qty :> el) ];
      node "p"
        [
          r.next;
          r.pause;
          r.resume;
          button ~id:"end" "End run"
            (when_playing (fun r -> finish r Settlement.Player_quit));
        ];
      text "h2" "Messages";
      r.log;
    ];
  active := Some r;
  refresh r;
  say r (tips r Glossary.[ Bid; Ask; Spread; Portfolio; Net_worth ]);
  Lwt.async (fun () -> ticker r);
  Lwt.async (fun () -> watcher r)

(** [finish r reason] ends [r], saves its score (final cash from [Game.settle]),
    and shows the result and the leaderboard. Storage is read again first, so
    runs finished in another tab are kept. *)
and finish r reason =
  active := None;
  let g = r.game in
  let final_cash = Game.settle g in
  restore_scores ();
  let entries =
    Leaderboard.add_and_save Leaderboard.default_file
      {
        Leaderboard.name = r.name;
        duration = g.duration;
        headlines = g.headlines_reached;
        final_cash;
      }
  in
  keep_scores ();
  let end_tips =
    if reason = Settlement.Bankrupt then tips r [ Glossary.Net_worth ] else []
  in
  show
    ([
       text "h1" "Game over";
       text ~id:"end-reason" "p" (Settlement.reason_to_string reason);
       text "p" (Printf.sprintf "Headlines reached: %d" g.headlines_reached);
       text "p"
         (Printf.sprintf "Final cash: %s (you started with %s)"
            (price final_cash) (price Game.starting_cash));
     ]
    @ (if Portfolio.holdings g.portfolio = [] then []
       else [ text "p" "Your holdings were sold at the next day's bids." ])
    @ List.map (text "p") end_tips
    @ [
        text "h2"
          (Printf.sprintf "Leaderboard (%s games)"
             (Types.string_of_duration g.duration));
        leaderboard g.duration entries;
        node "p" [ button ~id:"play-again" "Play again" show_start ];
      ])

(** [ticker r] moves every bot's quote once per [tick_interval], skipping ticks
    while paused, until [r] ends. *)
and ticker r =
  let* () = Js_of_ocaml_lwt.Lwt_js.sleep tick_interval in
  if is_active r then begin
    if r.game.phase = Game.Playing then begin
      r.game <- Game.tick_bots r.game;
      refresh r
    end;
    ticker r
  end
  else Lwt.return_unit

(** [watcher r] ends [r] once time runs out or the player goes bankrupt,
    redrawing the clock each check, until [r] ends. *)
and watcher r =
  let* () = Js_of_ocaml_lwt.Lwt_js.sleep deadline_poll in
  if is_active r && not (ended r) then begin
    set_text r.status (status_line r.game);
    watcher r
  end
  else Lwt.return_unit

(** [ended r] is [true], after ending [r], if its time is up or the player is
    bankrupt. Time running out is checked first, as in the terminal version. *)
and ended r =
  let g = r.game in
  if Clock.expired g.clock ~now:(now ()) then begin
    finish r Settlement.Time_up;
    true
  end
  else if Settlement.bankrupt g.portfolio ~sale_price:(bid g) then begin
    finish r Settlement.Bankrupt;
    true
  end
  else false

(** [when_playing f ()] is [f r] for the active run [r], unless its time is up
    or the player is bankrupt, in which case [r] ends instead. Every button
    checks first, since the watcher only looks every [deadline_poll] seconds. *)
and when_playing f () =
  match !active with
  | Some r -> if not (ended r) then f r
  | None -> ()

let () = show_start ()
