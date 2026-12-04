(** Trading terms the game teaches the first time they appear.

    Owner: Shreya (MS1 Task 8). *)

(** A term is explained the first time anything to do with it comes up in a run,
    as listed for each term. *)
type term =
  | Bid  (** First time a bid price is shown, or the player sells. *)
  | Ask  (** First time an ask price is shown, or the player buys. *)
  | Spread  (** First time a bid and an ask are shown side by side. *)
  | Portfolio  (** First time the player's holdings are shown, or they buy. *)
  | Net_worth
      (** First time net worth is shown or checked, such as the bankrupt check
          or the end of the run. *)

val all_terms : term list
(** Every term, in the order the glossary lists them. *)

val name : term -> string
(** [name t] is the display name, e.g. ["net worth"]. *)

val definition : term -> string
(** [definition t] is a one- or two-sentence explanation for beginners. *)

type seen
(** The set of terms already explained during this run. *)

val none_seen : seen
(** No terms explained yet. *)

val introduce : term -> seen -> string option * seen
(** [introduce t s] is [(Some explanation, s')] the first time [t] comes up in a
    run, where [s'] records [t] as seen, and [(None, s)] after that. *)
