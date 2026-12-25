# The machine in the page: v86 (an x86 emulator in WebAssembly), a tiny Linux,
# and saved machines that have one or more compilers ready. v86 is 32-bit, so this only covers the
# compilers that have a 32-bit version here. The others run in nix/qemu, which
# is slower and needs a web server that sends two headers.
{ pkgs, pkgs32, tools, cases }:
let
  inherit (pkgs) lib;

  raw = path: hash: pkgs.fetchurl {
    url = "https://raw.githubusercontent.com/copy/v86/3d290f2fcdde31e41a70374fc87fc6ba19bc6849/${path}";
    inherit hash;
  };
  v86 = pkgs.runCommand "v86-0.5.494"
    {
      src = pkgs.fetchurl {
        url = "https://registry.npmjs.org/v86/-/v86-0.5.494.tgz";
        hash = "sha512-ADC7I/RMC7u/FSgYv8d68I3DkL2+drxalZsjMXKqJ/XIbM62KvHvk4mFAjavloQSH0svkFY72EUzg5RM34BQug==";
      };
    } ''
    mkdir $out
    tar xzf $src
    cp package/build/{libv86.js,libv86.mjs,v86.wasm} package/LICENSE $out
    cp ${raw "bios/seabios.bin" "sha256-c+PzWRAuOpmCw1/OmOt80I8YMDrH8bpuv75s3BwkTZg="} $out/seabios.bin
    cp ${raw "bios/vgabios.bin" "sha256-pLwNgMw8oCjHPa+o/uOWuNBUzofr2Kv70xsGtDdgeIA="} $out/vgabios.bin
  '';
  fs2json = raw "tools/fs2json.py" "sha256-VGsM59CxcvqFVYcgkxio1HO85t4j+jJ87rW2wRX9oj8=";
  copyToSha = raw "tools/copy-to-sha256.py" "sha256-e/uUc2r7uXU7be6pIhhO7C+bIFvgIUvF+YZs+ZC/p3w=";

  kernel = import ./kernel.nix { inherit pkgs; };
  ghc = import ./ghc.nix { inherit pkgs32; };
  inherit (import ../rust.nix { pkgs = pkgs32; }) stable nightly;
  par = import ../par.nix { pkgs = pkgs32; rust = stable; };
  # OCaml 5 has no native compiler for 32 bits, so there's none to install.
  ocaml = pkgs32.ocaml.overrideAttrs { installTargets = [ "install" ]; doCheck = false; };
  idris2 = import ./idris2.nix { inherit pkgs32; };
  tsc = pkgs.typescript_7.overrideAttrs (o: {
    env = o.env // { GOARCH = "386"; };
    doCheck = false;
    doInstallCheck = false;
    # Go puts programs for another processor in a folder of their own.
    postInstall = "mv $out/bin/linux_386/tsgo $out/bin/ && rmdir $out/bin/linux_386\n" + o.postInstall;
  });
  effect = tools.tsc-effect.library;
  python = pkgs32.python3Minimal.override { stripBytecode = false; };
  # Only the language and its own library.
  ruby = pkgs32.ruby.override { docSupport = false; opensslSupport = false; gdbmSupport = false; cursesSupport = false; fiddleSupport = false; };
  lua = pkgs32.lua5_4;
  sqlite = pkgs32.sqlite.override { interactive = false; };
  tinycc = pkgs32.tinycc.overrideAttrs { doInstallCheck = false; };
  # The machines leave out packages with headers, so these go in under another name.
  headers = pkgs.runCommand "c-headers" { } "mkdir $out; cp -rL ${lib.getDev pkgs32.stdenv.cc.libc}/include $out/include";
  tcc = "${lib.getBin tinycc}/bin/tcc -nostdinc -isystem ${lib.getLib tinycc}/lib/tcc/include -isystem ${headers}/include";
  goKit = import ../go.nix { inherit pkgs; arch = "386"; };

  rustc = toolchain: "${toolchain}/bin/rustc --edition 2024 --crate-type lib --emit=metadata -Adead_code -Aunused";

  running = import ../run {
    pkgs = pkgs32;
    have = {
      rust = stable; rustNightly = nightly; tsc = "${tsc}/lib/typescript/tsc";
      inherit par ghc ocaml idris2 effect python ruby lua sqlite tcc goKit;
      inherit (pkgs) esbuild;
    };
  };

  # One machine can serve several tools. `paths` go in whole, without following
  # their references to a C compiler: nothing here links a program with one. `warm`
  # names programs in warm/ that load more of a standard library than ours do.
  computers = {
    rust = {
      paths = [ stable par ];
      scripts.rustc = ''${rustc stable} "$1"'';
      scripts.rustc-par = ''${rustc stable} -L dependency=${par} --extern par="$(echo ${par}/libpar-*.rlib)" --extern futures="$(echo ${par}/libfutures-*.rlib)" "$1"'';
    };
    rust-nightly = { paths = [ nightly ]; scripts.rustc-nightly = ''${rustc nightly} "$1"''; };
    haskell = {
      paths = [ ghc ];
      scripts.ghc = ''${ghc}/bin/ghc -v0 -fno-code -Werror=incomplete-patterns "$1"'';
      # There is no C compiler here. GHC only asks it where a library is when it runs
      # a program, and the name itself is a good answer: the loader finds the rest.
      bin.gcc = ''
        for last; do :; done
        case "$*" in *-print-file-name*) echo "$last" ;; *) exit 1 ;; esac
      '';
      memory = 768;
    };
    ocaml = { paths = [ ocaml ]; scripts.ocaml = ''${ocaml}/bin/ocamlc -w +8 -warn-error +8 -c "$1"''; };
    typescript = {
      paths = [ tsc (dirOf effect) ];
      scripts.tsc = ''${tsc}/lib/typescript/tsc --strict --noEmit --skipLibCheck --moduleDetection force "$1"'';
      scripts.tsc-effect = "ln -s ${effect} node_modules\n" + ''${tsc}/lib/typescript/tsc --strict --noEmit --skipLibCheck --target es2022 --module nodenext "$1"'';
    };
    # Small enough to live together, so changing between them takes no time.
    everyday = {
      paths = [ python ruby lua sqlite (lib.getBin tinycc) (lib.getLib tinycc) headers ];
      scripts.python = ''${python}/bin/python3 -c 'import ast, sys; ast.parse(open(sys.argv[1]).read(), sys.argv[1])' "$1"'';
      scripts.javascript = ''${lib.getBin pkgs32.quickjs-ng}/bin/qjsc -m -C -o /dev/null "$1"'';
      scripts.ruby = ''${ruby}/bin/ruby -c "$1"'';
      scripts.lua = ''${lua}/bin/luac -p "$1"'';
      scripts.sql = ''${lib.getBin sqlite}/bin/sqlite3 -batch -bail :memory: < "$1"'';
      scripts.c = ''${tcc} -Wall -c -o main.o "$1"'';
      warm = { python = "python.py"; ruby = "ruby.rb"; c = "c.c"; };
    };
    go = {
      paths = [ goKit ];
      scripts.go = ''${goKit}/bin/compile -p main -importcfg ${goKit}/importcfg -o main.o "$1"'';
      warm.go = "go.go";
      memory = 768;
    };
    idris = { paths = [ idris2 ]; scripts.idris2 = ''${idris2}/bin/idris2 --no-color --check "$1" > log 2>&1; ok=$?; grep -vE '^[0-9]+.[0-9]+: Building' log; exit $ok''; };
  };

  # The scripts that run a program, one to prepare it and one to start it.
  goers = tool: lib.mapAttrs (step: script: pkgs.writeText "${step}-${tool}" "#!/bin/sh\nset -e\n${script}\n") running.programs.${tool};

  root = id: c: pkgs.runCommand "root32-${id}"
    {
      nativeBuildInputs = [ pkgs.python3 pkgs.zstd ];
      closure = pkgs.closureInfo { rootPaths = c.paths ++ [ pkgs32.busybox running.relay ] ++ lib.concatMap (tool: lib.attrValues (goers tool)) (lib.attrNames c.scripts); };
    } ''
    mkdir -p r/{bin,dev,proc,sys,tmp,nix/store} $out/files
    grep -vE -- '-(gcc|gcc-wrapper|binutils|binutils-wrapper|linux-headers|perl|bash-interactive)-[0-9.p]+$|-cargo-[0-9]|-(dev|doc|man|debug)$|-stdenv-|-(build|go)-[a-z0-9-]+$' $closure/store-paths | while read -r p; do cp -a $p r/nix/store/; done
    chmod -R u+w r
    rm -rf r/nix/store/*/share/{doc,man,locale,info} r/nix/store/*/lib/ghc-*/doc
    find r -name '*.so*' -type f -size +5M -exec ${pkgs.binutils}/bin/strip --strip-unneeded {} + || true
    for a in $(${pkgs32.busybox}/bin/busybox --list); do ln -s ${pkgs32.busybox}/bin/busybox r/bin/$a; done
    install -m755 ${./init} r/init
    ln -s ${running.relay}/relay r/bin/relay
    ${lib.concatStrings (lib.mapAttrsToList (tool: script: ''
      install -m755 ${pkgs.writeText "compile-${tool}" "#!/bin/sh\n${script}\n"} r/compile-${tool}
      install -m755 ${(goers tool).build} r/build-${tool}
      install -m755 ${(goers tool).go} r/go-${tool}
    '') c.scripts)}
    ${lib.concatStrings (lib.mapAttrsToList (name: script: "install -m755 ${pkgs.writeText name "#!/bin/sh\n${script}"} r/bin/${name}\n") (c.bin or { }))}
    python3 ${fs2json} --zstd --out $out/fs.json r
    python3 ${copyToSha} r $out/files > /dev/null
    find $out/files -name '*.bin' -print0 | xargs -0 -P $NIX_BUILD_CORES -n 50 zstd -q -10 --rm
    du -sh r $out/files
  '';

  # What the page and the snapshot builder must agree on.
  hardware = c: {
    memory = c.memory or 512;
    cmdline = "console=ttyS0 quiet root=host9p rootfstype=9p rootflags=trans=virtio,version=9p2000.L,cache=loose,msize=262144 ro init=/init mitigations=off tsc=reliable random.trust_cpu=on nokaslr";
  };

  snapshot = id: c: pkgs.runCommand "machine32-${id}"
    {
      nativeBuildInputs = [ pkgs.nodejs pkgs.zstd pkgs.jq ];
      config = builtins.toJSON (hardware c // {
        v86 = "${v86}"; kernel = "${kernel}/bzImage"; root = "${root id c}";
        warm = lib.mapAttrsToList (tool: file: { inherit tool file; code = builtins.readFile (./warm + "/${file}"); }) (c.warm or { });
      });
      passAsFile = [ "config" ];
    } ''
    mkdir $out
    jq --slurpfile l <(cat ${toString (map (tool: cases.${tool}) (lib.attrNames c.scripts))}) '. + {languages: $l}' $configPath > config.json
    node --max-old-space-size=8192 ${./snapshot.mjs} config.json state | tee $out/log
    zstd -q -19 -T$NIX_BUILD_CORES state -o $out/state.zst
    ls -la $out
  '';
in
rec {
  languages = lib.concatMap (c: lib.attrNames c.scripts) (lib.attrValues computers);
  machines = lib.mapAttrs snapshot computers;

  # Everything the page needs, ready for any web server.
  page = pkgs.runCommand "machines32"
    {
      nativeBuildInputs = [ pkgs.jq ];
      index = builtins.toJSON (lib.concatMapAttrs
        (machine: c: lib.mapAttrs (tool: _: hardware c // { inherit machine; }) c.scripts)
        computers);
      passAsFile = [ "index" ];
    } ''
    mkdir -p $out/files
    cp ${v86}/{libv86.js,v86.wasm,seabios.bin,vgabios.bin} $out
    cp ${v86}/LICENSE $out/v86-LICENSE
    cp ${kernel}/bzImage $out
    cp $indexPath index.json
    ${lib.concatStrings (lib.mapAttrsToList (id: c: ''
      mkdir $out/${id}
      cp ${root id c}/fs.json $out/${id}/
      cp ${machines.${id}}/state.zst $out/${id}/
      cp -n ${root id c}/files/* $out/files/ || true
      jq --argjson n $(stat -c %s $out/${id}/state.zst) 'map_values(if .machine == "${id}" then .bytes = $n else . end)' index.json > i && mv i index.json
    '') computers)}
    cp index.json $out/index.json
    du -sh $out $out/*
  '';
}
