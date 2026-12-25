# Idris 2 for 32 bits. Version 0.8.0 has one bracket too many in a line that
# only 32-bit machines compile. gcc instead of clang saves building LLVM.
{ pkgs32 }:
let
  fixTypo = package: package.overrideAttrs (o: {
    postPatch = (o.postPatch or "") + ''
      sed -i 's/(idris2_mkInt32_Boxed(x)))$/(idris2_mkInt32_Boxed(x))/' support/refc/memoryManagement.h
    '';
  });
  newScope = scope: pkgs32.newScope (scope // {
    clang = pkgs32.stdenv.cc;
    libidris2_support = fixTypo scope.libidris2_support;
    idris2-unwrapped = fixTypo scope.idris2-unwrapped; # builds the libraries
  });
  original = pkgs32.callPackage "${pkgs32.path}/pkgs/by-name/id/idris2/package.nix" { inherit newScope; };
in
(fixTypo original.unwrapped).withPackages (_: [ ])
