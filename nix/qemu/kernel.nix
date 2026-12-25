# A 64-bit Linux with only what the machine in the page has: serial ports, virtio
# disks and nothing on PCI. Everything is built in, so there is no initrd.
{ pkgs }:
let on = pkgs.writeText "config" (pkgs.lib.concatMapStrings (o: "CONFIG_${o}=y\n") (pkgs.lib.splitString " " (pkgs.lib.concatStringsSep " " [
  "64BIT SMP PRINTK TTY SERIAL_8250 SERIAL_8250_CONSOLE VIRTIO_MENU VIRTIO VIRTIO_MMIO VIRTIO_MMIO_CMDLINE_DEVICES"
  "BLOCK BLK_DEV VIRTIO_BLK HW_RANDOM HW_RANDOM_VIRTIO MISC_FILESYSTEMS EROFS_FS OVERLAY_FS"
  "NET UNIX INET BINFMT_ELF BINFMT_SCRIPT PROC_FS PROC_SYSCTL SYSFS CGROUPS"
  "DEVTMPFS DEVTMPFS_MOUNT TMPFS TMPFS_POSIX_ACL SHMEM FUTEX FUTEX_PI EPOLL EVENTFD SIGNALFD TIMERFD POSIX_TIMERS HIGH_RES_TIMERS AIO IO_URING"
  "MULTIUSER FILE_LOCKING INOTIFY_USER ADVISE_SYSCALLS MEMBARRIER RSEQ SYSVIPC POSIX_MQUEUE NO_HZ_IDLE X86_X2APIC CC_OPTIMIZE_FOR_PERFORMANCE"
]))); in
pkgs.stdenv.mkDerivation {
  pname = "kernel64";
  inherit (pkgs.linux) version src;
  nativeBuildInputs = with pkgs; [ flex bison bc perl elfutils openssl python3 xz ];
  hardeningDisable = [ "all" ];
  # QEMU serves the disk from another thread. In WebAssembly ordinary reads and
  # writes promise nothing about their order there, unlike on a real PC, and fences
  # everywhere would be slow. So the driver asks for the fences that it needs.
  postPatch = ''
    patchShebangs scripts
    substituteInPlace include/linux/virtio_ring.h --replace-fail 'dma_rmb()' 'rmb()' --replace-fail 'dma_wmb()' 'wmb()'
    substituteInPlace drivers/virtio/virtio_mmio.c --replace-fail 'true, true, ctx' 'false, true, ctx'
  '';
  configurePhase = ''
    make ARCH=x86_64 tinyconfig
    ./scripts/kconfig/merge_config.sh -m .config ${on}
    make ARCH=x86_64 olddefconfig
    while read -r o; do grep -qx "$o" .config || echo "not set: $o"; done < ${on}
  '';
  buildPhase = "make ARCH=x86_64 -j$NIX_BUILD_CORES bzImage";
  installPhase = "install -D arch/x86/boot/bzImage $out/bzImage; cp .config $out/config";
  dontFixup = true;
}
