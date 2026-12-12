#!/usr/bin/env bash
# The Nix wrapper supplies the executable paths, GPU mode and patched libpng.
readonly muvm gpu_mode guest_env env_bin png_lib
steam_root="${XDG_DATA_HOME:-$HOME/.local/share}/Steam"
steam_runtime="$steam_root/steamrtarm64"
nix_ld_dir=/run/current-system/sw/share/nix-ld/lib
nix_ld_path="${NIX_LD_LIBRARY_PATH:-$nix_ld_dir}"
host_library_path="/usr/lib:$nix_ld_path:/run/opengl-driver/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"

# Keep Valve's libraries ahead of host libraries only inside the guest command.
run_muvm() {
  local library_path="$1"
  shift
  "$muvm" \
    --gpu-mode="$gpu_mode" \
    --env="NIX_LD=${NIX_LD:-$nix_ld_dir/ld.so}" \
    --env="NIX_LD_LIBRARY_PATH=$nix_ld_path" \
    --env="LD_LIBRARY_PATH=$host_library_path" \
    --env="SYSTEM_LD_LIBRARY_PATH=$host_library_path" \
    -- "$guest_env" "$env_bin" "LD_LIBRARY_PATH=$steam_runtime:$library_path" "$@"
}

bootstrap_complete() {
  [[ -f "$steam_runtime/steam" &&
     -e "$steam_runtime/libSDL3.so.0" &&
     -e "$steam_runtime/libavcodec.so.62" ]]
}

client_complete() {
  bootstrap_complete &&
    [[ -f "$steam_root/steam.sh" && -f "$steam_root/public/steambootstrapper_english.txt" ]]
}

safe_symlink() {
  local target="$1" link="$2"
  if [[ -e "$link" && ! -L "$link" ]]; then
    echo "Refusing to replace non-symlink path: $link" >&2
    exit 1
  fi
  ln -sfnT "$target" "$link"
}

ensure_layout() {
  mkdir -p "$steam_root/package" "$HOME/.steam"
  echo publicbeta > "$steam_root/package/beta"
  safe_symlink "$steam_runtime" "$steam_root/steamrt64"
  touch "$steam_root/.steam-enable-steamrt64-client"
  safe_symlink "$steam_root" "$HOME/.steam/steam"
  safe_symlink "$steam_root" "$HOME/.steam/root"
  if [[ -e "$steam_root/linuxarm64" ]]; then
    safe_symlink "$steam_root/linuxarm64" "$HOME/.steam/sdkarm64"
  fi
}

install_bootstrap() {
  local server=https://client-update.steamstatic.com
  local cache_dir="${XDG_CACHE_HOME:-$HOME/.cache}/steam-asahi"
  local manifest component pattern archive executable

  echo "Installing Steam ARM64 public beta bootstrap..."
  manifest=$(curl -fsSL "$server/steam_client_publicbeta_linuxarm64")
  mkdir -p "$cache_dir" "$steam_root"

  for component in bins_linuxarm64_linuxarm64 codecs_linuxarm64_linuxarm64 sdl3_linuxarm64_linuxarm64; do
    pattern="${component}[.]zip[.][[:xdigit:]]+"
    if [[ ! $manifest =~ $pattern ]]; then
      echo "Failed to resolve Steam ARM64 component: $component" >&2
      exit 1
    fi

    archive="$cache_dir/$component.zip"
    echo "Downloading $component..."
    rm -f "$archive.part"
    curl -fLS --retry 3 --retry-delay 2 -o "$archive.part" "$server/${BASH_REMATCH[0]}"
    mv -f "$archive.part" "$archive"
    unzip -qo "$archive" -d "$steam_root"
  done

  if ! bootstrap_complete; then
    echo "Incomplete bootstrap in $steam_runtime (Steam, SDL3 or codecs missing)." >&2
    exit 1
  fi

  chmod -R u+rwX "$steam_runtime"
  for executable in steam steamwebhelper steamwebhelper.sh gldriverquery vulkandriverquery steamsysinfo; do
    if [[ -e "$steam_runtime/$executable" ]]; then
      chmod u+x "$steam_runtime/$executable"
    fi
  done
}

complete_client_install() {
  local attempt status
  for attempt in 1 2 3; do
    echo "Running Steam bootstrap update pass $attempt..."
    status=0
    run_muvm "$host_library_path" "$steam_runtime/steam" \
      -forcesteamupdate -forcepackagedownload -exitsteam || status=$?

    # Steam can exit nonzero after successfully applying an update.
    if client_complete; then
      chmod u+x "$steam_runtime/steam" "$steam_root/steam.sh"
      ensure_layout
      return
    fi

    echo "Steam bootstrap update pass exited with status $status." >&2
    case "$status" in
      0|42|254) ;;
      *) exit "$status" ;;
    esac
    if (( attempt < 3 )); then
      sleep 1
    fi
  done
  echo "Steam ARM64 client installation did not complete after 3 attempts." >&2
  exit 1
}

run_client() {
  local restart status
  local runtime_tools="$steam_root/steamapps/common/SteamLinuxRuntime_4-arm64/pressure-vessel/bin"
  cd "$steam_root" || exit 1

  # Reopen a hidden client even when the desktop has no tray icon.
  if (( $# == 0 )); then
    set -- steam://open/games
  fi
  if [[ -x "$runtime_tools/steam-runtime-launcher-service" ]]; then
    export PATH="$PATH:$runtime_tools"
  fi

  for ((restart = 0; restart <= 5; restart++)); do
    status=0
    run_muvm "$png_lib:$host_library_path" /bin/bash "$steam_root/steam.sh" \
      -noverifyfiles "$@" || status=$?
    if (( status != 42 )); then
      exit "$status"
    fi
  done
  echo "Steam requested more than 5 consecutive restarts; stopping." >&2
  exit 42
}

if ! bootstrap_complete; then
  install_bootstrap
fi
ensure_layout
if ! client_complete; then
  complete_client_install
fi
run_client "$@"
