(* Trading-term explanations. Owner: Shreya (Task 8). See glossary.mli for the
   spec. *)

type term =
  | Bid
  | Ask
  | Spread
  | Portfolio
  | Net_worth

let all_terms = [ Bid; Ask; Spread; Portfolio; Net_worth ]

let name = function
  | Bid -> "bid"
  | Ask -> "ask"
  | Spread -> "spread"
  | Portfolio -> "portfolio"
  | Net_worth -> "net worth"

let definition = function
  | Bid ->
      "The bid is the highest price a buyer will pay right now. When you sell, \
       you get the bid."
  | Ask ->
      "The ask is the lowest price a seller will take right now. When you buy, \
       you pay the ask."
  | Spread ->
      "The spread is the gap between the ask and the bid. Buying and then \
       selling right away loses the spread."
  | Portfolio ->
      "Your portfolio is everything you own: your cash plus your holdings of \
       each commodity."
  | Net_worth ->
      "Your net worth is your cash plus what your holdings would sell for at \
       the current bids. If it reaches $0, you are bankrupt."

(* AF: [s] is the set of terms already explained this run.

   RI: no term appears in [s] more than once. *)
type seen = term list

let none_seen = []

let introduce t s =
  if List.mem t s then (None, s)
  else (Some ("New term, " ^ name t ^ ". " ^ definition t), t :: s)
