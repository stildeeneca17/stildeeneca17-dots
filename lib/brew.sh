# shellcheck shell=bash
# Homebrew helpers. Requires PACKAGES_DIR (absolute path to packages/).

_brew_shellenv() {
  local prefix
  for prefix in /opt/homebrew /usr/local /home/linuxbrew/.linuxbrew; do
    if [[ -x "$prefix/bin/brew" ]]; then
      eval "$("$prefix/bin/brew" shellenv)"
      return 0
    fi
  done
  return 1
}

ensure_brew() {
  if command -v brew >/dev/null 2>&1 || _brew_shellenv; then
    log_skip "Homebrew already installed ($(brew --version | head -1))"
    return
  fi
  note_change
  if $DRY_RUN; then
    log_info "[dry-run] Would install Homebrew"
    return
  fi
  log_info "Installing Homebrew..."
  local noninteractive=""
  $ASSUME_YES && noninteractive=1
  NONINTERACTIVE="$noninteractive" /bin/bash -c \
    "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  _brew_shellenv || die "Homebrew installed but brew is not on PATH"
  log_ok "Homebrew installed"
}

# bundle_profile <name> [essential commands]  → brew bundle packages/<name>.Brewfile
# If the bundle fails, the installer stops only when one of the essential commands is still
# missing; otherwise the failure becomes a warning that lists the unmet entries.
bundle_profile() {
  local name="$1" essential="${2:-}"
  local file="$PACKAGES_DIR/$name.Brewfile"
  [[ -f "$file" ]] || die "Missing package list: packages/$name.Brewfile"

  if ! command -v brew >/dev/null 2>&1; then
    # Only reachable in --dry-run before Homebrew exists
    note_change
    log_info "[dry-run] Would install everything in packages/$name.Brewfile"
    return
  fi

  if brew bundle check --file="$file" --no-upgrade >/dev/null 2>&1; then
    log_skip "packages/$name.Brewfile — everything installed"
    return
  fi

  note_change
  if $DRY_RUN; then
    log_info "[dry-run] Would install from packages/$name.Brewfile:"
    brew bundle check --file="$file" --no-upgrade --verbose 2>&1 | sed 's/^/        /' || true
    return
  fi

  log_info "Installing packages/$name.Brewfile..."
  local log
  log="$(mktemp)"
  if HOMEBREW_BUNDLE_NO_LOCK=1 brew bundle install --file="$file" --no-upgrade 2>&1 | tee "$log"; then
    rm -f "$log"
    log_ok "packages/$name.Brewfile installed"
    return
  fi

  local unmet cmd missing=""
  unmet="$(brew bundle check --file="$file" --no-upgrade --verbose 2>&1 | sed -n 's/^→ //p' | tr '\n' ';' || true)"
  for cmd in $essential; do
    command -v "$cmd" >/dev/null 2>&1 || missing="$missing $cmd"
  done
  # Brewfiles declare their third-party taps as trusted; an older Homebrew may still refuse them
  if grep -q "untrusted tap" "$log"; then
    add_warning "Homebrew refused an untrusted tap in packages/$name.Brewfile. Run: brew update, then rerun ./install.sh (or trust it once: brew trust <tap>)"
  fi
  rm -f "$log"
  if [[ -n "$missing" ]]; then
    die "brew bundle failed for packages/$name.Brewfile and essential tools are missing:$missing"
  fi
  add_warning "packages/$name.Brewfile partly failed (${unmet%;}) — rerun: brew bundle --file=packages/$name.Brewfile"
}
