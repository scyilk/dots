{ pkgs, ... }:

let
  # B8-rc1 is an RC: no distro package exists and the client must match the
  # Windows IDD version exactly.  Update both together.
  looking-glass-client = pkgs.stdenv.mkDerivation {
    pname = "looking-glass-client";
    version = "B8-rc1";

    src = pkgs.fetchurl {
      url = "https://looking-glass.io/artifact/B8-rc1/source";
      name = "looking-glass-B8-rc1.tar.gz";
      hash = "sha256-iCCnfBpo+CO+DBnbzdscOj5qCKOIkl2oFwNmW355+XE=";
    };

    sourceRoot = "looking-glass-B8-rc1/client";

    nativeBuildInputs = with pkgs; [
      cmake
      pkg-config
      gawk
      wayland-scanner
    ];

    buildInputs = with pkgs; [
      fontconfig
      fuse3
      libGL
      libffi
      spice-protocol
      nettle
      gmp
      wayland
      wayland-protocols
      libxkbcommon
      libx11
      libxi
      libxfixes
      libxscrnsaver
      libxinerama
      libxcursor
      libxpresent
      libxrandr
      libxext
      libxdmcp
      pipewire
      pulseaudio
      libsamplerate
      usbredir
    ];

    cmakeFlags = [
      "-DOPTIMIZE_FOR_NATIVE=OFF"
      "-DENABLE_BACKTRACE=no"
      "-DENABLE_TESTS=no"
    ];
  };
in
{
  home.packages = [ looking-glass-client ];

  xdg.configFile."looking-glass/client.ini".text = ''
    [lgmp]
    shmDevice=/dev/kvmfr0

    [spice]
    host=127.0.0.1
    port=5900
  '';
}
