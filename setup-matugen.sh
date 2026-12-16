#!/usr/bin/env bash
set -euo pipefail

FORCE=0
WALLPAPER=""

info() { printf "\033[1;34m[INFO]\033[0m  %s\n" "$*"; }
warn() { printf "\033[1;33m[WARN]\033[0m  %s\n" "$*"; }
error() {
  printf "\033[1;31m[ERROR]\033[0m %s\n" "$*"
  exit 1
}

usage() {
  cat <<'EOF'
Usage: ./setup-matugen.sh [--force] [wallpaper]

Set up matugen-driven colors for Claude Code helpers:
  - install/update the claude-skins plugin when claude is available
  - apply cached matugen colors to ccstatusline and claude-skins
  - when a wallpaper path is given, run matugen -m dark image <wallpaper>
    first, which also triggers the post_hook scripts

Options:
  --force     Update the claude-skins plugin if already installed
  -h, --help  Show this help
EOF
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --force) FORCE=1 ;;
    -h|--help) usage; exit 0 ;;
    -*) error "Unknown option: $1 (try --help)" ;;
    *)
      if [ -n "$WALLPAPER" ]; then
        error "Only one wallpaper path can be given."
      fi
      WALLPAPER="$1"
      ;;
  esac
  shift
done

if ! command -v jq >/dev/null 2>&1; then
  error "jq not found; install jq first."
fi

if [ ! -f "$HOME/.config/matugen/config.toml" ]; then
  error "~/.config/matugen/config.toml not found; run install.sh first."
fi

setup_claude_plugins() {
  if ! command -v claude >/dev/null 2>&1; then
    warn "claude not found, skipping skins plugin."
    return 0
  fi

  if claude plugin list --json 2>/dev/null | grep -Fq '"skins@hellosverre-mods"'; then
    if [ "$FORCE" -ne 1 ]; then
      info "skins plugin already installed, skipping."
      return 0
    fi
    info "Updating skins plugin (--force)..."
    claude plugin marketplace update hellosverre-mods || warn "Failed to update hellosverre-mods marketplace."
    claude plugin update skins@hellosverre-mods || warn "Failed to update skins plugin."
    return 0
  fi

  info "Installing skins plugin..."
  if ! claude plugin marketplace list 2>/dev/null | grep -Fq 'hellosverre-mods'; then
    claude plugin marketplace add hellosverre/claude-skins || warn "Failed to add hellosverre-mods marketplace."
  fi
  claude plugin install skins@hellosverre-mods -y || warn "Failed to install skins plugin."
}

setup_claude_plugins

if [ -n "$WALLPAPER" ]; then
  [ -f "$WALLPAPER" ] || error "Wallpaper not found: $WALLPAPER"
  command -v matugen >/dev/null 2>&1 || error "matugen not found."
  info "Running matugen with wallpaper: $WALLPAPER"
  matugen -m dark image "$WALLPAPER"
else
  info "Applying cached matugen colors..."
  if [ -f "$HOME/.cache/ccstatusline-colors.json" ]; then
    bash "$HOME/.config/matugen/apply-ccstatusline.sh"
  else
    warn "No cached ccstatusline colors (~/.cache/ccstatusline-colors.json); run matugen or pass a wallpaper."
  fi
  if [ -f "$HOME/.cache/claude-skins-colors.json" ]; then
    bash "$HOME/.config/matugen/apply-claude-skins.sh"
  else
    warn "No cached claude-skins colors (~/.cache/claude-skins-colors.json); run matugen or pass a wallpaper."
  fi
  if [ -f "$HOME/.cache/matugen-tmux-theme.conf" ]; then
    bash "$HOME/.config/matugen/apply-tmux.sh"
  else
    warn "No cached tmux colors (~/.cache/matugen-tmux-theme.conf); run matugen or pass a wallpaper."
  fi
fi

if ! command -v ccstatusline >/dev/null 2>&1; then
  warn "ccstatusline command not found; settings were updated, but install ccstatusline to use the status line."
fi

info "Done. Restart Claude Code to load the matugen skin if it was updated."
