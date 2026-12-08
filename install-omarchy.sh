#!/bin/bash
# One-shot Omarchy dotfiles setup. Reproduces the ilyaascompute config.
# Usage:  bash install-omarchy.sh
#   Optional: OMP_SOURCE=<ssh-host-of-your-other-machine> bash install-omarchy.sh
#             (ports the secret omp config + keys from that machine)
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OM="$DOTFILES_DIR/omarchy"
OMP_SOURCE="${OMP_SOURCE:-}"

step() { printf '\n\033[1;36m▸ %s\033[0m\n' "$*"; }
copy() { # copy <repo-rel> <home-rel>; backs up any existing real file/dir
  local src="$DOTFILES_DIR/$1" tgt="$HOME/$2"
  [ -e "$src" ] || { echo "  skip (missing in repo): $1"; return; }
  if [ -e "$tgt" ] && [ ! -L "$tgt" ]; then
    mv "$tgt" "$tgt.omarchy.bak" 2>/dev/null || true
  fi
  mkdir -p "$(dirname "$tgt")"
  cp -a "$src" "$tgt"
}

ARCH="$(uname -m)"

step "1/8 Packages (sudo; enter password when prompted)"
PACMAN_PKGS=(
  stow feh zsh zsh-autosuggestions zsh-syntax-highlighting zsh-history-substring-search
  flatpak jdk21-openjdk gradle scrcpy android-tools python-pyusb
)
if [ "$ARCH" = "x86_64" ]; then
  PACMAN_PKGS+=(ghidra obsidian teensy-loader-cli)
fi
sudo pacman -S --needed --noconfirm "${PACMAN_PKGS[@]}" \
    || echo "⚠️  install aborted — run that pacman line manually."

step "2/8 Desktop apps & tools (Flathub native arm64/x86_64 + Teensy CLI)"
if command -v flatpak >/dev/null 2>&1; then
  flatpak remote-add --if-not-exists --user flathub https://flathub.org/repo/flathub.flatpakrepo \
    || echo "⚠️  failed to add Flathub remote"
  FLATPAK_APPS=(com.bambulab.BambuStudio)
  if [ "$ARCH" != "x86_64" ]; then
    # Not in Arch Linux ARM extra/; Flathub provides verified native aarch64 builds.
    # Note: omp also auto-provisions its own headless copy in ~/.omp/ghidra on first use.
    FLATPAK_APPS+=(org.ghidra_sre.Ghidra md.obsidian.Obsidian)
  fi
  flatpak install -y --user flathub "${FLATPAK_APPS[@]}" \
    || echo "⚠️  some Flatpak installs failed — retry: flatpak install --user flathub ${FLATPAK_APPS[*]}"
else
  echo "  ⚠️  flatpak not installed; skipping Bambu Studio / Ghidra / Obsidian Flatpaks"
fi

# Teensy Loader CLI (official repo on x86_64; build from source on aarch64 if absent)
if ! command -v teensy-loader-cli >/dev/null 2>&1 && ! command -v teensy_loader_cli >/dev/null 2>&1; then
  if pacman -Si teensy-loader-cli >/dev/null 2>&1; then
    sudo pacman -S --needed --noconfirm teensy-loader-cli || echo "⚠️  teensy-loader-cli install failed"
  else
    echo "  Building teensy_loader_cli from source ($ARCH)..."
    sudo pacman -S --needed --noconfirm base-devel git libusb-compat 2>/dev/null || true
    TL_TMP="$(mktemp -d)"
    if git clone --depth 1 https://github.com/PaulStoffregen/teensy_loader_cli.git "$TL_TMP/src" \
      && make -C "$TL_TMP/src"; then
      mkdir -p "$HOME/.local/bin"
      install -m 755 "$TL_TMP/src/teensy_loader_cli" "$HOME/.local/bin/teensy_loader_cli"
    else
      echo "  ⚠️  teensy_loader_cli build failed (GUI loader: https://www.pjrc.com/teensy/loader_linux.html)"
    fi
    rm -rf "$TL_TMP"
  fi
fi

# Optional apps without native aarch64 pacman/Flathub packages
if [ "$ARCH" = "x86_64" ] && command -v yay >/dev/null 2>&1; then
  yay -S --needed --noconfirm windscribe-v2-bin zcode-bin android-studio \
    || echo "⚠️  optional AUR installs failed (windscribe-v2-bin, zcode-bin, android-studio)"
else
  echo "  ℹ️  Manual/optional installs on $ARCH:"
  echo "     - Windscribe VPN (arm64 .deb/.rpm only): https://github.com/Windscribe/Desktop-App/releases/latest"
  echo "     - ZCode AI editor (arm64 Linux build):   https://zcode.z.ai/"
  echo "     - Android Studio / ASFP:                 x86_64-only on Linux (no native aarch64 build)"
