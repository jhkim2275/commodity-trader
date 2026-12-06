(* A running clock stores the time the run ends, in the same seconds as
   [~now]. A paused clock stores the seconds that were left when it paused. *)
type t =
  | Running of float
  | Paused of float

let duration_seconds = function
  | Types.Two_min -> 120.
  | Types.Five_min -> 300.
  | Types.Ten_min -> 600.

let create d ~now = Running (now +. duration_seconds d)

let remaining c ~now =
  match c with
  | Running deadline -> Float.max 0. (deadline -. now)
  | Paused left -> left

let expired c ~now = remaining c ~now <= 0.

let is_paused = function
  | Paused _ -> true
  | Running _ -> false

let pause c ~now =
  match c with
  | Running _ -> Paused (remaining c ~now)
  | Paused _ -> c

let resume c ~now =
  match c with
  | Paused left -> Running (now +. left)
  | Running _ -> c
