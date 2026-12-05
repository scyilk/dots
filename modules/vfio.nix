{ config, lib, pkgs, ... }:

let
  # Refuse to start win11 unless both NVIDIA functions are already on
  # vfio-pci.  Otherwise libvirt would unbind nvidia out from under the
  # running Sway session when the VM is started in host mode.
  vfioGuard = pkgs.writeShellScript "win11-vfio-guard" ''
    if [ "$1" != "win11" ] || [ "$2" != "prepare" ]; then
      exit 0
    fi
    cat > /dev/null

    for dev in 0000:01:00.0 0000:01:00.1; do
      drv=$(${pkgs.coreutils}/bin/basename "$(${pkgs.coreutils}/bin/readlink "/sys/bus/pci/devices/$dev/driver" 2>/dev/null)" 2>/dev/null || true)
      if [ "$drv" != "vfio-pci" ]; then
        echo "win11: $dev is bound to ''${drv:-nothing}, not vfio-pci; boot the VFIO entry" >&2
        exit 1
      fi
    done
  '';
in
{
  # A separate boot entry, nested under the current generation in limine.
  # The normal entry keeps the NVIDIA GPU on Linux (PRIME offload); this one
  # binds it to vfio-pci for the Windows VM.
  specialisation.vfio.configuration = {
    system.nixos.tags = [ "vfio" ];
    boot.kernelParams = [
      "intel_iommu=on"
      "iommu=pt"
      "vfio-pci.ids=10de:1f95,10de:10fa"
      # Keep the dGPU in D0 while vfio-pci owns it.  Without this the GPU sits
      # in D3cold and vfio-pci loops on "not ready after resume", freezing the
      # boot/display.
      "vfio-pci.disable_idle_d3=1"
    ];
    boot.initrd.kernelModules = [ "vfio_pci" "vfio_iommu_type1" "vfio" ];
    # Keep the NVIDIA driver from probing a device owned by vfio-pci; its
    # failed probes wake/reset the GPU and cause the same resume loop.
    boot.blacklistedKernelModules = [ "nvidia" "nvidia_drm" "nvidia_modeset" "nvidia_uvm" ];
  };

  virtualisation.libvirtd.hooks.qemu.vfio-guard = vfioGuard;
}