fi

step "3/8 Copy base configs (nvim, ghostty, zsh/shell, lf, rofi, tmux, .zshenv) — skips hypr (Omarchy owns it)"
for p in .config/nvim .config/ghostty .config/zsh .config/shell .config/lf .config/rofi .zshenv .tmux.conf; do
  copy "base/$p" "$p"
done
# .local/bin scripts (individual, don't clobber ~/.local)
if [ -d "$DOTFILES_DIR/base/.local/bin" ]; then
  mkdir -p "$HOME/.local/bin"
  for f in "$DOTFILES_DIR"/base/.local/bin/*; do
    [ -f "$f" ] && cp -a "$f" "$HOME/.local/bin/$(basename "$f")"
  done
fi

step "4/8 Omarchy Hyprland overrides (monitors, input, bindings, looknfeel, overlays, paper mode)"
mkdir -p "$HOME/.config/hypr/scripts" "$HOME/.config/hypr/shaders"
for f in monitors.lua input.lua bindings.lua looknfeel.lua; do
  copy "omarchy/hypr/$f" ".config/hypr/$f"
done
cp "$OM/scripts/kb-layout-overlay.sh" "$HOME/.config/hypr/scripts/"
chmod +x "$HOME/.config/hypr/scripts/kb-layout-overlay.sh"
# Keyboard layout image + Bigme/Paper-mode scripts and shader (tracked in base)
for s in glove80_layout.png toggle-paper.py bigme-auto-mode.py; do
  src="$DOTFILES_DIR/base/.config/hypr/scripts/$s"
  [ -f "$src" ] && cp -a "$src" "$HOME/.config/hypr/scripts/$s" \
    || echo "  ⚠️  $s not in repo"
done
chmod +x "$HOME/.config/hypr/scripts/toggle-paper.py" "$HOME/.config/hypr/scripts/bigme-auto-mode.py" 2>/dev/null || true
cp -a "$DOTFILES_DIR/base/.config/hypr/paper-white.png" "$HOME/.config/hypr/paper-white.png" 2>/dev/null || true
for sh in paper.glsl paper-mode.LICENSE; do
  src="$DOTFILES_DIR/base/.config/hypr/shaders/$sh"
  [ -f "$src" ] && cp -a "$src" "$HOME/.config/hypr/shaders/$sh" || true
done

step "5/8 Omarchy defaults"
omarchy default terminal ghostty || echo "  ⚠️  terminal default failed"
omarchy default browser    zen     || echo "  ⚠️  browser default failed"

step "6/8 zsh as login shell + preserve Omarchy in zsh"
chsh -s /usr/bin/zsh 2>/dev/null || sudo chsh -s /usr/bin/zsh "$(id -un)" 2>/dev/null \
  || echo "  ⚠️  run: sudo chsh -s /usr/bin/zsh"
if ! grep -q "env-bootstrap" "$HOME/.zshenv" 2>/dev/null; then
  printf '\n# Omarchy environment (preserved for zsh)\nsource /usr/share/omarchy/default/bash/env-bootstrap 2>/dev/null\n' >> "$HOME/.zshenv"
fi
ZRC="$HOME/.config/zsh/.zshrc"
if [ -f "$ZRC" ] && ! grep -q "default/bash/rc" "$ZRC" 2>/dev/null; then
  sed -i '1a source "${OMARCHY_PATH:-/usr/share/omarchy}/default/bash/rc" 2>/dev/null' "$ZRC"
fi
bash "$DOTFILES_DIR/setup-zsh-plugins.sh" 2>/dev/null || true

step "7/8 omp config + keys (SECRET — not in this public repo)"
if [ -n "$OMP_SOURCE" ]; then
  mkdir -p "$HOME/.omp/agent" "$HOME/.omp/remote-host"
  rsync -a -e ssh "$OMP_SOURCE":~/.omp/agent/ "$HOME/.omp/agent/" 2>/dev/null && echo "  ported omp config" || echo "  ⚠️  omp rsync failed"
  rsync -a -e ssh "$OMP_SOURCE":~/.omp/remote-host/ "$HOME/.omp/remote-host/" 2>/dev/null || true
else
  echo "  omp config+keys are secret. After setup, transfer from your other machine:"
  echo "    rsync -a -e ssh <machine>:~/.omp/agent/ ~/.omp/agent/"
  echo "    rsync -a -e ssh <machine>:~/.omp/remote-host/ ~/.omp/remote-host/"
fi

step "8/8 Reload Hyprland"
hyprctl reload 2>/dev/null || true

echo
echo "✅ Omarchy setup complete. Terminal=ghostty · Browser=zen · zsh=login · overlay=Super+Shift+K."
echo "   Open a new terminal (or log out/in) to get zsh."
