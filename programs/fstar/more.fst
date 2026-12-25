module Main

// The type of guests rules out zero, so this can't go wrong.
let share (cake: int) (guests: int{guests <> 0}) : int =
  cake / guests

let main () : FStar.All.ML unit =
  FStar.IO.print_string (string_of_int (share 12 4) ^ "\n")
