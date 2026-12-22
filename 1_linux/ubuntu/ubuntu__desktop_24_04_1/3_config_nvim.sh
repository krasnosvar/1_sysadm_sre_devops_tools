#!/usr/bin/env bash
# Ubuntu Neovim + LazyVim idempotent setup script.
#
# Installs Neovim dependencies, sets vi/vim alternatives, and bootstraps a
# curated LazyVim setup in ~/.config/nvim without overwriting an existing
# working configuration.

set -euo pipefail

[ "$#" -eq 0 ] \
  || { printf 'No flags required; run ./3_config_nvim.sh\n' >&2; exit 2; }
[ "${EUID:-$(id -u)}" -ne 0 ] \
  || { printf 'Run as your normal user, not root.\n' >&2; exit 1; }

log() { printf '\033[1;34m[INFO]\033[0m %s\n' "$*"; }

missing_pkgs=()
for pkg in neovim git curl ripgrep fd-find unzip tar make gcc python3-pynvim; do
  if ! dpkg-query -W -f='${db:Status-Status}' "$pkg" 2>/dev/null \
    | grep -qx 'installed'; then
    missing_pkgs+=("$pkg")
  fi
done

if [ "${#missing_pkgs[@]}" -gt 0 ]; then
  log "Installing Neovim dependencies via APT: ${missing_pkgs[*]}"
  sudo apt-get update
  sudo apt-get install -y "${missing_pkgs[@]}"
fi

git config --global core.editor nvim

if [ -x /usr/bin/nvim ]; then
  sudo update-alternatives --install /usr/bin/vi vi /usr/bin/nvim 100
  sudo update-alternatives --install /usr/bin/vim vim /usr/bin/nvim 100
  sudo update-alternatives --set vi /usr/bin/nvim
  sudo update-alternatives --set vim /usr/bin/nvim
fi

NVIM_CONFIG_DIR="$HOME/.config/nvim"
if [ -f "$NVIM_CONFIG_DIR/lazy-lock.json" ] \
  || [ -d "$NVIM_CONFIG_DIR/lua" ]; then
  log "Existing Neovim config found; preserving it: $NVIM_CONFIG_DIR"
else
  if [ -e "$NVIM_CONFIG_DIR" ]; then
    backup_dir="${NVIM_CONFIG_DIR}_backup_$(date +%Y%m%d_%H%M%S)"
    log "Backing up $NVIM_CONFIG_DIR -> $backup_dir"
    mv "$NVIM_CONFIG_DIR" "$backup_dir"
  fi
  log "Cloning LazyVim starter into $NVIM_CONFIG_DIR ..."
  git clone --depth=1 https://github.com/LazyVim/starter "$NVIM_CONFIG_DIR"
  rm -rf "$NVIM_CONFIG_DIR/.git"
fi

PLUGINS_DIR="$NVIM_CONFIG_DIR/lua/plugins"
mkdir -p "$PLUGINS_DIR" "$HOME/my_projects"

tmp_spec="$(mktemp)"
cat > "$tmp_spec" <<'EOF'
-- Extra popular plugins layered on top of LazyVim starter.
return {
  { "nvim-lualine/lualine.nvim", opts = { options = { theme = "auto" } } },
  {
    "nvim-tree/nvim-tree.lua",
    cmd = { "NvimTreeToggle", "NvimTreeFindFile" },
    opts = {},
  },
  { "numToStr/Comment.nvim", opts = {} },
  { "lewis6991/gitsigns.nvim", opts = {} },
  { "akinsho/bufferline.nvim", event = "VeryLazy", opts = {} },
  { "lukas-reineke/indent-blankline.nvim", main = "ibl", opts = {} },
  { "windwp/nvim-autopairs", event = "InsertEnter", opts = {} },
  { "folke/which-key.nvim", opts = {} },
  {
    "catppuccin/nvim",
    name = "catppuccin",
    priority = 1000,
    config = function()
      vim.cmd.colorscheme("catppuccin-macchiato")
    end,
  },
}
EOF

if [ ! -f "$PLUGINS_DIR/extras.lua" ] \
  || ! cmp -s "$tmp_spec" "$PLUGINS_DIR/extras.lua"; then
  install -m 0644 "$tmp_spec" "$PLUGINS_DIR/extras.lua"
  log "Written: $PLUGINS_DIR/extras.lua"
fi
rm -f "$tmp_spec"

log "Syncing Neovim plugins headlessly..."
nvim --headless "+Lazy! sync" +qa || true
log "Neovim + LazyVim setup complete: $NVIM_CONFIG_DIR"
