# Interactive integrations. Each one loads only if the tool is installed.
status is-interactive; or return

if command -q pyenv
    pyenv init - fish | source
    if command -q pyenv-virtualenv-init
        pyenv virtualenv-init - fish | source
    end
end

command -q starship; and starship init fish | source
command -q zoxide; and zoxide init fish | source
command -q fzf; and fzf --fish | source
command -q direnv; and direnv hook fish | source
