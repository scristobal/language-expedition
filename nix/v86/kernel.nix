# A 32-bit Linux with only what the machine in the page has: a serial port and
# one 9p filesystem. Everything is built in, so there is no initrd.
{ pkgs }:
let on = pkgs.writeText "config" (pkgs.lib.concatMapStrings (o: "CONFIG_${o}=y\n") (pkgs.lib.splitString " " (pkgs.lib.concatStringsSep " " [
  "PRINTK TTY SERIAL_8250 SERIAL_8250_CONSOLE PCI PCI_DIRECT VIRTIO_MENU VIRTIO VIRTIO_PCI VIRTIO_PCI_LEGACY"
  "NET UNIX INET NETWORK_FILESYSTEMS NET_9P NET_9P_VIRTIO 9P_FS BINFMT_ELF BINFMT_SCRIPT PROC_FS PROC_SYSCTL SYSFS"
  "DEVTMPFS DEVTMPFS_MOUNT TMPFS SHMEM FUTEX EPOLL EVENTFD SIGNALFD TIMERFD POSIX_TIMERS HIGH_RES_TIMERS AIO"
  "MULTIUSER FILE_LOCKING ADVISE_SYSCALLS MEMBARRIER RSEQ SYSVIPC POSIX_MQUEUE NO_HZ_IDLE X86_PAE COMPAT_32BIT_TIME FUTEX_PI MPENTIUM4 CC_OPTIMIZE_FOR_PERFORMANCE"
]))); in
pkgs.stdenv.mkDerivation {
  pname = "kernel32";
  inherit (pkgs.linux) version src;
  nativeBuildInputs = with pkgs; [ flex bison bc perl elfutils openssl python3 xz ];
  hardeningDisable = [ "all" ];
  postPatch = "patchShebangs scripts";
  configurePhase = ''
    make ARCH=i386 tinyconfig
    ./scripts/kconfig/merge_config.sh -m .config ${on}
    make ARCH=i386 olddefconfig
    while read -r o; do grep -qx "$o" .config || echo "not set: $o"; done < ${on}
  '';
  buildPhase = "make ARCH=i386 -j$NIX_BUILD_CORES bzImage";
  installPhase = "install -D arch/x86/boot/bzImage $out/bzImage; cp .config $out/config";
  dontFixup = true;
}
