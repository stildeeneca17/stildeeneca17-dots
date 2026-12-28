#!/usr/bin/env bash
# shellcheck disable=SC2016,SC2034,SC2012  # checks are single-quoted code run by eval; ls on a known dir
# Simulated macOS install on Linux (or macOS): runs ./install.sh with uname/brew/curl/git/chsh replaced by
# stubs and HOME pointing to a temp dir. Starts from what the old copy-based installer left behind and checks
# dry-run safety, linking, backups, idempotency and the OpenCode 2 step. Nothing outside the temp dir is touched.
#
#   tests/macos-sim.sh            exit 0 when every check passes
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
export HOME="$T/home" STATE="$T/state" STUB="$T/bin"
mkdir -p "$HOME" "$STATE" "$STUB"
REAL_GIT="$(command -v git)"
export REAL_GIT

stub() {
  printf '#!/usr/bin/env bash\n%s\n' "$2" >"$STUB/$1"
  chmod +x "$STUB/$1"
}
stub uname 'case "${1:-}" in -m) echo arm64;; *) echo Darwin;; esac'
stub brew 'case "$1" in
  --version) echo "Homebrew 4.9.9 (stub)";;
  --prefix) echo /opt/homebrew;;
  shellenv) :;;
  bundle) f=""; for a in "$@"; do case "$a" in --file=*) f="${a#--file=}";; esac; done
          n="$(basename "$f")"
          case "$2" in
            check) grep -qxF "$n" "$STATE/bundled" 2>/dev/null && exit 0
                   case " $* " in *" --verbose "*) echo "→ (stub) $n needs to be installed";; esac; exit 1;;
            install) echo "$n" >>"$STATE/bundled"; echo "brew bundle $n" >>"$STATE/calls";;
          esac;;
  *) echo "brew $*" >>"$STATE/calls";;
esac'

# curl: writes a fake install script for each known URL
cat >"$STUB/curl" <<'EOF'
#!/usr/bin/env bash
out=""; url=""
while [ $# -gt 0 ]; do case "$1" in -o) out="$2"; shift;; http*) url="$1";; esac; shift; done
echo "curl $url" >>"$STATE/calls"
case "$url" in
  *opencode.ai/v2/install*)
    cat >"$out" <<'SCRIPT'
echo "opencode-installer $*" >>"$STATE/calls"
mkdir -p "$HOME/.opencode/bin"
printf '#!/bin/sh\necho v2.4.1\n' >"$HOME/.opencode/bin/opencode"
chmod +x "$HOME/.opencode/bin/opencode"
SCRIPT
    ;;
  *ohmyzsh*) echo 'mkdir -p "$HOME/.oh-my-zsh/custom/themes"' >"$out" ;;
  *claude.ai*) printf 'mkdir -p "$HOME/.local/bin"; printf "#!/bin/sh\\n" >"$HOME/.local/bin/claude"; chmod +x "$HOME/.local/bin/claude"\n' >"$out" ;;
  *chatgpt.com*) printf 'printf "#!/bin/sh\\n" >"$STUB/codex"; chmod +x "$STUB/codex"\n' >"$out" ;;
  *) : >"$out" ;;
esac
EOF
chmod +x "$STUB/curl"

stub git 'if [ "$1" = clone ]; then d="${@: -1}"; mkdir -p "$d/bin"; printf "#!/bin/sh\nexit 0\n" >"$d/bin/install_plugins"; chmod +x "$d/bin/install_plugins"; echo "git clone $d" >>"$STATE/calls"; exit 0; fi
exec "$REAL_GIT" "$@"'
stub dscl 'echo "UserShell: $(cat "$STATE/shell" 2>/dev/null || echo /bin/zsh)"'
stub chsh 'echo "$2" >"$STATE/shell"; echo "chsh $*" >>"$STATE/calls"'
stub sudo 'cat >/dev/null; echo "sudo $*" >>"$STATE/calls"'
stub npm 'printf "#!/bin/sh\n" >"$STUB/gemini"; chmod +x "$STUB/gemini"; echo "npm $*" >>"$STATE/calls"'
# fish must exist for the default-shell step; a stub is enough
command -v fish >/dev/null 2>&1 || stub fish 'exit 0'

# PATH without the host's opencode/claude/brew, so the run starts like a fresh Mac
CLEAN_PATH="$(printf '%s' "$PATH" | tr ':' '\n' | grep -vE '/\.opencode/bin|/\.local/bin|linuxbrew|/mnt/' | paste -sd: -)"
export PATH="$STUB:$CLEAN_PATH"
export USER=tester SHELL=/usr/bin/fish
FISH="$(command -v fish)"

