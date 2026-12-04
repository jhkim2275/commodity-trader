type reason =
  | Time_up
  | Player_quit
  | Bankrupt

let reason_to_string = function
  | Time_up -> "Time ran out."
  | Player_quit -> "You ended the run."
  | Bankrupt ->
      failwith "TODO (Task 9, Shreya): Settlement.reason_to_string Bankrupt"

let bankrupt p ~sale_price =
  failwith "TODO (Task 9, Shreya): Settlement.bankrupt"

let liquidate p ~sale_price =
  List.fold_left
    (fun acc (c, n) -> acc + (n * sale_price c))
    (Portfolio.cash p) (Portfolio.holdings p)
