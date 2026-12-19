#!/usr/bin/env bash
set -euo pipefail

info() { printf "\033[1;34m[INFO]\033[0m  %s\n" "$*"; }
warn() { printf "\033[1;33m[WARN]\033[0m  %s\n" "$*"; }
error() {
  printf "\033[1;31m[ERROR]\033[0m %s\n" "$*"
  exit 1
}

has() { command -v "$1" &>/dev/null; }

pkg_installed() {
  pacman -Q "$1" >/dev/null 2>&1 && return 0
  pacman -Qg "$1" >/dev/null 2>&1
}

FORCE=0
USE_TUI=1

usage() {
  cat <<'EOF'
Usage: ./setup.sh [--force] [--no-tui]

Install missing packages and write missing configuration. Entries that are
already installed or configured are skipped.

With --force, package/config steps are run again where safe; destructive
disk steps (swapfile, zram) are still only run when missing.

Options:
  --force     Reinstall/rewrite existing packages and configs
  --no-tui    Skip package checklists and use every candidate
  -h, --help  Show this help
EOF
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --force) FORCE=1 ;;
    --no-tui) USE_TUI=0 ;;
    -h|--help) usage; exit 0 ;;
    *) error "Unknown option: $1 (try --help)" ;;
  esac
  shift
done

SELECTED_PACKAGES=()

select_packages() {
  local title="$1"
  shift
  local candidates=("$@")
  SELECTED_PACKAGES=()

  if [ "${#candidates[@]}" -eq 0 ]; then
    return 0
  fi

  if [ "$USE_TUI" -eq 1 ] && [ -t 0 ] && [ -t 1 ] && has whiptail; then
    local args=()
    local pkg
    for pkg in "${candidates[@]}"; do
      args+=("$pkg" "" "ON")
    done
    local result
    if ! result=$(whiptail --title "setup.sh" --separate-output --checklist "$title" 22 78 14 "${args[@]}" 3>&1 1>&2 2>&3); then
      error "Package selection cancelled."
    fi
    if [ -n "$result" ]; then
      mapfile -t SELECTED_PACKAGES <<< "$result"
    fi
    return 0
  fi

  if [ "$USE_TUI" -eq 1 ]; then
    warn "whiptail or an interactive terminal is unavailable; selecting all candidates."
  fi
  SELECTED_PACKAGES=("${candidates[@]}")
}

# ── archlinuxcn ────────────────────────────────────────────

setup_archlinuxcn() {
  info "Checking archlinuxcn repository..."
  if grep -q "archlinuxcn" /etc/pacman.conf 2>/dev/null && [ "$FORCE" -ne 1 ]; then
    info "archlinuxcn already configured, skipping."
    return 0
  fi

  if ! grep -q "archlinuxcn" /etc/pacman.conf 2>/dev/null; then
    {
      echo "[archlinuxcn]"
      echo "Server = https://repo.archlinuxcn.org/\$arch"
      echo "SigLevel = Optional TrustAll"
    } | sudo tee -a /etc/pacman.conf
    info "archlinuxcn added."
  fi
  sudo pacman -Sy --noconfirm
  sudo pacman -S --needed --noconfirm archlinuxcn-keyring
  info "archlinuxcn ready."
}

# ── pacman ─────────────────────────────────────────────────

setup_pacman() {
  local packages=(
    noto-fonts-emoji nvm fvm jenv pyenv android-tools net-tools tree bat fastfetch
    curl neovim vim ghostty fcitx5-im fcitx5-rime btrfs-progs ttf-jetbrains-mono-nerd wl-clipboard cliphist tmux ripgrep btop
    zram-generator p7zip reflector jq imv mpv
    ffmpegthumbnailer gst-plugins-base gst-plugins-good gst-libav
    ddcutil obs-studio inter-font ttf-fira-code zenity baobab gdu
    dnsmasq clang cmake os-prober grub efibootmgr dconf-editor wine
    fsearch less
    niri quickshell matugen satty wf-recorder slurp
    dgop accountsservice
    base-devel
  )

  local missing=()
  local pkg
  for pkg in "${packages[@]}"; do
    pkg_installed "$pkg" || missing+=("$pkg")
  done

  if [ "$FORCE" -ne 1 ] && [ "${#missing[@]}" -eq 0 ]; then
    info "pacman packages already installed, skipping."
    return 0
  fi

  local candidates=()
  if [ "$FORCE" -eq 1 ]; then
    candidates=("${packages[@]}")
  else
    candidates=("${missing[@]}")
  fi

  select_packages "Select pacman packages to install (space: toggle, enter: confirm)" "${candidates[@]}"
  local selected=("${SELECTED_PACKAGES[@]}")
  if [ "${#selected[@]}" -eq 0 ]; then
    info "No pacman packages selected, skipping."
    return 0
  fi

  if [ "$FORCE" -eq 1 ]; then
    info "Installing/updating selected pacman packages (--force): ${selected[*]}"
    sudo pacman -Syu --needed --noconfirm "${selected[@]}"
  else
    info "Installing selected pacman packages: ${selected[*]}"
    sudo pacman -S --needed --noconfirm "${selected[@]}"
  fi
  info "pacman packages installed."
}

