# IlyaasK's Dotfiles

These are my personal dotfiles, configured for **Omarchy Linux** (Arch + Hyprland + Quickshell), **Fedora Asahi Remix**, and **macOS**. On Fedora/macOS they use GNU Stow (`base/`); on Omarchy they apply native overrides from `omarchy/` without clobbering Omarchy-managed configs.

## Setup Instructions

### 1. Clone the repository
```bash
git clone https://github.com/IlyaasK/.dotfiles.git ~/.dotfiles
cd ~/.dotfiles
```

### 2. Install Packages
Depending on your operating system, run the correct installer to get all required CLI utilities and GUI applications:

**For macOS (Requires Homebrew):**
```bash
bash install-mac.sh
```

**For Fedora Asahi:**
```bash
bash install-fedora.sh
```

**For Arch Linux:**
```bash
bash install-arch.sh
```

### 3. Deploy Configs
Once the packages are installed, deploy the symlinks to your home directory:
```bash
./deploy.sh
```
*Note: This script will automatically backup any existing folders in `~/.config/` or `~/.zshenv` to `.bak` before symlinking to avoid conflicts.*

**Hyprland config**: the live config is `~/.config/hypr/hyprland.lua` (Lua, requires Hyprland ≥ 0.56). The legacy `hyprland.conf` is gone — `hyprland.lua` is the single source of truth. The `Super+K` keyboard-layout overlay (hold to show, release to hide) uses `~/.config/hypr/scripts/split_keeb_layout.sh`, which needs `feh` and `python3` (both installed by the Linux installers above).

`Super+Shift+P` toggles White + Paper mode, including the Ghostty palette, GTK appearance, wallpaper, and screen shader; pressing it again restores the previous appearance. Hyprland's Lua configuration owns the binding and monitor events, while `scripts/toggle-paper.py` coordinates the external applications. If the toggle reports a hyprpaper IPC error, restart hyprpaper and retry. The laptop is disabled only when Hyprland identifies the Bigme by its display description.

### 4. macOS Aesthetics & Window Management
If you are running macOS, you can configure it to behave like a tiling window manager (similar to Hyprland) using AeroSpace and JankyBorders. Run the aesthetics script:
```bash
./setup-mac-aesthetics.sh
```
This script will:
1. Remap Caps Lock to Escape
2. Remap macOS menu Copy/Paste/Cut/Quit to Alt+C/V/X/Q
3. Disable macOS system animations for instant window tiling
4. Install and start JankyBorders (for active window borders)
5. Set your desktop wallpaper

### 5. Omarchy (Arch-based — x86_64 & Apple Silicon)
Omarchy is Arch-based (Hyprland Lua + Quickshell). One-shot setup (or `./deploy.sh --omarchy`):
```bash
git clone https://github.com/IlyaasK/.dotfiles.git ~/.dotfiles && cd ~/.dotfiles
bash install-omarchy.sh
```
Optional flags: `--with-flatpaks` (Bambu Studio, Ghidra, Obsidian) and `--with-teensy` (`teensy_loader_cli`).

What `install-omarchy.sh` configures:
- Installs packages (`stow`, `feh`, `zsh` + plugins, `jdk21-openjdk`, `gradle`, `scrcpy`, `android-tools`, `python-pyusb`).
- Copies portable configs (`nvim`, `zsh`, `shell`, `lf`, `tmux`, `.zshenv`, `~/.local/bin/*`) while preserving Omarchy's dynamically themed Ghostty config and Quickshell menu.
- Applies `omarchy/hypr/` overrides (`monitors.lua`, `input.lua`, `bindings.lua`, `looknfeel.lua`, `autostart.lua`, `hyprsunset.conf` with 2000K nightlight from 18:00–06:00) and the `Super+Shift+K` Glove80 overlay.
- Sets defaults (`ghostty`, `zen`), disables the bottom dock (`omarchy dock visibility off`), sets the Firewatch wallpaper, installs `paper-mode` (customized to switch Omarchy to its `White` theme + shader on `Super+Shift+P` and restore on off) + `sero.local-ai`, and installs Herdr integrations (`omp`, `antigravity-cli`, `codex`).
- Makes `zsh` the login shell while preserving Omarchy's `env-bootstrap` in `~/.zshenv` and ports `~/.omp` when `OMP_SOURCE` is set.

