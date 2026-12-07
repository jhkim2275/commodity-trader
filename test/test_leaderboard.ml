(* Tests for Leaderboard. Owner: Danny (Task 11). *)

open OUnit2
open Commodity_trader
open Types

(** [entry ~name duration headlines final_cash] is a saved run by [name]
    (["Ana"] if not given). *)
let entry ?(name = "Ana") duration headlines final_cash : Leaderboard.entry =
  { name; duration; headlines; final_cash }

(** [string_of_entry e] is [e] as text, e.g. ["{Ana, 2 min, 12, $10500.00}"],
    for showing what went wrong when a test fails. *)
let string_of_entry (e : Leaderboard.entry) =
  Printf.sprintf "{%s, %s, %d, %s}" e.name
    (string_of_duration e.duration)
    e.headlines
    (string_of_price e.final_cash)

(** [entries_printer es] is [es] as text, for test failure messages. *)
let entries_printer es =
  "[" ^ String.concat "; " (List.map string_of_entry es) ^ "]"

(** [assert_entries expected actual] checks that [actual] is exactly [expected],
    in the same order. *)
let assert_entries expected actual =
  assert_equal expected actual ~printer:entries_printer

(** [with_temp_file f] is [f path] for a fresh, empty file at [path], and
    deletes the file afterwards, even if [f] fails. *)
let with_temp_file f =
  let path = Filename.temp_file "leaderboard_test" ".txt" in
  Fun.protect
    ~finally:(fun () -> if Sys.file_exists path then Sys.remove path)
    (fun () -> f path)

(** [with_missing_file f] is [f path] for a [path] where no file exists. *)
let with_missing_file f =
  with_temp_file (fun path ->
      Sys.remove path;
      f path)

(** [with_dir f] is [f path] for a fresh, empty directory at [path], which can't
    be opened as a file, and deletes the directory afterwards. *)
let with_dir f =
  with_missing_file (fun path ->
      Sys.mkdir path 0o755;
      Fun.protect ~finally:(fun () -> Sys.rmdir path) (fun () -> f path))

(** [assert_raises_sys_error f] checks that [f ()] raises [Sys_error]. *)
let assert_raises_sys_error f =
  match f () with
  | () -> assert_failure "expected Sys_error"
  | exception Sys_error _ -> ()

(** [write_file path contents] overwrites the file at [path] with [contents]. *)
let write_file path contents =
  Out_channel.with_open_text path (fun oc ->
      Out_channel.output_string oc contents)

(** [read_file path] is the full text of the file at [path]. *)
let read_file path = In_channel.with_open_text path In_channel.input_all

(** [sign n] is [-1], [0], or [1] for negative, zero, or positive [n], since
    [compare_entries] only promises the sign of its result. *)
let sign n = Int.compare n 0

(** [assert_ranked better worse] checks that [compare_entries] sorts [better]
    before [worse], in both argument orders. *)
let assert_ranked better worse =
  assert_equal (-1)
    (sign (Leaderboard.compare_entries better worse))
    ~msg:"better entry should sort first" ~printer:string_of_int;
  assert_equal 1
    (sign (Leaderboard.compare_entries worse better))
    ~msg:"worse entry should sort last" ~printer:string_of_int

(* Runs used by several tests. Cash is in cents: 1_050_000 is $10,500.00. *)
let two_12_rich = entry ~name:"Wyatt" Two_min 12 1_050_000
let two_12_poor = entry ~name:"Danny" Two_min 12 990_000
let two_15_broke = entry ~name:"Shreya" Two_min 15 (-5_000)
let five_20 = entry ~name:"Connie" Five_min 20 2_000_000
let ten_3 = entry ~name:"Junghoon" Ten_min 3 1_000_000
let two_0 = entry Two_min 0 1_000_000

