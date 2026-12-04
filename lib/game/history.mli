(** The last 10 seconds of market prices.

    Owner: Connie (MS1 Task 7). [bin/loop.ml] records one snapshot per second of
    play, and none while paused. History is for display only; trades always use
    the current quote. *)

type snapshot = {
  day : int;  (** Which headline day the snapshot was taken on. *)
  elapsed : int;  (** Whole seconds of unpaused play when it was taken. *)
  quotes : (Types.commodity * Types.quote) list;  (** All five quotes. *)
}

type t

val capacity : int
(** At most this many snapshots are kept (10). *)

val empty : t
(** No snapshots yet. *)

val record : snapshot -> t -> t
(** [record s h] adds [s] as the newest snapshot, dropping the oldest once there
    are more than [capacity]. *)

val to_list : t -> snapshot list
(** [to_list h] is the snapshots, newest first. *)
