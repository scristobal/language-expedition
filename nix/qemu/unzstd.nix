# The part of Zstandard that decompresses, as a small WebAssembly file without
# JavaScript, so that a worker can use it while it answers a disk read.
{ pkgs }:
pkgs.runCommand "unzstd-wasm" { nativeBuildInputs = [ pkgs.emscripten pkgs.python3 ]; } ''
  cp -r ${pkgs.zstd.src} src; chmod -R u+w src; cd src/build/single_file_libs
  python3 combine.py -r ../../lib -x legacy/zstd_legacy.h -o zstddeclib.c zstddeclib-in.c
  export HOME=$TMPDIR EM_CACHE=$TMPDIR/cache
  mkdir $out
  emcc -O3 zstddeclib.c -o $out/unzstd.wasm --no-entry -sSTANDALONE_WASM -sALLOW_MEMORY_GROWTH \
    -sEXPORTED_FUNCTIONS=_malloc,_free,_ZSTD_decompress,_ZSTD_isError
  cp ../../LICENSE $out/zstd-LICENSE
''
