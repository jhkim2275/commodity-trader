open Commodity_trader
open Lwt.Syntax

(** Seconds between bot quote updates. *)
let tick_interval = 1.0

(** How often the deadline watcher checks the clock and for bankruptcy. *)
let deadline_poll = 0.25

let now () = Unix.gettimeofday ()

(** Prints each line, then flushes so it shows up right away. *)
let print_lines lines =
  let* () = Lwt_list.iter_s Lwt_io.printl lines in
  Lwt_io.flush Lwt_io.stdout

(** Prints the "> " input prompt. *)
let prompt () =
  let* () = Lwt_io.print "> " in
  Lwt_io.flush Lwt_io.stdout

(** The terms on screen whenever the market and holdings are shown. *)
let screen_terms = Glossary.[ Bid; Ask; Spread; Portfolio ]

let tips game terms =
  let explained =
    List.filter_map
      (fun term ->
        let g, tip = Game.introduce term !game in
        game := g;
        tip)
      terms
  in
  if explained = [] then [] else ("" :: explained) @ [ "" ]

(** [play_tips game terms] is [tips game terms] during play: when there are new
    tips and the game isn't already paused, it also reminds the player that they
    can pause to read them. *)
let play_tips game terms =
  match tips game terms with
  | [] -> []
  | lines when !game.Game.phase = Game.Paused -> lines
  | lines -> lines @ [ "(Type \"pause\" to stop the clock while you read.)" ]

(** Moves every bot's quote and records a history snapshot once per
    [tick_interval], forever, skipping ticks while paused. [Lwt.pick] cancels it
    when the run ends. It doesn't print anything, since that would scramble what
    the player is typing; new quotes show up on "status". *)
let rec ticker game =
  let* () = Lwt_unix.sleep tick_interval in
  if !game.Game.phase = Game.Playing then
    game := Game.record_history ~now:(now ()) (Game.tick_bots !game);
  ticker game

(** [bankrupt g] is whether [g]'s net worth at the current bids is $0 or less.
*)
let bankrupt (g : Game.t) =
  Settlement.bankrupt g.portfolio ~sale_price:(fun c -> (Game.quote g c).bid)

(** Tells the player the run is over because they went bankrupt. *)
let announce_bankrupt () =
  let* () = print_lines [ ""; "You're bankrupt!" ] in
  Lwt.return Settlement.Bankrupt

(** Tells the player the run is over because the clock ran out. *)
let announce_time_up () =
  let* () = print_lines [ ""; "Time's up!" ] in
  Lwt.return Settlement.Time_up

(** Ends the run once the clock expires or the player goes bankrupt, even while
    the player is idle at the prompt. *)
let rec deadline_watcher game =
  let* () = Lwt_unix.sleep deadline_poll in
  if Clock.expired !game.Game.clock ~now:(now ()) then announce_time_up ()
  else if bankrupt !game then announce_bankrupt ()
  else deadline_watcher game

(** The current status screen (headline, time, market, portfolio). *)
let status game = Render.status ~now:(now ()) !game

(** [timed game f] runs [f], a game update that needs the current time (pause or
    resume), and returns its messages. *)
let timed game f =
  let g, messages = f ~now:(now ()) !game in
  game := g;
  messages

(** [respond game cmd] runs [cmd] (anything but [Quit]) and returns the lines to
    print, including the tip for any term that comes up for the first time.
    Trades use the quote at the moment the command is run. *)
let respond game (cmd : Command.t) =
  match cmd with
  | Help -> [ Render.help ]
  | Status ->
      let screen = status game in
      screen :: play_tips game screen_terms
  | Pause -> timed game Game.pause
  | Resume -> timed game Game.resume
  | History ->
      let table = Render.history !game.Game.history in
      table :: play_tips game Glossary.[ Bid; Ask ]
  | Glossary -> [ Render.glossary () ]
  | Buy _ | Sell _ | Next | Quit ->
      let g, messages = Game.apply cmd !game in
      game := g;
      let terms =
        match cmd with
        | Buy _ -> Glossary.[ Ask; Portfolio ]
        | Sell _ -> Glossary.[ Bid ]
        | _ -> screen_terms
      in
      (* After a new headline, show the new prices and holdings. Not the full
         status, which would print the headline a second time. *)
      let shown =
        if cmd = Next then
          messages @ [ ""; Render.market g; ""; Render.portfolio g ]
        else messages
      in
      shown @ play_tips game terms

(** Runs typed commands until the player quits, input ends, time is up, or a
    command leaves the player bankrupt. Bankruptcy is checked right after each
    command, not only by the deadline watcher: the watcher looks every
    [deadline_poll] seconds, and input typed or pasted faster than that could
    otherwise keep playing below $0. *)
let rec input_loop game =
  let* () = prompt () in
  let* line = Lwt_io.read_line_opt Lwt_io.stdin in
  match line with
  | None -> Lwt.return Settlement.Player_quit
  | Some _ when Clock.expired !game.Game.clock ~now:(now ()) ->
      announce_time_up ()
  | Some line -> (
      match Command.parse line with
      | Ok Quit -> Lwt.return Settlement.Player_quit
      | Ok cmd ->
          let* () = print_lines (respond game cmd) in
          if bankrupt !game then announce_bankrupt () else input_loop game
      | Error msg ->
          let* () = print_lines [ msg ] in
          input_loop game)

let run game =
  (* The starting screen already showed the market and holdings. *)
  let* () = print_lines (play_tips game screen_terms) in
  Lwt.pick [ input_loop game; deadline_watcher game; ticker game ]
