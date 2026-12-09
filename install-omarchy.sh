#!/bin/bash
# One-shot Omarchy Linux dotfiles setup (x86_64 and Apple Silicon aarch64).
# Usage:
#   bash install-omarchy.sh                     # core Omarchy-native setup
#   bash install-omarchy.sh --with-flatpaks     # also install BambuStudio/Ghidra/Obsidian Flatpaks
#   bash install-omarchy.sh --with-teensy       # also install/build teensy_loader_cli
#   OMP_SOURCE=<ssh-host> bash install-omarchy.sh
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OM="$DOTFILES_DIR/omarchy"
OMP_SOURCE="${OMP_SOURCE:-}"
WITH_FLATPAKS=0
WITH_TEENSY=0

for arg in "$@"; do
  case "$arg" in
    --with-flatpaks) WITH_FLATPAKS=1 ;;
    --with-teensy)   WITH_TEENSY=1 ;;
    -h|--help)
      sed -n '2,7p' "$0"
      exit 0
      ;;
    *) echo "Unknown flag: $arg" >&2; exit 2 ;;
  esac
done

step() { printf '\n\033[1;36m▸ %s\033[0m\n' "$*"; }
copy() { # copy <repo-rel> <home-rel>; backs up any existing real file/dir once
  local src="$DOTFILES_DIR/$1" tgt="$HOME/$2"
  [ -e "$src" ] || { echo "  skip (missing in repo): $1"; return; }
  if [ -e "$tgt" ] && [ ! -L "$tgt" ] && [ ! -e "$tgt.omarchy.bak" ]; then
    mv "$tgt" "$tgt.omarchy.bak" 2>/dev/null || true
  elif [ -e "$tgt" ] || [ -L "$tgt" ]; then
    rm -rf "$tgt"
  fi
  mkdir -p "$(dirname "$tgt")"
  cp -a "$src" "$tgt"
}

ARCH="$(uname -m)"

step "1/8 Packages (sudo; enter password when prompted)"
PACMAN_PKGS=(
  stow feh zsh zsh-autosuggestions zsh-syntax-highlighting zsh-history-substring-search
  jdk21-openjdk gradle scrcpy android-tools python-pyusb
)
if [ "$WITH_FLATPAKS" -eq 1 ]; then
  PACMAN_PKGS+=(flatpak)
fi
if [ "$ARCH" = "x86_64" ]; then
  PACMAN_PKGS+=(ghidra obsidian)
  [ "$WITH_TEENSY" -eq 1 ] && PACMAN_PKGS+=(teensy-loader-cli)
fi
sudo pacman -S --needed --noconfirm "${PACMAN_PKGS[@]}" \
    || echo "⚠️  install aborted — run that pacman line manually."

step "2/8 Optional Flatpaks & Teensy CLI (opt-in via --with-flatpaks / --with-teensy)"
if [ "$WITH_FLATPAKS" -eq 1 ] && command -v flatpak >/dev/null 2>&1; then
  flatpak remote-add --if-not-exists --user flathub https://flathub.org/repo/flathub.flatpakrepo \
    || echo "⚠️  failed to add Flathub remote"
  FLATPAK_APPS=(com.bambulab.BambuStudio)
  if [ "$ARCH" != "x86_64" ]; then
    FLATPAK_APPS+=(org.ghidra_sre.Ghidra md.obsidian.Obsidian)
  fi
  flatpak install -y --user flathub "${FLATPAK_APPS[@]}" \
    || echo "⚠️  some Flatpak installs failed — retry: flatpak install --user flathub ${FLATPAK_APPS[*]}"
else
  echo "  skip Flatpaks (pass --with-flatpaks to install)"
fi

if [ "$WITH_TEENSY" -eq 1 ] && ! command -v teensy-loader-cli >/dev/null 2>&1 && ! command -v teensy_loader_cli >/dev/null 2>&1; then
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
      echo "  ⚠️  teensy_loader_cli build failed"
    fi
    rm -rf "$TL_TMP"
  fi
else
  echo "  skip Teensy CLI (pass --with-teensy to install)"
fi

step "3/8 Copy portable base configs (nvim, zsh, shell, lf, tmux, .zshenv) — preserves Omarchy hypr & ghostty"
for p in .config/nvim .config/zsh .config/shell .config/lf .zshenv .tmux.conf; do
  copy "base/$p" "$p"
