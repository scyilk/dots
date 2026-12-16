{ pkgs, system, unstable, bedrock-on-linux, llm-agents, oneclient, ... }:
let
  # OneClient's FHS does not expose system libraries to the game JVM:
  # AppRun's LD_LIBRARY_PATH is AppImage-relative and is stripped before the
  # JVM is spawned, and Nix glibc has no system ld.so.cache. Keep the driver
  # and audio paths in the environment so the game can dlopen libGL, libvulkan
  # and the OpenAL backends.  The Vulkan loader is not in
  # /run/opengl-driver/lib (that only holds the ICDs), so it comes from
  # nixpkgs' vulkan-loader, which is patched to read
  # /run/opengl-driver/share/vulkan/icd.d (nvidia_icd.json included).
  oneclientPkg = oneclient.packages.${system}.default;
  oneclientLdLibraryPath = [
    "/run/opengl-driver/lib"
    "${pkgs.libglvnd}/lib"
    "${pkgs.vulkan-loader}/lib"
    "${pkgs.stdenv.cc.cc.lib}/lib"
    "${pkgs.alsa-lib}/lib"
    "${pkgs.libpulseaudio}/lib"
    "${pkgs.pipewire}/lib"
    # Minecraft's GLFW (3.5.0-dev) dlopens the X11 stack instead of linking
    # it, and the FHS environment has no ld.so.cache to fall back on. Without
    # libXcursor the X11 backend cannot install the invisible cursor used to
    # grab the mouse ("X11: Standard cursor shape unavailable"), so the game
    # keeps the pointer visible and it drifts with the camera. PrismLauncher
    # gets the same paths via additionalLibs below.
    "${pkgs.libx11}/lib"
    "${pkgs.libxcursor}/lib"
    "${pkgs.libxext}/lib"
    "${pkgs.libxi}/lib"
    "${pkgs.libxinerama}/lib"
    "${pkgs.libxrandr}/lib"
    "${pkgs.libxrender}/lib"
    "${pkgs.libxxf86vm}/lib"
  ];
  oneclientWrapped = pkgs.symlinkJoin {
    name = "oneclient-${oneclientPkg.version}-wrapped";
    paths = [ oneclientPkg ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      wrapProgram $out/bin/oneclient \
        --prefix LD_LIBRARY_PATH : "${builtins.concatStringsSep ":" oneclientLdLibraryPath}"
    '';
  };

  # All Yazi optional dependencies except zoxide.
  yaziOptionalDeps = with pkgs; [
    jq
    poppler-utils
    _7zz
    ffmpeg-headless
    fd
    ripgrep
    fzf
    imagemagick
    chafa
    resvg
  ];
in
{
  home.packages = with pkgs; [
    tor-browser

    unstable.vesktop
    telegram-desktop
    nheko

    mpv
    obs-studio
    kdePackages.kdenlive
    kdePackages.okular
    stirling-pdf
    losslesscut-bin
    ffmpeg-full
    yt-dlp
    deno # JS runtime for yt-dlp's YouTube nsig/ejs challenge solving
    moonlight-qt
    sunshine
    gpu-screen-recorder
    pinta
    apostrophe

    # Upstream nixpkgs 1.144.0 packaging still looks for the old ripped
    # ripgrep path; point it at the new bundled path.
    (vscode.overrideAttrs (old: {
      postPatch = builtins.replaceStrings
        [ "resources/app/node_modules/@vscode/ripgrep/bin/rg" ]
        [ "resources/app/node_modules.asar.unpacked/@vscode/ripgrep-universal/bin/linux-x64/rg" ]
        old.postPatch;
    })).fhs
    vscodium
    zed-editor
    llm-agents.packages.${system}.opencode2
    llm-agents.packages.${system}.omp
    llm-agents.packages.${system}.bb-app
    jetbrains.idea
    android-studio
    kdePackages.kate
    electron-fiddle

    zulu25
    android-tools
    arduino-ide

    alacritty
    (yazi.override { optionalDeps = yaziOptionalDeps; })
    ripgrep
    aria2
    fd
    exiftool
    imagemagick
    renameutils
    rmlint
    hyprpicker
    grim
    slurp
    swappy
    wl-clipboard
    # cliphist
    wget
    jq
    yq
    sway
    udiskie
    adwaita-icon-theme

    # SDL3 (bundled with Minecraft) dlopens this X11/Wayland stack instead of
    # linking it, and nixpkgs' PrismLauncher wrapper omits these libraries.
    # Without libXi, SDL's XInput2 init fails and relative mouse mode is
    # rejected ("That operation is not supported"), so the cursor is never
    # grabbed on XWayland (MC-312114). libxkbcommon/libdecor are needed if
    # SDL is switched to its native Wayland backend.
    (prismlauncher.override {
      additionalLibs = with pkgs; [
        libxi
        libxfixes
        libxinerama
        libxrender
        libxtst
        libxscrnsaver
        libxkbcommon
        libdecor
      ];
    })
    mangohud
    gamemode

    bisq2

    proton-vpn
    kdePackages.kdeconnect-kde
    snapshot

    bedrock-on-linux.packages.${system}.default
    oneclientWrapped

    devenv
  ];

  home.file = {
    ".local/share/jdks/zulu8".source = pkgs.zulu8;
    ".local/share/jdks/zulu21".source = pkgs.zulu21;
    ".local/share/jdks/zulu25".source = pkgs.zulu25;
  };
}
