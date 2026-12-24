# Homebrew on Apple Silicon (/opt/homebrew), Intel macOS (/usr/local) or Linux/WSL
# (/home/linuxbrew/.linuxbrew). Same effect as `brew shellenv`, without running brew.
if not set -q HOMEBREW_PREFIX
    for prefix in /opt/homebrew /usr/local /home/linuxbrew/.linuxbrew
        if test -x $prefix/bin/brew
            set -gx HOMEBREW_PREFIX $prefix
            set -gx HOMEBREW_CELLAR $prefix/Cellar
            if test $prefix = /usr/local
                set -gx HOMEBREW_REPOSITORY $prefix/Homebrew
            else
                set -gx HOMEBREW_REPOSITORY $prefix
            end
            break
        end
    end
end

if set -q HOMEBREW_PREFIX
    fish_add_path -g $HOMEBREW_PREFIX/bin $HOMEBREW_PREFIX/sbin
    set -q MANPATH; or set -gx MANPATH ''
    contains -- $HOMEBREW_PREFIX/share/man $MANPATH; or set -gx --prepend MANPATH $HOMEBREW_PREFIX/share/man
    set -q INFOPATH; or set -gx INFOPATH ''
    contains -- $HOMEBREW_PREFIX/share/info $INFOPATH; or set -gx --prepend INFOPATH $HOMEBREW_PREFIX/share/info
end
