(* Trading-term explanations. Owner: Shreya (Task 8). See glossary.mli for the
   spec. *)

type term =
  | Bid
  | Ask
  | Spread
  | Portfolio
  | Net_worth

let all_terms = [ Bid; Ask; Spread; Portfolio; Net_worth ]
let name t = failwith "TODO (Task 8, Shreya): Glossary.name"
let definition t = failwith "TODO (Task 8, Shreya): Glossary.definition"

(* TODO (Task 8, Shreya): choose a representation for the seen terms, then
   update [none_seen] to match. *)
type seen = unit

let none_seen = ()
let introduce t s = failwith "TODO (Task 8, Shreya): Glossary.introduce"
