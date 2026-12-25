// Whoever calls this has to prove that there are guests.
method Share(cake: int, guests: int) returns (each: int)
  requires guests > 0
  ensures each == cake / guests
{
  each := cake / guests;
}

method Main() {
  var each := Share(12, 4);
  print "Everybody gets ", each, " slices.\n";
}
