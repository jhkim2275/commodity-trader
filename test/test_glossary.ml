(* Tests for Glossary. Owner: Shreya (Task 8). *)

open OUnit2
open Commodity_trader

let tests =
  "Glossary"
  >::: [
         ( "all_terms lists each term once" >:: fun _ ->
           let unique = List.sort_uniq compare Glossary.all_terms in
           assert_equal 5 (List.length unique) );
         ( "every term has its name" >:: fun _ ->
           assert_equal
             [ "bid"; "ask"; "spread"; "portfolio"; "net worth" ]
             (List.map Glossary.name Glossary.all_terms)
             ~printer:(String.concat ", ") );
         ( "every term has its own definition" >:: fun _ ->
           let defs = List.map Glossary.definition Glossary.all_terms in
           assert_bool "empty definition"
             (List.for_all (fun d -> d <> "") defs);
           assert_equal 5 (List.length (List.sort_uniq compare defs)) );
         ( "a term is explained the first time" >:: fun _ ->
           let msg, _ = Glossary.introduce Glossary.Bid Glossary.none_seen in
           assert_bool "no explanation" (msg <> None) );
         ( "a term is not explained twice" >:: fun _ ->
           let _, s = Glossary.introduce Glossary.Bid Glossary.none_seen in
           let msg, _ = Glossary.introduce Glossary.Bid s in
           assert_equal None msg );
         ( "each term is tracked separately" >:: fun _ ->
           let _, s = Glossary.introduce Glossary.Bid Glossary.none_seen in
           let msg, _ = Glossary.introduce Glossary.Ask s in
           assert_bool "ask was not explained" (msg <> None) );
       ]