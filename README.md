<div align="left">

# dotfiles

Personal configuration files for Arch Linux.

</div>

## Overview

| Program                | Description                       |
| ---------------------- | --------------------------------- |
| **niri**               | Wayland compositor                |
| **ghostty**            | Terminal emulator                 |
| **nvim**               | Text editor (based on LazyVim)    |
| **tmux**               | Terminal multiplexer (oh-my-tmux) |
| **matugen**            | Color scheme generator            |
| **fcitx5**             | Input method framework            |
| **DankMaterialShell**  | QuickShell desktop UI             |

## Installation

### Dotfiles sync

```bash
git clone https://github.com/crowforkotlin/crowforkotlin.config.arch.git ~/.dotfiles
cd ~/.dotfiles
./install.sh
```

Initialize submodules, back up existing configs, and create symbolic links.

### System environment

```bash
./setup.sh
```

Install missing packages (pacman / yay / paru) with an optional whiptail package
checklist, configure fonts, cursor, swap, and brightness. Existing entries are
skipped; pass `--force` to redo, `--no-tui` to skip package selection.

### Matugen / Claude Code colors

```bash
./setup-matugen.sh [wallpaper]
```

Install the claude-skins plugin when `claude` is available, and apply matugen
colors to ccstatusline and claude-skins. Pass a wallpaper path to run matugen
first; without a path it reapplies the cached colors.

## Scripts

| Script             | Purpose                                      |
| ------------------ | -------------------------------------------- |
| `install.sh`       | Submodule init + symlink deployment          |
| `setup.sh`         | System packages and environment config       |
| `setup-matugen.sh` | claude-skins plugin + matugen color apply    |

## Documentation

Full setup guide:
[`Arch-Linux-Config.md`](https://github.com/crowforkotlin/crowforkotlin.github.io-source/blob/main/source/_posts/Unix/Arch-Linux-Config.md)
