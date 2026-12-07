(* The browser version of the game. Owner: Danny (Task 12). See web/README.md.

   The page plays the same game as the terminal version by calling the same
   rules in lib/ (Game, Command, Settlement, Glossary, and Leaderboard). This
   file only builds the page, reacts to clicks, and runs the timers: the page
   uses js_of_ocaml, and the timers use js_of_ocaml-lwt in place of lwt.unix,
   which can't run in a browser. *)

open Js_of_ocaml
open Commodity_trader
open Lwt.Syntax

(** Seconds between bot quote updates, the same as the terminal version. *)
let tick_interval = 1.0

(** Seconds between checks for the end of the run. Each check also redraws the
    clock. *)
let deadline_poll = 0.25

(** How many recent messages the message log shows. *)
let log_size = 10

(** How many runs the leaderboard shows, the same as the terminal version. *)
let leaderboard_size = 10

(** The browser storage key that keeps a copy of the saved scores. *)
let scores_key = Js.string "commodity-trader-scores"

(** The terms on the game screen. Each is explained the first time it appears,
    as in the terminal version. The page always shows net worth, so unlike the
    terminal it explains net worth at the start too. *)
let screen_terms = Glossary.[ Bid; Ask; Spread; Portfolio; Net_worth ]

(** [now ()] is the current time in seconds. *)
let now () = Js.to_float (new%js Js.date_now)##getTime /. 1000.

(** [element ?id ?cls tag] is a new, empty [tag] element with the given id and
    CSS class. *)
let element ?id ?cls tag =
  let el = Dom_html.document##createElement (Js.string tag) in
  Option.iter (fun i -> el##.id := Js.string i) id;
  Option.iter (fun c -> el##.className := Js.string c) cls;
  el

(** [set_text el s] replaces everything inside [el] with the text [s]. *)
let set_text (el : Dom_html.element Js.t) s =
  el##.textContent := Js.some (Js.string s)

(** [set_class el cls] sets the CSS class of [el] to [cls]. *)
let set_class (el : Dom_html.element Js.t) cls = el##.className := Js.string cls

(** [text ?id ?cls tag s] is a new [tag] element containing the text [s]. *)
let text ?id ?cls tag s =
  let el = element ?id ?cls tag in
  set_text el s;
  el

(** [append parent children] adds [children] to the end of [parent], in order.
*)
let append (parent : Dom_html.element Js.t) children =
  List.iter (fun child -> Dom.appendChild parent child) children

(** [clear el] removes everything inside [el]. *)
let clear (el : Dom_html.element Js.t) = el##.innerHTML := Js.string ""

(** [card ?id ?cls children] is a boxed section of the page holding [children].
    [cls] adds more CSS classes after ["card"]. *)
let card ?id ?cls children =
  let cls =
    match cls with
    | Some c -> "card " ^ c
    | None -> "card"
  in
  let el = element ?id ~cls "section" in
  append el children;
  el

(** [stat label value] is a small tile showing [label] above [value]. *)
let stat label (value : Dom_html.element Js.t) =
  let el = element ~cls:"stat" "div" in
  append el [ text ~cls:"stat-label" "span" label; value ];
  el

(** [title_bar extra] is the page header: the game's name, then [extra]. *)
let title_bar extra =
  let bar = element ~cls:"title-bar" "header" in
  append bar (text "h1" "Commodity Trader" :: extra);
  bar

(** [button ?id ?cls label on_click] is a button showing [label] that runs
    [on_click ()] when it is clicked. *)
let button ?id ?cls label on_click =
  let b = text ?id ?cls "button" label in
  b##.onclick :=
    Dom_html.handler (fun _ ->
        on_click ();
        Js._false);
  b

(** [set_enabled b enabled] lets the button [b] be clicked when [enabled] is
    [true], and greys it out when it is [false]. *)
let set_enabled (b : Dom_html.element Js.t) enabled =
  if enabled then b##removeAttribute (Js.string "disabled")
  else b##setAttribute (Js.string "disabled") (Js.string "")

(** [set_shown b shown] shows the button [b] when [shown] is [true], and hides
    it when it is [false]. A hidden button keeps its space, so the table doesn't
    shift, and it can't be clicked or reached with Tab. *)
let set_shown (b : Dom_html.element Js.t) shown =
  b##.style##.visibility := Js.string (if shown then "visible" else "hidden")

(** [table ?id header rows] is a table with one heading cell for each string in
    [header], then one row for each list in [rows], with one element per cell.
*)
let table ?id header rows =
  let t = element ?id "table" in
  let heading = element "tr" in
  append heading (List.map (text "th") header);
  let row cells =
    let tr = element "tr" in
    List.iter
      (fun cell ->
        let td = element "td" in
        append td [ cell ];
        append tr [ td ])
      cells;
    tr
  in
  append t (heading :: List.map row rows);
  t

(** [clock_text secs] is [secs] seconds as ["m:ss"], rounded up, so ["0:00"]
    shows only once time is up. Zero, negative, or NaN input shows ["0:00"]. *)
let clock_text secs =
  let total = if not (secs > 0.) then 0 else int_of_float (Float.ceil secs) in
  Printf.sprintf "%d:%02d" (total / 60) (total mod 60)

(** [price p] is the amount [p], in cents, as dollars, e.g. ["$12.34"]. *)
let price p = Types.string_of_price p

(** [bids g] is the current bid for every commodity in [g]. *)
let bids g = List.map (fun (c, (q : Types.quote)) -> (c, q.bid)) (Game.quotes g)

(** [bankrupt g] is whether [g]'s net worth at the current bids is $0 or less,
    which ends the run. *)
let bankrupt (g : Game.t) =
  Settlement.bankrupt g.portfolio ~sale_price:(fun c -> (Game.quote g c).bid)

(** [panel ?id title children] is a collapsible section headed [title] that
    shows [children] when opened. *)
let panel ?id title children =
  let details = element ?id ~cls:"panel" "details" in
  append details (text "summary" title :: children);
  details

(** [glossary_panel ()] is a collapsible list of every trading term and its
    definition. *)
let glossary_panel () =
  let term t =
    let p = element "p" in
    append p
      [
        text "strong" (Glossary.name t ^ ": ");
        text "span" (Glossary.definition t);
      ];
    p
  in
  panel "Trading terms" (List.map term Glossary.all_terms)

(** [storage ()] is the browser's local storage, or [None] if the browser
    doesn't have it or blocks it, as some private windows do. *)
let storage () =
  try Js.Optdef.to_option Dom_html.window##.localStorage
  with Js_error.Exn _ -> None

(** [storage_up_to_date] is whether browser storage holds every score in
    [Leaderboard.default_file]: true until a save to storage fails. *)
let storage_up_to_date = ref true

(** [restore_scores ()] copies the scores saved in browser storage into
    [Leaderboard.default_file], replacing it. A page's files are kept only in
    memory, so the leaderboard would otherwise forget every run on reload. It
    does nothing if browser storage can't be used, has no scores yet, or missed
    the last save, since replacing the file then would lose the runs that were
    saved only in memory. *)
let restore_scores () =
  match storage () with
  | None -> ()
  | Some _ when not !storage_up_to_date -> ()
  | Some s -> (
      try
        Js.Opt.iter
          (s##getItem scores_key)
          (fun saved ->
            Out_channel.with_open_text Leaderboard.default_file (fun oc ->
                Out_channel.output_string oc (Js.to_string saved)))
      with Js_error.Exn _ | Sys_error _ -> ())

(** [keep_scores ()] copies [Leaderboard.default_file] into browser storage, so
    the scores are still there after the page is closed, and records in
    [storage_up_to_date] whether that worked. It does nothing else if browser
    storage can't be used or is full. *)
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

type row = {
  bid : Dom_html.element Js.t;
  ask : Dom_html.element Js.t;
  owned : Dom_html.element Js.t;
  qty : Dom_html.inputElement Js.t;
  buy : Dom_html.element Js.t;
  sell : Dom_html.element Js.t;
}
(** The page elements for one commodity's row in the market table. *)

type view = {
  headline : Dom_html.element Js.t;
  day : Dom_html.element Js.t;
  reached : Dom_html.element Js.t;
  time_left : Dom_html.element Js.t;
  paused : Dom_html.element Js.t;
  cash : Dom_html.element Js.t;
  net_worth : Dom_html.element Js.t;
  rows : (Types.commodity * row) list;
  next : Dom_html.element Js.t;
  pause : Dom_html.element Js.t;
  resume : Dom_html.element Js.t;
  log : Dom_html.element Js.t;
}
(** The page elements that change while a run is being played. *)

type run = {
  id : int;
  name : string;
  view : view;
  mutable game : Game.t;
  mutable messages : string list;
  mutable last_bids : (Types.commodity * Types.price) list;
}
(** A run being played. [id] is unique to the run, so its timers can stop once
    it ends. [messages] is the message log, newest first. [last_bids] is each
    commodity's bid before the latest price change, used to show which way
    prices moved. *)

(** The run being played, or [None] on the start and game-over screens. *)
let active : run option ref = ref None

(** How many runs have started on this page. *)
let run_count = ref 0

(** [is_active r] is whether [r] is still the run being played. *)
let is_active r =
  match !active with
  | Some a -> a.id = r.id
  | None -> false

(** [app ()] is the element that holds the whole page. *)
let app () = Dom_html.getElementById_exn "app"

(** [movement before after] is the CSS class for a price that went from [before]
    to [after]: ["up"], ["down"], or [""] if it didn't change. *)
let movement before after =
  match before with
  | Some b when after > b -> "up"
  | Some b when after < b -> "down"
  | _ -> ""

(** [trade_command c verb qty] is the command to buy or sell, for [verb] ["buy"]
    or ["sell"], the quantity [qty] typed in [c]'s row, checked with
    [Command.parse] exactly as in the terminal version. It is [Error msg] for an
    empty quantity, one with spaces in it, or anything [Command.parse] rejects.
*)
let trade_command c verb qty =
  let qty = String.trim qty in
  if qty = "" then Error "Type a quantity first."
  else if String.exists (fun ch -> ch = ' ' || ch = '\t') qty then
    (* [Command.parse] would read the extra word as a usage error, which only
       makes sense in the terminal. *)
    Error ("Quantity must be a positive whole number: " ^ qty)
  else Command.parse (String.concat " " [ verb; Commodity.to_string c; qty ])

(** [can_trade g c verb qty] is whether pressing [c]'s [verb] button with [qty]
    typed would make the trade right now: [g] is not paused, [qty] is a valid
    quantity, and [Portfolio.buy] or [Portfolio.sell] accepts it at the current
    ask or bid, so the player has the cash or the units. *)
let can_trade (g : Game.t) c verb qty =
  g.phase = Game.Playing
  &&
  let ({ bid; ask } : Types.quote) = Game.quote g c in
  match trade_command c verb qty with
  | Ok (Buy (_, qty)) -> Result.is_ok (Portfolio.buy g.portfolio c ~qty ~ask)
  | Ok (Sell (_, qty)) -> Result.is_ok (Portfolio.sell g.portfolio c ~qty ~bid)
  | Ok _ | Error _ -> false

(** [refresh r] redraws everything on the page that shows [r]'s game: the
    headline, day, score, clock, cash, net worth, quotes, and holdings. It hides
    each Buy and Sell button whose trade can't be made right now (see
    [can_trade]), and greys out moving on while paused and pausing or resuming
    twice. *)
let refresh r =
  let g = r.game and v = r.view in
  let playing = g.phase = Game.Playing in
  set_text v.headline
    (match g.headline with
    | Some h -> h.text
    | None -> "No headline yet. Press \"Next headline\" for the first one.");
  set_text v.day (string_of_int g.day);
  set_text v.reached (string_of_int g.headlines_reached);
  set_text v.time_left (clock_text (Clock.remaining g.clock ~now:(now ())));
  set_class v.paused (if playing then "badge hidden" else "badge");
  set_text v.cash (price (Portfolio.cash g.portfolio));
  set_text v.net_worth
    (price (Portfolio.net_worth g.portfolio (fun c -> (Game.quote g c).bid)));
  List.iter
    (fun (c, row) ->
      let ({ bid; ask } : Types.quote) = Game.quote g c in
      let moved = movement (List.assoc_opt c r.last_bids) bid in
      set_text row.bid (price bid);
      set_text row.ask (price ask);
      set_class row.bid ("num " ^ moved);
      set_class row.ask ("num " ^ moved);
      set_text row.owned (string_of_int (Portfolio.holding g.portfolio c));
      let qty = Js.to_string row.qty##.value in
      set_shown row.buy (can_trade g c "buy" qty);
      set_shown row.sell (can_trade g c "sell" qty))
    v.rows;
  set_enabled v.next playing;
  set_enabled v.pause playing;
  set_enabled v.resume (not playing)

(** [refresh_clock r] redraws only the time left in [r]. The end-of-run check
    calls this 4 times a second, and redrawing only the clock leaves the rest of
    the page alone, so the player can still select its text. *)
let refresh_clock r =
  set_text r.view.time_left
    (clock_text (Clock.remaining r.game.clock ~now:(now ())))

(** [say r lines] adds [lines] to the top of [r]'s message log, in order,
    keeping the newest [log_size] messages. *)
let say r lines =
  if lines <> [] then begin
    r.messages <- List.filteri (fun i _ -> i < log_size) (lines @ r.messages);
    clear r.view.log;
    append r.view.log (List.map (text "li") r.messages)
  end

(** [tips r terms] marks each of [terms] as explained in [r]'s game, and is the
    explanation of each term that comes up for the first time this run. *)
let tips r terms =
  List.filter_map
    (fun term ->
      let g, tip = Game.introduce term r.game in
      r.game <- g;
      tip)
    terms

(** [play_tips r terms] is [tips r terms] during play: when there are new tips,
    it also reminds the player that they can pause to read them. *)
let play_tips r terms =
  match tips r terms with
  | [] -> []
  | lines -> lines @ [ "(Press \"Pause\" to stop the clock while you read.)" ]

(** [apply r cmd] runs [cmd], a [Buy], [Sell], or [Next], on [r]'s game, then
    shows its messages and the tip for any term that comes up for the first
    time, the same terms as the terminal version. *)
let apply r (cmd : Command.t) =
  if cmd = Next then r.last_bids <- bids r.game;
  let g, messages = Game.apply cmd r.game in
  r.game <- g;
  let terms =
    match cmd with
    | Buy _ -> Glossary.[ Ask; Portfolio ]
    | Sell _ -> Glossary.[ Bid ]
    | _ -> screen_terms
  in
  say r (messages @ play_tips r terms);
  refresh r

(** [trade r c verb] buys or sells, for [verb] ["buy"] or ["sell"], the quantity
    typed in [c]'s row (see [trade_command]), or shows why it can't. *)
let trade r c verb =
  let row = List.assoc c r.view.rows in
  match trade_command c verb (Js.to_string row.qty##.value) with
  | Ok cmd -> apply r cmd
  | Error msg -> say r [ msg ]

(** [timed r f] runs [f], [Game.pause] or [Game.resume], on [r]'s game at the
    current time, and shows what happened. [Game.pause]'s message tells the
    player to type "resume", so when the game has just been paused, the page
    points to the Resume button instead. *)
let timed r f =
  let was_playing = r.game.phase = Game.Playing in
  let g, messages = f ~now:(now ()) r.game in
  r.game <- g;
  say r
    (if was_playing && g.phase = Game.Paused then
       [ "Paused. Press \"Resume\" to continue." ]
     else messages);
  refresh r

(** [rank e entries] is [e]'s place among [entries]: one more than the number of
    runs in [entries] that rank strictly better than [e], so tied runs share a
    place. *)
let rank e entries =
  1
  + List.length
      (List.filter (fun x -> Leaderboard.compare_entries x e < 0) entries)

(** [leaderboard d entries] is a table of the best [leaderboard_size] runs of
    length [d] in [entries], ranked by headlines reached and then final cash. *)
let leaderboard d entries =
  let best =
    List.filteri (fun i _ -> i < leaderboard_size) (Leaderboard.top d entries)
  in
  let row (e : Leaderboard.entry) =
    [
      text "span" (string_of_int (rank e best));
      text "span" e.name;
      text "span" (string_of_int e.headlines);
      text ~cls:"num" "span" (price e.final_cash);
    ]
  in
  table ~id:"leaderboard"
    [ "Rank"; "Name"; "Headlines"; "Final cash" ]
    (List.map row best)

(** [rules ()] is the short list of rules shown on the start screen. *)
let rules () =
  let ul = element "ul" in
  append ul
    (List.map (text "li")
       [
         "Each headline moves prices. Bots quote a bid and an ask for every \
          commodity, and the quotes change every second.";
         "You buy at the ask and sell at the bid.";
         Printf.sprintf
           "Each new day costs a %s living fee, taken when you press \"Next \
            headline\"."
           (price Game.daily_fee);
         "If your net worth (cash plus holdings at the bid) falls to $0 or \
          below, you go bankrupt and the run ends.";
         "When the run ends, your holdings are sold at the next day's bids. \
          Score: headlines reached, then final cash.";
       ]);
  ul

(** The name the player last typed on the start screen, kept between runs so
    they don't have to type it again. *)
let player_name = ref ""

(** [show_start ()] shows the start screen, where the player types their name
    and picks a game length. *)
let rec show_start () =
  let root = app () in
  clear root;
  let name_box =
    Dom_html.createInput ~_type:(Js.string "text") Dom_html.document
  in
  name_box##.id := Js.string "player-name";
  name_box##.value := Js.string !player_name;
  name_box##.maxLength := Leaderboard.max_name_length;
  name_box##setAttribute (Js.string "placeholder")
    (Js.string Leaderboard.anonymous);
  name_box##setAttribute (Js.string "aria-label") (Js.string "Your name");
  name_box##.className := Js.string "name-box";
  let lengths = element ~cls:"lengths" "div" in
  append lengths
    (List.map
       (fun (d, id) ->
         button ~id ~cls:"primary big" (Types.string_of_duration d) (fun () ->
             player_name := Js.to_string name_box##.value;
             start d))
       [
         (Types.Two_min, "start-2");
         (Types.Five_min, "start-5");
         (Types.Ten_min, "start-10");
       ]);
  let name_label = text "label" "Your name" in
  name_label##setAttribute (Js.string "for") (Js.string "player-name");
  append root
    [
      title_bar [];
      card ~cls:"hero"
        [
          text ~cls:"lead" "p"
            "Trade wheat, oil, gold, lumber, and cattle as the news breaks. \
             Reach as many headlines as you can before the clock runs out.";
          name_label;
          (name_box :> Dom_html.element Js.t);
          text ~cls:"note" "p"
            "It's shown on the leaderboard next to your scores.";
          text "h2" "Choose a game length";
          lengths;
        ];
      card [ text "h2" "How to play"; rules () ];
      glossary_panel ();
    ]

(** [start d] starts a new run of length [d] and shows the game screen. *)
and start d =
  incr run_count;
  let t = now () in
  let game = Game.create ~seed:(int_of_float t) ~duration:d ~now:t in
  let r =
    {
      id = !run_count;
      name = Leaderboard.clean_name !player_name;
      view = build_view ();
      game;
      messages = [];
      last_bids = [];
    }
  in
  active := Some r;
  refresh r;
  say r (play_tips r screen_terms);
  Lwt.async (fun () -> ticker r);
  Lwt.async (fun () -> watcher r)

(** [build_view ()] builds the game screen and is its changing elements. The
    buttons act on the active run. Only the active run's screen is ever on the
    page, so a click always belongs to it. *)
and build_view () =
  let root = app () in
  clear root;
  let span ?cls id = text ~id ?cls "span" "" in
  let day = span "day" and reached = span "reached" in
  let time_left = span ~cls:"clock" "time-left" in
  let paused = text ~id:"paused" ~cls:"badge hidden" "span" "PAUSED" in
  let headline = text ~id:"headline" ~cls:"headline" "p" "" in
  let cash = span ~cls:"num" "cash"
  and net_worth = span ~cls:"num" "net-worth" in
  let stats = element ~cls:"stats" "div" in
  append stats
    [
      stat "Time left" time_left;
      stat "Day" day;
      stat "Headlines" reached;
      stat "Cash" cash;
      stat "Net worth" net_worth;
    ];
  let make_row c =
    let name = Commodity.to_string c in
    let qty =
      Dom_html.createInput ~_type:(Js.string "text") Dom_html.document
    in
    qty##.id := Js.string ("qty-" ^ name);
    qty##.value := Js.string "1";
    qty##.className := Js.string "qty";
    qty##setAttribute (Js.string "inputmode") (Js.string "numeric");
    qty##setAttribute (Js.string "aria-label")
      (Js.string ("Quantity of " ^ name));
    (* Typing a quantity changes which trades can be made, so the Buy and Sell
       buttons are shown or hidden again right away. *)
    qty##.oninput :=
      Dom_html.handler (fun _ ->
          when_playing refresh ();
          Js._true);
    (* Every row's buttons say just Buy and Sell, so the label names the
       commodity for screen readers. *)
    let trade_button verb label =
      let b =
        button
          ~id:(verb ^ "-" ^ name)
          ~cls:verb label
          (when_playing (fun r -> trade r c verb))
      in
      b##setAttribute (Js.string "aria-label") (Js.string (label ^ " " ^ name));
      b
    in
    ( c,
      {
        bid = span ~cls:"num" ("bid-" ^ name);
        ask = span ~cls:"num" ("ask-" ^ name);
        owned = span ~cls:"num" ("own-" ^ name);
        qty;
        buy = trade_button "buy" "Buy";
        sell = trade_button "sell" "Sell";
      } )
  in
  let rows = List.map make_row Commodity.all in
  let market =
    table ~id:"market"
      [ "Commodity"; "Bid"; "Ask"; "You own"; "Quantity"; "" ]
      (List.map
         (fun (c, row) ->
           let trade_buttons = element ~cls:"trade-buttons" "div" in
           append trade_buttons [ row.buy; row.sell ];
           [
             text ~cls:"commodity" "span" (Commodity.to_string c);
             row.bid;
             row.ask;
             row.owned;
             (row.qty :> Dom_html.element Js.t);
             trade_buttons;
           ])
         rows)
  in
  let next =
    button ~id:"next" ~cls:"primary" "Next headline"
      (when_playing (fun r -> apply r Command.Next))
  in
  let pause =
    button ~id:"pause" "Pause" (when_playing (fun r -> timed r Game.pause))
  in
  let resume =
    button ~id:"resume" "Resume" (when_playing (fun r -> timed r Game.resume))
  in
  let quit =
    button ~id:"end" "End run"
      (when_playing (fun r -> finish r Settlement.Player_quit))
  in
  let controls = element ~cls:"controls" "div" in
  append controls [ next; pause; resume; quit ];
  (* On a narrow screen the table scrolls sideways inside this box, instead of
     making the whole page wider than the screen. *)
  let market_box = element ~cls:"table-wrap" "div" in
  append market_box [ market ];
  let log = element ~id:"log" ~cls:"log" "ul" in
  append root
    [
      title_bar [ paused ];
      stats;
      card ~cls:"news" [ text ~cls:"eyebrow" "p" "Today's headline"; headline ];
      card
        [
          text "h2" "Market";
          text ~cls:"note" "p" "You buy at the ask and sell at the bid.";
          market_box;
          controls;
        ];
      card [ text "h2" "Messages"; log ];
      glossary_panel ();
      panel "How to play" [ rules () ];
    ];
  {
    headline;
    day;
    reached;
    time_left;
    paused;
    cash;
    net_worth;
    rows;
    next;
    pause;
    resume;
    log;
  }

(** [finish r reason] ends [r] for [reason], stops its timers, saves its score,
    and shows the game-over summary and the leaderboard. Final cash comes from
    [Game.settle], which sells every holding at the next day's bids. Scores are
    saved with [Leaderboard.add_and_save], like the terminal version, and kept
    in browser storage. Storage is read again first, so runs finished in another
    tab since this page loaded are kept. *)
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
  (* Going bankrupt is the moment net worth matters most. *)
  let end_tips =
    if reason = Settlement.Bankrupt then tips r [ Glossary.Net_worth ] else []
  in
  let sold_note =
    if Portfolio.holdings g.portfolio = [] then []
    else [ text "p" "Your holdings were sold at the next day's bids." ]
  in
  let root = app () in
  clear root;
  let stats = element ~cls:"stats" "div" in
  let change = final_cash - Game.starting_cash in
  append stats
    [
      stat "Headlines"
        (text ~id:"end-headlines" "span" (string_of_int g.headlines_reached));
      stat "Final cash"
        (text ~id:"final-cash" ~cls:"num" "span" (price final_cash));
      stat "Profit"
        (text
           ~cls:("num " ^ if change >= 0 then "up" else "down")
           "span"
           ((if change >= 0 then "+" else "-") ^ price (abs change)));
      stat "Game length" (text "span" (Types.string_of_duration g.duration));
    ];
  let leaderboard_box = element ~cls:"table-wrap" "div" in
  append leaderboard_box [ leaderboard g.duration entries ];
  append root
    [
      title_bar [];
      card ~cls:"news"
        ([
           text ~cls:"eyebrow" "p" "Game over";
           text ~id:"end-reason" ~cls:"headline" "p"
             (Settlement.reason_to_string reason);
           text ~cls:"note" "p"
             (Printf.sprintf "You started with %s." (price Game.starting_cash));
         ]
        @ sold_note
        @ List.map (text ~cls:"tip" "p") end_tips);
      stats;
      card
        [
          text "h2"
            (Printf.sprintf "Leaderboard for %s games"
               (Types.string_of_duration g.duration));
          text ~cls:"note" "p" "Most headlines first, then most final cash.";
          leaderboard_box;
          text ~cls:"note" "p"
            "Scores are saved in this browser, separately from the terminal \
             version's scores.txt.";
        ];
      button ~id:"play-again" ~cls:"primary big" "Play again" show_start;
    ]

(** [ticker r] moves every bot's quote once per [tick_interval] while [r] is
    playing, like the terminal version, skipping ticks while it is paused. It
    stops once [r] ends. *)
and ticker r =
  let* () = Js_of_ocaml_lwt.Lwt_js.sleep tick_interval in
  if not (is_active r) then Lwt.return_unit
  else begin
    if r.game.phase = Game.Playing then begin
      r.last_bids <- bids r.game;
      r.game <- Game.tick_bots r.game;
      refresh r
    end;
    ticker r
  end

(** [watcher r] ends [r] once its clock runs out or the player goes bankrupt,
    checking every [deadline_poll] seconds and redrawing the clock each time. It
    stops once [r] ends. *)
and watcher r =
  let* () = Js_of_ocaml_lwt.Lwt_js.sleep deadline_poll in
  if (not (is_active r)) || ended r then Lwt.return_unit
  else begin
    refresh_clock r;
    watcher r
  end

(** [ended r] is [true], after ending [r] and showing the summary, if [r]'s
    clock has run out or the player has gone bankrupt, and [false] otherwise.
    Time running out is checked first, as in the terminal version. *)
and ended r =
  if Clock.expired r.game.clock ~now:(now ()) then begin
    finish r Settlement.Time_up;
    true
  end
  else if bankrupt r.game then begin
    finish r Settlement.Bankrupt;
    true
  end
  else false

(** [when_playing f ()] is [f r] for the active run [r], unless [r] has already
    run out of time or gone bankrupt, in which case [r] ends instead. The
    end-of-run check only runs every [deadline_poll] seconds, or less often in a
    background tab, so every button checks first, like the terminal checks the
    clock before each command. *)
and when_playing f () =
  match !active with
  | Some r -> if not (ended r) then f r
  | None -> ()

let () = show_start ()
