(* Recent price snapshots. Owner: Connie (Task 7). See history.mli for the
   spec. *)

type snapshot = {
  day : int;
  elapsed : int;
  quotes : (Types.commodity * Types.quote) list;
}

(* TODO (Task 7, Connie): choose a representation for the history, then update
   [empty] to match. *)
type t = unit

let capacity = 10
let empty = ()
let record s h = failwith "TODO (Task 7, Connie): History.record"
let to_list h = failwith "TODO (Task 7, Connie): History.to_list"