# ── yay ────────────────────────────────────────────────────

setup_yay() {
  if has yay; then
    info "yay already installed."
  else
    info "Building yay from AUR..."
    mkdir -p ~/develop/github
    rm -rf ~/develop/github/yay
    git clone https://aur.archlinux.org/yay.git ~/develop/github/yay
    (cd ~/develop/github/yay && makepkg -si --noconfirm)
    rm -rf ~/develop/github/yay
    info "yay installed."
  fi

  local packages=(
    niri-sidebar-git rime-ice-git ttf-jetbrains-maple-mono-nf-xx-xx
    visual-studio-code-bin aliyun-adrive-bin clash-verge-rev-bin
    linuxqq-wayland-fix-git paru android-studio
    ab-download-manager-bin wps-office-cn
    dux-shell
  )

  local missing=()
  local pkg
  for pkg in "${packages[@]}"; do
    pkg_installed "$pkg" || missing+=("$pkg")
  done

  if [ "$FORCE" -ne 1 ] && [ "${#missing[@]}" -eq 0 ]; then
    info "AUR packages via yay already installed, skipping."
    return 0
  fi

  local candidates=()
  if [ "$FORCE" -eq 1 ]; then
    candidates=("${packages[@]}")
  else
    candidates=("${missing[@]}")
  fi

  select_packages "Select AUR packages to install via yay (space: toggle, enter: confirm)" "${candidates[@]}"
  local selected=("${SELECTED_PACKAGES[@]}")
  if [ "${#selected[@]}" -eq 0 ]; then
    info "No AUR packages via yay selected, skipping."
    return 0
  fi

  if [ "$FORCE" -eq 1 ]; then
    info "Installing/updating selected AUR packages via yay (--force): ${selected[*]}"
    yay -Syu --noconfirm --needed "${selected[@]}"
  else
    info "Installing selected AUR packages via yay: ${selected[*]}"
    yay -S --noconfirm --needed "${selected[@]}"
  fi
  info "yay packages installed."
}

# ── paru ───────────────────────────────────────────────────

setup_paru() {
  if ! has paru; then
    warn "paru not found, installing via yay..."
    yay -S --noconfirm paru
  fi

  local pkg="ttf-maplemono-nf-cn-unhinted"
  if pkg_installed "$pkg" && [ "$FORCE" -ne 1 ]; then
    info "paru packages already installed, skipping."
    return 0
  fi

  select_packages "Select AUR packages to install via paru (space: toggle, enter: confirm)" "$pkg"
  local selected=("${SELECTED_PACKAGES[@]}")
  if [ "${#selected[@]}" -eq 0 ]; then
    info "No paru packages selected, skipping."
    return 0
  fi

  info "Installing selected AUR packages via paru: ${selected[*]}"
  if [ "$FORCE" -eq 1 ]; then
    paru -S --noconfirm "${selected[@]}"
  else
    paru -S --noconfirm --needed "${selected[@]}"
  fi
  info "paru packages installed."
}

# ── fonts ──────────────────────────────────────────────────

