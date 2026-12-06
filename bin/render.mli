(** Turning game state into text for the terminal.

    Every function returns a string; [Loop] does the printing. *)

open Commodity_trader

val welcome : string
(** Shown once when the program starts. *)

val help : string
(** The list of commands, for the [help] command. *)

val time_left : float -> string
(** [time_left secs] formats seconds as ["m:ss"]. *)

val market : Game.t -> string
(** A table with one row per commodity: name, bid, ask. *)

val portfolio : Game.t -> string
(** Cash and nonzero holdings. *)

val status : now:float -> Game.t -> string
(** Headline, day, headlines reached, time left, market, and portfolio, plus a
    [PAUSED] marker while the game is paused (Task 6). *)

val game_over : Settlement.reason -> Game.t -> string
(** The end-of-run summary: why it ended (including [Bankrupt]), headlines
    reached, game length, and final cash ([Game.settle]). *)

val history : History.t -> string
(** A table of the last 10 seconds of prices, newest first, one row per snapshot
    with its day and time (Task 7). *)

val glossary : unit -> string
(** Every trading term with its definition, for the [glossary] command (Task 8).
*)

val leaderboard : Types.duration -> Leaderboard.entry list -> string
(** The best saved runs (at most 10) for one game length, ranked by headlines
    reached and then final cash (Task 11). *)
