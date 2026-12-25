# QEMU as WebAssembly: a 64-bit PC that runs in a browser tab. Upstream QEMU can do
# this with an interpreter. The patch adds the part that makes it fast.
{ pkgs }:
let
  # MEMORY64=2 keeps 64-bit code but addresses it like 32-bit WebAssembly, which
  # every browser runs, and faster. The price is a limit of 4 GB in total.
  flags = "-O3 -pthread -m64 -sMEMORY64=2";
  libraries = import ./libraries.nix { inherit pkgs flags; };
  inherit (libraries) zlib ffi pcre2 glib;
  inherit (pkgs) lib;
  # Asyncify lets QEMU's functions pause, which makes them slower. These translate
  # guest code or look something up, and never have to wait for a device.
  neverPause = [
    "tb_gen_code" "tcg_gen_*" "tcg_out*" "tcg_wasm_*" "tcg_op_*" "tcg_reg_*" "tcg_temp_*" "tcg_emit_*" "tcg_constant_*" "tcg_func_start"
    "liveness_*" "la_*" "temp_*" "fold_*" "init_ts_info" "finish_*" "gen_*" "do_gen_*" "disas_*" "decode_*" "i386_tr_*" "translator_*"
    "linked_buf_*" "write_mod*" "compile_pending" "qht_lookup*" "qht_insert*" "tb_lookup*" "tb_htable_lookup" "tb_link_page" "tb_page_*"
    "helper_lookup_tb_ptr" "get_page_addr_code*" "x86_get_tb_cpu_state" "mmu_translate" "x86_cpu_tlb_fill" "tlb_*" "probe_access*"
    "g_hash_table_*" "g_tree_*" "g_malloc*" "g_free" "g_realloc"
  ];
  # Emscripten gives a thread 64 KB, and nothing notices when QEMU needs more. That
  # made about half of all cold boots crash.
  stack = "2MB";
  devices = pkgs.writeText "browser.mak" ''
    CONFIG_MICROVM=y
    CONFIG_VIRTIO_BLK=y
    CONFIG_VIRTIO_SERIAL=y
    CONFIG_VIRTIO_RNG=y
  '';
in
pkgs.stdenvNoCC.mkDerivation {
  pname = "qemu-wasm";
  inherit (pkgs.qemu) version src;
  patches = [ ./wasm-tcg.patch ./wasm-tcg-faster.patch ];
  passthru = { inherit libraries; };
  nativeBuildInputs = (with pkgs; [ emscripten pkg-config meson ninja flex bison perl pkgs.glib.dev ])
    ++ (with pkgs.python3Packages; [ python distlib packaging pip setuptools wheel ]);
  depsBuildBuild = [ pkgs.stdenv.cc ];
  postPatch = ''
    cp -r ${pkgs.dtc.src} subprojects/dtc; chmod -R u+w subprojects/dtc; sed -i "/subdir('tests')/d" subprojects/dtc/meson.build
    patchShebangs scripts python target tcg subprojects/keycodemapdb
    cp ${devices} configs/devices/x86_64-softmmu/browser.mak
    sed -i "s/-sTOTAL_MEMORY=2GB/-sTOTAL_MEMORY=3GB/g; s/'-sASYNCIFY=1'/'-sASYNCIFY=1','-sSTACK_SIZE=${stack}','-sASYNCIFY_REMOVE=${lib.concatStringsSep "" (lib.intersperse "," neverPause)}'/g" configs/meson/emscripten.txt
    grep -q 'STACK_SIZE=${stack}.*ASYNCIFY_REMOVE' configs/meson/emscripten.txt
  '';
  dontUpdateAutotoolsGnuConfigScripts = true;
  dontUseMesonConfigure = true;
  dontUseNinjaBuild = true;
  dontUseNinjaInstall = true;
  configurePhase = ''
    ${libraries.setup}
    export PKG_CONFIG_PATH=${zlib}/lib/pkgconfig:${ffi}/lib/pkgconfig:${pcre2}/lib/pkgconfig:${glib}/lib/pkgconfig
    export EM_PKG_CONFIG_PATH=$PKG_CONFIG_PATH CPATH=${ffi}/include LDFLAGS="-L${glib}/lib -L${zlib}/lib"
    mkdir build; cd build
    # QEMU looks for the macro EMSCRIPTEN, which Emscripten 6 no longer sets.
    emconfigure ../configure --cc="emcc -DEMSCRIPTEN" --cxx="em++ -DEMSCRIPTEN" --cpu=wasm64 --enable-wasm64-32bit-address-limit --static --disable-tools --disable-docs \
      --disable-download --without-default-features --enable-system --enable-tcg --enable-fdt=internal --disable-pixman --disable-pie \
      --target-list=x86_64-softmmu --without-default-devices --with-devices-x86_64=browser --disable-werror \
      || { tail -n 40 meson-logs/meson-log.txt; tail -n 25 config.log; exit 1; }
  '';
  buildPhase = "emmake ninja -k 0 -j$NIX_BUILD_CORES qemu-system-x86_64.js";
  installPhase = ''
    mkdir -p $out; cp qemu-system-x86_64.js qemu-system-x86_64.wasm $out; cp ../scripts/run-emscripten.mjs $out
    cp ../pc-bios/{qboot.rom,linuxboot_dma.bin} $out
    # Emscripten 6 ends a thread when one of its coroutines is resumed. Emscripten 4,
    # which the patch was written for, didn't.
    substituteInPlace $out/qemu-system-x86_64.js --replace-fail 'return callUserCallback(func)' 'return func()'
  '';
  dontStrip = true;
  dontFixup = true;
}
