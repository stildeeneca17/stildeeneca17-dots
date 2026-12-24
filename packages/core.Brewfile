# core — always installed. Shell, prompt, tmux, Neovim, Git and everyday CLI tools.
# Used by: brew bundle --file=packages/core.Brewfile --no-upgrade

# ── Shell & prompt ────────────────────────────────────────
brew "fish"
brew "starship"
brew "carapace"
brew "zoxide"
brew "atuin"
brew "direnv"

# ── Terminal multiplexer ──────────────────────────────────
brew "tmux"

# ── Neovim and what LazyVim needs ─────────────────────────
brew "neovim"
brew "node"              # LSP servers installed by Mason
brew "gcc"
brew "tree-sitter-cli"   # `tree-sitter` command used by nvim-treesitter
brew "ripgrep"
brew "fd"
brew "fzf"
brew "lazygit"

# ── Git ───────────────────────────────────────────────────
brew "git"
brew "git-delta"
brew "gh"

# ── CLI utilities ─────────────────────────────────────────
brew "bat"
brew "eza"
brew "tree"
brew "jq"
brew "yq"
brew "coreutils" if OS.mac?   # GNU tools on macOS; Linux already has them
brew "curl"
brew "wget"
brew "htop"
brew "btop"
brew "fastfetch"
brew "tlrc"              # official tldr client (the "tldr" formula was removed)
brew "xh"
brew "mkcert"
brew "shellcheck"