# ── What the old copy-based installer leaves behind ─────
mkdir -p "$HOME/.config/fish" "$HOME/.config/nvim/lua" "$HOME/.config/opencode/node_modules/x" "$HOME/.config/opencode/plugins"
cp "$REPO/home/.config/tmux/tmux.conf" "$HOME/.tmux.conf"
echo "# old config.fish" >"$HOME/.config/fish/config.fish"
echo "SETUVAR x:1" >"$HOME/.config/fish/fish_variables"
echo "-- old copy" >"$HOME/.config/nvim/init.lua"
echo "my own file" >"$HOME/.config/nvim/lua/mine.lua"
echo '{ "$schema": "https://opencode.ai/config.json" }' >"$HOME/.config/opencode/opencode.json"
# OpenCode 1 plugins as the old installer copied them: a V1-only engram.ts and background-agents.ts
printf 'import type { Plugin } from "@opencode-ai/plugin"\nexport const Engram: Plugin = async () => ({})\n' >"$HOME/.config/opencode/plugins/engram.ts"
printf 'export const BackgroundAgents = async () => ({})\n' >"$HOME/.config/opencode/plugins/background-agents.ts"
printf '[user]\n\tname = Ana\n\temail = ana@x.io\n[core]\n\texcludesfile = ~/.gitignore_global\n\tpager = delta\n' >"$HOME/.gitconfig"

snapshot() { (cd "$HOME" && find . \( -type f -o -type l \) -print0 | LC_ALL=C sort -z | xargs -0 ls -ld 2>/dev/null | awk '{print $1, $5, $NF}'); }
run() { bash "$REPO/install.sh" "$@" 2>&1 | sed 's/\x1b\[[0-9;]*m//g'; }
changes() { sed -n 's/.* \([0-9]*\) change(s).*/\1/p' "$1" | tail -1; }

FAILS=0
chk() {
  if eval "$2"; then
    echo "ok   $1"
  else
    echo "FAIL $1"
    FAILS=$((FAILS + 1))
  fi
}

snapshot >"$T/before"
run --dry-run --yes --profile all >"$T/out1"
snapshot >"$T/after"
cp "$STATE/calls" "$T/dry-run-calls" 2>/dev/null || : >"$T/dry-run-calls"
run --yes --profile all --set-shell >"$T/out2"
ln -s "$REPO/home/.config/fish/conf.d/deno.fish" "$HOME/.config/fish/conf.d/deno.fish" # stale link
run --yes --profile all >"$T/out3"
run --yes --profile all >"$T/out4"

B="$(ls -d "$HOME"/.stildeeneca_backup_* 2>/dev/null | head -1)"
chk "dry-run leaves HOME untouched and runs nothing" 'diff -q "$T/before" "$T/after" >/dev/null && [ ! -s "$T/dry-run-calls" ]'
chk "dry-run announces changes" '[ "$(changes "$T/out1")" -gt 0 ]'
chk "nvim dir is a symlink to the repo" '[ "$(readlink "$HOME/.config/nvim")" = "$REPO/home/.config/nvim" ]'
chk "fish files linked, fish_variables kept" '[ -L "$HOME/.config/fish/conf.d/00-brew.fish" ] && [ -L "$HOME/.config/fish/config.fish" ] && [ -f "$HOME/.config/fish/fish_variables" ] && [ ! -L "$HOME/.config/fish/fish_variables" ]'
chk "tmux.conf linked at the XDG path, old ~/.tmux.conf moved away" '[ -L "$HOME/.config/tmux/tmux.conf" ] && [ ! -e "$HOME/.tmux.conf" ]'
chk "git config + ignore linked, ~/.gitconfig untouched" '[ -L "$HOME/.config/git/config" ] && [ -L "$HOME/.config/git/ignore" ] && "$REAL_GIT" config -f "$HOME/.gitconfig" user.email | grep -q ana@x.io'
chk "warns about ~/.gitconfig overrides and excludesfile" 'grep -q "overrides repo settings: core.pager" "$T/out2" && grep -q "sets core.excludesfile" "$T/out2"'
chk "zsh files linked" '[ -L "$HOME/.zshrc" ] && [ -L "$HOME/.p10k.zsh" ]'
chk "OpenCode 2 installed with --no-modify-path, old ~/.config/opencode left as is" '[ "$("$HOME/.opencode/bin/opencode" --version)" = v2.4.1 ] && grep -q "opencode-installer --no-modify-path" "$STATE/calls" && [ ! -L "$HOME/.config/opencode/opencode.json" ]'
chk "warns about OpenCode 1 plugins" 'grep -q "background-agents.ts is an OpenCode 1 plugin" "$T/out2" && grep -q "engram.ts only supports OpenCode 1" "$T/out2"'
chk "one backup folder with old nvim (incl. own file), tmux.conf, config.fish and MANIFEST" '[ "$(ls -d "$HOME"/.stildeeneca_backup_* | wc -l)" -eq 1 ] && [ -f "$B/.config/nvim/lua/mine.lua" ] && [ -f "$B/.tmux.conf" ] && [ -f "$B/.config/fish/config.fish" ] && [ -s "$B/MANIFEST" ]'
chk "default shell switched with --set-shell" '[ "$(cat "$STATE/shell")" = "$FISH" ]'
chk "stale link to a deleted repo file removed" '[ ! -L "$HOME/.config/fish/conf.d/deno.fish" ] && grep -q "Removed stale link" "$T/out3"'
chk "last run makes 0 changes" '[ "$(changes "$T/out4")" = 0 ]'
chk "orca profile (in --profile all) installs packages/orca.Brewfile" 'grep -q "brew bundle orca.Brewfile" "$STATE/calls"'
chk "next steps mention Orca" 'grep -q "Orca  *open Orca from Applications" "$T/out2"'

if [ "$FAILS" -gt 0 ]; then
  echo "── install output (run 2):"
  cat "$T/out2"
  exit 1
fi
echo "all checks passed"
