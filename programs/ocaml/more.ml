type shape =
  | Circle of float
  | Square of float

(* No types here, but OCaml knows them all. *)
let area = function
  | Circle radius -> Float.pi *. radius *. radius
  | Square side -> side *. side

let () =
  Printf.printf "%.2f\n" (area (Square 3.));
  Printf.printf "%.2f\n" (area (Circle 1.))
