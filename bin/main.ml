(* Entry point.

   Run with: dune exec commodity_trader *)

open Commodity_trader
open Lwt.Syntax

(** [ask question] prints [question] and a "> " prompt, then reads one line.
    [None] means input ended. *)
let ask question =
  let* () = Lwt_io.printl question in
  let* () = Lwt_io.print "> " in
  let* () = Lwt_io.flush Lwt_io.stdout in
  let* line = Lwt_io.read_line_opt Lwt_io.stdin in
  Lwt.return (Option.map String.trim line)

(** Asks for a 2, 5, or 10 minute game until the player gives a valid answer.
    [None] means input ended before they chose. *)
let rec choose_duration () =
  let* answer = ask "Choose a game length: 2, 5, or 10 (minutes)" in
  match answer with
  | None -> Lwt.return None
  | Some "2" -> Lwt.return (Some Types.Two_min)
  | Some "5" -> Lwt.return (Some Types.Five_min)
  | Some "10" -> Lwt.return (Some Types.Ten_min)
  | Some _ ->
      let* () = Lwt_io.printl "Please type 2, 5, or 10." in
      choose_duration ()

(** Asks whether to play again until the player answers yes or no. Input ending
    counts as no. *)
let rec play_again () =
  let* answer = ask "Play again? (y/n)" in
  match Option.map String.lowercase_ascii answer with
  | Some ("y" | "yes") -> Lwt.return true
  | None | Some ("n" | "no") -> Lwt.return false
  | Some _ ->
      let* () = Lwt_io.printl "Please type y or n." in
      play_again ()

(** Plays one run with a brand-new game: run the live loop, show the result,
    then save the score and show the leaderboard for this game length. *)
let play duration =
  let start = Loop.now () in
  let game =
    ref (Game.create ~seed:(int_of_float start) ~duration ~now:start)
  in
  let* () = Lwt_io.printl (Render.status ~now:start !game) in
  let* () = Lwt_io.printl "Type \"help\" for commands." in
  let* reason = Loop.run game in
  (* Going bankrupt is the moment net worth matters most. *)
  let tips =
    if reason = Settlement.Bankrupt then Loop.tips game [ Glossary.Net_worth ]
    else []
  in
  let* () = Lwt_list.iter_s Lwt_io.printl tips in
  let g = !game in
  let* () = Lwt_io.printl (Render.game_over reason g) in
  let entries =
    Leaderboard.add_and_save Leaderboard.default_file
      {
        Leaderboard.duration;
        headlines = g.headlines_reached;
        final_cash = Game.settle g;
      }
  in
  Lwt_io.printl (Render.leaderboard duration entries)

(** Asks for a game length and plays, then offers to play again, until the
    player says no or input ends. *)
let rec play_runs () =
  let* duration = choose_duration () in
  match duration with
  | None -> Lwt.return_unit
  | Some d ->
      let* () = play d in
      let* again = play_again () in
      if again then play_runs () else Lwt_io.printl "Thanks for playing!"

(** Shows the welcome screen, then plays runs until the player stops. *)
let main () =
  let* () = Lwt_io.printl Render.welcome in
  play_runs ()

(* Starts the Lwt event loop. *)
let () = Lwt_main.run (main ())
