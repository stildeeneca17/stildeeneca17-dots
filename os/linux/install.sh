#!/usr/bin/env bash
# shellcheck source-path=SCRIPTDIR/../..
# Linux installer for Ubuntu/Debian, native or under WSL2. Run it through ./install.sh.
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

# ══════════════════════════════════════════════════════════
#   CHECKS
# ══════════════════════════════════════════════════════════

[[ "$(uname -s)" == "Linux" ]] || die "os/linux/install.sh only supports Linux. Detected: $(uname -s)"
[[ "$(id -u)" -ne 0 ]] || die "Run as your regular user (with sudo), not as root: Homebrew refuses to run as root."
[[ -r /etc/os-release ]] || die "Cannot read /etc/os-release"
# shellcheck disable=SC1091
. /etc/os-release
case " ${ID:-} ${ID_LIKE:-} " in
  *" ubuntu "* | *" debian "*) ;;
  *) die "Only Ubuntu and Debian (or derivatives) are supported. Detected: ${PRETTY_NAME:-unknown}" ;;
esac
command -v sudo >/dev/null 2>&1 || die "sudo is required (for apt and /etc/shells)"

IS_WSL=false
if [[ -n "${WSL_DISTRO_NAME:-}" ]] || grep -qi microsoft /proc/version 2>/dev/null; then IS_WSL=true; fi
SYSTEM_LABEL="${PRETTY_NAME:-Linux}"
if $IS_WSL; then SYSTEM_LABEL="$SYSTEM_LABEL — WSL2 (${WSL_DISTRO_NAME:-distro})"; fi

# ══════════════════════════════════════════════════════════
#   LINUX-ONLY STEPS
# ══════════════════════════════════════════════════════════

apt_installed() {
  [[ "$(dpkg-query -W -f='${Status}' "$1" 2>/dev/null || true)" == "install ok installed" ]]
}

step_apt_prereqs() {
  log_step "📦  APT prerequisites"
  local wanted missing="" pkg
  wanted="$(sed -e 's/#.*//' -e '/^[[:space:]]*$/d' "$PACKAGES_DIR/apt.txt")"
  for pkg in $wanted; do
    apt_installed "$pkg" || missing="$missing $pkg"
  done
  if [[ -z "$missing" ]]; then
    log_skip "packages/apt.txt — everything installed"
    return
  fi
  note_change
  if $DRY_RUN; then
    log_info "[dry-run] Would run: sudo apt-get install$missing"
    return
  fi
  log_info "Installing$missing (sudo)..."
  sudo apt-get update -qq || die "apt-get update failed"
  # shellcheck disable=SC2086  # word splitting of the package list is intended
  sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends $missing ||
    die "apt-get install failed:$missing"
  log_ok "APT prerequisites installed"
}

step_wsl_checks() {
  log_step "🪟  WSL"
  case "$REPO_DIR" in
    /mnt/[a-z]/*)
      add_warning "The repo is on a Windows drive ($REPO_DIR). Clone it under ~ for speed: git clone ... ~/dotfiles"
      ;;
    *) log_skip "Repo is on the Linux filesystem" ;;
  esac

  has_profile devops || return 0
  # Docker comes from Docker Desktop on Windows (README → Windows prerequisites), never from apt
  if apt_installed docker-ce; then
    add_warning "docker-ce is installed inside this distro. With Docker Desktop, uninstall it to avoid conflicts (sudo apt-get remove docker-ce docker-ce-cli)"
  fi
  local docker_path
  docker_path="$(command -v docker 2>/dev/null || true)"
  if [[ -z "$docker_path" ]]; then
    add_warning "docker not found. Install Docker Desktop on Windows and enable Settings → Resources → WSL Integration for this distro"
  elif ! docker info >/dev/null 2>&1; then
    # With Docker Desktop stopped, the integration link is gone and docker.exe from Windows is found instead
    add_warning "Docker engine not reachable. Start Docker Desktop on Windows and check Settings → Resources → WSL Integration for this distro"
  elif [[ "$docker_path" == /mnt/* ]]; then
    add_warning "docker runs the Windows docker.exe (Docker VMM mode): no socket in WSL, so lazydocker and Testcontainers fail. In Docker Desktop, enable 'Use WSL 2 based engine'"
  else
    log_skip "Docker Desktop reachable from WSL"
  fi
}

# ══════════════════════════════════════════════════════════
#   RUN
# ══════════════════════════════════════════════════════════

print_plan "Linux" "$SYSTEM_LABEL"

step_apt_prereqs

log_step "🍺  Homebrew"
ensure_brew
# shellcheck disable=SC2119  # no always-on extra Brewfile on Linux
bundle_selected_profiles

run_common_steps

if $IS_WSL; then step_wsl_checks; fi

step_default_shell "$(getent passwd "$(id -un)" | cut -d: -f7)"

if $IS_WSL; then
  print_next_steps "Windows side        ${DIM}font + WezTerm: os/windows/install.ps1 (see README)${RESET}"
else
  print_next_steps "Terminal font       ${DIM}install MesloLGS Nerd Font and select it in your terminal${RESET}"
fi
