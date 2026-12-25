# How a program runs after its compiler said yes. Python and TypeScript don't
# need that yes. Every tool has two scripts, which get the file name as $1 and
# start in its folder:
#   build   turns the file into something that runs, and may be empty
#   go      runs it
# `have` holds the compilers. The 32-bit machines use the same scripts with
# compilers of their own, so whatever they don't have is never looked at.
{ pkgs, have }:
let
  inherit (pkgs) lib;

  # A linker, and the few files that every C program is linked with. This does
  # what gcc does with its 60 MB, without the wrapper scripts that take seconds
  # in an emulated computer.
  libc = pkgs.stdenv.cc.libc;
  gcc = pkgs.stdenv.cc.cc;
  loader = "$(echo ${libc}/lib/ld-linux*.so.2)";
  binutils = pkgs.binutils-unwrapped;
  kit = pkgs.runCommand "link-kit" { nativeBuildInputs = [ pkgs.patchelf ]; } ''
    mkdir -p $out/lib
    cp ${binutils}/bin/ld.bfd $out/ld
    cp ${lib.getLib binutils}/lib/lib{bfd,ctf,sframe}*.so* $out/lib
    chmod -R u+w $out
    for f in $out/ld $out/lib/*.so*; do patchelf --set-rpath $out/lib:${lib.makeLibraryPath [ pkgs.zlib pkgs.zstd pkgs.jansson libc ]} $f; done
    cp ${libc}/lib/crt{1,i,n}.o $(find ${gcc}/lib/gcc -name crtbegin.o -o -name crtend.o | grep -v '/32/') $out/lib
    cp ${libc}/lib/libc_nonshared.a $out/lib/nonshared
    echo "GROUP ( ${libc}/lib/libc.so.6 $out/lib/nonshared AS_NEEDED ( ${loader} ) )" > $out/lib/libc.so
    echo "INPUT ( ${libc}/lib/libm.so.6 )" > $out/lib/libm.so
    for l in util rt pthread dl; do echo "INPUT ( ${libc}/lib/libc.so.6 )" > $out/lib/lib$l.so; done
    echo "INPUT ( ${lib.getLib gcc}/lib/libgcc_s.so.1 )" > $out/lib/libgcc_s.so
    echo "-dynamic-linker ${loader} -L$out/lib -rpath ${libc}/lib:${lib.getLib gcc}/lib $out/lib/crt1.o $out/lib/crti.o $out/lib/crtbegin.o $out/lib/crtend.o $out/lib/crtn.o" > $out/arguments
  '';

  rust = toolchain: flags: {
    build = ''
      ${toolchain}/bin/rustc --edition 2024 -Awarnings -C debuginfo=0 -C strip=debuginfo -C codegen-units=1 -C relocation-model=static \
        -C linker=${kit}/ld -C linker-flavor=ld -C link-args="$(cat ${kit}/arguments)" ${flags} -o prog "$1"
    '';
    go = "exec ./prog";
  };

  quickjs = lib.getBin pkgs.quickjs-ng;
  js = "exec ${quickjs}/bin/qjs --std -I ${./prelude.js}";
  # The Effect library as one file. QuickJS looks for "effect" in the current folder.
  effectFile = pkgs.runCommand "effect.js" { nativeBuildInputs = [ have.esbuild ]; } ''
    ln -s ${have.effect} node_modules
    echo 'export * from "effect"' > in.js
    esbuild in.js --bundle --format=esm --platform=neutral --main-fields=module,main --conditions=import --minify-whitespace --outfile=$out
  '';
  typescript = before: {
    # Its complaints were shown before. It writes JavaScript anyway.
    build = ''
      ${before}
      ${have.tsc} --skipLibCheck --target es2022 --module es2022 --moduleResolution bundler --outDir out "$1" > /dev/null || true
    '';
    go = ''${js} -m "out/''${1%.ts}.js"'';
  };

  # Linked into every C program: print line by line.
  lines = pkgs.writeText "lines.c" ''
    #include <stdio.h>
    __attribute__((constructor)) static void lines(void) { setvbuf(stdout, 0, _IOLBF, 0); }
  '';

  haskell = ghc: { build = ""; go = ''exec ${ghc}/bin/ghc -v0 -w -ignore-dot-ghci -e main "$1"''; };

  # Runs the class that has a main method.
  jvm = java: options: classpath: ''
    cd out
    class=$(find . -name '*.class' ! -name '*$*' -exec ${pkgs.gnugrep}/bin/grep -laP '\x01\x00\x04main' {} + | head -n 1)
    [ -n "$class" ] || { echo "None of these classes has a main method."; exit 1; }
    class=''${class#./}; class=''${class%.class}
    exec ${java}/bin/java -XX:TieredStopAtLevel=1 -XX:+UseSerialGC -XX:-UsePerfData -Xmx256m ${options} -cp ".${classpath}" "$(echo "$class" | tr / .)"
  '';
  # Java checks every class of Scala's library again at each start. Without that,
  # programs start a quarter faster.
  trust = "-XX:+UnlockDiagnosticVMOptions -XX:-BytecodeVerificationRemote";
  # The compiler already wrote classes when it checked this same program.
  classes = ''[ -d out ] || compile "$1"'';

  # F* writes OCaml. Its library for that comes with bytecode. This is that and
  # everything it needs, in one folder.
  fstarLibrary = pkgs.runCommand "fstar-library" { nativeBuildInputs = [ have.fstarOcaml.findlib have.fstarOcaml.ocaml ]; buildInputs = [ have.fstar ] ++ have.fstar.propagatedBuildInputs; } ''
    mkdir $out
    for d in $(ocamlfind query -r -predicates byte fstar.lib); do cp -n $d/*.cmi $d/dll*.so $out 2> /dev/null || true; done
    cp -n $(find $buildInputs -name 'dll*.so') $out || true
    for a in $(ocamlfind query -r -predicates byte -a-format fstar.lib); do cp -n $a $out; basename $a; done | tr '\n' ' ' > $out/arguments
    chmod -R u+w $out
  '';
in
{
  # Passes on what a program prints, and can stop it.
  relay = pkgs.runCommandCC "relay" { } "mkdir $out; $CC -O2 -Wall -Werror ${./relay.c} -o $out/relay";
  programs = {
    rustc = rust have.rust "";
    rustc-nightly = rust have.rustNightly "";
    rustc-par = rust have.rust ''-L dependency=${have.par} --extern par="$(echo ${have.par}/libpar-*.rlib)" --extern futures="$(echo ${have.par}/libfutures-*.rlib)"'';
    flux = rust have.rustFlux "-Zcrate-attr='feature(register_tool)' -Zcrate-attr='register_tool(flux)' -Zcrate-attr='register_tool(flux_rs)'";

    ghc = haskell have.ghc;
    # The conditions were checked, and to GHC itself they are comments.
    liquid-haskell = {
      build = ''mkdir -p go; sed 's/-fplugin=LiquidHaskell//' "$1" > "go/$1"'';
      go = ''cd go; ${(haskell have.haskell).go}'';
    };

    ocaml = { build = ''${have.ocaml}/bin/ocamlc -w -a -o prog "$1"''; go = "exec ${have.ocaml}/bin/ocamlrun ./prog"; };
    oxcaml = { build = ''${have.oxcaml}/bin/ocamlc -w -a -o prog "$1"''; go = "exec ${have.oxcaml}/bin/ocamlrun ./prog"; };
    fstar = {
      build = ''
        [ -e "$1.checked" ] || ${have.fstar}/bin/fstar.exe --cache_checked_modules "$1" > log || { cat log; exit 1; }
        ${have.fstar}/bin/fstar.exe --codegen OCaml --custard_main "''${1%.fst}.main" --odir . "$1" > log || { cat log; exit 1; }
        ${have.fstarOcaml.ocaml}/bin/ocamlc -w -a -I ${fstarLibrary} $(cat ${fstarLibrary}/arguments) -o prog Custard.ml
      '';
      go = "exec ${have.fstarOcaml.ocaml}/bin/ocamlrun -I ${fstarLibrary} ./prog";
    };

    tsc = typescript "";
    tsc-effect = typescript "ln -sfn ${have.effect} node_modules; ln -sf ${effectFile} effect";
    pyright = { build = ""; go = ''exec ${have.python}/bin/python3 -uB "$1"''; };

    javac = { build = classes; go = jvm have.jdk "" ""; };
    scalac = { build = classes; go = jvm have.scalaJdk trust ":${have.scala}/lib/scala.jar"; };
    scalac-iron = { build = classes; go = jvm have.scalaJdk trust ":${have.scala}/lib/scala.jar:${have.iron}"; };

    swiftc = {
      build = ''
        ${have.swift}/bin/swiftc -module-cache-path "$PWD/cache" $(${pkgs.gnugrep}/bin/grep -q '@main' "$1" && echo -parse-as-library) -suppress-warnings -module-name Program -c -o prog.o "$1"
        l=$(echo ${have.swiftLibraries}/lib/swift/linux)
        ${kit}/ld -o prog $(cat ${kit}/arguments) "$l/x86_64/swiftrt.o" prog.o -L"$l" -rpath "$l" \
          -lswiftSwiftOnoneSupport -lswiftCore -lswift_Concurrency -lswift_StringProcessing -lgcc_s -lm -lc
      '';
      go = "exec ./prog";
    };
    gnat = { build = ''${have.gnat}/bin/gnatmake -q -o prog "$1" -bargs -shared''; go = "exec ./prog"; };

    # Languages that need no compiler first, or a very quick one. What they print
    # should show up line by line, also when nobody watches a terminal.
    python = { build = ""; go = ''exec ${have.python}/bin/python3 -uB "$1"''; };
    javascript = { build = ""; go = ''${js} -m "$1"''; };
    ruby = { build = ""; go = ''exec ${have.ruby}/bin/ruby --disable-gems -r${pkgs.writeText "sync.rb" "$stdout.sync = true"} "$1"''; };
    lua = { build = ""; go = ''exec ${have.lua}/bin/lua -e 'io.stdout:setvbuf("line")' "$1"''; };
    sql = { build = ""; go = ''exec ${have.sqlite}/bin/sqlite3 -batch -bail -table :memory: < "$1"''; };
    c = { build = ''${have.tcc} -Wall -o prog "$1" ${lines} -lm''; go = "exec ./prog"; };
    go = {
      build = ''
        ${have.goKit}/bin/compile -p main -importcfg ${have.goKit}/importcfg -pack -o main.a "$1"
        ${have.goKit}/bin/link -importcfg ${have.goKit}/importcfg -s -w -o prog main.a
      '';
      go = "exec ./prog";
    };

    lean = { build = ""; go = ''exec ${have.lean}/bin/lean --run "$1"''; };
    futhark = { build = ""; go = ''exec ${have.futhark}/bin/futhark eval -w -f "$1" main''; };
    idris2 = { build = ''${have.idris2}/bin/idris2 --no-color --cg node -o prog.js "$1"''; go = ''${js} -e 'require("build/exec/prog.js")' ''; };
    agda = { build = ''${have.agda}/bin/agda --js "$1" > log || { cat log; exit 1; }''; go = ''${js} -e "require('jAgda.''${1%.agda}')"''; };
    effekt = { build = classes; go = ''${js} -e "require('out/''${1%.effekt}').main()"''; };
    # Koka compiles its library again in every new folder, so the machines have
    # one that's ready, in /tmp/koka.
    koka = {
      build = ''
        folder=.koka; [ -e /tmp/koka ] && folder=/tmp/koka
        ${have.koka}/bin/koka --target=jsnode --verbose=0 --console=raw --builddir=$folder "$1"
        ls -t $folder/*/js*/"''${1%.kk}__main.mjs" | head -n 1 > entry
      '';
      go = ''${js} -m "$(cat entry)"'';
    };
    dafny = {
      build = ''translate "$1"'';
      go = ''exec ${have.python}/bin/python3 -uB "''${1%.dfy}-py/__main__.py"'';
    };
  };
}
