{ pkgs, username, ... }:
{
  networking.networkmanager.enable = true;
  networking.firewall.enable = true;

  services.openssh = {
    enable = true;
    openFirewall = true;
    settings.PasswordAuthentication = false;
  };

  services.syncthing = {
    enable = true;
    user = username;
    dataDir = "/home/${username}/.local/share/syncthing";
  };

  services.tailscale.enable = true;

  services.fwupd.enable = true;
  services.thermald.enable = true;
  services.fstrim.enable = true;
  zramSwap.enable = true;

  services.pipewire = {
    enable = true;
    audio.enable = true;
    alsa.enable = true;
    pulse.enable = true;
  };
  services.pulseaudio.enable = false;
  security.rtkit.enable = true;

  services.udisks2.enable = true;
  services.gvfs.enable = true;
  services.avahi = {
    enable = true;
    nssmdns4 = true;
    openFirewall = true;
  };

  services.flatpak.enable = true;
  services.gnome.gcr-ssh-agent.enable = false;
  security.polkit.enable = true;

  # KeePassXC is installed per-user by home-manager, whose profile polkitd
  # does not scan. Without a system-wide action file Quick Unlock fails with
  # "Polkit authorization failed" (keepassxreboot/keepassxc#11316).
  environment.etc."polkit-1/actions/org.keepassxc.KeePassXC.policy".source =
    "${pkgs.keepassxc}/share/polkit-1/actions/org.keepassxc.KeePassXC.policy";

  virtualisation.podman.enable = true;
  virtualisation.libvirtd.enable = true;
  virtualisation.libvirtd.qemu.package = pkgs.qemu_full;
  # Emulated TPM 2.0 for guests; puts swtpm on libvirtd's PATH so
  # virt-manager's "TPM" device works without further config.
  virtualisation.libvirtd.qemu.swtpm.enable = true;
  # virtiofsd: libvirt discovers it through /var/lib/qemu/vhost-user, which the
  # module builds from this list. Enables virt-manager's "VirtIOFS" filesystem
  # driver (shared folders for guests).
  virtualisation.libvirtd.qemu.vhostUserPackages = [ pkgs.virtiofsd ];

  programs.virt-manager.enable = true;
  programs.steam.enable = true;
  programs.ssh.startAgent = true;
}
