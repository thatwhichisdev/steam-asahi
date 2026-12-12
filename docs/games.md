# ARM64 game workarounds

These Windows builds worked on an Apple M1 Max in September 2026. Apply each
workaround only to the named game. For diagnostics, add `PROTON_LOG=1` before
`%command%` to write `~/steam-<app-id>.log`.

## Slay the Spire 2

With Proton 11.0 (ARM64), set **Properties → Launch Options** to

```text
DOTNET_EnableWriteXorExecute=0 %command% --rendering-driver vulkan
```

Vulkan avoided a Direct3D 12 resize error. Disabling .NET’s separate writable
and executable mappings resolved the remaining black screen. Keep this
setting scoped to the game.

## FTL: Faster Than Light

Build 4710954 with Proton Experimental (ARM64) reported
`Unable to load function: (KERNEL32.dll)` during BASSmix initialization.
Proton Experimental (ARM64) requires Steam Linux Runtime 4.0 for ARM64
(app ID 4185400).

1. Close FTL and back up `bass.dll` and `bassmix.dll` from the game directory.
2. Download [BASS](https://www.un4seen.com/files/bass24.zip) and
   [BASSmix](https://www.un4seen.com/files/bassmix24.zip). Use the **32-bit
   Windows** DLLs at the top level of each archive.
3. Replace both game DLLs and clear the game’s Launch Options.

The vendor updates these archives. The tested BASS 2.4.18 and BASSmix 2.4.13
files had these SHA-256 hashes.

```text
ce5e97630cf4e1ef12a9afad785683414b7504efc443766333360ad2ed142eba  bass.dll
4ccefb281fe22dfaa79b1a70537036665a21bd770a0431146c339b516bce5758  bassmix.dll
```

To undo the change, close FTL and restore both backups. Steam updates or file
verification may also restore the bundled DLLs.
