(* Tests for Settlement. *)

open OUnit2
open Commodity_trader
open Types

(** [ok r] is the portfolio in [r] for a trade the test expects to succeed, and
    fails the test with the error message if [r] is [Error]. *)
let ok = function
  | Ok p -> p
  | Error e -> assert_failure (Portfolio.error_to_string e)

(** [assert_cents expected actual] checks that the final cash [actual] is
    [expected] cents. *)
let assert_cents expected actual =
  assert_equal expected actual ~printer:string_of_int

(** [no_value] prices every commodity at 0, so only cash counts. *)
let no_value _ = 0

let tests =
  "Settlement"
  >::: [
         ( "no holdings is just cash" >:: fun _ ->
           let p = Portfolio.create ~cash:5_000 in
           assert_cents 5_000
             (Settlement.liquidate p ~sale_price:(fun _ -> 999)) );
         ( "each holding sells at its own price" >:: fun _ ->
           let p = Portfolio.create ~cash:100_000 in
           let p = ok (Portfolio.buy p Wheat ~qty:2 ~ask:600) in
           let p = ok (Portfolio.buy p Oil ~qty:1 ~ask:7_500) in
           let sale_price = function
             | Wheat -> 500
             | Oil -> 7_000
             | _ -> 0
           in
           assert_cents 99_300 (Settlement.liquidate p ~sale_price) );
         ( "selling at a loss lowers final cash" >:: fun _ ->
           let p = Portfolio.create ~cash:10_000 in
           let p = ok (Portfolio.buy p Gold ~qty:1 ~ask:10_000) in
           assert_cents 8_000
             (Settlement.liquidate p ~sale_price:(fun _ -> 8_000)) );
         ( "matches net worth at the same prices" >:: fun _ ->
           let p =
             ok
               (Portfolio.buy
                  (Portfolio.create ~cash:50_000)
                  Lumber ~qty:3 ~ask:9_000)
           in
           let price_of _ = 8_500 in
           assert_cents
             (Portfolio.net_worth p price_of)
             (Settlement.liquidate p ~sale_price:price_of) );
         ( "bankrupt at exactly $0" >:: fun _ ->
           assert_bool "not bankrupt"
             (Settlement.bankrupt (Portfolio.create ~cash:0)
                ~sale_price:no_value) );
         ( "not bankrupt above $0" >:: fun _ ->
           assert_bool "bankrupt"
             (not
                (Settlement.bankrupt (Portfolio.create ~cash:1)
                   ~sale_price:no_value)) );
         ( "bankrupt below $0 after the fee" >:: fun _ ->
           let p = Portfolio.pay (Portfolio.create ~cash:100) 200 in
           assert_bool "not bankrupt"
             (Settlement.bankrupt p ~sale_price:no_value) );
         ( "holdings can keep you out of bankruptcy" >:: fun _ ->
           let p =
             ok
               (Portfolio.buy
                  (Portfolio.create ~cash:1_000)
                  Wheat ~qty:1 ~ask:1_000)
           in
           let p = Portfolio.pay p 500 in
           assert_bool "bankrupt"
             (not (Settlement.bankrupt p ~sale_price:(fun _ -> 600))) );
         ( "bankrupt message" >:: fun _ ->
           assert_equal "You went bankrupt."
             (Settlement.reason_to_string Settlement.Bankrupt)
             ~printer:Fun.id );
         ( "reasons have different messages" >:: fun _ ->
           let msgs =
             List.map Settlement.reason_to_string
               Settlement.[ Time_up; Player_quit; Bankrupt ]
           in
           assert_equal 3 (List.length (List.sort_uniq compare msgs)) );
       ]
