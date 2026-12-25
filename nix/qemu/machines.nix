# The 64-bit machines for the page: one disk, and per language the memory of a
# machine that just ran the page's programs. `without` are the languages that have
# a 32-bit machine.
{ pkgs, tools, cases, without }:
let
  inherit (pkgs) lib;
  ids = lib.subtractLists without (lib.attrNames cases);
  kernel = import ./kernel.nix { inherit pkgs; };
  qemu = import ./default.nix { inherit pkgs; };
  disk = import ./disk.nix { inherit pkgs tools ids; };
  # In megabytes. WebAssembly can address 2 GB here, and QEMU needs some too.
  memory = 1024;
  machine = [ "-cpu" "max" "-M" "microvm,acpi=off" "-m" (toString memory) "-nodefaults" "-no-reboot" "-display" "none" ];
  tooling = [ pkgs.python3 pkgs.zstd pkgs.jq ];
  state = id: pkgs.runCommand "machine64-${id}" { nativeBuildInputs = tooling; } ''
    mkdir -p $out
    jq -s add ${cases.${id}} ${pkgs.writeText "${id}.json" (builtins.toJSON {
      inherit machine; disk = "${disk}"; kernel = "${kernel}/bzImage"; qemu = "${pkgs.qemu}/bin/qemu-system-x86_64";
      cmdline = "console=ttyS0 quiet root=/dev/vda rootfstype=erofs ro init=/init random.trust_cpu=on nokaslr panic=-1";
    })} > config.json
    python3 ${./snapshot.py} config.json state | tee $out/log
    python3 ${./chunks.py} state $out ${id} 8
  '';
in
rec {
  states = lib.genAttrs ids state;
  # Everything the page needs for them. The pieces are links, to not have them twice.
  page = pkgs.runCommand "machines64" { nativeBuildInputs = [ pkgs.jq ]; } ''
    mkdir -p $out/parts
    cp ${qemu}/{qemu-system-x86_64.js,qemu-system-x86_64.wasm,qboot.rom,linuxboot_dma.bin} ${import ./unzstd.nix { inherit pkgs; }}/* $out
    cp ${pkgs.writeText "NOTICE" ''
      qemu-system-x86_64.wasm is QEMU ${pkgs.qemu.version}, under the GNU General Public License, version 2
      (https://www.qemu.org). It was built from the official source with the patches in
      nix/qemu. The largest one is the WebAssembly code generator by Kohei Tokunaga
      (https://github.com/ktock/qemu-wasm). The compilers on the disk have their own licences.
    ''} $out/NOTICE
    echo '{}' > index.json
    for d in ${pieces} ${lib.concatMapStringsSep " " (id: "${states.${id}}") ids}; do
      ln -sf $d/*.json $out
      find $d/parts -name '*.zst' -print0 | xargs -0 ln -sf -t $out/parts
    done
    for id in ${toString ids}; do
      jq --arg id $id --argjson bytes $(jq .packed $out/$id.json) --argjson args '${builtins.toJSON machine}' '.[$id] = {pc: {machine: $id, $args, $bytes}}' index.json > i; mv i index.json
    done
    cp index.json $out
    du -shL $out
  '';
  pieces = pkgs.runCommand "disk64-pieces" { nativeBuildInputs = tooling; } "mkdir $out; python3 ${./chunks.py} ${disk} $out disk 1";
}
