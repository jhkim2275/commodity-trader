(* Saved scores. Owner: Danny (Task 11). See leaderboard.mli for the spec. *)

type entry = {
  duration : Types.duration;
  headlines : int;
  final_cash : Types.price;
}

let default_file = "scores.txt"

let compare_entries a b =
  failwith "TODO (Task 11, Danny): Leaderboard.compare_entries"

let load file = failwith "TODO (Task 11, Danny): Leaderboard.load"
let save file entries = failwith "TODO (Task 11, Danny): Leaderboard.save"

let add_and_save file e =
  failwith "TODO (Task 11, Danny): Leaderboard.add_and_save"

let top d entries = failwith "TODO (Task 11, Danny): Leaderboard.top"
