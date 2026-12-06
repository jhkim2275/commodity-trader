type reason =
  | Time_up
  | Player_quit
  | Bankrupt

let reason_to_string = function
  | Time_up -> "Time ran out."
  | Player_quit -> "You ended the run."
  | Bankrupt -> "You went bankrupt."

let bankrupt p ~sale_price = Portfolio.net_worth p sale_price <= 0

let liquidate p ~sale_price =
  List.fold_left
    (fun acc (c, n) -> acc + (n * sale_price c))
    (Portfolio.cash p) (Portfolio.holdings p)
