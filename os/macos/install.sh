#!/usr/bin/env bash
# shellcheck source-path=SCRIPTDIR/../..
# macOS installer. Run it through ./install.sh at the repo root, or directly.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
DOTFILES_HOME="$REPO_DIR/home"
# shellcheck disable=SC2034  # used by lib/brew.sh
PACKAGES_DIR="$REPO_DIR/packages"

# shellcheck source=lib/log.sh
source "$REPO_DIR/lib/log.sh"
# shellcheck source=lib/args.sh
source "$REPO_DIR/lib/args.sh"
# shellcheck source=lib/backup.sh
source "$REPO_DIR/lib/backup.sh"
# shellcheck source=lib/link.sh
source "$REPO_DIR/lib/link.sh"
# shellcheck source=lib/brew.sh
source "$REPO_DIR/lib/brew.sh"
# shellcheck source=lib/steps.sh
source "$REPO_DIR/lib/steps.sh"

parse_args "$@"

[[ "$(uname)" == "Darwin" ]] || die "os/macos/install.sh only supports macOS. Detected: $(uname)"
if [[ "$(uname -m)" == "arm64" ]]; then ARCH_LABEL="Apple Silicon (arm64)"; else ARCH_LABEL="Intel (x86_64)"; fi

print_plan "macOS" "$ARCH_LABEL"

log_step "🍺  Homebrew"
ensure_brew
bundle_selected_profiles macos

run_common_steps

step_default_shell "$(dscl . -read "/Users/$USER" UserShell 2>/dev/null | awk '{print $2}')"

print_next_steps "iTerm2 font         ${DIM}Settings → Profiles → Text → MesloLGS Nerd Font Mono${RESET}"
