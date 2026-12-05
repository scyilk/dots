{ pkgs, username, ... }:
{
  programs.sway = {
    enable = true;
    xwayland.enable = true;
  };

  services.greetd = {
    enable = true;
    settings = {
      # Auto-login on boot. greetd starts this with XDG_SESSION_CLASS=user,
      # so logind can lock the session (default_session sessions are class
      # "greeter", where LockSession returns NotSupported).
      initial_session = {
        command = "${pkgs.sway}/bin/sway";
        user = username;
      };

      # greetd always requires a default_session. It runs after the session
      # exits (logout) or a greetd restart, so use the bundled text greeter;
      # logins it starts are ordinary user-class sessions too.
      default_session = {
        command = "${pkgs.greetd}/bin/agreety --cmd ${pkgs.sway}/bin/sway";
      };
    };
  };

  programs.dconf.enable = true;

  fonts.packages = with pkgs; [
    nerd-fonts.jetbrains-mono
    jetbrains-mono
    noto-fonts
    noto-fonts-cjk-sans
    dejavu_fonts
  ];
  fonts.fontconfig.enable = true;

  # WLR_DRM_DEVICES is a colon-separated list, so the udev by-path name
  # (which contains colons) is unusable.  Create a stable, colon-free link to
  # the card that owns the internal eDP panel before greetd starts.
  systemd.services.dri-intel-link = {
    description = "Stable /dev/dri/intel link for Sway";
    wantedBy = [ "multi-user.target" ];
    before = [ "greetd.service" ];
    after = [ "systemd-udevd.service" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    script = ''
      for _ in $(${pkgs.coreutils}/bin/seq 50); do
        for c in /sys/class/drm/card*-eDP-1; do
          [ -e "$c" ] || continue
          card=''${c##*/}
          card=''${card%%-*}
          if [ -e "/dev/dri/$card" ]; then
            ${pkgs.coreutils}/bin/ln -sfn "/dev/dri/$card" /dev/dri/intel
            exit 0
          fi
        done
        ${pkgs.coreutils}/bin/sleep 0.2
      done
      echo "dri-intel-link: no eDP DRM card found" >&2
      exit 1
    '';
  };

  environment.sessionVariables = {
    NIXOS_OZONE_WL = "1";
    MOZ_ENABLE_WAYLAND = "1";
    WLR_NO_HARDWARE_CURSORS = "1";
    SWAY_UNSUPPORTED_GPU = "1";
    # The panel is wired to the Intel iGPU. Keep wlroots off the NVIDIA render
    # node: NVIDIA is either PRIME-offloaded per app, or bound to vfio-pci for
    # the VM. Without this Sway opens renderD129 and hangs when the GPU is
    # detached.
    WLR_DRM_DEVICES = "/dev/dri/intel";
  };
}
