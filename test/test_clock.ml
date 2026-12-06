(* Tests for Clock. *)

open OUnit2
open Commodity_trader
open Types

(** A 2 minute clock started at time 100, so its deadline is 220. *)
let clock = Clock.create Two_min ~now:100.

let tests =
  "Clock"
  >::: [
         ( "each duration has the right length in seconds" >:: fun _ ->
           assert_equal [ 120.; 300.; 600. ]
             (List.map Clock.duration_seconds [ Two_min; Five_min; Ten_min ]) );
         ( "remaining counts down and never goes below 0" >:: fun _ ->
           assert_equal [ 120.; 60.; 0.; 0. ]
             (List.map
                (fun now -> Clock.remaining clock ~now)
                [ 100.; 160.; 220.; 500. ]) );
         ( "expired is true at or after the deadline" >:: fun _ ->
           assert_equal
             [ false; false; true; true ]
             (List.map
                (fun now -> Clock.expired clock ~now)
                [ 100.; 219.9; 220.; 500. ]) );
         ( "no time is charged while paused, across repeated pauses"
         >:: fun _ ->
           (* Paused at 130 with 90s left, so the time spent paused (130 to 200)
              is not charged. Resumed at 200, the deadline moves to 290. *)
           let c = Clock.pause clock ~now:130. in
           assert_bool "not paused" (Clock.is_paused c);
           assert_equal [ 90.; 90. ]
             (List.map (fun now -> Clock.remaining c ~now) [ 130.; 1000. ]);
           assert_bool "expired while paused" (not (Clock.expired c ~now:1000.));
           let c = Clock.resume c ~now:200. in
           assert_bool "still paused" (not (Clock.is_paused c));
           assert_equal 80. (Clock.remaining c ~now:210.);
           (* A second pause from 210 to 300 moves the deadline to 380. *)
           let c = Clock.resume (Clock.pause c ~now:210.) ~now:300. in
           assert_equal
             [ false; true ]
             (List.map (fun now -> Clock.expired c ~now) [ 379.9; 380. ]) );
         ( "pausing a paused clock or resuming a running one does nothing"
         >:: fun _ ->
           let c = Clock.pause clock ~now:130. in
           assert_equal c (Clock.pause c ~now:150.);
           assert_equal clock (Clock.resume clock ~now:150.) );
       ]
