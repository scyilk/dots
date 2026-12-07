{ pkgs, system, unstable, bedrock-on-linux, matcha, llm-agents, oneclient, ... }:
let
  # OneClient's FHS does not expose system libraries to the game JVM:
  # AppRun's LD_LIBRARY_PATH is AppImage-relative and is stripped before the
  # JVM is spawned, and Nix glibc has no system ld.so.cache. Keep the driver
  # and audio paths in the environment so the game can dlopen libGL and the
  # OpenAL backends.
  oneclientPkg = oneclient.packages.${system}.default;
  oneclientLdLibraryPath = [
    "/run/opengl-driver/lib"
    "${pkgs.libglvnd}/lib"
    "${pkgs.stdenv.cc.cc.lib}/lib"
    "${pkgs.alsa-lib}/lib"
    "${pkgs.libpulseaudio}/lib"
    "${pkgs.pipewire}/lib"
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
    (matcha.packages.${system}.default.overrideAttrs (old: {
      nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ [ pkgs.git ];
      checkPhase = ''
        runHook preCheck
        export HOME=$(mktemp -d)
        go test $(go list ./... | grep -v '/tests/integration')
        runHook postCheck
      '';
    }))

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

    prismlauncher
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
