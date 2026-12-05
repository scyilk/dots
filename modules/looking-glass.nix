{ config, pkgs, ... }:

let
  # 1440p SDR (and the guest's 1080p panel) fit in 64 MiB.  Must match the
  # memory-backend-file size in the libvirt hook below and kvmfr's
  # static_size_mb.
  shmSizeMiB = 64;

  # libvirt passes the domain XML on stdin for the "prepare" action.  Add the
  # IVSHMEM device here instead of hand-editing the win11 domain, so the VM
  # keeps working after virt-manager rewrites its XML.
  qemuHook = pkgs.writeScript "looking-glass-qemu-hook" ''
    #!${pkgs.python3.interpreter}
    import os
    import stat
    import subprocess
    import sys
    import xml.etree.ElementTree as ET

    QEMU_NS = "http://libvirt.org/schemas/domain/qemu/1.0"
    DOMAIN = "win11"
    SHM_SIZE = ${toString shmSizeMiB} * 1024 * 1024

    if len(sys.argv) < 3 or sys.argv[1] != DOMAIN or sys.argv[2] != "prepare":
        sys.exit(0)

    xml = sys.stdin.read()

    # A nixos-rebuild switch does not load newly added kernel modules, so make
    # sure the device exists before QEMU creates a regular file in its place.
    if os.path.exists("/dev/kvmfr0") and not stat.S_ISCHR(
            os.stat("/dev/kvmfr0").st_mode):
        os.unlink("/dev/kvmfr0")
    subprocess.run(
        ["${pkgs.kmod}/bin/modprobe", "kvmfr"],
        check=False, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

    ET.register_namespace("qemu", QEMU_NS)
    root = ET.fromstring(xml)

    # Already carrying the device (e.g. hand-edited XML): leave it untouched.
    for cmdline in root.findall(f"{{{QEMU_NS}}}commandline"):
        for arg in cmdline.findall(f"{{{QEMU_NS}}}arg"):
            if "/dev/kvmfr0" in (arg.get("value") or ""):
                sys.stdout.write(xml)
                sys.exit(0)

    cmdline = ET.SubElement(root, f"{{{QEMU_NS}}}commandline")
    for value in (
        "-object",
        '{"qom-type":"memory-backend-file","id":"looking-glass",'
        '"mem-path":"/dev/kvmfr0","size":%d,"share":true}' % SHM_SIZE,
        "-device",
        '{"driver":"ivshmem-plain","id":"shmem0","memdev":"looking-glass"}',
    ):
        ET.SubElement(cmdline, f"{{{QEMU_NS}}}arg", {"value": value})

    sys.stdout.write(ET.tostring(root, encoding="unicode"))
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

  virtualisation.libvirtd.hooks.qemu.looking-glass = qemuHook;
}