## Directory Structure
- `base/` - The core GNU Stow package. Everything in here perfectly mirrors your home folder (`~/`). For example, `base/.config/` maps to `~/.config/`.
- `Brewfile` - Declarative Homebrew package and cask list for macOS.
- `install-mac.sh` - Installs macOS packages by running `brew bundle`.
- `install-fedora.sh` - Installs Fedora dnf packages.
- `install-arch.sh` - Installs Arch pacman/AUR packages (using paru).
- `install-omarchy.sh` - One-shot **Omarchy** (Arch + Hyprland + Quickshell) setup: packages, portable configs, Hyprland/hyprsunset overrides, wallpaper, plugins (`paper-mode` + `sero.local-ai`), Herdr integrations, zsh, omp.
- `omarchy/` - Omarchy-specific overrides (`hypr/{monitors,input,bindings,looknfeel,autostart}.lua`, `hypr/hyprsunset.conf`, `plugins/paper-mode/PaperModeService.qml`, `scripts/kb-layout-overlay.sh`).
- `setup-zsh-plugins.sh` - Installs Zsh plugins into `${XDG_DATA_HOME:-$HOME/.local/share}/zsh/plugins` for platforms that do not provide them through the package manager.
- `setup-ai-skills.sh` - Installs Cursor plugins from `cursor/plugins` into Cursor, Claude Code, and Codex.
- `setup-git.sh` - Configures Git and generates an SSH key for GitHub.
- `setup-updater-cron.sh` - Installs a weekly background cronjob to safely fetch OS updates.
- `setup-mac-aesthetics.sh` - Terminal commands to tweak macOS to feel like Hyprland.
- `setup-parallel.sh` - Shared helper for running independent setup tasks concurrently.
- `deploy.sh` - Uses Stow to safely link your dotfiles.

## AI Agent Skills

`setup-ai-skills.sh` keeps a local checkout of `https://github.com/cursor/plugins.git` in `${XDG_CACHE_HOME:-$HOME/.cache}/cursor-plugins` and links it into local agent config:

- Cursor plugins: `~/.cursor/plugins/local/<plugin>`
- Claude Code skills: `~/.claude/skills/<skill>`
- Codex skills: `${CODEX_HOME:-$HOME/.codex}/skills/<skill>`

Run it directly to update the installed skills/plugins:

```bash
bash setup-ai-skills.sh
```

Install only specific plugins:

```bash
bash setup-ai-skills.sh cursor-team-kit cli-for-agent create-plugin
```

Useful overrides:

```bash
AI_SKILL_PLUGINS="cursor-team-kit cli-for-agent" bash setup-ai-skills.sh
AI_SKILL_REPO_DIR="$HOME/src/cursor-plugins" bash setup-ai-skills.sh
```

Some Cursor plugins include Cursor-specific agents, hooks, rules, or Canvas workflows. Cursor gets the full plugin; Claude Code and Codex get only the portable `SKILL.md` skill directories. If two plugins provide the same skill name, the first marketplace entry wins and the duplicate is skipped.

## 🛡️ Safe Migration for Existing Machines
Because this repository is engineered using **GNU Stow** and **Homebrew/OS Package Managers**, it is incredibly safe to install on a machine that already has an active workspace.

If you are pulling these dotfiles down to an existing machine (like an established Mac):

1. **Package Managers are Idempotent**: If you run `bash install-mac.sh`, Homebrew will simply skip any apps you already have installed (e.g. `neovim` or `git`) without overwriting or destroying them.
2. **GNU Stow prevents Data Loss**: If Stow attempts to link a config file (like `~/.zshrc`) but notices you already have an existing physical file there, **it will throw an error and refuse to link**. It forces you to manually rename/backup your old config (`mv ~/.zshrc ~/.zshrc.bak`) and run `./deploy.sh` again, completely preventing accidental overwrites.
3. **SSH Key Preservation**: `./setup-git.sh` natively checks for existing `id_ed25519` SSH keys. If you already have one, it safely skips key generation to preserve your current GitHub access, and only appends the correct `~/.ssh/config` parameters.
