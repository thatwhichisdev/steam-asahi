# Steam Asahi

![Steam Asahi preview](preview.png)

Run Valve’s native ARM64 Steam beta on NixOS with Apple Silicon and Asahi Linux.
This experimental flake installs the launcher and host dependencies. Steam
downloads and updates the client. Game compatibility varies.

> **Disclaimer** — This repository was written entirely by AI, based on the
> example of Ubuntu Asahi Linux’s [steam-arm64 package](https://github.com/UbuntuAsahi/steam-arm64).

## Install

Start with [NixOS on Apple Silicon](https://github.com/nix-community/nixos-apple-silicon)
(`aarch64-linux`), flakes, KVM and working Asahi graphics.

Add this input alongside `nixpkgs` in your `flake.nix`.

```nix
inputs.steam-asahi = {
  url = "github:thatwhichisdev/steam-asahi";
  inputs.nixpkgs.follows = "nixpkgs";
};
```

In your flake’s `outputs`, include `steam-asahi` in the input arguments.
Add these entries to your host’s existing `nixosSystem.modules` list,
replacing `alice` with your username.

```nix
steam-asahi.nixosModules.default
{
  programs.steam-asahi = {
    enable = true;
    users = [ "alice" ];
  };
}
```

Rebuild from your configuration directory, replacing `my-host` with your host name.

```sh
sudo nixos-rebuild switch --flake .#my-host
```

Log out and back in for KVM group membership to take effect. Run `steam-asahi`
or open **Steam (ARM64 / Asahi)** from your desktop.

## Launch

The launcher selects `publicbeta` on every start. It uses
`${XDG_DATA_HOME:-$HOME/.local/share}/Steam`, including any existing installation
there. Valve’s downloads are outside `flake.lock`. The launcher passes
`-noverifyfiles` and checks only for required bootstrap files.

| Command | Action |
| --- | --- |
| `steam-asahi` | Open the Library, even if Steam is hidden |
| `steam-asahi -silent` | Start silently |
| `steam-asahi -shutdown` | Exit Steam |

Other flags and Steam URLs pass through unchanged.

## Configuration

The module enables graphics, Steam hardware rules and `nix-ld`.
[`muvm`](https://github.com/AsahiLinux/muvm) runs the ARM64 client in a KVM
guest with 4 KiB pages. An FHS environment provides the filesystem layout
Steam’s game containers expect.

| `programs.steam-asahi` option | Default | Purpose |
| --- | --- | --- |
| `enable` | `false` | Install the launcher and configure the host |
| `users` | `[ ]` | Add these users to the `kvm` group |
| `gpuMode` | `"drm"` | Select `drm`, `venus` or `software` for muvm |
| `extraLibraries` | `[ ]` | Add ARM64 libraries to nix-ld and the default guest environment |
| `package` | Local launcher build | Override the launcher |

For a custom `package`, configure its GPU mode and guest libraries separately.
Avoid overriding Steam’s bundled SDL and FFmpeg libraries.

## Games and troubleshooting

For Windows games, select an ARM64 Proton build in **Properties → Compatibility**.
The flake leaves Proton, Steam Linux Runtime and x86 translation to the game
setup. See [game workarounds](games.md) for Slay the Spire 2 and FTL.

If the UI stalls, check `logs/` under the Steam directory. Look in
`transport_client.txt` for rejected local connections and `webhelper.txt` for
startup failures. Rebuild with the current module if `libnm.so.0` is missing.
Check `steamsysinfo.txt` to confirm which GPU Steam selected.

## Test a checkout

With the host module enabled, fully exit Steam so the existing client cannot
intercept the launch. From the checkout, run `nix flake check` and then
`nix run .`. To update the installed launcher, run `nix flake update steam-asahi`
in your NixOS configuration and rebuild.

[MIT license and attribution](LICENSE.md)
