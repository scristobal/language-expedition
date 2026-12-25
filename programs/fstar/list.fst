module Main

type item = { name: string; price: int }

let items = [
  { name = "bread"; price = 3 };
  { name = "milk"; price = 2 };
  { name = "apples"; price = 4 };
]

let rec sum (items: list item) : int =
  match items with
  | [] -> 0
  | item :: rest -> item.price + sum rest

let line (name: string) (price: int) : string =
  name ^ ": " ^ string_of_int price ^ "\n"

let main () : FStar.All.ML unit =
  FStar.List.iter (fun item -> FStar.IO.print_string (line item.name item.price)) items;
  FStar.IO.print_string (line "Total" (sum items))
