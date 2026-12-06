(** Saved scores from completed runs.

    Owner: Danny (MS1 Task 11). Runs are ranked by headlines reached (more is
    better), then by final cash (more is better), and only compared against runs
    of the same duration. *)

type entry = {
  duration : Types.duration;
  headlines : int;  (** Headlines reached (settlement day excluded). *)
  final_cash : Types.price;
}

val default_file : string
(** Where scores are saved: ["scores.txt"] in the working directory. *)

val compare_entries : entry -> entry -> int
(** Sorts best first: more headlines, then more cash. *)

val load : string -> entry list
(** [load file] reads saved entries. A missing file gives [[]], and malformed
    lines are skipped instead of raising. *)

val save : string -> entry list -> unit
(** [save file entries] overwrites [file] with [entries]. Raises [Sys_error] if
    [file] can't be written. *)

val add_and_save : string -> entry -> entry list
(** [add_and_save file e] loads [file], adds [e], saves the result back to
    [file], and returns every entry. If [file] can't be written, [e] is not
    saved but is still returned with the others, so this never raises.
    [bin/main.ml] calls this once at the end of each run. *)

val top : Types.duration -> entry list -> entry list
(** [top d entries] is the entries for duration [d], best first. *)
