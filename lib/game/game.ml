open Types

type phase =
  | Playing
  | Paused

type t = {
  duration : duration;
  day : int;
  headlines_reached : int;
  headline : Headline.t option;
  deck : Headline.deck;
  market : Market.t;
  bots : (commodity * Bot.t) list;
  portfolio : Portfolio.t;
  clock : Clock.t;
  phase : phase;
  history : History.t;
  seen_terms : Glossary.seen;
  rng : Random.State.t;
}

let starting_cash = 1_000_000
let daily_fee = 20_000

(* TODO (Task 3, Shreya): start the deck with [Headline.shuffle rng], so each
   game has a different headline order. *)
let create ~seed ~duration ~now =
  let rng = Random.State.make [| seed |] in
  let market = Market.init () in
  let bots =
    List.map
      (fun c -> (c, Bot.create rng ~true_value:(Market.true_value market c)))
      Commodity.all
  in
  {
    duration;
    day = 0;
    headlines_reached = 0;
    headline = None;
    deck = Headline.new_deck ();
    market;
    bots;
    portfolio = Portfolio.create ~cash:starting_cash;
    clock = Clock.create duration ~now;
    phase = Playing;
    history = History.empty;
    seen_terms = Glossary.none_seen;
    rng;
  }

let quote g c = Bot.quote (List.assoc c g.bots)
let quotes g = List.map (fun c -> (c, quote g c)) Commodity.all

let tick_bots g =
  { g with bots = List.map (fun (c, b) -> (c, Bot.tick g.rng b)) g.bots }

(** [trade_message verb c qty price] is e.g. "Bought 5 wheat at $6.12 each." *)
let trade_message verb c qty price =
  Printf.sprintf "%s %d %s at %s each." verb qty (Commodity.to_string c)
    (string_of_price price)

(** [after_trade g c qty price verb result] is the game after a buy or sell: the
    new portfolio on success, or [g] unchanged with the reason on failure. *)
let after_trade g c qty price verb = function
  | Ok portfolio -> ({ g with portfolio }, [ trade_message verb c qty price ])
  | Error e -> (g, [ Portfolio.error_to_string e ])

(* TODO (Task 3, Shreya): when the deck is empty, refill it with
   [Headline.shuffle g.rng (Headline.new_deck ())] before drawing, so later
   passes through the headlines are shuffled too. *)

(** [draw_and_move g] draws the next headline, moves the hidden market, and
    re-centers every bot on its commodity's new true value. It does not change
    the day, the score, or cash; [next_day] and [settle] both build on it. *)
let draw_and_move g =
  let headline, deck = Headline.draw g.deck in
  let market = Market.apply_headline g.rng headline g.market in
  let bots =
    List.map
      (fun (c, b) ->
        (c, Bot.reset g.rng ~true_value:(Market.true_value market c) b))
      g.bots
  in
  (headline, { g with deck; market; bots })

(** [next_day g] starts a new day: the next headline and market move, plus the
    daily living fee taken from cash. *)
let next_day g =
  let headline, g = draw_and_move g in
  let day = g.day + 1 in
  ( {
      g with
      day;
      headlines_reached = g.headlines_reached + 1;
      headline = Some headline;
      portfolio = Portfolio.pay g.portfolio daily_fee;
    },
    [
      Printf.sprintf "Day %d: %s" day headline.text;
      Printf.sprintf "Paid the daily living fee of %s."
        (string_of_price daily_fee);
    ] )

let apply (cmd : Command.t) g =
  match (g.phase, cmd) with
  | Paused, (Buy _ | Sell _ | Next) ->
      (g, [ "The game is paused. Type \"resume\" first." ])
  | _, Buy (c, qty) ->
      let { ask; _ } = quote g c in
      after_trade g c qty ask "Bought" (Portfolio.buy g.portfolio c ~qty ~ask)
  | _, Sell (c, qty) ->
      let { bid; _ } = quote g c in
      after_trade g c qty bid "Sold" (Portfolio.sell g.portfolio c ~qty ~bid)
  | _, Next -> next_day g
  | _, (Status | Help | Quit | Pause | Resume | History | Glossary) -> (g, [])

let final_cash g =
  Settlement.liquidate g.portfolio ~sale_price:(fun c -> (quote g c).bid)

let pause ~now g =
  match g.phase with
  | Paused -> (g, [ "The game is already paused." ])
  | Playing ->
      ( { g with phase = Paused; clock = Clock.pause g.clock ~now },
        [ "Paused. Type \"resume\" to continue." ] )

let resume ~now g =
  match g.phase with
  | Playing -> (g, [ "The game is not paused." ])
  | Paused ->
      ( { g with phase = Playing; clock = Clock.resume g.clock ~now },
        [ "Resumed." ] )

let record_history ~now g =
  let elapsed =
    int_of_float
      (Clock.duration_seconds g.duration -. Clock.remaining g.clock ~now)
  in
  let snapshot = { History.day = g.day; elapsed; quotes = quotes g } in
  { g with history = History.record snapshot g.history }

let introduce term g =
  let explanation, seen_terms = Glossary.introduce term g.seen_terms in
  ({ g with seen_terms }, explanation)

let settle g =
  (* A copy of the rng, so settling does not change the live game. *)
  let _, g = draw_and_move { g with rng = Random.State.copy g.rng } in
  final_cash g
