(** The whole state of one run, and how commands change it.

    This module ties the others together: it is the only place that should know
    about all of them. It is pure; timers, input, and printing are in [bin/]. *)

(** Whether the run is going or paused (Task 6). *)
type phase =
  | Playing
  | Paused

type t = {
  duration : Types.duration;  (** The length the player picked. *)
  day : int;  (** 0 before the first headline, then 1, 2, ... *)
  headlines_reached : int;  (** Score: headlines the player has seen. *)
  headline : Headline.t option;  (** Today's headline ([None] on day 0). *)
  deck : Headline.deck;  (** Headlines not yet shown. *)
  market : Market.t;  (** Hidden true values for today. *)
  bots : (Types.commodity * Bot.t) list;  (** One bot per commodity. *)
  portfolio : Portfolio.t;  (** Player's cash and holdings. *)
  clock : Clock.t;  (** Countdown to the end of the run. *)
  phase : phase;  (** Playing or paused (Task 6). *)
  history : History.t;  (** The last 10 seconds of quotes (Task 7). *)
  seen_terms : Glossary.seen;  (** Terms already explained this run (Task 8). *)
  rng : Random.State.t;
      (** All randomness comes from here. A fixed seed gives the same results
          for the same sequence of calls. In a live game the bot ticker runs on
          a timer, so how many ticks happen between commands can vary. *)
}

val starting_cash : Types.price
(** Cash at the start of every run ($10,000). *)

val daily_fee : Types.price
(** The living fee ($200) taken from cash each time [Next] starts a new day,
    using [Portfolio.pay]. There is no fee at the start of the run or on the
    settlement day. The fee can push cash below 0, which is how a run can end in
    [Settlement.Bankrupt]. *)

val create : seed:int -> duration:Types.duration -> now:float -> t
(** [create ~seed ~duration ~now] is a fresh run: starting cash, no holdings,
    day 0, clock started at [now]. *)

val quote : t -> Types.commodity -> Types.quote
(** [quote g c] is the bid and ask the player can trade [c] at right now. *)

val quotes : t -> (Types.commodity * Types.quote) list
(** [quotes g] is the current quote for every commodity, in display order. *)

val tick_bots : t -> t
(** [tick_bots g] moves every bot's quote once. [bin/loop.ml] calls this every
    second. *)

val apply : Command.t -> t -> t * string list
(** [apply cmd g] runs a command that changes the game ([Buy], [Sell], [Next])
    and returns the new state plus messages to show the player. While [g] is
    paused, [Buy], [Sell], and [Next] are rejected with a message and [g] is
    unchanged. [Pause] and [Resume] need the time, so the terminal calls [pause]
    and [resume] for them instead. Display-only commands ([Status], [Help],
    [History], [Glossary], [Quit]) are handled by the terminal, and return [g]
    unchanged. *)

val pause : now:float -> t -> t * string list
(** [pause ~now g] pauses the clock and the market at [now] and returns a
    message for the player. Pausing a paused game only returns a message. *)

val resume : now:float -> t -> t * string list
(** [resume ~now g] restarts the clock with the time it had left when paused,
    and returns a message for the player. Resuming a running game only returns a
    message. *)

val record_history : now:float -> t -> t
(** [record_history ~now g] adds a snapshot of the current quotes, labeled with
    the day and the seconds of play so far, to [g.history]. [bin/loop.ml] calls
    this once per tick while playing. *)

val introduce : Glossary.term -> t -> t * string option
(** [introduce term g] is [g] with [term] marked as explained, plus its
    explanation the first time [term] comes up in this run, and [None] after
    that. *)

val settle : t -> Types.price
(** [settle g] is the final cash when the run ends: one more headline is drawn
    to make the next day's prices, and every holding is sold at those bids. That
    extra day does not count toward [headlines_reached]. [settle] does not
    change [g], including [g.rng] (draw from [Random.State.copy g.rng]), so
    calling it more than once gives the same answer: the game-over screen and
    the leaderboard both use it. *)

val final_cash : t -> Types.price
(** [final_cash g] is the player's cash after selling every holding at its
    current bid (uses [Settlement.liquidate]). Shown when the run ends. *)
