(* Tests for Game. *)

open OUnit2
open Commodity_trader
open Types

(** [new_game ()] is a fresh game with a fixed seed, so runs repeat. *)
let new_game () = Game.create ~seed:42 ~duration:Two_min ~now:0.

let tests =
  "Game"
  >::: [
         ( "a new game starts on day 0 with only cash" >:: fun _ ->
           let g = new_game () in
           assert_equal 0 g.day;
           assert_equal 0 g.headlines_reached;
           assert_equal None g.headline;
           assert_equal Commodity.all (List.map fst (Game.quotes g));
           assert_equal Game.starting_cash (Game.final_cash g) );
         ( "a new game starts with a full deck" >:: fun _ ->
           assert_equal
             (List.length Headline.all)
             (Headline.remaining (new_game ()).deck)
             ~printer:string_of_int );
         ( "buying and selling move cash at the ask and bid" >:: fun _ ->
           let g = new_game () in
           let { ask; _ } = Game.quote g Wheat in
           let g, msgs = Game.apply (Buy (Wheat, 2)) g in
           assert_equal 1 (List.length msgs);
           assert_equal
             (Game.starting_cash - (2 * ask))
             (Portfolio.cash g.portfolio);
           assert_equal 2 (Portfolio.holding g.portfolio Wheat);
           let { bid; _ } = Game.quote g Wheat in
           assert_equal
             (Portfolio.cash g.portfolio + (2 * bid))
             (Game.final_cash g);
           let g, _ = Game.apply (Sell (Wheat, 2)) g in
           assert_equal 0 (Portfolio.holding g.portfolio Wheat) );
         ( "a rejected trade leaves the game unchanged" >:: fun _ ->
           let g = new_game () in
           (* 1000 ounces of gold costs far more than $10,000. *)
           let g', msgs = Game.apply (Buy (Gold, 1000)) g in
           assert_equal 1 (List.length msgs);
           assert_bool "game changed" (g' == g) );
         (* TODO (Task 3, Shreya): once the deck is shuffled, the first headline
            is no longer [List.hd Headline.all]; check against [g.headline] and
            its effects instead. *)
         ( "next shows a headline, charges the fee, and moves the market"
         >:: fun _ ->
           let g, msgs = Game.apply Next (new_game ()) in
           let h =
             match g.headline with
             | Some h -> h
             | None -> assert_failure "no headline after next"
           in
           assert_equal 1 g.day;
           assert_equal 1 g.headlines_reached;
           assert_bool "headline is not one of ours" (List.mem h Headline.all);
           assert_equal
             [
               "Day 1: " ^ h.text;
               "Paid the daily living fee of "
               ^ string_of_price Game.daily_fee
               ^ ".";
             ]
             msgs;
           assert_equal
             (Game.starting_cash - Game.daily_fee)
             (Portfolio.cash g.portfolio);
           List.iter
             (fun ({ commodity = c; pct_change } : Headline.impact) ->
               let before = Commodity.starting_value c in
               let after = Market.true_value g.market c in
               if pct_change > 0. then
                 assert_bool
                   (Commodity.to_string c ^ " did not go up")
                   (after > before)
               else if pct_change < 0. then
                 assert_bool
                   (Commodity.to_string c ^ " did not go down")
                   (after < before))
             h.effects;
           List.iter
             (fun c ->
               assert_equal
                 (Market.true_value g.market c)
                 (Bot.true_value (List.assoc c g.bots))
                 ~printer:string_of_int)
             Commodity.all );
         ( "display-only commands do not change the game" >:: fun _ ->
           let g = new_game () in
           List.iter
             (fun cmd ->
               let g', msgs = Game.apply cmd g in
               assert_bool "game changed" (g' == g);
               assert_equal [] msgs)
             [ Command.Status; Help; Quit; Pause; Resume; History; Glossary ] );
         ( "pause and resume toggle the phase and freeze the clock" >:: fun _ ->
           let g, msgs = Game.pause ~now:10. (new_game ()) in
           assert_equal Game.Paused g.phase;
           assert_equal 1 (List.length msgs);
           let g', msgs = Game.pause ~now:20. g in
           assert_bool "pausing twice changed the game" (g' == g);
           assert_equal 1 (List.length msgs);
           (* Paused at 10s with 110s left; 20s spent paused is not charged. *)
           let g, _ = Game.resume ~now:30. g in
           assert_equal Game.Playing g.phase;
           assert_equal 110. (Clock.remaining g.clock ~now:30.);
           let g', msgs = Game.resume ~now:40. g in
           assert_bool "resuming twice changed the game" (g' == g);
           assert_equal 1 (List.length msgs) );
         ( "buy, sell, and next are rejected while paused" >:: fun _ ->
           let g = { (new_game ()) with phase = Paused } in
           List.iter
             (fun cmd ->
               let g', msgs = Game.apply cmd g in
               assert_bool "game changed" (g' == g);
               assert_equal 1 (List.length msgs))
             [ Command.Buy (Wheat, 1); Sell (Wheat, 1); Next ] );
         ( "record_history keeps quotes labeled with the day and seconds played"
         >:: fun _ ->
           let g = Game.record_history ~now:3. (new_game ()) in
           let g, _ = Game.apply Next g in
           let g = Game.record_history ~now:7.5 g in
           match History.to_list g.history with
           | [ newest; oldest ] ->
               assert_equal (1, 7) (newest.day, newest.elapsed);
               assert_equal (0, 3) (oldest.day, oldest.elapsed);
               assert_equal (Game.quotes g) newest.quotes
           | _ -> assert_failure "expected two snapshots, newest first" );
         ( "seconds played do not count time spent paused" >:: fun _ ->
           let g, _ = Game.pause ~now:10. (new_game ()) in
           let g = Game.record_history ~now:25. g in
           let g, _ = Game.resume ~now:30. g in
           let g = Game.record_history ~now:35. g in
           assert_equal [ 15; 10 ]
             (List.map
                (fun (s : History.snapshot) -> s.elapsed)
                (History.to_list g.history)) );
         ( "introduce explains a term only the first time" >:: fun _ ->
           let g, first = Game.introduce Bid (new_game ()) in
           let g, again = Game.introduce Bid g in
           let _, other = Game.introduce Ask g in
           assert_bool "first time is explained" (first <> None);
           assert_equal None again;
           assert_bool "a new term is explained" (other <> None) );
         ( "settle sells at the next day's bids, with no fee" >:: fun _ ->
           (* Same seed and same calls, so settling matches playing one more
              day, minus that day's fee. *)
           let buy_wheat () = fst (Game.apply (Buy (Wheat, 2)) (new_game ())) in
           let g = buy_wheat () in
           let next, _ = Game.apply Next (buy_wheat ()) in
           assert_equal (Game.final_cash next + Game.daily_fee) (Game.settle g)
         );
         ( "tick_bots ticks each commodity's own bot once" >:: fun _ ->
           (* Bot behavior is tested in test_bot.ml; this only checks that every
              bot is ticked with the game's rng and stays with its commodity. *)
           let g = new_game () in
           let expected = new_game () in
           let expected =
             List.map
               (fun (c, b) -> (c, Bot.quote (Bot.tick expected.rng b)))
               expected.bots
           in
           assert_equal expected (Game.quotes (Game.tick_bots g)) );
       ]