{
  lib,
  pkgs,
  buildFHSEnv,
  writeShellScript,
  bash,
  coreutils,
  curl,
  findutils,
  gnugrep,
  gnused,
  gnutar,
  gzip,
  lsof,
  makeDesktopItem,
  muvm,
  pciutils,
  procps,
  symlinkJoin,
  unzip,
  util-linux,
  writeShellApplication,
  xdg-user-dirs,
  xz,
  libpng,
  gpuMode ? "drm",
  extraLibraries ? [ ],
}:

let
  # Keep Steam’s exported png_* symbols from interposing on SDL3_image’s libpng calls.
  libpngSymbolic = libpng.overrideAttrs (old: {
    preConfigure = (old.preConfigure or "") + ''
      export LDFLAGS="''${LDFLAGS:-} -Wl,-Bsymbolic-functions"
    '';
  });

  runtimeLibraries =
    with pkgs;
    [
      # Steam diagnostics / driver query
      SDL2

      # Chromium / steamwebhelper
      nss
      nspr
      dbus
      cups
      expat
      alsa-lib
      ibus
      at-spi2-core

      # SteamRT's steamclient.so directly links against libnm.so.0.
      # This supplies the client library, not a NetworkManager daemon.
      networkmanager

      # GLib / GTK
      glib
      gtk2
      gdk-pixbuf

      # Graphics / video acceleration
      libglvnd
      libdrm
      libgbm
      libva
      vulkan-loader

      # Audio
      pipewire
      libpulseaudio
      openal

      # Fonts / text rendering
      fontconfig
      freetype
      cairo
      pango

      # X11
      libx11
      libxcb
      libxcomposite
      libxcursor
      libxdamage
      libxext
      libxfixes
      libxi
      libxinerama
      libxrandr
      libxrender
      libxtst
      libice
      libsm

      # Wayland
      wayland
      libxkbcommon
    ]
    ++ extraLibraries;

  runtimeTools = [
    bash
    coreutils
    curl
    findutils
    gnugrep
    gnused
    gnutar
    gzip
    # Steam authenticates web-helper IPC connections using lsof.
    lsof
    pciutils
    procps
    unzip
    # Valve's steamwebhelper.sh invokes taskset.
    util-linux
    xdg-user-dirs
    xz
  ];

  guestEnv = buildFHSEnv {
    name = "steam-asahi-env";
    targetPkgs =
      p:
      runtimeLibraries
      ++ runtimeTools
      ++ [
        p.file
        p.xdg-utils
      ];
    includeClosures = true;
    runScript = writeShellScript "steam-asahi-guest" ''
      exec "$@"
    '';
    # Match Nixpkgs' Steam environment: avoid an ldconfig symlink loop in
    # nested pressure-vessel containers.
    extraBuildCommands = "cp -f $out/usr/{bin,sbin}/ldconfig";
    profile = ''
      unset GIO_EXTRA_MODULES
      export XDG_DATA_DIRS="/run/opengl-driver/share:/usr/share:''${XDG_DATA_DIRS:-}"
      export LIBGL_DRIVERS_PATH=/run/opengl-driver/lib/dri
      export __EGL_VENDOR_LIBRARY_DIRS=/run/opengl-driver/share/glvnd/egl_vendor.d
      export LIBVA_DRIVERS_PATH=/run/opengl-driver/lib/dri
      export SDL_JOYSTICK_DISABLE_UDEV=1
    '';
  };

  launcher = writeShellApplication {
    name = "steam-asahi";

    runtimeInputs = runtimeTools ++ [ muvm ];

    text = ''
      muvm=${lib.getExe muvm}
      gpu_mode=${lib.escapeShellArg gpuMode}
      guest_env=${lib.getExe guestEnv}
      env_bin=${coreutils}/bin/env
      png_lib=${libpngSymbolic}/lib
    ''
    + builtins.readFile ./launcher.sh;
  };

  desktopItem = makeDesktopItem {
    name = "steam-asahi";

    desktopName = "Steam (ARM64 / Asahi)";
    comment = "Native ARM64 Steam client running through muvm";

    exec = "${lib.getExe launcher} %U";
    icon = "applications-games";

    terminal = false;

    categories = [
      "Game"
      "Network"
    ];

    mimeTypes = [
      "x-scheme-handler/steam"
      "x-scheme-handler/steamlink"
    ];
  };
in
symlinkJoin {
  name = "steam-asahi";

  paths = [
    launcher
    desktopItem
  ];

  passthru = { inherit runtimeLibraries guestEnv; };

  meta = {
    description = "Native ARM64 Steam launcher for NixOS on Asahi Linux";
    homepage = "https://github.com/thatwhichisdev/steam-asahi";
    license = lib.licenses.mit;
    platforms = [ "aarch64-linux" ];
    mainProgram = "steam-asahi";
  };
}
