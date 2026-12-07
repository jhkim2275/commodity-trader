(** Ending a run: why it ended, and selling every holding for cash.

    When a run ends, every holding is sold at the current bid, so the player
    finishes with only cash. *)

(** Why a run ended. *)
type reason =
  | Time_up  (** The clock reached 0. *)
  | Player_quit  (** The player typed [quit]. *)
  | Bankrupt  (** Net worth reached $0 (Task 9). *)

val reason_to_string : reason -> string
(** [reason_to_string r] is a sentence telling the player why the run ended,
    e.g. ["Time ran out."]. *)

val bankrupt :
  Portfolio.t -> sale_price:(Types.commodity -> Types.price) -> bool
(** [bankrupt p ~sale_price] is [true] when [p]'s net worth (cash, which the
    daily fee can push below 0, plus every holding valued at [sale_price]) is $0
    or less. The game ends early when this is [true]. *)

val liquidate :
  Portfolio.t -> sale_price:(Types.commodity -> Types.price) -> Types.price
(** [liquidate p ~sale_price] is the final cash after selling every holding in
    [p] at [sale_price c] per unit. The game passes the current bid as
    [sale_price]. *)
