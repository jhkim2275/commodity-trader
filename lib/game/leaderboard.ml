(* Saved scores. Owner: Danny (Task 11). See leaderboard.mli for the spec. *)

type entry = {
  name : string;
  duration : Types.duration;
  headlines : int;
  final_cash : Types.price;
}

let default_file = "scores.txt"
let anonymous = "Anonymous"
let max_name_length = 20

(** [utf8_prefix s n] is the longest prefix of [s] with at most [n] bytes that
    doesn't end partway through a UTF-8 character. A byte from 0x80 to 0xBF
    continues the character before it, so the cut moves back past those. *)
let utf8_prefix s n =
  if String.length s <= n then s
  else
    let rec cut i =
      if i > 0 && Char.code s.[i] land 0xC0 = 0x80 then cut (i - 1) else i
    in
    String.sub s 0 (cut n)

let clean_name s =
  let safe =
    String.map
      (fun ch -> if ch = ',' || ch < ' ' || ch = '\127' then ' ' else ch)
      s
  in
  let words = List.filter (( <> ) "") (String.split_on_char ' ' safe) in
  match String.trim (utf8_prefix (String.concat " " words) max_name_length) with
  | "" -> anonymous
  | name -> name

let compare_entries a b =
  match Int.compare b.headlines a.headlines with
  | 0 -> Int.compare b.final_cash a.final_cash
  | by_headlines -> by_headlines

(** [minutes_of_duration d] is how many whole minutes a game of length [d]
    lasts, which is how the scores file records the length. *)
let minutes_of_duration = function
  | Types.Two_min -> 2
  | Types.Five_min -> 5
  | Types.Ten_min -> 10

(** [duration_of_minutes m] is [Some d] for the game length [d] that lasts [m]
    minutes, or [None] if no game length lasts [m] minutes. *)
let duration_of_minutes = function
  | 2 -> Some Types.Two_min
  | 5 -> Some Types.Five_min
  | 10 -> Some Types.Ten_min
  | _ -> None

(** [line_of_entry e] is [e] as one line of the scores file, without the
    newline: the game length in minutes, the headlines reached, the final cash
    in cents, and the player's name, separated by commas. For example, a 2
    minute run by Wyatt that reached 12 headlines and ended with $10,500.00 is
    ["2,12,1050000,Wyatt"]. [clean_name] removes commas from the name, so it
    can't add a field. *)
let line_of_entry e =
  Printf.sprintf "%d,%d,%d,%s"
    (minutes_of_duration e.duration)
    e.headlines e.final_cash (clean_name e.name)

(** [whole_number s] is [Some n] if [s] is the whole number [n] written in
    decimal digits, optionally after a ["-"] sign, such as ["12"] or ["-5000"].
    It is [None] for anything else, including ["+5"], ["0x0C"], ["1_000"], and
    numbers too large for an [int]. *)
let whole_number s =
  let start = if String.starts_with ~prefix:"-" s then 1 else 0 in
  let digits = String.sub s start (String.length s - start) in
  (* [int_of_string_opt] alone would also accept forms like "0x0C" and "1_000",
     so only plain digits get that far. It rejects "" and "-" by itself. *)
  if String.for_all (fun ch -> '0' <= ch && ch <= '9') digits then
    int_of_string_opt s
  else None

(** [entry_of_line s] is [Some e] if [s] is a line written by [line_of_entry e],
    or [None] if [s] is malformed. A well-formed line has three comma-separated
    whole numbers (see [whole_number]): a game length in minutes (2, 5, or 10),
    a headline count of at least 0, and a final cash amount in cents, which may
    be negative. Then comes the player's name as a fourth field; a line with
    only the three numbers was saved before names were added, and gets the name
    [anonymous]. Spaces around each field, and a trailing carriage return, are
    ignored. *)
let entry_of_line s =
  let entry minutes headlines cash name =
    match
      ( Option.bind (whole_number minutes) duration_of_minutes,
        whole_number headlines,
        whole_number cash )
    with
    | Some duration, Some headlines, Some final_cash when headlines >= 0 ->
        Some { name = clean_name name; duration; headlines; final_cash }
    | _ -> None
  in
  match List.map String.trim (String.split_on_char ',' s) with
  | [ minutes; headlines; cash ] -> entry minutes headlines cash anonymous
  | [ minutes; headlines; cash; name ] -> entry minutes headlines cash name
  | _ -> None

(* A file that can't be opened or read (missing, or a directory) is treated like
   an empty board. *)
let load file =
  match In_channel.with_open_text file In_channel.input_all with
  | contents ->
      List.filter_map entry_of_line (String.split_on_char '\n' contents)
  | exception Sys_error _ -> []

let save file entries =
  Out_channel.with_open_text file (fun oc ->
      List.iter
        (fun e -> Out_channel.output_string oc (line_of_entry e ^ "\n"))
        entries)

(* The new entry goes last, so the file lists runs in the order they were
   played. Malformed lines are dropped by [load], so they are not written back.
   If the file can't be written (for example, in a read-only folder), the run is
   still returned with the others, so a problem with the scores file never ends
   the game; the run just isn't saved. *)
let add_and_save file e =
  let entries = load file @ [ e ] in
  (try save file entries with Sys_error _ -> ());
  entries

(* A stable sort, so runs with the same headlines and cash keep the order they
   were played in. *)
let top d entries =
  List.stable_sort compare_entries
    (List.filter (fun e -> e.duration = d) entries)
