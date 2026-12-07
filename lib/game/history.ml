(* Recent price snapshots. Owner: Connie (Task 7). See history.mli for the
   spec. *)

type snapshot = {
  day : int;
  elapsed : int;
  quotes : (Types.commodity * Types.quote) list;
}

(* The snapshots, newest first, never more than [capacity]. *)
type t = snapshot list

let capacity = 10
let empty = []
let record s h = List.filteri (fun i _ -> i < capacity) (s :: h)
let to_list h = h
