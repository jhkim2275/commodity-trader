(* Tests for Headline. *)

open OUnit2
open Commodity_trader

(** [draw_n n d] draws [n] headlines from [d] and returns the deck left over. *)
let rec draw_n n d = if n = 0 then d else draw_n (n - 1) (snd (Headline.draw d))

(** [cards d] is every headline in [d] in the order they would be drawn. *)
let cards d =
  let rec go d n =
    if n = 0 then []
    else
      let h, d' = Headline.draw d in
      h :: go d' (n - 1)
  in
  go d (Headline.remaining d)

(** [shuffled seed] is a full deck shuffled with a fixed [seed]. *)
let shuffled seed =
  Headline.shuffle (Random.State.make [| seed |]) (Headline.new_deck ())

(** [texts d] is the text of every headline in [d], sorted. *)
let texts d =
  List.sort compare (List.map (fun (h : Headline.t) -> h.text) (cards d))

let tests =
  "Headline"
  >::: [
         ( "there are at least 10 headlines (MS1)" >:: fun _ ->
           assert_bool "fewer than 10 headlines" (List.length Headline.all >= 10)
         );
         ( "draw from a full deck returns the first headline" >:: fun _ ->
           let h, rest = Headline.draw (Headline.new_deck ()) in
           assert_equal (List.hd Headline.all) h;
           assert_equal (List.length Headline.all - 1) (Headline.remaining rest)
         );
         ( "draw from an empty deck refills it first" >:: fun _ ->
           let n = List.length Headline.all in
           let empty = draw_n n (Headline.new_deck ()) in
           assert_equal 0 (Headline.remaining empty);
           let h, rest = Headline.draw empty in
           assert_equal (List.hd Headline.all) h;
           assert_equal (n - 1) (Headline.remaining rest) );
         ( "shuffle keeps every headline" >:: fun _ ->
           assert_equal
             (List.length Headline.all)
             (Headline.remaining (shuffled 1));
           assert_equal (texts (Headline.new_deck ())) (texts (shuffled 1)) );
         ( "the same seed gives the same order" >:: fun _ ->
           assert_equal (cards (shuffled 1)) (cards (shuffled 1)) );
         ( "different seeds give different orders" >:: fun _ ->
           assert_bool "same order" (cards (shuffled 1) <> cards (shuffled 2)) );
       ]