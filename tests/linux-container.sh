#!/usr/bin/env bash
# Real install in a clean Ubuntu/Debian container (needs Docker and internet; ~6 min for core,
# ~15 min with ai,devops,languages): installs the given profiles twice as a non-root user with sudo,
# then checks that the second run makes 0 changes, that every selected Brewfile is satisfied (third-party
# taps included), that the main tools are on PATH and that LazyVim passes :checkhealth lazy.
#
#   tests/linux-container.sh [image] [profiles]     defaults: ubuntu:24.04 core
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
IMAGE="${1:-ubuntu:24.04}"
PROFILES="${2:-core}"
TAG="dots-test:$(echo "$IMAGE" | tr ':/' '--')"
CTX="$(mktemp -d)"
trap 'rm -rf "$CTX"' EXIT

# Build context: tracked and new files of the repo, without .git
mkdir -p "$CTX/dotfiles"
(cd "$REPO" && git ls-files -co --exclude-standard | tar -cf - -T -) | tar -xf - -C "$CTX/dotfiles"
cat >"$CTX/Dockerfile" <<EOF
FROM $IMAGE
RUN apt-get update -qq && apt-get install -y -qq sudo >/dev/null \\
 && useradd -m -s /bin/bash tester \\
 && echo 'tester ALL=(ALL) NOPASSWD:ALL' >/etc/sudoers.d/tester
COPY --chown=tester:tester dotfiles /home/tester/dotfiles
USER tester
WORKDIR /home/tester/dotfiles
ENV LANG=C.UTF-8
EOF
docker build -q -t "$TAG" "$CTX" >/dev/null

docker run --rm -e PROFILES="$PROFILES" "$TAG" bash -c '
set -uo pipefail
strip() { sed "s/\x1b\[[0-9;]*m//g"; }
changes() { sed -n "s/.* \([0-9]*\) change(s).*/\1/p" "$1" | tail -1; }
FAILS=0
chk() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; FAILS=$((FAILS + 1)); fi; }

./install.sh --yes --profile "$PROFILES" 2>&1 | strip >/tmp/run1.log
./install.sh --yes --profile "$PROFILES" 2>&1 | strip >/tmp/run2.log
eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv)"

chk "first run finishes" "grep -q \"Done — \" /tmp/run1.log"
chk "second run makes 0 changes" "[ \"\$(changes /tmp/run2.log)\" = 0 ]"
for c in fish starship tmux nvim git delta rg fd fzf lazygit eza bat zoxide tree-sitter; do
  chk "$c on PATH" "command -v $c >/dev/null"
done
chk "configs are symlinks into the repo" "[ -L ~/.config/nvim ] && [ -L ~/.config/tmux/tmux.conf ] && [ -L ~/.config/fish/config.fish ]"
chk "fish loads the config" "fish -i -c \"set -q HOMEBREW_PREFIX\" </dev/null >/dev/null 2>&1"
chk "no Brewfile left partly installed" "! grep -q \"partly failed\" /tmp/run1.log"
chk "no untrusted-tap refusals" "! grep -q \"untrusted tap\" /tmp/run1.log"
for p in ${PROFILES//,/ }; do
  [ -f packages/$p.Brewfile ] || continue
  chk "packages/$p.Brewfile satisfied" "brew bundle check --file=packages/$p.Brewfile --no-upgrade >/dev/null 2>&1"
done
case ",$PROFILES," in *,ai,*) for c in engram gga; do chk "$c on PATH (third-party tap)" "command -v $c >/dev/null"; done ;; esac
case ",$PROFILES," in *,devops,*) for c in flux terraform; do chk "$c on PATH (third-party tap)" "command -v $c >/dev/null"; done ;; esac

timeout 900 nvim --headless "+Lazy! sync" +qa >/tmp/lazy.log 2>&1
chk "LazyVim installed its plugins" "[ \"\$(ls ~/.local/share/nvim/lazy | wc -l)\" -gt 20 ]"
for mod in lazy lazyvim; do
  HEALTH_MOD=$mod HEALTH_OUT=/tmp/h-$mod.txt nvim --headless "+luafile tests/nvim-health.lua" "+qa!" >/dev/null 2>&1
  chk ":checkhealth $mod has no ERROR or WARNING" "[ -s /tmp/h-$mod.txt ] && ! grep -qE \"ERROR|WARNING\" /tmp/h-$mod.txt"
done

if [ "$FAILS" -gt 0 ]; then
  echo "── run 1:"; tail -40 /tmp/run1.log
  echo "── run 2:"; tail -20 /tmp/run2.log
  for f in /tmp/h-*.txt; do echo "── $f:"; grep -E "ERROR|WARNING" "$f"; done
  exit 1
fi
echo "all checks passed"
'
