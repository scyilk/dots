{ config, pkgs, ... }:

let
  # 1440p SDR (and the guest's 1080p panel) fit in 64 MiB.  Must match the
  # memory-backend-file size in the win11 domain XML and kvmfr's
  # static_size_mb.
  shmSizeMiB = 64;

  # libvirt 12 ignores a hook's stdout on the start/prepare path, so the
  # IVSHMEM device lives in the win11 domain XML (<qemu:commandline>).  This
  # hook's only job is to make sure /dev/kvmfr0 exists before QEMU opens it;
  # otherwise QEMU would create a regular file in its place.
  kvmfrHook = pkgs.writeShellScript "looking-glass-kvmfr-hook" ''
    if [ "$1" != "win11" ] || [ "$2" != "prepare" ]; then
      exit 0
    fi

    # Drain the domain XML libvirt writes to stdin.
    cat > /dev/null

    if [ -c /dev/kvmfr0 ]; then
      exit 0
    fi

    if [ -e /dev/kvmfr0 ]; then
      # Left behind by a start that ran before the module was loaded.
      rm -f /dev/kvmfr0
    fi

    kernel=$(${pkgs.coreutils}/bin/uname -r)
    for tree in /run/booted-system /run/current-system; do
      modules="$tree/kernel-modules/lib/modules"
      if [ -e "$modules/$kernel/kernel/drivers/misc/kvmfr.ko" ]; then
        MODULE_DIR="$modules" ${pkgs.kmod}/bin/modprobe kvmfr
        break
      fi
    done

    if [ ! -c /dev/kvmfr0 ]; then
      echo "Looking Glass: /dev/kvmfr0 missing, refusing to start win11" >&2
      exit 1
    fi
  '';
in
{
  boot.extraModulePackages = [ config.boot.kernelPackages.kvmfr ];
  boot.kernelModules = [ "kvmfr" ];
  boot.extraModprobeConfig = "options kvmfr static_size_mb=${toString shmSizeMiB}";

  # The client runs as scyilk (member of kvm); QEMU runs as root by default.
  services.udev.extraRules = ''
    SUBSYSTEM=="kvmfr", GROUP="kvm", MODE="0660"
  '';

  # qemu:commandline bypasses libvirt's device cgroup, so allow the KVMFR
  # node explicitly.  Keep libvirt's default list, otherwise the guest loses
  # /dev/null and friends.
  virtualisation.libvirtd.qemu.verbatimConfig = ''
    namespaces = []
    cgroup_device_acl = [
      "/dev/kvmfr0",
      "/dev/null", "/dev/full", "/dev/zero",
      "/dev/random", "/dev/urandom",
      "/dev/ptmx", "/dev/kvm", "/dev/kqemu",
      "/dev/rtc", "/dev/hpet", "/dev/net/tun",
      "/dev/vfio/vfio"
    ]
  '';

  # NixOS marks libvirtd X-RestartIfChanged=false, so after the first switch
  # the hook is only installed once libvirtd restarts (or on reboot).  The
  # hook is required because NixOS' modprobe prefers /run/booted-system and
  # would otherwise miss a module added by the switch.
  virtualisation.libvirtd.hooks.qemu.looking-glass = kvmfrHook;
}