let ranking_tests =
  [
    ( "more headlines rank first, even with less cash" >:: fun _ ->
      assert_ranked two_15_broke two_12_rich );
    ( "with the same headlines, more cash ranks first" >:: fun _ ->
      assert_ranked two_12_rich two_12_poor );
    ( "negative cash ranks below zero cash" >:: fun _ ->
      assert_ranked (entry Two_min 4 0) (entry Two_min 4 (-1)) );
    ( "names don't change the ranking" >:: fun _ ->
      assert_equal 0
        (Leaderboard.compare_entries two_12_rich
           (entry ~name:"Zed" Two_min 12 1_050_000))
        ~printer:string_of_int );
    ( "the same headlines and cash are a tie" >:: fun _ ->
      assert_equal 0
        (Leaderboard.compare_entries two_12_rich (entry Two_min 12 1_050_000))
        ~printer:string_of_int );
    ( "top keeps only runs of the chosen length, best first" >:: fun _ ->
      let all =
        [ two_12_poor; five_20; two_0; ten_3; two_15_broke; two_12_rich ]
      in
      assert_entries
        [ two_15_broke; two_12_rich; two_12_poor; two_0 ]
        (Leaderboard.top Two_min all);
      assert_entries [ five_20 ] (Leaderboard.top Five_min all);
      assert_entries [ ten_3 ] (Leaderboard.top Ten_min all) );
    ( "top is empty with no runs, or none of the chosen length" >:: fun _ ->
      assert_entries [] (Leaderboard.top Two_min []);
      assert_entries [] (Leaderboard.top Ten_min [ two_12_rich; five_20 ]) );
  ]

let file_tests =
  [
    ( "scores are saved to scores.txt" >:: fun _ ->
      assert_equal "scores.txt" Leaderboard.default_file ~printer:Fun.id );
    ( "saving then loading gives back the same runs in order" >:: fun _ ->
      with_temp_file (fun path ->
          let runs = [ two_12_rich; five_20; two_15_broke; ten_3; two_0 ] in
          Leaderboard.save path runs;
          assert_entries runs (Leaderboard.load path)) );
    ( "each run is saved as one line: minutes, headlines, cents, name"
    >:: fun _ ->
      with_temp_file (fun path ->
          Leaderboard.save path [ two_12_rich; two_15_broke; ten_3 ];
          assert_equal
            "2,12,1050000,Wyatt\n2,15,-5000,Shreya\n10,3,1000000,Junghoon\n"
            (read_file path) ~printer:Fun.id) );
    ( "lines saved before names were added load as Anonymous" >:: fun _ ->
      with_temp_file (fun path ->
          write_file path "2,12,1050000\n5,20,2000000,Connie\n";
          assert_entries
            [ entry ~name:"Anonymous" Two_min 12 1_050_000; five_20 ]
            (Leaderboard.load path)) );
    ( "a name with a comma or newline is saved as one field" >:: fun _ ->
      with_temp_file (fun path ->
          Leaderboard.save path [ entry ~name:"A,B\nC" Two_min 1 100 ];
          assert_equal "2,1,100,A B C\n" (read_file path) ~printer:Fun.id;
          assert_entries
            [ entry ~name:"A B C" Two_min 1 100 ]
            (Leaderboard.load path)) );
    ( "saving replaces what was in the file" >:: fun _ ->
      with_temp_file (fun path ->
          Leaderboard.save path [ two_12_rich; five_20 ];
          Leaderboard.save path [ ten_3 ];
          assert_entries [ ten_3 ] (Leaderboard.load path);
          Leaderboard.save path [];
          assert_entries [] (Leaderboard.load path)) );
    ( "loading a missing file gives no runs" >:: fun _ ->
      with_missing_file (fun path -> assert_entries [] (Leaderboard.load path))
    );
    ( "loading an empty file gives no runs" >:: fun _ ->
      with_temp_file (fun path -> assert_entries [] (Leaderboard.load path)) );
    ( "malformed lines are skipped and valid lines are kept" >:: fun _ ->
      with_temp_file (fun path ->
          write_file path
            (String.concat "\n"
               [
                 "2,12,1050000,Wyatt";
                 "";
                 "not a score";
                 "2,12";
                 "2,12,1050000,Wyatt,7";
                 "3,12,1050000";
                 "2,twelve,1050000";
                 "2,-1,1050000";
                 "2,12,10500.00";
                 "2,12,99999999999999999999";
                 "2,0x0C,1050000";
                 "2,12,1_050_000";
                 "+2,12,1050000";
                 "2,+12,1050000";
                 "2,12,0x7FFFFFFFFFFFFFFF";
                 "2,12,-";
                 "2,,1050000";
                 "5,20,2000000,Connie";
                 " 10 , 3 , 1000000 , Junghoon \r";
               ]);
          let valid = [ two_12_rich; five_20; ten_3 ] in
          assert_entries valid (Leaderboard.load path)) );
    ( "add_and_save on a missing file starts a new board" >:: fun _ ->
      with_missing_file (fun path ->
          assert_entries [ two_12_rich ]
            (Leaderboard.add_and_save path two_12_rich);
          assert_entries [ two_12_rich ] (Leaderboard.load path)) );
    ( "add_and_save keeps earlier runs and adds the new one last" >:: fun _ ->
      with_temp_file (fun path ->
          Leaderboard.save path [ two_12_poor; five_20 ];
          let expected = [ two_12_poor; five_20; two_15_broke ] in
          assert_entries expected (Leaderboard.add_and_save path two_15_broke);
          assert_entries expected (Leaderboard.load path);
          let expected = expected @ [ ten_3 ] in
          assert_entries expected (Leaderboard.add_and_save path ten_3);
          assert_entries expected (Leaderboard.load path)) );
    ( "add_and_save drops malformed lines and keeps valid runs" >:: fun _ ->
      with_temp_file (fun path ->
          write_file path "2,12,1050000,Wyatt\ngarbage\n5,20,2000000,Connie\n";
          assert_entries
            [ two_12_rich; five_20; ten_3 ]
            (Leaderboard.add_and_save path ten_3);
          assert_equal
            "2,12,1050000,Wyatt\n5,20,2000000,Connie\n10,3,1000000,Junghoon\n"
            (read_file path) ~printer:Fun.id) );
    ( "a file that can't be written: save raises, add_and_save does not"
    >:: fun _ ->
      with_dir (fun dir ->
          assert_raises_sys_error (fun () -> Leaderboard.save dir [ ten_3 ]);
          assert_entries [ ten_3 ] (Leaderboard.add_and_save dir ten_3)) );
  ]