done
# Remove legacy dwm/startx .zprofile symlink from base/.config/zsh
rm -f "$HOME/.config/zsh/.zprofile"
mkdir -p "$HOME/.cache/zsh" "$HOME/.local/bin"
if [ -d "$DOTFILES_DIR/base/.local/bin" ]; then
  for f in "$DOTFILES_DIR"/base/.local/bin/*; do
    [ -f "$f" ] && cp -a "$f" "$HOME/.local/bin/$(basename "$f")"
  done
fi

step "4/8 Omarchy Hyprland overrides (monitors, input, bindings, looknfeel, autostart, hyprsunset 2000K, overlays)"
mkdir -p "$HOME/.config/hypr/scripts"
for f in monitors.lua input.lua bindings.lua looknfeel.lua autostart.lua hyprsunset.conf; do
  copy "omarchy/hypr/$f" ".config/hypr/$f"
done
cp -a "$OM/scripts/kb-layout-overlay.sh" "$HOME/.config/hypr/scripts/"
chmod +x "$HOME/.config/hypr/scripts/kb-layout-overlay.sh"
if [ -f "$DOTFILES_DIR/base/.config/hypr/scripts/glove80_layout.png" ]; then
  cp -a "$DOTFILES_DIR/base/.config/hypr/scripts/glove80_layout.png" "$HOME/.config/hypr/scripts/glove80_layout.png"
fi

step "5/8 Omarchy defaults, dock, wallpaper, plugins & Herdr integrations"
omarchy default terminal ghostty || echo "  ⚠️  terminal default failed"
omarchy default browser    zen     || echo "  ⚠️  browser default failed"
omarchy dock visibility    off     || echo "  ⚠️  dock visibility failed"

if [ -f "$DOTFILES_DIR/base/.config/hypr/current-wallpaper.jpg" ]; then
  mkdir -p "$HOME/.config/omarchy/backgrounds/tokyo-night"
  cp -a "$DOTFILES_DIR/base/.config/hypr/current-wallpaper.jpg" \
        "$HOME/.config/omarchy/backgrounds/tokyo-night/current-wallpaper.jpg"
  omarchy theme bg set "$HOME/.config/omarchy/backgrounds/tokyo-night/current-wallpaper.jpg" \
    || echo "  ⚠️  wallpaper set failed"
fi

if command -v omarchy >/dev/null 2>&1; then
  # Paper Mode plugin + White-theme toggle customization
  PAPER_DIR="$HOME/.config/omarchy/plugins/io.github.prathamesh913.paper-mode"
  if [ ! -d "$PAPER_DIR" ]; then
    omarchy plugin add https://github.com/Prathamesh913/paper-mode.git --enable --yes \
      || echo "  ⚠️  paper-mode plugin install failed"
  else
    omarchy plugin enable io.github.prathamesh913.paper-mode --section right 2>/dev/null || true
  fi
  if [ -d "$PAPER_DIR/services" ] && [ -f "$OM/plugins/paper-mode/PaperModeService.qml" ]; then
    cp -a "$OM/plugins/paper-mode/PaperModeService.qml" "$PAPER_DIR/services/PaperModeService.qml"
  fi

  # Local AI plugin
  if [ ! -d "$HOME/.config/omarchy/plugins/sero.local-ai" ]; then
    omarchy plugin add https://github.com/0xSero/omarchy-local-ai --enable --yes \
      || echo "  ⚠️  omarchy-local-ai plugin install failed"
  fi

  # 2000K Nightlight service clone + Omarchy menu override
  NL_DIR="$HOME/.config/omarchy/plugins/$(id -un).nightlight"
  if [ ! -d "$NL_DIR" ]; then
    omarchy plugin clone omarchy.nightlight || echo "  ⚠️  nightlight plugin clone failed"
  fi
  if [ -d "$NL_DIR" ] && [ -f "$OM/plugins/nightlight/Service.qml" ]; then
    cp -a "$OM/plugins/nightlight/Service.qml" "$NL_DIR/Service.qml"
  fi
  if [ -f "$OM/extensions/omarchy-menu.jsonc" ]; then
    mkdir -p "$HOME/.config/omarchy/extensions"
    cp -a "$OM/extensions/omarchy-menu.jsonc" "$HOME/.config/omarchy/extensions/omarchy-menu.jsonc"
  fi
fi

# Chromium external extensions matching Zen Browser setup
if command -v chromium >/dev/null 2>&1; then
  CHROMIUM_EXT_IDS=(
    eimadpbcbfnmbkopoojfekhnkhdbieeh  # Dark Reader
    mnjggcdmjocbbbhaepdhchncahnbgone  # SponsorBlock for YouTube
    gebbhagfogifgggkldgodflihgfeippi  # Return YouTube Dislike
    khncfooichmfjbepaaaebmommgaepoid  # Unhook
    phmcfcbljjdlomoipaffekhgfnpndbef  # Hide YouTube Thumbnails
    mmefeobjcchickbjelledfhagoddcklp  # Hide View Count
    fjcldmjmjhkklehbacihaiopjklihlgg  # News Feed Eradicator
    ljipkdpcjbmhkdjjmbbaggebcednbbme  # Behind The Overlay
    cndibmoanboadcifjkjbdpjgfedanolh  # BetterCampus
    kabafodfnabokkkddjbnkgbcbmipdlmb  # Tasks for Canvas
    pnhdnpnnffpijjbnhnipkehhibchdeok  # EpubPress
    hafcajcllbjnoolpfngclfmmgpikdhlm  # Monochromate
  )
  EXT_TMP="$(mktemp -d)"
  for id in "${CHROMIUM_EXT_IDS[@]}"; do
    printf '{"external_update_url": "https://clients2.google.com/service/update2/crx"}\n' > "$EXT_TMP/$id.json"
  done
  sudo install -d -m 0755 /usr/share/chromium/extensions && \
    sudo install -m 0644 "$EXT_TMP"/*.json /usr/share/chromium/extensions/ \
    || echo "  ⚠️  Chromium external extensions install skipped"
  rm -rf "$EXT_TMP"
fi

if command -v herdr >/dev/null 2>&1; then
  for agent in omp antigravity-cli codex; do
    herdr integration install "$agent" || echo "  ⚠️  herdr integration install $agent failed"
  done
fi

step "6/8 zsh as login shell + preserve Omarchy environment"
chsh -s /usr/bin/zsh 2>/dev/null || sudo chsh -s /usr/bin/zsh "$(id -un)" 2>/dev/null \
  || echo "  ⚠️  run: sudo chsh -s /usr/bin/zsh"
if ! grep -q "env-bootstrap" "$HOME/.zshenv" 2>/dev/null; then
  printf '\n# Omarchy environment (preserved for zsh)\nsource /usr/share/omarchy/default/bash/env-bootstrap 2>/dev/null\n' >> "$HOME/.zshenv"
fi
bash "$DOTFILES_DIR/setup-zsh-plugins.sh" 2>/dev/null || true

step "7/8 omp config + keys (SECRET — not in this public repo)"
if [ -n "$OMP_SOURCE" ]; then
  mkdir -p "$HOME/.omp/agent" "$HOME/.omp/remote-host"
  rsync -a -e ssh "$OMP_SOURCE":~/.omp/agent/ "$HOME/.omp/agent/" 2>/dev/null && echo "  ported omp config" || echo "  ⚠️  omp rsync failed"
  rsync -a -e ssh "$OMP_SOURCE":~/.omp/remote-host/ "$HOME/.omp/remote-host/" 2>/dev/null || true
else
  echo "  omp config+keys are secret. Restore from backup or transfer:"
  echo "    rsync -a -e ssh <machine>:~/.omp/agent/ ~/.omp/agent/"
fi

step "8/8 Reload Hyprland, hyprsunset & Omarchy shell"
hyprctl reload 2>/dev/null || true
setsid uwsm-app -- hyprsunset </dev/null >/dev/null 2>&1 &
omarchy restart shell 2>/dev/null || true

echo
echo "✅ Omarchy setup complete. Terminal=ghostty (themed) · Browser=zen · Dock=off · Nightlight=2000K · PaperMode=White+shader · zsh=login."
echo "   Log out and back in so new terminals inherit SHELL=/usr/bin/zsh."
