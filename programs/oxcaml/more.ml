type cake = { mutable slices : int }

(* "unique" means that nobody else has this cake. *)
let give (cake : cake @ unique) =
  Printf.printf "You get %d slices.\n" cake.slices

let () =
  let carrot = { slices = 8 } in
  let lemon = { slices = 6 } in
  give carrot;
  give lemon
