let items = [ ("bread", 3); ("milk", 2); ("apples", 4) ]

let total = List.fold_left (fun sum (_, price) -> sum + price) 0 items

let () =
  List.iter (fun (name, price) -> Printf.printf "%s: %d\n" name price) items;
  Printf.printf "Total: %d\n" total