(** [assert_clean expected s] checks that [Leaderboard.clean_name s] is
    [expected]. *)
let assert_clean expected s =
  assert_equal expected (Leaderboard.clean_name s) ~printer:Fun.id

let name_tests =
  [
    ("a plain name is kept" >:: fun _ -> assert_clean "Wyatt" "Wyatt");
    ( "spaces at either end are removed" >:: fun _ ->
      assert_clean "Wyatt Cox" "  Wyatt Cox \t" );
    ( "commas and control characters become spaces" >:: fun _ ->
      assert_clean "A B C D" "A,B\nC\rD" );
    ( "the delete character becomes a space" >:: fun _ ->
      (* "\127" (DEL) is a control character, like newline. *)
      assert_clean "A B" "A\127B" );
    ( "each run of spaces becomes one space" >:: fun _ ->
      assert_clean "Wyatt Cox" "Wyatt, Cox";
      assert_clean "a b" "a   \t\n b" );
    ( "a blank name is Anonymous" >:: fun _ ->
      assert_clean "Anonymous" "";
      assert_clean "Anonymous" "   ";
      assert_clean "Anonymous" ",,," );
    ( "a long name is cut to 20 bytes" >:: fun _ ->
      assert_equal 20 Leaderboard.max_name_length ~printer:string_of_int;
      assert_clean "abcdefghijklmnopqrst" "abcdefghijklmnopqrstuvwxyz";
      assert_clean "abcdefghijklmnopqrst" "abcdefghijklmnopqrst" );
    ( "cutting never splits a UTF-8 character" >:: fun _ ->
      (* "\xc3\xa9" is "é", 2 bytes. "a" then 10 of them is 21 bytes, and the
         last "é" is bytes 19 and 20, so cutting at 20 bytes would split it:
         only 9 fit. 11 of them is 22 bytes, and exactly 10 fit. *)
      let e = "\xc3\xa9" in
      let es n = String.concat "" (List.init n (fun _ -> e)) in
      assert_clean ("a" ^ es 9) ("a" ^ es 10);
      assert_clean (es 10) (es 11) );
    ( "a name cut to end in a space loses that space" >:: fun _ ->
      assert_clean "abcdefghijklmnopqrs" "abcdefghijklmnopqrs tuv" );
  ]

let tests = "Leaderboard" >::: ranking_tests @ file_tests @ name_tests
