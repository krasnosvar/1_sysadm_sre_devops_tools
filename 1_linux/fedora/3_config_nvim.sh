#!/usr/bin/env bash
# Fedora Neovim + LazyVim idempotent setup script.
#
# Installs Neovim dependencies and configures a curated LazyVim setup in
# ~/.config/nvim without overwriting an existing working configuration.
#
# Reference:
# https://fedoramagazine.org/configuring-neovim-on-fedora-as-an-ide-and-using-lazyvim/

set -euo pipefail

SCRIPT_DIR="$(dirname "$(realpath "$0")")"
# shellcheck source=lib_fedora_setup.sh
. "$SCRIPT_DIR/lib_fedora_setup.sh"

[ "$#" -eq 0 ] \
  || die "No flags required; run ./3_config_nvim.sh (idempotent)."

require_not_root
require_fedora_x86_64

log "Installing Neovim and developer dependencies via signed Fedora RPMs..."
dnf_install_if_missing \
  neovim git curl ripgrep fd-find unzip tar make gcc \
  python3 python3-neovim lazygit
ensure_fedora_nodejs

# --- Bootstrap LazyVim config without replacing an existing working config ---
NVIM_CONFIG_DIR="$HOME/.config/nvim"
backup_if_exists() {
  local p="$1"
  if [ -e "$p" ]; then
    local dest
    dest="${p}_backup_$(date +%Y%m%d_%H%M%S)"
    log "Backing up $p -> $dest"
    mv "$p" "$dest"
  fi
}

if [ -f "$NVIM_CONFIG_DIR/lazy-lock.json" ] \
  || [ -d "$NVIM_CONFIG_DIR/lua" ]; then
  log "Existing Neovim config found; preserving it: $NVIM_CONFIG_DIR"
elif [ -e "$NVIM_CONFIG_DIR" ]; then
  backup_if_exists "$NVIM_CONFIG_DIR"
  log "Cloning LazyVim starter into $NVIM_CONFIG_DIR ..."
  git clone --depth=1 https://github.com/LazyVim/starter "$NVIM_CONFIG_DIR"
  rm -rf "$NVIM_CONFIG_DIR/.git"
else
  log "Cloning LazyVim starter into $NVIM_CONFIG_DIR ..."
  git clone --depth=1 https://github.com/LazyVim/starter "$NVIM_CONFIG_DIR"
  rm -rf "$NVIM_CONFIG_DIR/.git"
fi

# --- Add extra popular plugins via LazyVim spec ---
PLUGINS_DIR="$NVIM_CONFIG_DIR/lua/plugins"
mkdir -p "$PLUGINS_DIR"

write_file_if_changed "$PLUGINS_DIR/extras.lua" <<'EOF'
-- Extra popular plugins layered on top of LazyVim starter.
-- Each entry adheres to lazy.nvim spec tables.
return {
  { "nvim-lualine/lualine.nvim", opts = { options = { theme = "auto" } } },
  {
    "nvim-tree/nvim-tree.lua",
    cmd = { "NvimTreeToggle", "NvimTreeFindFile" },
    opts = {},
  },
  {
    "nvim-telescope/telescope.nvim",
    dependencies = {
      { "nvim-lua/plenary.nvim" },
      {
        "nvim-telescope/telescope-fzf-native.nvim",
        build = "make",
        cond = function()
          return vim.fn.executable("make") == 1
        end,
        config = function()
          pcall(function()
            require("telescope").load_extension("fzf")
          end)
        end,
      },
    },
  },
  {
    "nvim-treesitter/nvim-treesitter",
    build = ":TSUpdate",
    opts = {
      ensure_installed = {
        "bash", "lua", "vim", "vimdoc", "json", "yaml", "toml", "python",
        "go", "rust", "javascript", "typescript", "tsx", "html", "css",
      },
    },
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

mkdir -p "$HOME/my_projects"

AUTOCMDS_FILE="$NVIM_CONFIG_DIR/lua/config/autocmds.lua"
mkdir -p "$(dirname "$AUTOCMDS_FILE")"
if ! grep -q \
  'Auto change working directory to ~/my_projects on empty startup' \
  "$AUTOCMDS_FILE" 2>/dev/null; then
  cat >> "$AUTOCMDS_FILE" <<'EOF_ACMD'
-- Auto change working directory to ~/my_projects on empty startup
-- (only when launching nvim without file arguments)
vim.api.nvim_create_autocmd("VimEnter", {
  callback = function()
    if vim.fn.argc() == 0 then
      local dir = vim.fn.expand("~/my_projects")
      if vim.fn.isdirectory(dir) == 1 then
        vim.cmd("cd " .. vim.fn.fnameescape(dir))
      end
    end
  end,
})
EOF_ACMD
fi

require_cmd nvim
log "Syncing plugins headlessly (this may take a while on first run)..."
nvim --headless "+Lazy! sync" +qa || true

log "All done! Launch Neovim with: nvim"
log "Configuration directory: $NVIM_CONFIG_DIR"
