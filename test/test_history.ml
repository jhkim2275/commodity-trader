(* Tests for History. Owner: Connie (Task 7). *)

open OUnit2
open Commodity_trader

(** [record_seconds ns] is the history after recording one snapshot for each
    second in [ns], in order, labeled by [elapsed]. *)
let record_seconds ns =
  List.fold_left
    (fun h n -> History.record { day = 0; elapsed = n; quotes = [] } h)
    History.empty ns

(** [seconds h] is the [elapsed] label of each snapshot in [h], newest first. *)
let seconds h =
  List.map (fun (s : History.snapshot) -> s.elapsed) (History.to_list h)

let tests =
  "History"
  >::: [
         ( "snapshots come out newest first" >:: fun _ ->
           assert_equal [] (seconds History.empty);
           assert_equal [ 3; 2; 1 ] (seconds (record_seconds [ 1; 2; 3 ])) );
         ( "at most capacity snapshots are kept, oldest dropped first"
         >:: fun _ ->
           assert_equal 10 History.capacity;
           assert_equal
             [ 12; 11; 10; 9; 8; 7; 6; 5; 4; 3 ]
             (seconds (record_seconds (List.init 12 (fun i -> i + 1)))) );
       ]
