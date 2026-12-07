(** Saved scores from completed runs.

    Owner: Danny (MS1 Task 11). Runs are ranked by headlines reached (more is
    better), then by final cash (more is better), and only compared against runs
    of the same duration. *)

type entry = {
  name : string;  (** Who played the run, as returned by [clean_name]. *)
  duration : Types.duration;
  headlines : int;  (** Headlines reached (settlement day excluded). *)
  final_cash : Types.price;
}

val default_file : string
(** Where scores are saved: ["scores.txt"] in the working directory. *)

val anonymous : string
(** The name used when a player gives none: ["Anonymous"]. *)

val max_name_length : int
(** The most bytes a saved name can have (20). *)

val clean_name : string -> string
(** [clean_name s] is [s] made safe to save and show: commas and control
    characters (such as newlines) become spaces, each run of spaces becomes one
    space, spaces at either end are removed, and it is cut to at most
    [max_name_length] bytes without splitting a UTF-8 character. It is
    [anonymous] if nothing is left. *)

val compare_entries : entry -> entry -> int
(** Sorts best first: more headlines, then more cash. *)

val load : string -> entry list
(** [load file] reads saved entries. A missing file gives [[]], and malformed
    lines are skipped instead of raising. Lines saved before names were added
    load with the name [anonymous]. *)

val save : string -> entry list -> unit
(** [save file entries] overwrites [file] with [entries], saving each name as
    [clean_name] gives it. Raises [Sys_error] if [file] can't be written. *)

val add_and_save : string -> entry -> entry list
(** [add_and_save file e] loads [file], adds [e], saves the result back to
    [file], and returns every entry. If [file] can't be written, [e] is not
    saved but is still returned with the others, so this never raises.
    [bin/main.ml] calls this once at the end of each run. *)

val top : Types.duration -> entry list -> entry list
(** [top d entries] is the entries for duration [d], best first. *)
