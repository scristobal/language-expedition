# The disk of the 64-bit machines: every compiler in `ids` with the packages it
# needs, without what no compiler opens. The machines are saved after running the
# page's programs on this disk, so a file that is missed stops the build there.
{ pkgs, tools, ids }:
let
  inherit (pkgs) lib;
  busybox = pkgs.pkgsStatic.busybox;
  chosen = map (id: tools.${id}) ids;
  # The commands of a language, from its warm version if it has one.
  best = t: if t.warm != null then t.warm else t;
  inherit (import ../run { inherit pkgs; have = { }; }) relay;
  closure = pkgs.closureInfo { rootPaths = [ busybox relay ] ++ lib.concatMap (t: [ (best t).check (best t).run ] ++ lib.optional (t.warm != null && t.warm.start != null) t.warm.start) chosen; };
  # Whole packages: documentation, debuggers, build tools and compilers that only built others.
  packages = lib.concatStringsSep "|" [
    ".*-doc" ".*-man" "lldb-.*" "llvm-2.*" "clang-2.*" "rustc-dev-.*" "rust-src-.*" "llvm-tools-.*" "cargo-.*" "dotnet-sdk-.*"
    "gnat-bootstrap-.*" "ocaml5.*-dev" "python3-3.*" "perl-5.*" "perl5.*" "cmake-.*" "libtapi-.*" "swiftpm-.*" "swift-build-.*" "swift-syntax-.*"
    "sourcekit-lsp-.*" "swift-tools-protocols-.*" "compiler-rt-.*" "iso-codes-.*" "gtk.*" ".*-npm"
  ];
  # Files: static and profiling libraries, debug information, translations.
  files = lib.concatStringsSep "|" [
    ".*\\.(a|cmt|cmti|ilean|p_hi|p_dyn_hi|p_o|jmod|html|mo|byte|hie|js\\.map)" ".*/share/(doc|man|info|locale)/.*"
    ".*-lean4-[^/]*/(src|lib/lean/(Lean|Lake))/.*" ".*/ghc-iserv[^/]*" ".*-(oxcaml|ocaml)-[^/]*/bin/(ocaml|ocamldebug|ocamldoc|ocamlnat|ocamlopt|ocamlj)(\\.opt)?" ".*-(oxcaml|ocaml)-[^/]*/compiler-libs/.*\\.cma"
    ".*/libHS[^/]*_p-ghc[^/]*\\.so" ".*/(cc1plus|lto1|lto-dump)" ".*/scala-cli\\.jar" ".*/libsourcekitd[^/]*" ".*/openjdk/lib/src\\.zip"
  ];
in
pkgs.runCommand "disk64" { nativeBuildInputs = [ pkgs.erofs-utils pkgs.util-linux ]; passthru = { inherit closure; }; } ''
  mkdir -p r/{nix/store,bin,dev,proc,sys,tmp,etc,usr/bin,tools}
  grep -vE '^/nix/store/[a-z0-9]{32}-(${packages})$' ${closure}/store-paths | xargs -I% -P8 cp -a % r/nix/store/
  chmod -R u+w r/nix/store
  find r/nix/store -regextype posix-extended -type f -regex '${files}' ! -name libgcc.a ! -name libgcc_eh.a ! -name libc_nonshared.a -delete
  hardlink -q r/nix/store # some packages contain copies of others

  for a in $(${busybox}/bin/busybox --list); do ln -s ${busybox}/bin/busybox r/bin/$a; done
  ln -s ${pkgs.coreutils}/bin/env r/usr/bin/env; echo 'root:x:0:0::/tmp:/bin/sh' > r/etc/passwd
  ${lib.concatMapStrings (t: ''
    mkdir r/tools/${t.id}
    ln -s ${(best t).check}/bin/check-${t.id} r/tools/${t.id}/check
    ln -s ${(best t).run}/bin/run-${t.id} r/tools/${t.id}/run
    ${lib.optionalString (t.warm != null && t.warm.start != null) "ln -s ${t.warm.start} r/tools/${t.id}/start"}
  '') chosen}
  ln -s ${relay}/relay r/bin/relay
  cp ${./init} r/init; chmod +x r/init
  du -sh r | sed 's/r$/on the disk/'
  mkfs.erofs -T0 --all-root -b4096 $out r
''
