# ╔══════════════════════════════════════════════╗
# ║          stildeeneca17 — Fish Config         ║
# ╚══════════════════════════════════════════════╝
#
# Fish loads conf.d/*.fish (in name order) before this file:
#   00-brew.fish     Homebrew paths on macOS and Linux
#   10-env.fish      EDITOR, PATH, pyenv, deno
#   20-tools.fish    starship, zoxide, fzf, pyenv, direnv
#   30-aliases.fish  k, lg, ll, l, ai, air
#
# For machine-specific settings, add a file to ~/.config/fish/conf.d/ that is not in the
# repo (for example local.fish). The installer only links the files listed above.

if status is-interactive
    fish_vi_key_bindings
end
