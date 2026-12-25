# The two Rust versions, for 64-bit and 32-bit computers.
{ pkgs }: {
  stable = pkgs.rust-bin.stable."1.100.1".minimal;
  nightly = pkgs.rust-bin.nightly."2026-12-19".minimal;
}