setup_fonts() {
  local changed=0
  info "Configuring fontconfig..."
  local fontconfig_dir="$HOME/.config/fontconfig"
  mkdir -p "$fontconfig_dir"

  if [ ! -f "$fontconfig_dir/fonts.conf" ] || [ "$FORCE" -eq 1 ]; then
    cat >"$fontconfig_dir/fonts.conf" <<'EOF'
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "fonts.dtd">
<fontconfig>
  <alias>
    <family>monospace</family>
    <prefer>
      <family>ChillRoundM</family>
      <family>Maple Mono NF CN</family>
      <family>Maple Mono NF</family>
      <family>JetBrainsMono Nerd Font</family>
    </prefer>
  </alias>
  <alias>
    <family>sans-serif</family>
    <prefer>
      <family>ChillRoundM</family>
    </prefer>
  </alias>
  <alias>
    <family>serif</family>
    <prefer>
      <family>ChillRoundM</family>
    </prefer>
  </alias>
</fontconfig>
EOF
    info "fontconfig written."
    changed=1
  else
    info "fontconfig already exists, skipping."
  fi

  # ChillRoundM font
  local chill_dir="$HOME/.local/share/fonts"
  local chill_font="$chill_dir/ChillRoundM-SemiBold.ttf"
  if [ ! -f "$chill_font" ] || [ "$FORCE" -eq 1 ]; then
    info "Downloading ChillRoundM font..."
    mkdir -p "$chill_dir"
    if curl -fsSL "https://raw.githubusercontent.com/crowforkotlin/ChillRoundM-font/main/ChillRoundM-SemiBold.ttf" -o "$chill_font.tmp" &&
      mv "$chill_font.tmp" "$chill_font"; then
      info "ChillRoundM font installed."
      changed=1
    else
      rm -f "$chill_font.tmp"
      warn "ChillRoundM font download failed (network/proxy?), skipping."
    fi
  else
    info "ChillRoundM font already installed, skipping."
  fi

  # K2D font
  local k2d_dir="$HOME/.local/share/fonts/truetype/K2D"
  if [ ! -d "$k2d_dir" ] || [ "$FORCE" -eq 1 ]; then
    info "Downloading K2D font..."
    mkdir -p "$k2d_dir"
    curl -fsSL "https://fonts.google.com/download/list?family=K2D" 2>/dev/null |
      sed '1s/^)]}'\''//' 2>/dev/null |
      jq -r '.manifest.fileRefs[] | select(.url != null and (.filename | endswith(".ttf"))) | "\(.url)\t\(.filename)"' 2>/dev/null |
      xargs -r -n 2 -P 8 sh -c 'curl -fsSL -o "$HOME/.local/share/fonts/truetype/K2D/$2" "$1" 2>/dev/null' _ \
      || warn "K2D font download failed (network/proxy?), skipping."
    info "K2D font installed."
    changed=1
  else
    info "K2D font already installed, skipping."
  fi

  # GTK font
  local gtk_font="K2D:weight=semibold 11"
  if [ "$FORCE" -ne 1 ] && [ "$(gsettings get org.gnome.desktop.interface font-name 2>/dev/null || true)" = "'$gtk_font'" ]; then
    info "GTK font already set, skipping."
  else
    info "Setting GTK font..."
    gsettings set org.gnome.desktop.interface font-name "$gtk_font" \
      || warn "Failed to set GTK font via gsettings (needs a D-Bus session), skipping."
    changed=1
  fi

  # Refresh font cache only when something changed
  if [ "$changed" -eq 1 ] || [ "$FORCE" -eq 1 ]; then
    fc-cache -fv
    info "Font cache refreshed."
  else
    info "Fonts already configured, skipping cache refresh."
  fi
}

# ── cursor ─────────────────────────────────────────────────

setup_cursor() {
  info "Installing BreezeX cursor themes..."
  local icons_dir="$HOME/.local/share/icons"
  mkdir -p "$icons_dir"

  local installed=0
  for variant in Dark Light Black; do
    if [ ! -d "$icons_dir/BreezeX-${variant}" ] || [ "$FORCE" -eq 1 ]; then
      curl -L "https://github.com/ful1e5/BreezeX_Cursor/releases/download/v2.0.1/BreezeX-${variant}.tar.xz" |
        tar -xJ -C "$icons_dir/"
      installed=$((installed + 1))
    else
      info "BreezeX-${variant} already installed."
    fi
  done

  if [ "$installed" -gt 0 ]; then
    info "BreezeX cursors installed."
  fi
}

# ── memory (zram + swap) ──────────────────────────────────

setup_memory() {
  info "Configuring zram (8 GB)..."
  if [ ! -f /etc/systemd/zram-generator.conf ] || ! grep -q "zram0" /etc/systemd/zram-generator.conf; then
    echo -e "[zram0]\nzram-size = min(ram, 8192)\ncompression-algorithm = zstd" |
      sudo tee /etc/systemd/zram-generator.conf
    sudo systemctl daemon-reload
    sudo systemctl restart systemd-zram-setup@zram0.service || warn "zram service failed to start, continuing."
    info "zram configured."
  else
    info "zram already configured."
  fi

  info "Configuring swapfile (10 GB)..."
  if ! grep -q "/swapfile" /etc/fstab 2>/dev/null; then
    sudo dd if=/dev/zero of=/swapfile bs=1M count=10240 status=progress
    sudo chmod 600 /swapfile
    sudo mkswap /swapfile
    sudo swapon /swapfile
    echo '/swapfile none swap defaults 0 0' | sudo tee -a /etc/fstab
    info "Swap configured."
  else
    info "Swap already configured."
  fi

  zramctl || true
  swapon --show || true
  free -h
}

