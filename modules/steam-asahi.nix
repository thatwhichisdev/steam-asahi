{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.programs.steam-asahi;

  defaultPackage = pkgs.callPackage ../pkgs/steam-asahi {
    inherit (cfg) gpuMode extraLibraries;
  };
in
{
  options.programs.steam-asahi = {
    enable = lib.mkEnableOption "native ARM64 Steam on Asahi Linux";

    package = lib.mkOption {
      type = lib.types.package;
      default = defaultPackage;
      defaultText = lib.literalExpression ''
        pkgs.callPackage <steam-asahi>/pkgs/steam-asahi {
          inherit (config.programs.steam-asahi) gpuMode extraLibraries;
        }
      '';
      description = "The steam-asahi package to install.";
    };

    users = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [ "alice" ];
      description = ''
        Users that should be granted access to KVM for running muvm.
      '';
    };

    extraLibraries = lib.mkOption {
      type = lib.types.listOf lib.types.package;
      default = [ ];
      example = lib.literalExpression "[ pkgs.libnotify ]";
      description = ''
        Additional native ARM64 host libraries made available to Steam
        through nix-ld and the default package's FHS environment.

        Do not add libraries already bundled by Steam, such as FFmpeg or
        SDL, unless required for a specific compatibility workaround.
      '';
    };

    gpuMode = lib.mkOption {
      type = lib.types.enum [
        "drm"
        "venus"
        "software"
      ];

      default = "drm";

      description = ''
        GPU virtualization mode passed to muvm by the default package.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = pkgs.stdenv.hostPlatform.system == "aarch64-linux";
        message = ''
          programs.steam-asahi is only supported on aarch64-linux.
        '';
      }
    ];

    environment.systemPackages = [
      cfg.package
      pkgs.muvm
    ];

    hardware.graphics.enable = true;
    hardware.steam-hardware.enable = true;

    # Keep Valve's bundled libraries ahead of the host libraries in the launcher.
    programs.nix-ld = {
      enable = true;

      libraries =
        defaultPackage.runtimeLibraries
        ++ [ config.hardware.graphics.package ]
        ++ config.hardware.graphics.extraPackages;
    };

    users.users = lib.genAttrs cfg.users (_: {
      extraGroups = lib.mkAfter [ "kvm" ];
    });
  };
}
