(* Integration tests: whole runs that use every module together through [Game],
   the way the terminal app does. Each module's own behavior is tested in its
   test_<module>.ml; these check that the pieces connect. *)

open OUnit2
open Commodity_trader
open Types

(** [new_game ()] is a fresh 2 minute game with a fixed seed, at time 0. *)
let new_game () = Game.create ~seed:42 ~duration:Two_min ~now:0.

(** [play g lines] types each line in [lines] into [g], like a player at the
    prompt: [Command.parse] the line, then [Game.apply] the command. Fails the
    test if a line doesn't parse. *)
let play g lines =
  List.fold_left
    (fun g line ->
      match Command.parse line with
      | Ok cmd -> fst (Game.apply cmd g)
      | Error msg -> assert_failure msg)
    g lines

(** [check_quotes g] fails unless every quote is valid ([0 < bid < ask]) and
    inside [Bot.max_deviation] of that commodity's hidden market value. *)
let check_quotes (g : Game.t) =
  List.iter
    (fun (c, { bid; ask }) ->
      let tv = float_of_int (Market.true_value g.market c) in
      assert_bool "0 < bid < ask" (0 < bid && bid < ask);
      assert_bool "quote in band"
        (float_of_int bid >= tv *. (1. -. Bot.max_deviation)
        && float_of_int ask <= tv *. (1. +. Bot.max_deviation)))
    (Game.quotes g)

let tests =
  "Integration"
  >::: [
         ( "typed trades move cash at the live quote, and final cash matches"
         >:: fun _ ->
           let g = new_game () in
           let { ask; _ } = Game.quote g Wheat in
           let g = play g [ "buy wheat 3"; "next"; "SELL wheat 1" ] in
           let { bid; _ } = Game.quote g Wheat in
           assert_equal 1 g.headlines_reached;
           assert_equal 2 (Portfolio.holding g.portfolio Wheat);
           assert_equal
             (Game.starting_cash - (3 * ask) + bid - Game.daily_fee)
             (Portfolio.cash g.portfolio);
           assert_equal
             (Portfolio.net_worth g.portfolio (fun c -> (Game.quote g c).bid))
             (Game.final_cash g) );
         (* TODO (Task 3, Shreya): once refills are shuffled, the headline after
            a refill is no longer [List.hd Headline.all]; update the last
            check. *)
         ( "quotes follow the market through every headline and a deck refill"
         >:: fun _ ->
           let days = List.length Headline.all + 1 in
           let g =
             List.fold_left
               (fun g _ ->
                 let g = play g [ "next" ] in
                 check_quotes g;
                 let g = Game.tick_bots (Game.tick_bots g) in
                 check_quotes g;
                 g)
               (new_game ()) (List.init days Fun.id)
           in
           assert_equal days g.headlines_reached;
           assert_equal (Some (List.hd Headline.all)) g.headline );
         ( "a new game's clock runs for the chosen length" >:: fun _ ->
           List.iter
             (fun d ->
               let g = Game.create ~seed:1 ~duration:d ~now:50. in
               let secs = Clock.duration_seconds d in
               assert_equal secs (Clock.remaining g.clock ~now:50.);
               assert_bool "expired early"
                 (not (Clock.expired g.clock ~now:(50. +. secs -. 1.)));
               assert_bool "not expired"
                 (Clock.expired g.clock ~now:(50. +. secs)))
             [ Two_min; Five_min; Ten_min ] );
         ( "pausing a run stops the clock and blocks trading until resume"
         >:: fun _ ->
           let g = play (new_game ()) [ "buy wheat 1" ] in
           (* Paused at 30s with 90s left. *)
           let g, _ = Game.pause ~now:30. g in
           assert_bool "paused game changed"
             (play g [ "buy wheat 1"; "sell wheat 1"; "next" ] == g);
           assert_equal 90. (Clock.remaining g.clock ~now:100.);
           (* Resumed at 100s, so the run now ends at 190s. *)
           let g, _ = Game.resume ~now:100. g in
           assert_bool "expired early" (not (Clock.expired g.clock ~now:189.9));
           assert_bool "not expired" (Clock.expired g.clock ~now:190.);
           let g = play g [ "sell wheat 1" ] in
           assert_equal 0 (Portfolio.holding g.portfolio Wheat) );
         ( "history keeps the last 10 seconds of play, skipping paused time"
         >:: fun _ ->
           (* Like the loop: each second, tick the bots and record. Seconds 1-5
              are played, the game is paused from 5.5s to 50s, then seconds
              51-58 count as 6.5-13.5s of play, recorded as 6-13. *)
           let tick_and_record g now =
             Game.record_history ~now (Game.tick_bots g)
           in
           let g =
             List.fold_left tick_and_record (new_game ()) [ 1.; 2.; 3.; 4.; 5. ]
           in
           let g, _ = Game.pause ~now:5.5 g in
           let g, _ = Game.resume ~now:50. g in
           let g =
             List.fold_left tick_and_record g
               (List.init 8 (fun i -> float_of_int (51 + i)))
           in
           match History.to_list g.history with
           | newest :: _ as snaps ->
               assert_equal
                 [ 13; 12; 11; 10; 9; 8; 7; 6; 5; 4 ]
                 (List.map (fun (s : History.snapshot) -> s.elapsed) snaps);
               assert_equal (Game.quotes g) newest.quotes
           | [] -> assert_failure "history is empty" );
       ]