# ── brightness ─────────────────────────────────────────────

setup_brightness() {
  local need_config=0 need_modprobe=0 need_pkg=0 need_group=0

  if [ ! -f /etc/modules-load.d/i2c_dev.conf ] || ! grep -qx i2c_dev /etc/modules-load.d/i2c_dev.conf 2>/dev/null; then
    need_config=1
  fi
  [ -d /sys/module/i2c_dev ] || need_modprobe=1
  pkg_installed ddcutil || need_pkg=1
  if ! id -nG "$USER" | tr ' ' '\n' | grep -qx i2c; then
    need_group=1
  fi

  if [ "$FORCE" -ne 1 ] && [ "$need_config" -eq 0 ] && [ "$need_modprobe" -eq 0 ] && [ "$need_pkg" -eq 0 ] && [ "$need_group" -eq 0 ]; then
    info "Brightness control already configured, skipping."
    return 0
  fi

  info "Configuring brightness control (ddcutil)..."
  if [ "$need_modprobe" -eq 1 ] || [ "$FORCE" -eq 1 ]; then
    sudo modprobe i2c_dev 2>/dev/null || warn "i2c_dev module unavailable (VM/container?), skipping."
  fi
  if [ "$need_config" -eq 1 ] || [ "$FORCE" -eq 1 ]; then
    printf 'i2c_dev\n' | sudo tee /etc/modules-load.d/i2c_dev.conf >/dev/null
  fi
  if [ "$need_pkg" -eq 1 ] || [ "$FORCE" -eq 1 ]; then
    sudo pacman -S --needed --noconfirm ddcutil
  fi
  if [ "$need_group" -eq 1 ] || [ "$FORCE" -eq 1 ]; then
    sudo usermod -aG i2c "$USER"
    info "Brightness control configured. Re-login required for group change."
  else
    info "Brightness control configured."
  fi
}

# ── fcitx5 themes ──────────────────────────────────────────

setup_fcitx5() {
  info "Installing fcitx5 mellow themes..."
  local themes_dir="$HOME/.local/share/fcitx5/themes"
  if [ ! -d "$themes_dir" ] || [ -z "$(ls -A "$themes_dir" 2>/dev/null)" ] || [ "$FORCE" -eq 1 ]; then
    local tmp_dir
    tmp_dir="$(mktemp -d)"
    git clone https://github.com/sanweiya/fcitx5-mellow-themes.git "$tmp_dir/fcitx5-mellow-themes"
    mkdir -p "$themes_dir"
    cp -r "$tmp_dir/fcitx5-mellow-themes/mellow-"* "$themes_dir/"
    rm -rf "$tmp_dir"
    info "fcitx5 themes installed."
  else
    info "fcitx5 themes already installed."
  fi

  # Rime config
  info "Configuring rime..."
  local rime_dir="$HOME/.local/share/fcitx5/rime"
  mkdir -p "$rime_dir"
  if [ ! -f "$rime_dir/default.custom.yaml" ] || [ "$FORCE" -eq 1 ]; then
    cat >"$rime_dir/default.custom.yaml" <<'EOF'
patch:
  schema_list:
    - schema: rime_ice
  "menu/page_size": 5
  key_binder/bindings:
    - { accept: bracketleft, send: Page_Up, when: has_menu }
    - { accept: bracketright, send: Page_Down, when: has_menu }
    - { accept: Left, send: Up, when: has_menu }
    - { accept: Right, send: Down, when: has_menu }
EOF
    info "rime config written."
  else
    info "rime config already exists, skipping."
  fi
}

# ── workspace directories ──────────────────────────────────

setup_directories() {
  if [ -d ~/develop/github ] && [ -d ~/develop/work ] && [ -d ~/develop/agents ]; then
    info "Workspace directories already exist, skipping."
    return 0
  fi
  info "Creating workspace directories..."
  mkdir -p ~/develop/github ~/develop/work ~/develop/agents
  info "Directories ready."
}

# ── Main ───────────────────────────────────────────────────

echo
echo "  Arch Linux Environment Setup"
echo "  ============================"
echo

setup_archlinuxcn
setup_pacman
setup_yay
setup_paru
setup_directories
setup_fonts
setup_cursor
setup_memory
setup_brightness
setup_fcitx5

echo
info "Setup complete. Re-login may be required for some changes to take effect."
