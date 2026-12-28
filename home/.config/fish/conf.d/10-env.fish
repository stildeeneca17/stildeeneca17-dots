# Environment shared by every platform. fish_add_path skips directories that do not exist.
set -gx EDITOR nvim
set -gx VISUAL nvim
set -g fish_greeting ""

fish_add_path -g $HOME/.local/bin
# OpenCode 2 (official installer, run with --no-modify-path by install.sh)
fish_add_path -g $HOME/.opencode/bin

# pyenv (languages profile)
set -gx PYENV_ROOT $HOME/.pyenv
fish_add_path -g $PYENV_ROOT/bin $PYENV_ROOT/shims

# Deno (languages profile)
set -gx DENO_INSTALL $HOME/.deno
if test -f $DENO_INSTALL/env.fish
    source $DENO_INSTALL/env.fish
else
    fish_add_path -g $DENO_INSTALL/bin
end
