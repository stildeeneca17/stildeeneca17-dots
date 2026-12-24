# Aliases are defined only when their tool is installed, so a missing tool shows
# "Unknown command" instead of a confusing error from inside the alias.
status is-interactive; or return

command -q kubectl; and alias k kubectl
command -q lazygit; and alias lg lazygit
if command -q eza
    alias ll 'eza --icons -la'
    alias l 'eza --icons'
end

# OpenCode: `ai` opens the TUI, `air "<prompt>"` runs one prompt. Models are chosen in
# opencode.json or with -m (list them with `opencode models`).
if command -q opencode
    alias ai opencode
    alias air 'opencode run'
end
