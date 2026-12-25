# The par crate (session types), compiled for the rustc that will use it.
{ pkgs, rust }:
(pkgs.makeRustPlatform { cargo = rust; rustc = rust; }).buildRustPackage {
  pname = "par-rlibs";
  version = "0.3.10";
  src = ./par;
  cargoLock.lockFile = ./par/Cargo.lock;
  postPatch = "mkdir -p src && echo 'pub use par;' > src/lib.rs";
  doCheck = false;
  # The library itself is unused; its compiled dependencies are the point.
  buildPhase = "cargo build --release --offline --lib --target-dir built";
  installPhase = ''
    mkdir -p $out
    find built -name '*.rlib' -o -name '*.rmeta' -o -name '*.so' | xargs cp -t $out
    test -n "$(find $out -name 'libpar-*.rlib')"
  '';
  dontFixup = true;
}
