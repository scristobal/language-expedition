# What QEMU links against, compiled to WebAssembly. The flags have to match QEMU's.
{ pkgs, flags }:
let
  inherit (pkgs) lib;
  emscripten = pkgs.emscripten;
  # Emscripten builds its own C library on first use and wants to keep it. Doing
  # that once here saves doing it again for every library.
  cache = pkgs.runCommand "emscripten-cache" { nativeBuildInputs = [ emscripten ]; } ''
    export HOME=$TMPDIR EM_CACHE=$TMPDIR/cache
    cp -r ${emscripten}/share/emscripten/cache $EM_CACHE; chmod -R u+w $EM_CACHE
    echo 'int main(void) { return 0; }' > a.c; echo 'int main() { return 0; }' > a.cc
    emcc ${flags} a.c -o a.js; em++ ${flags} a.cc -o b.js
    emcc ${flags} -sASYNCIFY=1 -sPROXY_TO_PTHREAD=1 -sFORCE_FILESYSTEM a.c -o c.js
    cp -r $EM_CACHE $out
  '';
  setup = ''
    export HOME=$TMPDIR EM_CACHE=$TMPDIR/cache
    cp -r ${cache} $EM_CACHE; chmod -R u+w $EM_CACHE
    export CFLAGS="${flags}" CXXFLAGS="${flags}"
  '';
  build = args: pkgs.stdenvNoCC.mkDerivation (args // {
    nativeBuildInputs = [ emscripten pkgs.pkg-config pkgs.python3 ] ++ args.nativeBuildInputs or [ ];
    preConfigure = setup + args.preConfigure or "";
    enableParallelBuilding = true;
    dontStrip = true;
    dontFixup = true;
  });
  list = lib.concatMapStringsSep ", " (f: "'${f}'") (lib.splitString " " flags);
  mesonCross = pkgs.writeText "cross.meson" ''
    [host_machine]
    system = 'emscripten'
    cpu_family = 'wasm64'
    cpu = 'wasm64'
    endian = 'little'
    [binaries]
    c = 'emcc'
    cpp = 'em++'
    ar = 'emar'
    ranlib = 'emranlib'
    pkgconfig = ['pkg-config', '--static']
    [built-in options]
    c_args = [${list}, '-Wno-incompatible-function-pointer-types']
    cpp_args = [${list}]
    c_link_args = [${list}]
    cpp_link_args = [${list}]
  '';
in
rec {
  inherit cache setup;
  zlib = build {
    name = "zlib-wasm"; inherit (pkgs.zlib) src;
    configurePhase = "runHook preConfigure; emconfigure ./configure --prefix=$out --static";
    buildPhase = "emmake make -j$NIX_BUILD_CORES libz.a";
    installPhase = "mkdir -p $out/{lib/pkgconfig,include}; cp libz.a $out/lib; cp zlib.h zconf.h $out/include; cp zlib.pc $out/lib/pkgconfig";
  };
  ffi = build {
    name = "libffi-wasm"; inherit (pkgs.libffi) src;
    configurePhase = "runHook preConfigure; emconfigure ./configure --host=wasm64-unknown-linux --prefix=$out --enable-static --disable-shared --disable-dependency-tracking --disable-builddir --disable-multi-os-directory --disable-raw-api --disable-docs";
    buildPhase = "emmake make -j$NIX_BUILD_CORES";
    installPhase = "emmake make install SUBDIRS=include; ls $out/lib || true";
  };
  pcre2 = build {
    name = "pcre2-wasm"; inherit (pkgs.pcre2) src;
    configurePhase = "runHook preConfigure; emconfigure ./configure --host=wasm32-unknown-emscripten --prefix=$out --enable-static --disable-shared --disable-jit";
    buildPhase = "emmake make -j$NIX_BUILD_CORES libpcre2-8.la";
    installPhase = "emmake make install-libLTLIBRARIES install-includeHEADERS install-nodist_includeHEADERS install-pkgconfigDATA";
  };
  glib = build {
    name = "glib-wasm"; inherit (pkgs.glib) src;
    nativeBuildInputs = [ pkgs.meson pkgs.ninja pkgs.gettext ];
    # Emscripten's C library lacks this one, and glib insists on it.
    preConfigure = ''
      echo 'int res_query(const char *n, int c, int t, unsigned char *d, int l) { return -1; }' > res_query.c
      mkdir -p $TMPDIR/stub; emcc $CFLAGS -c res_query.c -o $TMPDIR/stub/r.o; emar rcs $TMPDIR/stub/libresolv.a $TMPDIR/stub/r.o
      export PKG_CONFIG_PATH=${zlib}/lib/pkgconfig:${ffi}/lib/pkgconfig:${pcre2}/lib/pkgconfig EM_PKG_CONFIG_PATH=${zlib}/lib/pkgconfig:${ffi}/lib/pkgconfig:${pcre2}/lib/pkgconfig
      patchShebangs .
      # QEMU never calls this one.
      sed -i 's|^ *#error "g_unix_fd_query_path() not supported on this platform"|  g_set_error_literal (error, G_FILE_ERROR, G_FILE_ERROR_NOSYS, "not supported"); return NULL;|' glib/glib-unix.c
    '';
    configurePhase = ''
      runHook preConfigure
      sed "s|c_link_args = \[|c_link_args = ['-L$TMPDIR/stub', |" ${mesonCross} > cross.meson
      meson setup _build --prefix=$out --cross-file=cross.meson --default-library=static --buildtype=release --wrap-mode=nodownload \
        -Dselinux=disabled -Dxattr=false -Dlibmount=disabled -Dnls=disabled -Dtests=false -Dintrospection=disabled \
        -Dglib_debug=disabled -Dglib_assert=false -Dglib_checks=false -Ddocumentation=false -Dman-pages=disabled \
        || { grep -m3 -B4 -A12 "error:" _build/meson-logs/meson-log.txt; exit 1; }
      # Found while configuring, missing when linking.
      sed -i -E '/#define HAVE_POSIX_SPAWN 1/d; /#define HAVE_PTHREAD_GETNAME_NP 1/d' _build/config.h
    '';
    buildPhase = "ninja -C _build -k 0 -j$NIX_BUILD_CORES";
    installPhase = "meson install -C _build; cp $TMPDIR/stub/libresolv.a $out/lib";
  };
}
