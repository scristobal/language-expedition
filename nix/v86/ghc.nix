# The 32-bit GHC that the GHC team publishes. Building one takes most of an hour.
{ pkgs32 }:
pkgs32.stdenv.mkDerivation rec {
  pname = "ghc-i386-bindist";
  version = "9.12.4";
  src = pkgs32.fetchurl {
    url = "https://downloads.haskell.org/~ghc/${version}/ghc-${version}-i386-deb12-linux.tar.xz";
    sha256 = "1jvb2sypbxkd0v8is5w4y6giwpv59jhc2hah44gdwn6w323zxwll";
  };
  nativeBuildInputs = [ pkgs32.autoPatchelfHook pkgs32.perl ];
  buildInputs = with pkgs32; [ gmp ncurses6 libffi numactl zlib elfutils stdenv.cc.cc.lib ];
  postUnpack = "patchShebangs $sourceRoot";
  # configure and install run the shipped programs, so they need patching first.
  preConfigure = "autoPatchelf . || true";
  dontBuild = true;
  dontStrip = true;
  installFlags = [ "SPHINX_BUILD=NO" ];
  # Profiling and static libraries are only for linking programs. What's left
  # still has the build folder in its search paths from the patching above.
  postInstall = ''
    find $out/lib \( -name '*.p_hi' -o -name '*.p_dyn_hi' -o -name '*.a' -o -name '*_p-ghc*.so' -o -name '*_debug*.so' \) -delete
    find $out -type f \( -name '*.so*' -o -perm -100 \) | while read -r f; do
      if old=$(patchelf --print-rpath "$f" 2>/dev/null) && [[ $old == */build/* ]]; then
        patchelf --set-rpath "$(tr : '\n' <<< "$old" | grep -v '^/build/' | paste -sd: || true)" "$f"
      fi
    done
  '';
}
